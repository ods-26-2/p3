# P3: composição, build e ciclo de vida na Jetson
 
Repositório do **P3**, componente do grupo **SIS-1** (Sistemas) da disciplina **ODS: Oficina de Desenvolvimento de Software 2026/2**. O P3 define como cada aplicação e cada inferência é empacotada, construída, subida, testada e removida na placa **NVIDIA Jetson Orin** do laboratório (`ods-pc`, JetPack 6.2.1 / L4T R36.4.7).
 
> **Este README é para os grupos das aplicações (A1 a A8).** Ele explica o que a Jetson entrega à sua aplicação, como pedir, como testar e o que esperar. Os detalhes internos do P3 estão no [`CLAUDE.md`](CLAUDE.md) e no [`journal.md`](journal.md).
 
---
 
## 1. Vocabulário
 
| Sigla | Significado | Exemplos |
|---|---|---|
| **A** | **Aplicação** (produto de um grupo) | A1 Indústria, A2 Acesso, A3 Monitoramento, A4 Esporte, A5 EPI, A6 Libras, A7 Restaurante, A8 Estacionamento |
| **I** | **Inferência** (modelo que roda na Jetson e publica no Kafka) | I1 detecção, I2 rastreio, I3 calibração, I4 Libras, I5 fala, I6 QR/barras, I7 placas, I8 inspeção de peças, I9 EPI |
| **S** | **Serviço** (roda fora da placa, na nuvem) | S1 zonas, S2 regras e eventos, S3 alertas, S4 evidência de mídia, S5 métricas, S6 síntese de Libras |
| **P** | **Plataforma** | P1 imagem do sistema, P2 runtime de aceleração (TensorRT), **P3 composição e build**, P4 vídeo, P5 áudio, P6 gravação, P7 pan-tilt |
| **B** | Frentes transversais | B1 contratos, B3 barramento (Kafka), B4 testes de integração, B5 modelos |
 
Quem é quem nas aplicações: A1 VER-1, A2 VER-2, A3 VER-6, A4 INV-1, A5 VER-3, A6 APL-2, A7 VER-4, A8 VER-5.
 
---
 
## 2. Arranjo atual
 
Desde **23/11/2026**, as aplicações rodam **na nuvem** e a Jetson roda as **inferências**. Tudo se encontra no **Kafka da nuvem**:
 
```
 Jetson (P3)                        Nuvem
 ┌──────────────────────┐          ┌───────────────────────┐
 │ I1 I2 I3 I6 I7 I8 …  │ ──────▶  │ Kafka 34.66.235.91:9093│ ──▶ Aplicações A1…A8
 └──────────────────────┘          └───────────────────────┘     e serviços S1…S6
```
 
- A sua aplicação **consome os tópicos `ods.*`** publicados pelas inferências da placa. Não é preciso rodar nada na Jetson para recebê-los.
- **Exceção, o A6 (Libras):** a cadeia inteira (I4, A6 e S6) roda na placa, usando o **Kafka da placa** (`172.18.4.56:9093`).
- O **container `kafka` da placa pertence a outro grupo** e não é gerenciado pelo P3. Ele precisa continuar de pé.
 
---
 
## 3. O que cada aplicação recebe da Jetson
 
**Estado da placa em 06/12/2026:** só a build `inf_i5` está de pé (I5 + P5 simulado), mais o Kafka da turma. As demais builds foram removidas para liberar disco e **precisam ser subidas de novo** (`./ods.sh trocar inf`), o que pode exigir reconstruir imagens. A coluna abaixo mostra o **último aceite na placa**, não o que está de pé agora. O estado por componente fica em [`situacao_componentes.md`](situacao_componentes.md).
 
| App | Consome da Jetson | Build que entrega | Último aceite na placa | Observação |
|---|---|---|---|---|
| **A1** Indústria | `ods.i8.piece_analysis` | `inf_a1` + `inf_a4` | 7/0/0 em 03/12 | O I8 só publica quando há uma **sessão do I1** (VER1) pedida. |
| **A2** Acesso | `ods.i6.code_read` | `inf_a2` | 5/0/0 em 02/12 (vídeo de QR) | O compose lê a câmera do P4 (`imx519`) desde 04/12, ainda não rodado na placa. O A2 só associa `cam0` à catraca; o modo vídeo volta com `I6_SOURCE_MODE=direto`. |
| **A3** Monitoramento | `ods.i2.tracks` | `inf_a4` | I1 + I2: 10/0/0 em 03/12; VER6 ainda não rodado | O A3 não envia `START` ao I1: o P3 dispara a sessão VER6 no teste. |
| **A4** Esporte | `ods.i1.detections`, `ods.i2.tracks`, `ods.i3.calibration` | `inf_a4` | 10/0/0 em 03/12 | O A4 comanda o I1 sozinho. |
| **A5** EPI | `ods.i3.calibration` (e I1/I2/I9) | `inf_a4`; I9 na nuvem | I1 VER3 → I9: 8/0/2 em 02/12 | O P3 dispara a sessão VER3 no teste. Faltam correspondências para calibrar as câmeras do A5. |
| **A6** Libras | `ods.i4.sign`, `ods.i4.facial_marker`, `ods.s6.synthesis.reply` | `a6` sobre `inf_i4` (na **placa**) | 11/0/1 em 03/12 | Os commits novos do A6 e do S6 (04/12) ainda não rodaram. A tela usa o S6 simulado interno (ver §8). |
| **A7** Restaurante | `ods.i5.transcript` | `inf_i5` | 7/0/0 em 02/12 | **De pé agora**, mas o Whisper em FP16 repete texto: a qualidade da transcrição ainda não é boa. |
| **A8** Estacionamento | `ods.i7.plate_read` | `inf_a8` | 5/0/0 em 02/12 | Lê o `cam0.mp4` em laço, `source_id` `cam-entrada`. |
 
**Como pedir uma sessão do I1** (A1, A3 e A5 hoje dependem disso): o I1 é um orquestrador que escuta `ods.i1.command` (`START`, `HEARTBEAT` e `STOP` por equipe). Para o seu grupo dispensar o P3, envie o seu próprio `START`. O procedimento está em [`validacao/inf_a4/GUIA-BUILD-INF-A4.md`](validacao/inf_a4/GUIA-BUILD-INF-A4.md). O I1 atende **um modelo por vez** na GPU, com fila.
 
---
 
## 4. Como usar uma build
 
Tudo roda **na Jetson**, em `builds/`.
 
```bash
cd /opt/ods/p3-main/builds
./ods.sh lista                 # o que cada build ocupa na placa
./ods.sh trocar inf            # sobe todas as inferências da nuvem (mantém as outras de pé)
./ods.sh trocar a6             # sobe a cadeia do A6 (sobe antes a inf_i4)
```
 
Dentro de `builds/<build>/`:
 
| Comando | O que faz |
|---|---|
| `./<build>.sh` | Confere disco e Kafka, baixa o código no commit fixado, constrói só o que falta, sobe e espera |
| `./<build>.sh testar` | Teste de aceitação pelo Kafka. Grava o relatório em `resultados/` e a evidência em `validacao/` |
| `./<build>.sh status` / `parar` | Estado atual / derruba a build (volumes ficam) |
| `./limpar.sh` | Remove os containers (volumes ficam) |
| `./limpar.sh --imagens` | Remove também as imagens da build e o cache |
| `./limpar.sh --dados` | Remove também os volumes (pede para digitar o nome da build) |
| `./limpar.sh --codigo` | Remove também os clones usados só por ela |
 
Cada build em uso tem um `GUIA-RAPIDO.md` ou um `GUIA-BUILD-*.md` (em `validacao/<build>/`) explicando como disparar, testar e onde verificar.
 
### Builds disponíveis
 
| Build | O que sobe | Kafka |
|---|---|---|
| `inf_a4` | I1 (orquestrador, GPU) + I2; I3 sob demanda | nuvem |
| `inf_a1` | I8 real (`i8-serve`) | nuvem |
| `inf_a2` | I6 contínuo | nuvem |
| `inf_a8` | I7 contínuo (GPU) | nuvem |
| `inf_i5` | I5 (Whisper na GPU) + P5 simulado | nuvem |
| `inf` | I9 e I3; ao ser acionada, sobe as bases acima | nuvem |
| `inf_i4` | I4 (Libras ao vivo) + P4 simulado | placa |
| `a6` | A6 + S6, sobre a `inf_i4` | placa |
| `i1` | Orquestrador permanente do I1 (parado; a `inf_a4` tem o I1 próprio) | nuvem |
| `a1` … `a8` | Aplicação completa e cadeia P4 → I1 → I2 → S1 → S4/S5 na própria placa | placa |
 
As builds `a1` a `a8` são do arranjo anterior. **A `a8` e a `a5` foram executadas na placa.** As demais foram escritas e validadas só fora dela. Hoje o caminho principal são as builds `inf_*`.
 
---
 
## 5. Como validamos
 
Três camadas, todas com evidência versionada em `validacao/<build>/evidencias/`:
 
| Camada | O que confere | Onde |
|---|---|---|
| **Aceite pelo Kafka** (`C`, `T-*`) | A inferência publica, no contrato da B1/B4, o que a aplicação consome | `./<build>.sh testar` |
| **Sistema** (`S1`–`S9`) | Containers estáveis, memória, portas, volumes, reinício, tags de versão, disco, segredos e logs | `validacao/validacao-geral/validar-sistema.sh <app>` |
| **Fluxo pela API** (`F`) | Fluxo ponta a ponta da aplicação, sem deixar resíduo | `validacao/<app>/validar-<app>-fluxo.sh` |
 
Os resultados dizem sempre **onde** foram obtidos (Jetson, notebook ou simulação). Um `PASSOU 10/0/0` significa 10 passaram, 0 falharam, 0 avisos. Antes de tudo, `validacao/validacao-geral/validar-hardware-jetson.sh` confere arquitetura, GPU, CUDA, JetPack e memória.
 
---
 
## 6. Regras do P3
 
- **Versões fixas:** cada repositório fica fixado por **commit completo** no `<build>.env`. Nunca `main` ou `latest`. Quando o código mais apto está noutra branch (por exemplo `develop`), a build usa essa branch, fixada por commit.
- **Não alteramos o código dos grupos.** Defeitos viram recado ao grupo dono. Contornos ficam só no compose ou no comando, comentados com o motivo.
- **Segredos** ficam em `<build>.secrets.env`, fora do Git (`.gitignore`). Cada build traz um `.secrets.env.exemplo`.
- **Sem CI de imagens:** as imagens são construídas na própria Jetson, a partir de clones em `/opt/ods/src`.
- **Disco é o maior risco.** O cartão tem 57 GB. Abaixo de 4 GB livres as builds param. Já tivemos o Kafka da turma fora do ar por disco cheio.
- **Nunca tocamos** no container `kafka`, nas imagens base do SIS-1 (`l4t-*`, `ods/base-gpu`) nem nos recursos de outros grupos.
- **Pastas do SIS-2 (P4 e vídeos): somente leitura.**
 
---
 
## 7. Estrutura do repositório
 
```text
p3/
├── builds/                         # Uma pasta por build (compose, .env, scripts, testes)
│   ├── ods.sh                      # lista, troca e orquestra as builds
│   ├── comum/                      # lib.sh, preparar-codigo.sh, aceite/, utilitários compartilhados
│   ├── a1 … a8/                    # aplicações completas na placa (arranjo anterior)
│   ├── inf/, inf_a1/, inf_a2/      # inferências para a nuvem (ver §4)
│   ├── inf_a4/, inf_a8/, inf_i5/
│   ├── inf_i4/, a6/                # cadeia do A6 na placa
│   └── i1/                         # orquestrador permanente do I1
├── validacao/                      # Critérios, scripts e evidências por build
│   ├── README.md                   # critérios S1–S9 e convenções dos scripts
│   ├── validacao-geral/            # hardware, sistema (S1–S9) e funções comuns
│   └── a1…a8, inf*, i1, placa/     # relatórios, guias de build e evidências
├── evidencias/                     # Verificações de comunicação e de borda/latência com data
├── image-base-v1/                  # Imagem base do sistema (P1) e padrão de nomes
│   ├── gerar-imagem.sh             # backup da raiz via SSH com zstd
│   ├── imagem-base-v1.sha256       # hash do imagem-base-v1.tar.zst
│   ├── manifesto.txt, pacotes-*.txt
│   └── padronizacao/               # PADRAO-NOMES.md e verificar-padrao.sh
├── orçamento_de_memoria_e_GPU/     # Orçamento de RAM/VRAM (PDF) e log de tegrastats
├── política_de_armazenamento/      # Política de disco (PDF) e alerta_disco.sh
├── assets/                         # Vídeos de teste das equipes (VER1, INV1, epi)
├── situacao_componentes.md         # Estado de cada I e de cada A atendido
├── journal.md                      # Retrato do projeto: pedidos, estado e mensagens às equipes
├── CLAUDE.md                       # Contexto técnico, regras e pendências por equipe
└── faltaA8.md                      # Lista do que falta para o A8 usar um portão de verdade
```
 
`temp/` é o diário de trabalho local do P3 e fica fora do Git.
 
### Imagem base (`image-base-v1`)
 
- L4T R36.4.7 · JetPack 6.2.1 · CUDA 12.6.
- Arquivo `imagem-base-v1.tar.zst` (~9,1 GiB comprimido, ~21,8 GiB expandido), **fora do Git** pelo tamanho.
- SHA-256: `21ecc4ada2912ee077589be450707e0b5bfdbab5d36f6462f7907344d2363ea7`.
- Exclui `/home`, `/tmp`, `/var/tmp`, partições de firmware e imagens Docker em uso.
 
```bash
sha256sum -c image-base-v1/imagem-base-v1.sha256
```
 
### Padrão de nomes e disco
 
- Formato de referência para imagens: `ods/<serviço>:<versão>-jp6.2.1-b<ID>` (ver `image-base-v1/padronizacao/PADRAO-NOMES.md`). As builds do P3 usam hoje `ods-<serviço>:<commit>`, por decisão do grupo.
- `alerta_disco.sh` avisa quando a raiz passa de 80% de uso e pode rodar em `cron`.
 
---
 
## 8. Pendências que dependem dos grupos
 
O quadro completo, por equipe, está na §8 do [`CLAUDE.md`](CLAUDE.md). Os pontos que mais bloqueiam hoje:
 
| Grupo | O que ajudaria |
|---|---|
| **VER-1, VER-3, VER-6** (A1, A5, A3) | Enviar o próprio `START` ao I1 (`ods.i1.command`) para dispensar o disparo manual do P3. |
| **VER-3** (A5) | Enviar correspondências das câmeras para o P3 rodar o I3. Sem calibração, as zonas ficam em pixels. |
| **VER-4** (A7, I5) | O texto do Whisper FP16 entra em repetição. A engine em precisão mista não compilou no decoder por falta de memória. |
| **APL-2** (A6) | A tela usa a resposta do S6 simulado interno, não a do S6 real. O A6 precisa assinar `ods.s6.synthesis.trajectory`. Trocar a chave pública da API Qwen3. |
| **VER-2** (A2, I6) | Confirmar a chave AES da nuvem (hoje a de teste) e levar o limite de taxa do `image_analysis` para a `main`. |
| **SIS-2** (P4, P5, P7) | P5 sem serviço e sem modo de arquivo; P7 sem Kafka. |
| **TRA-1** (Kafka) | O broker da turma não reinicia sozinho, não tem autenticação e já mudou de listener sem aviso. |
 
---
 
## 9. Contato
 
Problemas com uma build ou pedidos de mudança: fale com o **SIS-1 (P3)**. Se for um defeito no código do seu componente, nós **não** o alteramos: registramos o recado e combinamos a correção com o seu grupo.
 
