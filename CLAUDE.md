# CLAUDE.md — Builds das aplicações ODS 2026/2 (P3 · SIS-1)

Este arquivo é o contexto de trabalho do Claude Code para a frente **P3** (composição, build e ciclo de vida das aplicações) do projeto ODS 2026/2. Coloque-o na raiz do clone do repositório `ods-26-2/p3`.

---

## 0. Antes de qualquer coisa: registro de progresso (obrigatório)

O trabalho é longo e a máquina pode desligar no meio (queda de energia, sessão encerrada). Todo avanço precisa estar em disco, nunca só na conversa.

1. **No início de toda sessão:**
   - Se existir `temp/PROGRESSO.md`, leia o arquivo inteiro antes de fazer qualquer coisa e retome a partir de **"Próximo passo"**.
   - Se a pasta `temp/` não existir, crie com `mkdir -p temp`.
   - Se o arquivo não existir, crie `temp/PROGRESSO.md` com o modelo abaixo.
2. **Depois de cada passo significativo,** atualize o arquivo **imediatamente**. Contam como passo: uma decisão tomada, um arquivo criado ou alterado, um resultado de comando, um problema descoberto ou uma resposta do usuário que muda o plano. Não acumule para o fim.
3. **Antes de um comando demorado** (build, teste, download), registre o que vai rodar e como retomar se for interrompido.
4. **Mantenha o bloco "Estado atual" no topo** sempre reescrito com a situação presente. Abaixo dele, o **Registro** é só acréscimo: nunca apague entradas.
5. **Quando o Registro passar de ~500 linhas,** mova as entradas antigas para `temp/PROGRESSO-arquivo-AAAA-MM-DD.md` e deixe um link no lugar.
6. **`journal.md` (raiz, versionado) é o retrato do projeto** (pedido do usuário, 27/11/2026): pedidos, estado das builds, pendências do P3, mensagens às equipes e resultados. Atualize-o **a cada pedido do usuário**, além do `temp/PROGRESSO.md`, que continua sendo o diário detalhado.
7. **`temp/` é diário de trabalho local.** Fica fora do Git (acrescente `temp/` ao `.gitignore` se ainda não estiver), a menos que o usuário peça para versionar.

Modelo de `temp/PROGRESSO.md`:

```markdown
# Progresso — builds ODS (P3)

## Estado atual
- Aplicação em foco: A?
- Fase: (levantamento | compose | script | teste | validado na Jetson)
- Último resultado: …
- Próximo passo: …
- Bloqueios / perguntas abertas ao usuário: …

## Registro
### AAAA-MM-DD HH:MM — <título curto>
- Feito: …
- Arquivos: …
- Resultado / evidência: …
- Próximo: …
```

---

## 1. Objetivo final

Gerar **uma pasta por aplicação principal (A1 a A8)** no repositório `p3`, cada uma capaz de subir a aplicação inteira, com toda a sua cadeia de dependências, com um comando só, e de limpá-la com outro:

```
builds/<app>/                      ex.: builds/a8/
├── <app>.sh                       sobe tudo: ./<app>.sh [subir|testar|status|parar]
├── limpar.sh                      remove o que a build criou (ver seção 7)
├── docker-compose.yml             composição: app + componentes + one-shots
├── <app>.env                      commits fixados, endereço do Kafka, caminhos (vai para o Git)
├── <app>.secrets.env.exemplo      modelo dos segredos (o .secrets.env real NÃO vai para o Git)
├── preparar-codigo.sh             clona/atualiza os repositórios nos commits do .env
├── artefatos/                     artefatos de exemplo (zonas, regras…) quando a app ainda não publicou os reais
└── aceite/                        teste de aceitação da app (opcional, recomendado)
```

**A8 é a referência:** ver a seção 5. Só falta o `limpar.sh` dele. As demais aplicações seguem o mesmo molde.

---

## 2. Contexto do projeto

- **Projeto:** ODS 2026/2. Arquitetura **6c** com quatro camadas, documentada em `ods-6cfinal.html` (Especificação de interfaces 1.0, de 13/10/2026). Peça o arquivo ao usuário se precisar de um contrato.
  - **Plataforma:** P1 imagem do sistema, P2 runtime de aceleração, P3 composição e build, P4 vídeo, P5 áudio, P6 gravação e replay, P7 pan-tilt.
  - **Inferência:** I1 detecção, I2 rastreio, I3 calibração, I4 Libras, I5 fala, I6 QR/barras, I7 placas, I8 inspeção de peças, I9 EPI.
  - **Serviços:** S1 zonas, S2 regras e eventos, S3 alertas, S4 evidência de mídia, S5 métricas, S6 síntese de Libras.
  - **Aplicações:** A1 Indústria (VER-1), A2 Acesso (VER-2), A3 Monitoramento (VER-6), A4 Esporte (INV-1), A5 EPI (VER-3), A6 Libras (APL-2), A7 Restaurante (VER-4), A8 Estacionamento (VER-5).
  - **Frentes transversais:** B1 contratos e validador (TRA-1), B2 tempo e replay (TRA-2), B3 barramento (TRA-1), B4 testes de integração (TRA-2), B5 modelos e artefatos (MOD-1), B6 interface (MOD-2).
- **Papel do P3, segundo o plano:** *"P3, pertencente ao SIS-1, define a composição, a build e o ciclo de vida por aplicação. Os squads donos fornecem componentes e artefatos versionados. O squad da aplicação seleciona versões e parâmetros. B1, B3 e B4 fornecem contratos, padrões de integração e verificação."* O P3 também empacota os serviços em container.
- **Código:** um repositório por componente em `https://github.com/ods-26-2/<id>` (`p4`, `i1`, `s5`, `a8`…), todos públicos.
  - **Branches:** a maioria só tem `main`. O S4 usa `master`, o S2 tem a versão mais nova em `develop`, e o **I1 usa sempre a `develop` como base** (decisão do usuário, 14/11/2026). **Regra geral (usuário, 27/11/2026):** se o código mais apto está numa branch diferente da `main`, a build usa essa branch (fixada por commit); conferir com `git rev-list --left-right --count main...<branch>`. Hoje: A3 `dev`; I1 `feat/cpu-gpu-prefetch` na `inf_a4` e no `builds/i1` (02/12/2026; `0aa2c55` desde 03/12); I7 e A8 voltaram para a `main` em 01/12/2026 (a VER-5 mesclou: I7 `7cd86d2`, A8 `c2fe14c`; a `inf_a8` segue no `9e24056`, mesmo código do I7).
  - **Sem CI de imagens:** as imagens são **construídas na própria Jetson**, a partir dos clones, no commit fixado.
- **Barramento:** Kafka. O Guia de Uso do Kafka (TRA-1) **proíbe broker paralelo**: toda build usa o Kafka compartilhado da turma. O repositório `b3` está vazio, e não há configuração do broker versionada.
- **Arranjo desde 23/11/2026 (usuário):** as aplicações migraram para a nuvem; a Jetson roda as inferências (os I's). O I1 usa o **Kafka da nuvem** `34.66.235.91:9093` (em 23/11 a porta recusou conexão de fora do laboratório: conferir na placa). As builds A1–A8 ainda apontam para o Kafka da placa.

---

## 3. A Jetson (ambiente de execução)

| Item | Valor |
|---|---|
| Máquina | Jetson Orin, usuário `ods`, hostname `ods-pc`, JetPack 6.2.1 |
| Disco | Cartão de **57 GB** (`/dev/mmcblk0p1`). **É o maior risco operacional.** |
| IP no laboratório | `172.18.4.56` |
| Kafka da turma | Container **`kafka`** (`confluentinc/cp-kafka:latest`), de **outro grupo**, com `restart: no` e **sem autenticação** |
| Listeners do Kafka | `INTERNAL localhost:9092` (só fora de containers) · **`PRIVATE 172.18.4.56:9093` (o que as builds usam)** · `EXTERNAL 200.17.66.56:9094` |
| Clone do p3 | `/opt/ods/p3` (dono `ods:docker`) |
| **Clone de trabalho do P3 (desde 01/12/2026)** | **`/opt/ods/p3-main`**: worktree da `main` (o `/opt/ods/p3` ficou na branch `provas`, de outra pessoa; não mexer). Ele fica em detached HEAD (para não prender a `main` e não bloquear o outro clone): atualizar com `git fetch && git checkout --detach origin/main`, não com `git pull`. Builds novas daqui. Os `.local.env`, `.secrets.env` e `resultados/` das builds antigas estão só em `/opt/ods/p3`: daqui, subir só a build da vez (`./<app>.sh`), sem `./ods.sh trocar`, que recriaria as outras a partir desta pasta |
| Código das equipes | `/opt/ods/src/<repo>` (criado pelo `preparar-codigo.sh`) |
| Dados | `/var/lib/ods/` (artefatos, vídeos, imagens do I7, mídia) |

**Onde você está rodando:** confirme com o usuário, ou com `hostname`, se o Claude Code está na Jetson (`ods-pc`) ou no computador dele. Fora da Jetson, você só edita arquivos, valida (`docker compose config`, `bash -n`, `shellcheck`) e prepara commits. Os comandos na placa ficam com o usuário, que traz a saída de volta.

**Para conferir o Kafka da turma:**

```bash
docker ps -a --filter name='^kafka$' --format '{{.Names}} {{.Status}}'
docker run --rm confluentinc/cp-kafka:latest kafka-broker-api-versions \
  --bootstrap-server 172.18.4.56:9093 2>/dev/null | grep -m1 'id:'   # deve terminar em "-> ("
```

O dono já mudou os listeners três vezes sem aviso. Se uma build parar de conectar, olhe primeiro `docker inspect kafka` (`KAFKA_ADVERTISED_LISTENERS`).

---

## 4. Regras de trabalho (não negociáveis)

**Disco**
- Antes e depois de cada build, rode `df -h /`. Abaixo de **4 GB livres**, pare.
- Depois de cada build, rode **`docker builder prune -af`**. Sem o `-a`, uns 9 GB de cache ficaram para trás.
- O disco encheu duas vezes na mesma semana. Na primeira, o Kafka da turma caiu por 4 dias.

**Comandos proibidos sem o usuário pedir explicitamente:**
- `docker system prune -a` e `docker image prune -a`: apagam imagens de serviços sob demanda (P4, I1, I7…) e as imagens base do SIS-1.
- `docker volume prune` e `docker compose down -v`: apagam bancos, clipes e o cache de modelo do I7.

**Recursos de outros grupos:** nunca pare, recrie nem reconfigure o container `kafka`, as imagens `nvcr.io/nvidia/l4t-*` e `ods/base-gpu:*` (do SIS-1) nem os containers e volumes de outras aplicações (`a1-*` etc.).

**P4 e pastas do `sys2` (SIS-2): só leitura** (usuário, 26/11/2026). O P3 não altera nada em `/home/sys2` (código do P4, venv, vídeos): montagens só leitura, `git --no-optional-locks`, scripts do P4 com `PYTHONDONTWRITEBYTECODE=1`, e nada de apagar arquivo deles (nem socket velho no `/tmp`: avisar a SIS-2).

**Mínimo necessário:**
- O usuário quer **só o que a aplicação precisa**.
- Antes de compor, **leia o código da aplicação** para ver o que ela de fato consome. A árvore da 6c é o alvo, mas o código pode estar atrás dela: o A8 hoje só consome `ods.i7.plate_read`.
- Diferencie sempre "mínimo pelo código" de "cadeia do plano".

**Versões:** todo repositório fica fixado por commit completo no `<app>.env`. Nunca use `main` ou `latest` numa build.

**Segredos:** ficam só em `<app>.secrets.env`, fora do Git. O `.gitignore` do p3 já tem `builds/*/*.secrets.env`.

**Honestidade sobre validação:**
- Diga sempre o que foi validado e onde: `config` local, simulação ou execução na Jetson.
- Contornos provisórios ficam comentados no compose, com o motivo e como desfazer.

**Não editar o código das equipes.**
- Defeitos do código vão como recado para o squad dono.
- Contornos, só no compose ou no comando, e documentados.

---

## 5. Estado atual: A8 (referência, validado na Jetson)

**Arquivos em `builds/a8/`:** `a8.sh`, `limpar.sh`, `docker-compose.yml`, `a8.env`, `a8.secrets.env.exemplo`, `preparar-codigo.sh`, `artefatos/zones-a8-p3-1.json` e `.descriptor.json`, `aceite/aceite_a8.py`.

**`limpar.sh`** (13/11/2026) usa `builds/comum/lib.sh`; o `a8.sh` validado continua independente da lib.

### Builds A1–A7 e estrutura comum (13/11/2026, ainda não rodadas na Jetson)

- `builds/comum/lib.sh` (subir/status/parar/limpar), `comum/preparar-codigo.sh` (todo `<REPO>_REF` do `.env`), `comum/kafka_override/sitecustomize.py` (broker fixo no código; usado pelo A3).
- `builds/ods.sh`: `lista` e `trocar <app>` (limpa as outras com `--imagens --manter <app>` e sobe a nova).
- `builds/a1` … `builds/a7`: mesmo molde do A8; resumo por app em `builds/README.md`.
- Testes (13/11/2026): `./<app>.sh testar` (aceitação pelo Kafka, `builds/comum/aceite/` + `<app>/aceite/`), `validacao/validacao-geral/validar-sistema.sh <app>` (S1–S9) e `validacao/<app>/validar-<app>-fluxo.sh` (API). Testados só fora da placa: Kafka e APIs falsos (caminhos de falha e de sucesso).
- Validado só fora da Jetson: `bash -n`, checagem estática em Python (variáveis, commits, contextos e `COPY` no commit fixado) e os scripts contra um `docker` simulado. **Falta `docker compose config` real e a execução na placa.**

### Build dedicada do I1 (23/11/2026; aceite rodado na Jetson em 24/11 com o Kafka da placa)

- `builds/i1/` (projeto `ods-i1`): serviço **permanente**, o orquestrador do I1 (develop `3b2a9cc`, `I1/run_orchestrator.py`), sempre de pé (`restart: unless-stopped`, log com rotação). Ele escuta `ods.i1.command` (`START`/`HEARTBEAT`/`STOP` por equipe; fila FIFO; um modelo por vez na GPU; TTL padrão de 60 s) e publica em `ods.i1.detections`.
- Engines de `I1_PACOTES` (plates, epi, industry, sports) em `/var/lib/ods/engines`; vídeos em `VIDEO_DIR` (`<SQUAD>.mp4`); sockets do P4 de outra build via `ipc: host` + `I1_P4_DIR` (`/var/lib/ods/p4-shm`) em `/tmp`.
- `./ods.sh trocar` não a remove; `comum/lib.sh` (`ODS_PERMANENTES`) protege a imagem dela no `limpar.sh --imagens` das apps. A futura build de "todas as inferências" pede ao I1 por comando, sem `i1` próprio.
- Guia e resultado esperado: `validacao/i1/GUIA-BUILD-I1.md`; teste `./i1.sh testar` (T01–T42).
- **Jetson, 24/11/2026** (Kafka da placa): `./i1.sh testar` PASSOU 16, FALHOU 0, AVISO 1 (`validacao/i1/evidencias/aceite-i1-20261124-011649.txt`). Troca de modelo 0,2–0,8 s; ~25 quadros/s; sem reinício nem OOM. O AVISO (T1-INV1) era a bola fora de cena nos 30 primeiros quadros do `INV1.mp4` (ONNX na CPU confirma; bola a partir do quadro ~120): o teste passou a pedir 150 quadros ao INV1 (`I1_TESTE_QUADROS_EQUIPE`), ainda não rodado.
- Broker: o da nuvem (`KAFKA_BROKER`; `KAFKA_CONTAINER=` vazio faz a `checar_kafka` da lib não procurar o container `kafka` local). Em 23/11 o da nuvem estava desligado (porta recusada da Jetson e do notebook): o teste vai no Kafka da placa via `builds/i1/i1.local.env` (cópia do `.exemplo`; a lib lê `<app>.local.env`, fora do Git, depois do `<app>.env`).
- Vídeos das equipes versionados em `assets/` (`VER1.mp4` 4K, `INV1.mp4`, `epi.mp4`); `./i1.sh videos` (também no `subir`) copia para `VIDEO_DIR` e cria os links `<SQUAD>.mp4` de `I1_VIDEOS`. O `cam0.mp4` (VER5) já está na placa.
- A8 e A5 passaram para o I1 `3b2a9cc` (23/11, só `I1_REF`; não testados com ele).

### Build "inf": todas as inferências (24/11/2026; validada na Jetson em 25/11 com o Kafka da placa)

- **Desde 27/11/2026, a `inf` roda SOBRE as builds da nuvem** (Jetson 28/11, nuvem: `./inf.sh testar` 8/0/2, `validacao/inf/evidencias/aceite-inf-20261128-120314.txt`) (decisão do usuário): I1/I2 da `inf_a4`, I8 da `inf_a1`, I6 da `inf_a2`, I7 da `inf_a8`. A `inf` fica só com o `i9` contínuo (`249ac83`, Dockerfile da equipe) e o `i3` sob demanda; `./ods.sh trocar inf` sobe as quatro antes (`base_de` com várias builds); `./inf.sh testar` dispara I1 e I3 e espera, juntos, os tópicos dos contínuos que estão rodando (`INF_ESPERA_NUVEM_S`, 420 s); T-I7 exige `-fp16` no log do i7 da `inf_a8`; `testar-inf-repos.sh` lê imagens e commits das builds da nuvem e roda o `test_i6.py` (R-I6). I4 (`d6a2185`) e I5 (`aabe73b`) atualizados só nos comentários do `inf.env`, fora. Estado por componente: `situacao_componentes.md` (raiz). O texto abaixo descreve o arranjo anterior.

- `builds/inf/` (projeto `ods-inf`): **sem `i1` nem `i2` próprios desde 27/11/2026** (decisão do usuário): usa os da `inf_a4` (pede ao I1 dela por `ods.i1.command`, `./inf.sh i1 [EQUIPE] [QUADROS]`, com `"source": "/videos-p3/<EQUIPE>.mp4"` quando o vídeo do P3 existe; recusa subir se o broker do I1 for outro; avisa se o I1 permanente estiver de pé). `./ods.sh trocar inf` mantém e sobe a `inf_a4` antes (`base_de`; `limpar.sh --manter` aceita várias builds). **Atenção:** `./ods.sh trocar <outra app>` derruba a `inf_a4` e deixa o A4 da nuvem sem detecções. Commits desde 27/11: I2 `5f4957c`, I3 `0a7f944`, I6 `89143c9` (imagem nova, também lê o P4 por SHM; aqui no modo teste). **I4 fora desde 27/11** (decisão do usuário; comentado como o I5): as imagens `ods-i4*` já construídas não saem com o `limpar.sh`. **Jetson 27/11/2026, Kafka da nuvem:** `./inf.sh testar` PASSOU 8, FALHOU 0, AVISO 2 (T-I4/T-I5, fora) — `validacao/inf/evidencias/aceite-inf-20261127-005013.txt`; I7 `-fp16`, I1 sem reinício.
- Contínuos: `i2`, `i4-server` + `i4` (Libras ao vivo; servidor websocket 18080 em `127.0.0.1`), `i5` **fora desde 24/11** (comentado no compose a pedido do usuário, que tem build própria do I5 na placa; a imagem `ods-i5-cpu` sai), `i6` (vídeo de QR gerado pelo P3 em `VIDEO_DIR/inf-qr.mp4`), `i9`. Sob demanda: `i3` (quadra do A4, `--registro` em volume), `i4-video`, `i5-audio`, `i7` (`--video`; **detector na GPU** desde 24/11: imagem do P3 `ods-i7-gpu` na base `l4t-tensorrt` do I1, P2 0.2.0a1 [trt], lê a engine `app-plates-1.0.0` do I1 — mesmo ONNX, sha256 `b698a519…`; OCR em CPU; T-I7 exige `artifact_version` `-fp16`), `i8` (mocks 2.0).
- Commits mais novos que os das apps: I3 `c3d876e`, I4 `503f64b`, I5 `d7b1379`, I7 `1441bbb`. Script do I8 movido para `builds/comum/i8` (o A1 também usa).
- `./inf.sh testar`: contagem por tópico antes/depois dos disparos (T-I1…T-I9 + T-I1M memória do I1). Guia: `validacao/inf/GUIA-BUILD-INF.md`.
- **Jetson, 25/11/2026 (Kafka da placa):** `./inf.sh testar` PASSOU 9, FALHOU 0, AVISO 1 (T-I5, fora) — `validacao/inf/evidencias/aceite-inf-20261125-080428.txt`. I7 na GPU (`-fp16`, 4 placas). No 1º teste o I7 caiu uma vez com código 139 (SIGSEGV) antes de baixar o OCR; não se repetiu (causa não confirmada). Suítes das equipes nas imagens (`validacao/inf/testar-inf-repos.sh`): I1 45/46, I2 35, I3 33, I8 139, I9 130 OK; I4 74/77 (`pyarrow` × numpy). Imagem `ods-i7-gpu`: 1,86 GB. Disco depois: ~6 GB livres.
- Lições: `docker compose run -T` deixa o stdin ligado ao terminal sem ser TTY (o I3 com `--linhas` travou lendo): disparos com `< /dev/null`. O `.dockerignore` do I2 e do I3 tira os testes da imagem. Kafka da nuvem desligado em 25/11 (recusa imediata da placa e do notebook): troca descrita no guia, quando a TRA-1 ligar.

### Build "inf_a4": só I1, I2 e I3 para o A4 (25/11/2026 como `inf_restrita`, renomeada em 26/11; Jetson: PASSOU 10/10 nos Kafkas da placa e da nuvem)

- `builds/inf_a4/` (projeto `ods-inf_a4`): **I1 próprio** (orquestrador, mesma imagem `ods-i1-gpu:<I1_REF>` do `builds/i1`, grupo `ods-i1-inf-a4`) + `i2` contínuos; `i3` sob demanda. Commits = HEAD de cada repo (I1 **`feat/cpu-gpu-prefetch` `0aa2c55` desde 03/12/2026** (pedido do usuário: +2 commits sobre o `768881c`: pacote **`app-industry` 1.1.0** para VER1/A1, engine nova a compilar na placa, mesma entrada/saída do 1.0.0; `realtime_sync` espera quando adiantado; modo benchmark no `demo_kafka_bus.py`; suíte no notebook 54/55; **Jetson 04/12 (03/12 22:46 na placa), Kafka da nuvem: `./inf_a4.sh testar` PASSOU 10/0/0**, `aceite-inf_a4-20261203-224515.txt`; sessões longas do `768881c` na placa: 78–84 quadros/s, infer 9,2 ms; imagens `ods-i1-gpu:3b2a9cc` e `768881c` removidas, disco 6,2 GB livres). Antes `768881c` desde 02/12/2026 (pedido do usuário; `develop` `140ac9d` + 1 commit de desempenho: prefetch da decodificação e do letterbox na CPU enquanto a GPU infere, tempos por etapa na linha "Sessão … encerrada", logs em stdout UTC, pré-criação de `ods.i1.command`/`ods.i1.detections`; `I1_PREFETCH_BUFFER` 2; `--realtime-sync` desligado; pacotes de modelo iguais, engines valem; também no `builds/i1`; **Jetson 03/12, Kafka da nuvem: `./inf_a4.sh testar` PASSOU 10/0/0**, `aceite-inf_a4-20261203-120016.txt`; 1ª sessão do container: 150 quadros em 10,2 s com a carga da engine, decode 12,3 ms, pre 7,6 ms, infer 18,8 ms, pub 1,9 ms; ganho de quadros/s ainda não medido com sessão longa), antes develop `3b2a9cc`, I2 `5283d60`, I3 `0a7f944` desde 26/11: só documentação a mais que o `c3d876e`). É a camada 1-2 do A4 (A4, I3 de registro e S1 na nuvem; o A4 pede o I1 por `ods.i1.command`, câmera `INV1`; a `cal-INV1-1` já foi publicada pelo INV-1, por isso o I3 daqui calibra só o `source_id` do teste).
- **Kafka da nuvem** (`34.66.235.91:9093`, no `.env`). "Manter o Kafka local" = **manter o container `kafka` da placa rodando** (usuário, 25/11), não usar o broker dele: a build confere (`KAFKA_LOCAL_CONTAINER`) e avisa se estiver parado. Broker da placa só por `inf_a4.local.env`. Recusa subir/testar se o I1 permanente estiver de pé no mesmo broker (dois orquestradores na GPU): `../i1/i1.sh parar`.
- Testes: `./inf_a4.sh testar` (T-I1/T-I1S/T-I1G/T-I1M/T-I2/T-I3 por `source_id` do teste + T-C1–T-C4: contrato com o schema do próprio repositório, dentro da imagem dele, `contrato/validar.py`) e `./inf_a4.sh repos` (= `validacao/inf/testar-inf-repos.sh --build inf_a4`; o `testar-i1-servico.sh` aceita `--build inf_a4`). Guia: `validacao/inf_a4/GUIA-BUILD-INF-A4.md`.
- Dependências (6c): P2 (wheel 0.2.0a1 na imagem do I1; existe 0.2.0a3), B5 (pacotes na develop do I1, mais novos que a `main` do B5), P4 opcional.
- Vídeos (25/11): o I1 lê a pasta **original** do código, `/home/sys2/SIS-2/videos` (existe na placa, dono `sys2`/SIS-2; INV1, INV2, VER2, VER2_2, VER5), montada só leitura no mesmo caminho, sem `I1_VIDEOS_DIR` e sem criar a pasta (`create_host_path: false`). Os do P3 ficam em `/videos-p3` (pedido com `"source"`). O I1 não registra no log qual vídeo abriu.
- **P4 da SIS-2 → I1** (26/11): `./inf_a4.sh p4 [VIDEO] [QUADROS]` sobe o P4 nativo (`/home/sys2/SIS-2/p4`, `sudo -u sys2`, `p4_demo.sh video`), lê um quadro com o `p4_ler.sh`, pede ao I1 `"source": "video"` e confere detecções e contrato (T-P4A…T-P4T). **Desde 03/12/2026 o padrão é `I1_P4_DIR=/tmp`** (o `/tmp` da placa, **só leitura** no I1; antes `/var/lib/ods/p4-shm`, e o socket ficava invisível: 0 quadros do P4, relato de um grupo); `./inf_a4.sh status` confere o socket e a montagem. Antes era contorno no `inf_a4.local.env`. Com o P4, o I1 publica com o `source_id` do P4 (`file_INV1`), não o `INV1` que o A4 espera. Validado só em simulação.
- **Guardar/restaurar pelo notebook** (26/11, rodam NO NOTEBOOK, por `ssh`, sem arquivo na placa): `builds/inf_a4/guardar-no-notebook.sh` (`docker save` das 3 imagens + engines do I1 → `~/ods-imagens/inf_a4-<data>/`) e `builds/inf_a4/subir-do-notebook.sh [pasta]` (confere commits e disco, `docker load`, engines, `./inf_a4.sh subir`). De fora do laboratório: `--comprimir-na-placa` / `--descomprimir-na-placa` (zstd ou gzip na placa, `nice 19`) e `JETSON=<endereço>`.
- **Jetson 25/11, Kafka da nuvem:** `./inf_a4.sh testar` PASSOU 10/0/0 (antes da troca para a pasta original); do notebook, os 5 tópicos aparecem na nuvem.

### Build "inf_a8": I7 contínuo para o A8 da nuvem (27/11/2026; Jetson: PASSOU 5/0/0 na nuvem)

- **08/12/2026 (pedido do usuário; não rodado na placa):** I7 `main` `d7e39ed` (envio opcional dos mosaicos ao A8, `scripts/envio_mosaicos.py`; `MOSAICO_ENVIO_URL`/`MOSAICO_TOKEN` vêm de `I7_MOSAICO_*` do `inf_a8.local.env`, fora do Git) e `I7_SOURCE_ID=12312312312312/cam-entrada` (o envio exige CNPJ).
- **Projeto e serviço:** `builds/inf_a8/` (projeto `ods-inf_a8`) sobe só o `i7` contínuo. Desde 27/11 usa o I7 `development` `9e24056` (Jetson 28/11: 5/0/0, `aceite-inf_a8-20261128-120413.txt`) (contém a `main` `1441bbb`; valida o contrato antes de publicar; `SALVAR_MOSAICOS=publicados`). A `inf` não tem mais I7. A engine `app-plates-1.0.0` é a da `inf_a4`.
- **Entrada:** lê o `cam0.mp4` de `/var/lib/ods/videos` (só leitura, `create_host_path: false`) em laço. Não usa o `VER5.mp4` da SIS-2: as placas dele não são brasileiras, e o I7 descartou todas como "Inválida" na placa em 27/11. A câmera real do P4 não funciona. Segue com pausa de `I7_PAUSA_S`. O laço está no comando do compose: se o I7 falhar, o container sai e o Docker reinicia.
- **Ritmo:** com `I7_TEMPO_REAL=sim`, o `i7_continuo.py` (do P3) faz o I7 ler no ritmo do vídeo. Ele troca o `cv2.VideoCapture` e roda o script do I7 por `runpy`, sem editar o código.
- **Saída:** `source_id` `cam-entrada` (a cancela do A8 só aceita `cam-entrada` e `cam-saida`), no Kafka da nuvem.
- **Por que só o I7:** o A8 (`develop` `f50b5a4`) consome só `ods.i7.plate_read`.
  - O I1 do VER5 fica sob demanda pelo orquestrador da `inf_a4` (`./inf_a8.sh i1`). Uma sessão contínua seguraria o orquestrador e deixaria o A4 sem I1.
  - O I3 e o I6 ficam de fora, porque o A8 não os consome.
- **Convivência:** `ods.sh` tem `NUVEM=(inf_a4 inf_a8)`. Trocar para uma delas, ou para a `inf`, mantém as duas; trocar para uma aplicação derruba as duas, com aviso.
- **Testes:** `./inf_a8.sh testar` (T-I7C, T-I7, T-I7G, T-I7T, T-C1, com o `validar_evento` do I7 dentro da imagem). Guardar e subir pelo notebook com `guardar-no-notebook.sh` e `subir-do-notebook.sh`. Guia: `validacao/inf_a8/GUIA-BUILD-INF-A8.md`.
- **Jetson 27/11, Kafka da nuvem, `cam0.mp4`:** `./inf_a8.sh testar` PASSOU 5/0/0 (9 placas válidas, `-fp16`, captura→publicação 0,1 s, RAM 3,8 GB livres) — `validacao/inf_a8/evidencias/aceite-inf_a8-20261127-020650.txt`. O 1º teste, com o VER5.mp4, não publicou nada (placas estrangeiras).

### Build "inf_a1": I8 contínuo (modelo real) para o A1 da nuvem (refeita em 03/12/2026; ainda não rodada na placa)

- **Desde 03/12/2026 (decisão do usuário):** o `i8` é o serviço real da VER-1, `i8-serve` (I8 `main` `02f41dc`, `Dockerfile.servico` copiado no compose com **uma linha a mais, `pip==26.3`** (contorno de 04/12: o pip 23.0.1 do bookworm não instala o Torch do índice do PyTorch, "inconsistent Name" do `typing_extensions`; o build parou na placa), imagem `ods-i8-servico:<ref>`, Torch CPU, USER 1000). Modelo `caixa_papelao` `*-sprint4-001` (`/repo/models`); `I8_ARTIFACT_VERSION=composition-sprint4-001` (nome do P3, a confirmar com a VER-1). Publica em **`ods.i8.piece_analysis`** (1.0 da B1): o A1 `main` `276cd43` consome os dois tópicos, e os eventos do builder do I8 passam no validador do A1. Nenhuma equipe precisa mudar código, e essa era a condição do usuário. Os **eventos sintéticos saíram** (eram ~5,7 mil por dia no A1). A antiga `ods-i8-publisher:051851f` agora só serve à build `a1`.
- **Quadros:** modo arquivo (`I8_VIDEO`) com o `dataset/real/VER1/VER1.mp4` **do repositório do I8**, o vídeo do treino (1280x720, 7 caixas; o `assets/VER1.mp4` 4K é outro). O `inf_a1.sh` copia o vídeo do commit fixado (`git show`) para `VIDEO_DIR/VER1-i8.mp4`. O I1 da `inf_a4` é pedido com esse arquivo, com `source_id` `VER1-esteira` (`I8_SOURCE_ID`, o filtro do I8) e `session_id` UUID. O I1 e o I8 numeram os quadros do arquivo do mesmo jeito (conferido no código). Sem P4, sem `ipc: host` e sem o `/tmp` da placa.
- **Consequência:** sem sessão do I1, o I8 não publica. O A1 só recebe com `./inf_a1.sh i1` ou `testar`, e a `inf` pede a sessão no T-I8.
- **Testes:** `./inf_a1.sh testar` (T-I8C, T-I1 peças no vídeo, T-I8, T-C1 validador do A1, T-I8R resultados × gabarito, **T-I8L latência I1 → I8 pelo broker**, **T-I8B benchmark da VER-1 na imagem**), `./inf_a1.sh latencia`. O R-I8 do `testar-inf-repos.sh` roda o `tests/` do I8 na imagem (pytest instalado no `/tmp` do container). Guia: `validacao/inf_a1/GUIA-BUILD-INF-A1.md`.
- **Riscos:** o `app-industry` do I1 nunca foi testado no vídeo do I8. Rótulos sem revisão e política provisória (VER-1).
- **Jetson 04/12/2026 (03/12 23:39 na placa), Kafka da nuvem:** `./inf_a1.sh testar` PASSOU 7/0/0 (`aceite-inf_a1-20261203-233536.txt`): 467 `peca` do I1 (`app-industry` 1.1.0) em 240 quadros, 467 eventos válidos no validador do A1, CONFORMING 224 / NON_CONFORMING 225 / UNCERTAIN 18; **latência I1 → I8 p50 65 s, máx 129 s** (fila: I8 a 116 ms por peça na CPU, 3,5 eventos/s, contra 467 detecções em 3,5 s do I1). Imagem `ods-i8-publisher` removida.
- **Validado antes só no notebook:** `bash -n`, YAML e interpolação, `pyflakes`, eventos × validador do A1, `analisar_i8.py` com mensagens simuladas, testes do I8 sem Torch (37 passaram, 1 pulado). **Falta:** `docker compose config`, `shellcheck`, construção e execução na placa.
- **Versão anterior** (Jetson 28/11, Kafka da nuvem: 3/0/0 com os eventos sintéticos): `validacao/inf_a1/evidencias/aceite-inf_a1-20261128-120553.txt`.

### Build "inf_a2": I6 contínuo para o A2 da nuvem (27/11/2026; Jetson 28/11: PASSOU 5/0/0 na nuvem)

- **Projeto e serviço:** `builds/inf_a2/` (projeto `ods-inf_a2`) sobe só o `i6` contínuo. I6 `main` **`442b3cd` desde 04/12/2026** (só QR/CODE128/EAN13; desde o `bf7bb9a`, conversão RG10 da câmera corrigida; antes `89143c9`, validado na placa em 28/11). **Imagem em duas partes desde 04/12** (pedido do usuário): `ods-i6-base:<I6_BASE_VERSAO>` (Dockerfile da VER-2 sem o `COPY`, pip sob `I6_PIP_RESTRICOES`, construída uma vez) + `ods-i6:<ref>` (`FROM` a base + `leitor.py`, segundos); o `inf_a2.sh` avisa se o Dockerfile da VER-2 mudar (`I6_DOCKERFILE_BLOB`). A venv precisa do `--system-site-packages` (o `gi` do modo câmera vem do apt).
- **Fonte desde 04/12/2026 (pedido do usuário; não rodado na placa):** `I6_SOURCE_MODE=camera`, câmera `imx519` do P4 nativo (`/tmp/p4_imx519_shm`, `ipc: host`, `/tmp` só leitura). O `source_id` passa a ser `imx519`, e o A2 (intocado) só liga o `cam0` à catraca. O vídeo de QR abaixo é o modo `direto` (`inf_a2.local.env`).
- **Entrada:** em modo teste, o I6 lê em laço o `VIDEO_DIR/a2-qr.mp4`, no ritmo do vídeo (`builds/comum/ritmo_video.py`, do P3). O `source_id` é `cam0`, que o `catracas.json` do A2 liga à `catraca-01`.
- **QR válido para o A2:**
  - o `codigo_a2.py` monta os 16 bytes (base do CPF de teste, validade de 30 dias, dias da semana) e o `openssl` da placa cifra com AES-256-ECB; o texto do QR é o hex;
  - o vídeo sai do OpenCV da imagem do I6 (`i6/gerar_video_qr_a2.py`);
  - o `inf_a2.sh` refaz o código e o vídeo se o vídeo faltar, se o CPF ou o intervalo mudar, se faltar menos de 1 dia para vencer ou se a chave mudar; para forçar, `./inf_a2.sh qr`;
  - a chave `A2_AES_KEY` fica no `inf_a2.secrets.env`; sem ele, vale a de teste do A2 (`"a"` × 32);
  - **falta confirmar com a VER-2 qual chave o A2 da nuvem usa.**
- **Testes:** `./inf_a2.sh testar` (T-I6C, T-I6, T-I6Q com as regras do A2, T-I6T até 2 s, T-C1 com o `validar_evento_i6`). Guia: `validacao/inf_a2/GUIA-BUILD-INF-A2.md`.
- **Validação:** Jetson 28/11, Kafka da nuvem: `./inf_a2.sh testar` PASSOU 5/0/0 (QR aceito pelas regras do A2, chave de teste) — `validacao/inf_a2/evidencias/aceite-inf_a2-20261128-120509.txt`.

### Build "inf_i5": I5 contínuo (Whisper na GPU) para o A7 da nuvem (01/12/2026; Jetson 02/12: PASSOU 7/0/0 na nuvem, texto com repetição)

- **05/12/2026 (tarde, pedido do usuário; não rodado na placa): I5 `1b6ae3e`** (só Python: corte de frases repetidas no decodificador e no texto final, mais aliases de "Lexie"; Dockerfile e engines iguais; imagem nova `ods-i5-gpu:1b6ae3e`).
- **05/12/2026 (pedido do usuário; não rodado na placa): I5 `266c658` + P5 simulado IGUAL ao P5 real.** A Jetson só precisa disso para o A7 da nuvem (A7 `e88e4c8` consome só `ods.i5.transcript`; métricas locais, sem S5; Ollama vai com o A7). O `p5_sim.py` foi reescrito como o `produtor_shm_ring.py` (`p5` `ba277fd`): anel `/dev/shm/jetson_audio_ring_shm` (65.544 B, `<Q` + 8 × 8.192), S16LE mono 44,1 kHz, blocos de 1.024 amostras, mesmos metadados, unlink ao sair; só muda a origem (silêncio ou fila via `ffmpeg`) e o `source_id` (`p5-sim-p3`). `p5-sim` e `i5` em `ipc: host`; o `i5` usa o ambiente do `Dockerfile.jetson` (contorno de `PYTHONPATH`/`P2_BACKEND` saiu; `I5_IPC`, `P5_SHM_*` e `P5_SIM_CHUNK_MS` saíram). Notebook: consumidor do I5 `266c658` lendo o produtor real (PyAudio falso) e o simulado: iguais (ring, 0 saltos, mesmas chaves). Novo: `./inf_i5.sh p5-sim parar|iniciar` (trocar pelo P5 real), T-P5F, segmento no `status`. Engines valem (mesmos nomes).
- **Projeto e serviços:** `builds/inf_i5/` (projeto `ods-inf_i5`, Kafka da nuvem). Sobe `p5-sim` e `i5` contínuos.
  - `i5`: `main` `aabe73b`, `Dockerfile.jetson` da equipe sem mudança, imagem `ods-i5-gpu:<ref>`.
  - `p5-sim`: P5 simulado pelo P3 (`p5_sim.py`, na mesma imagem, `ipc: shareable`; o `i5` usa `ipc: service:p5-sim`).
  - Faz parte da `inf`: `base_de inf` e `NUVEM` no `ods.sh`. É **base opcional** (`BASES_OPCIONAIS`): sem engines, a troca avisa e segue. O `./inf.sh testar` toca o áudio (T-I5; AVISO sem a build) e o `./inf.sh i5` chama o `falar`.
- **Engines:** `./inf_i5.sh engines [--parar-gpu|--parar-ods] [--pouca-memoria] [--forcar]`, uma vez. Placa 01–02/12: imagem construída; **encoder compilado** (`p2-build`); **decoder falhou por memória** (NvMap error 12, região de 386–773 MB) até com 5,4 GB livres (`--parar-ods`, sessão gráfica e VS Code desligados). `--pouca-memoria` usa o `compilar_baixa_memoria.py` do P3: API do P2 0.2.0a3 (`read_package`, `write_compiled`, manifesto e teste do P2) com o `compile()` trocado (eixos fixados num subprocesso, `parse_from_file`, workspace 256 MB, `builder_optimization_level` 1); testado só com `tensorrt` falso. **Placa 02/12: com `--parar-ods --pouca-memoria` (sessão gráfica e VS Code desligados) o decoder COMPILOU**; as duas engines carregam em `-fp16` e o `jfk.wav` foi transcrito certo (conf 0,90, 929 ms, 1,2 GB de GPU); pastas 670 MB (encoder) e 959 MB (decoder), com as cópias do ONNX.
- **Jetson 02/12/2026, Kafka da nuvem:** `./inf_i5.sh testar` PASSOU 7/0/0 (`validacao/inf_i5/evidencias/aceite-inf_i5-20261201-232531.txt`): `-fp16`, contrato 1/1. **Qualidade ruim:** o texto do `audio4.ogg` começa certo ("Oi gente, tô tentando aqui…") e entra em repetição até 448 tokens (20 s de Whisper para 14,7 s de áudio). **Causa: a engine FP16** (02/12, notebook: o mesmo código do I5 com o ONNX em FP32 transcreve certo e para em 36–56 tokens; `scratchpad` não versionado). O teste confere só se há texto. O `i5` falha a 1ª carga por memória e entra na 2ª (RestartCount 1).
- **Precisão mista (05/12/2026, pedido do usuário; não rodada na placa):** `./inf_i5.sh engines --parar-ods --mista` (implica `--pouca-memoria`). O `compilar_baixa_memoria.py --precisao mista` põe em FP32 os `Reduce`, `Softmax`, `Normalization`, `Pow`, `Sqrt` e os `Sub`/`Add`/`Div` alimentados por eles, com `OBEY_PRECISION_CONSTRAINTS` (`WHISPER_RESTRICAO=prefer` troca por `PREFER_…`); o resto continua em FP16, e o arquivo continua `fp16.engine` (`-fp16`). Registro em `p3-precisao.json`, na pasta da engine; o `status` e o relatório mostram `mista`/`fp16`/`fp16-p2`. Recompila só a engine que não é mista; a antiga fica até a nova ficar pronta. Para o `i5` da build e o recria no fim. Notebook: no grafo ONNX real, a regra marca só as LayerNorm desmontadas e os Softmax (encoder 187 = 25×7+12, decoder 283 = 37×7+24); com `tensorrt` falso, Mul do gamma, MatMul, residual e Erf ficam em FP16. Teste novo **T-I5Q**: palavras esperadas do `audio4.ogg` (`I5_TESTE_PALAVRAS`, mín. 3, tiradas do Whisper FP32 do notebook) e repetição; com a FP16 pura deve FALHAR. Alternativa se o texto seguir ruim: decoder inteiro em FP32 (não preparada). **Placa 05/12: decoder misto NÃO compila** (região consts de 386 MB, NvMap error 12, mesmo com 5,7 GB disponíveis; o FP16 puro compilou com 5,4 GB em 02/12). Ficou: encoder misto + decoder FP16; o encoder misto sozinho não corrigiu o texto (T-I5Q 1/5 e 0/5, conf 0,24–0,38). **Parado por decisão do usuário; para tentar depois: swap temporário em disco** (~3 GB, prioridade acima do zram, só durante a compilação; o kafka da turma pode ter páginas paradas no disco; depois swapoff, apagar o arquivo e fstrim). Alternativa sem swap: ONNX com pesos FP16 antes do parser. **Swap feito (05/12, pedido do usuário; não rodado na placa):** `./inf_i5.sh engines --parar-ods --mista --swap[=GB]` (`WHISPER_SWAP_ARQ`, prioridade 100, desligado/apagado/`fstrim` no `trap`; tamanho automático = o maior que deixa `MIN_LIVRE_GB` no pico `WHISPER_PICO_GB` 2 com os ONNX já baixados, até `WHISPER_SWAP_GB` 3; com 7 GB livres, 1 GB). **Placa 05/12 20:26, swap de 2 GB: falhou igual** (5,5 GB disponíveis, mas só 2 GB livres e 3,8 GB de cache de arquivos). **Hipótese: o NvMap não toma memória do cache** (como o I1 em 14/11); em 02/12 o FP16 compilou logo depois de um `drop_caches`, que o script só rodava abaixo de `WHISPER_RAM_MIN_MB`. Correção (não rodada): `engines` sempre esvazia o cache antes de compilar, e o `compilar_baixa_memoria.py` faz `fsync` + `posix_fadvise(DONTNEED)` nos ONNX (pacote, cópia, temporário), apaga o temporário logo depois do parser e registra livre/disponível/cache no log. **Placa 05/12 20:41: DECODER MISTO COMPILADO** (166 s; `drop_caches` antes: livre 6,5 GB; dentro do container o cache voltou a 3 GB com a conferência de sha256 e o build passou com 2 GB livres / 4,3 GB disponíveis): engine 372 MB, encoder e decoder mistos, `jfk.wav` certo (conf 0,912 contra 0,903 do FP16; 804 ms; GPU 830 MB contra 1,2 GB) — `validacao/inf_i5/evidencias/engines-20261205-204059-mista-decoder-compilado.log`. Qual das duas mudanças decidiu (drop_caches ou fadvise) não dá para separar. Falta o `./inf_i5.sh testar` (T-I5Q).
- **1º teste na placa (02/12):** FALHOU, porque o `p5-sim` não leu o `audio4.ogg` (Opus do WhatsApp): na Jetson o `soundfile` usa a `libsndfile` do Ubuntu 22.04 ("file is malformed"). Corrigido: o `p5_sim.py` cai para o `ffmpeg` da imagem. A 1ª partida do `i5` deu `OUT_OF_MEMORY` ao carregar o decoder (386 MB) enquanto o I1 e o I7 eram religados; a 2ª carregou. O T-I5C conta agora só os erros de memória desde o início do teste. IPC conferido (mesmo segmento nos dois containers).
  - Roda o `src/whisper_setup.py` do I5 (cópia idêntica do `examples/whisper_setup.py` do P2 `fddf028`) na própria imagem.
  - Grava `ENGINES_DIR/whisper-small-{encoder,decoder}-1.0.0`. O nome da pasta é `<artifact_id>-<artifact_version>`, e o `p2.load` procura esse nome em `P2_ENGINE_DIR` (conferido no P2 em 01/12).
  - Confere a carga em `-fp16`, transcreve o `jfk.wav` e apaga os ONNX.
  - Pede `WHISPER_DISCO_MIN_GB` 8 e `WHISPER_RAM_MIN_MB` 4000. O `--parar-gpu` para os `ods-*` com GPU durante a compilação e os religa no fim.
- **P5 simulado:** cria `/dev/shm/jetson_audio_stream_raw` uma vez e o mantém aberto, porque o consumidor do I5 não reconecta.
  - Manda silêncio contínuo, porque o VAD só fecha um lote com silêncio depois da fala.
  - Toca na fila o que o `./inf_i5.sh falar [ARQUIVO]` põe lá (padrão: `audio4.ogg` da equipe). Envelope `ods.p5.audio_chunk` do B1.
  - Sem pedido, não toca nada (nada de pedidos falsos ao A7).
- **Contorno:** o comando chama o `src/pipeline.py` com os argumentos do cenário 1, com `P2_BACKEND=trt` e `/usr/lib/python3.10/dist-packages` no `PYTHONPATH`.
  - O `run.sh`/`1_principal` fixa `PYTHONPATH=/app`, e o `tensorrt` da base fica fora do caminho padrão.
  - Sem o contorno, o P2 iria para o ORT, que no 0.2.0a3 quebra com o `onnxruntime` 1.20.1 do I5 (`ort_state.NotFound`, visto no notebook).
  - `--no-save-json`. `I5_MODO=continuo` (padrão; `wake-word` = cenário 1 com "lexie").
- **Testes:** `./inf_i5.sh testar` (T-I5C, T-P5S, T-I5V, T-I5, T-I5G `-fp16`, T-I5O, T-C1 com o `validar_envelope_i5` do I5 na imagem). Guia: `validacao/inf_i5/GUIA-BUILD-INF-I5.md`.
- **Validado só no notebook:** `bash -n`, YAML e interpolação, `pyflakes`.
  - Simulação com o código real do I5 (`p5_sim.py` → `ShmAudioConsumer` + `RealtimeSpeechPipeline`, P2 falso): 2 áudios seguidos, 2 transcrições, sem reconectar; `validar_i5` 2/2.
  - **Falta:** `docker compose config`, `shellcheck`, docker simulado, compilação das engines e execução na placa. O disco tinha 4,8 GB em 28/11, menos que os 8 GB que a compilação pede.

### Build "inf_i4": I4 (Libras ao vivo) com o pyarrow fixado, vídeo pelo P4 simulado (02/12/2026; base da `a6` desde 03/12; ainda não rodada na placa)

- **P4 real como opção (04/12/2026, pedido do usuário; não rodado na placa):** `I4_FONTE=sim|p4` (padrão `sim`). Com `p4` (no `inf_i4.local.env` + `./inf_i4.sh subir`), o i4 usa `ipc: host` e o `/tmp` da placa só leitura em `/p4host`; `./inf_i4.sh p4 iniciar [VIDEO]|parar|status` roda o `p4_demo.sh kafka` da SIS-2 (`sudo -b -u sys2`, log em `estado/p4-real.log`) com o vídeo **em laço numa sessão só** (publica `ods.session.started` e `ods.p4.frame`) e **reinicia o i4, porque o `ao_vivo` do I4 não reconecta**; `./inf_i4.sh testar` com `p4` (T-P4R, T-P4K, T-I4V = o sinal fecha em laço, sem a cauda de pretos?). Guia §3.1.
- **08/12/2026 (pedido do usuário; não rodado na placa): I4 `4252c0a`, `I4_MODO=calibrado` (padrão; `geral` = o de antes), imagem em duas partes.** O calibrado é o `ao_vivo_calibrado_shm` da INV-2 (perfil `jetson` deles): DTW com `I4_USUARIOS=hugo,lucas,giulia` (94 sinais = léxico do A6; cache versionado `rec_786f175b…` = esses três, partida ~5 s; volume `i4-cache`), publica **só sinal reconhecido** e **nenhum `facial_marker`**; sinal fechado e rejeitado deixa T-I4/T-C1 em AVISO. Imagem: `ods-i4-base:<I4_BASE_VERSAO>` (`py311-1`; apt + torch + requirements, uma vez, perfil `base`) + `ods-i4-p3:<ref>` (código, segundos); o `inf_i4.sh` avisa se `I4_REQS_BLOB`/`I4_DOCKERFILE_BLOB` mudarem. Notebook: `ods.i4.sign` do calibrado passa no `validate_message` da INV-2; assinatura do cache conferida.
- **Desde 03/12/2026 (decisão do usuário):** base da build `a6` (cadeia do A6 inteira na placa): **Kafka da placa** (`172.18.4.56:9093`, `KAFKA_CONTAINER=kafka`; **nunca a nuvem** (usuário, 09/12/2026): `a6.sh` e `inf_i4.sh` recusam `KAFKA_BROKER` fora do `JETSON_IP`, e os `docker run` de testes passam `ODS_KAFKA_BOOTSTRAP`, porque o `ods_bus` do I4/S6 e o Dockerfile do A6 caem na nuvem sem a variável), saiu de `NUVEM` no `ods.sh`, I4 **`d003f95`** (o `s6_synthesis/` saiu do repositório: o `COPY` saiu do `dockerfile_inline`; `ao_vivo` e `ods_bus` iguais ao `34d436c`).
- **Projeto e serviços:** `builds/inf_i4/` (projeto `ods-inf_i4`, **fora** da `inf`). `i4` = `pipeline.live.ao_vivo` da INV-2 (modelo geral `model_versao_final.pt`, `--publish`, `--expr-rules padrao`, `--socket /run/ods/p4_file_shm`, `--save-frames-dir ""`); `p4-sim` = P4 simulado do P3 (`p4_video_sim.py`, com o `ShmBgrPublisher`/`criar_cabecalho_p4r1` do `web_shm_publish.py` da INV-2), `ipc: shareable`, toca o `INV2.mp4` da pasta da SIS-2 (só leitura) **quando pedido** (`./inf_i4.sh tocar`; `I4_LACO=sim` para laço), uma sessão P4 nova por vez.
- **Imagem `ods-i4-p3:<ref>`:** `dockerfile.python` da INV-2 copiado (`dockerfile_inline`), com `pip install -r requirements.txt -c <restrições>` (`I4_RESTRICOES_PIP`, padrão `pyarrow==17.0.0`): fixa o pyarrow sem editar o requirements (o Dockerfile deles só declara o `ARG REQS`).
- **Testes:** `./inf_i4.sh repos` (pytest da INV-2 na imagem + versões de numpy/pyarrow/mediapipe; esperado todos passando, eram 74/77) e `./inf_i4.sh testar` (T-I4C, T-P4S, T-I4V, T-I4 pela sessão do teste, T-C1/T-C2 com o `validate_message` do `ods_bus` da INV-2). O texto dos sinais não é conferido. Guia: `validacao/inf_i4/GUIA-BUILD-INF-I4.md`.
- **Validado só no notebook:** `bash -n`, YAML e interpolação, `pyflakes`; `p4_video_sim.py` com ponte P4R1 falsa e vídeos gerados (fila, sessões, redimensionamento, socket velho); `validar_i4.py` com mensagens do `build_message` da INV-2.

### Build "a6": cadeia do A6 (Libras) inteira na placa (03/12/2026; **Jetson 03/12, 3ª execução: PASSOU 11/0/1**, cadeia inteira; AVISO = tela com o S6 simulado)

- **Desenho (decisão do usuário, 03/12):** tudo na Jetson, **Kafka da placa**, vídeo `INV2.mp4`. `builds/a6/` (projeto `ods-a6`) sobe `s6` (repositório `s6` `main` **`d06db83` desde 04/12** (antes `6cac9d6`), `dockerfile.python` da INV-2, grupo `S6-synthesis-jetson`, trajetórias no volume `s6-trajetorias`) e `a6` (A6 `main` **`534db9c` desde 04/12** (antes `f9bd2d8`; Qwen3 numa thread ao fechar a frase; assina `ods.session.started`, criado pelo `kafka-topicos`), Dockerfile da APL-2, `--no-mock`, porta 8086, `QWEN3_TIMEOUT=60`, `QWEN3_*` opcionais em `a6.secrets.env`) **sobre a `inf_i4`** (I4 + P4 simulado): o `./a6.sh subir` sobe a `inf_i4` antes se ela não estiver de pé e recusa subir se os brokers das duas forem diferentes. `ods.sh`: `base_de a6` = `inf_i4`; trocar para `a6` ou `inf_i4` não derruba as builds da nuvem nem a `inf`.
- **09/12/2026 (2), pedido do usuário; não rodado na placa: A6 `184228b`** (Blender na imagem, `.glb` de cada trajetória, tela troca só depois do `.glb`; contorno: `ybot.fbx` do clone montado, porque o `.dockerignore` da APL-2 tira `avatar/*.fbx`; JSON vai para `entry/_processados/`; teste T-A6G; esperado 16/0/1 ou 13/0/4; imagem maior, medir disco).
- **09/12/2026 (pedido do usuário; não rodado na placa): S6 `330d69b`, I4 `b8b1ba0`; só Kafka da placa.** S6: léxico `calibragem/` (94 sinais; `S6_LEXICON_DIR`; imagem nova), cobre 92 das 94 glosas do A6 (`E-MAIL`×`e_mail`, `OSCELAR`×`oscilar`, recado à INV-2/APL-2). I4: calibrado com expressões (`I4_CAL_EXPR=modelo|regras|nao`, padrão `modelo` = `expression_model_v1.pt`), volta a publicar `ods.i4.facial_marker`; `face_landmarker.task` baixado na construção; base `py311-1` vale. `a6.sh`/`inf_i4.sh` recusam `KAFKA_BROKER` fora do `JETSON_IP`. `./a6.sh verificar [kafka|s6|a6|i4|todas]` (cada parte isolada). A6 `9b6f0fa` segue = `main`.
- **08/12/2026 (pedido do usuário; não rodado na placa): A6 `9b6f0fa`, S6 `1f71c26`, I4 `4252c0a` (calibrado).** O A6 assina `ods.s6.synthesis.trajectory`, grava `/app/avatar/entry/traj_<id>.json` e, com `--no-mock`, a tela **não usa mais o S6 simulado** (`/api/translate` espera a trajetória real até 18 s; senão `ENVIADO_AO_BARRAMENTO` e o `/api/state` a mostra depois); léxico 94 sinais, mesma `lexicon-a6-1.3`; `A6_VIDEO_DIR=/videos`. T-A6T/T-A6M passam a esperar PASSOU (arquivo `traj_<id>.json` no A6; `kafka://…/<id>` no translate ou no `/api/state`); `./a6.sh trajetoria` só confere (copia se faltar). S6 `1f71c26` = só parquets fora da imagem: `reaproveitar_imagem` (lib) põe a tag nova na imagem do `d06db83`, sem build. Esperado: **15/0/1** (T-A6P), ou **12/0/4** se a pessoa do `INV2.mp4` não estiver calibrada. **Rapidez da subida (todas as builds):** gancho `antes_de_construir` e `reaproveitar_imagem` na `lib.sh`; `preparar-codigo.sh` pula checkout e `fsck` quando HEAD = ref e `diff-index`/`diff-files` limpos; `kafka-topicos` do `a6` e do `inf_i4` com uma listagem só (a6: 2 JVMs em vez de 8). Validado só no notebook: `bash -n`, YAML/interpolação, `kafka-topicos` com `kafka-topics`/`kafka-configs` falsos, `reaproveitar_imagem` com `docker` falso e o clone real do S6, `preparar-codigo.sh` (pulo, commit novo, arquivo apagado). Sem `docker compose` nem `shellcheck` no notebook.
- **S6 `d06db83` (04/12/2026, pedido do usuário; não rodado na placa):** a trajetória vai pelo Kafka, `ods.s6.synthesis.trajectory` (EV-SERVICO; payload `trajectory_id`, `fps`, `frame_count`, `frames`), e a reply traz `trajectory_id` (sem `trajectory_ref`, sem `--trajectory-dir`). Build: saiu o volume `s6-trajetorias` e o `S6_TRAJECTORY_DIR`; `kafka-topicos` cria o tópico com `max.message.bytes` 5 MB (só o tópico; ~300 KB gzip para 257 quadros); `validar_s6.py` confere o evento (T-S6J); T-A6R pelo histórico do A6 (`/app/mensagens_recebidas_kafka/historico_kafka.jsonl`); T-A6T = AVISO enquanto o A6 `534db9c` não assinar o tópico (ele só busca `trajectory_ref`: hoje não pega a trajetória real; a APL-2 vai atualizar); `./a6.sh trajetoria [ID]` lê o evento do Kafka e faz `docker cp` para `ods-a6:/app/avatar/entry/<ID>.json`. Esperado: 13/0/3. Volume órfão na placa: `docker volume rm ods-a6_s6-trajetorias`.
- **A6 `534db9c` (04/12/2026, não rodado na placa):** busca a trajetória de cada `ods.s6.synthesis.reply` (`buscar_trajetoria`: `S6_TRAJECTORY_DIR` → HTTP → `docker cp S6_CONTAINER:…`; se falhar, **gera uma simulada no lugar**). Containers com nome fixo (`container_name`): `A6_CONTAINER=ods-a6`, `S6_CONTAINER=ods-s6` (o `.env` da APL-2 traz o nome da imagem). O `docker cp` de dentro do A6 não roda (sem cliente docker; socket do Docker não montado de propósito): o volume `s6-trajetorias` vai também ao A6 (só leitura, `/data/trajectories`, `S6_TRAJECTORY_DIR`). `./a6.sh trajetoria [REF]` faz a cópia em dois passos pela placa (`ods-s6` → temp → `ods-a6:/app/avatar/entry/`); T-A6T confere se a cópia do A6 é igual à do S6.
- **Jetson 04/12/2026 09:51 (A6 `534db9c`, S6 `6cac9d6`, I4 `d003f95`), Kafka da placa: `./a6.sh testar` PASSOU 12, FALHOU 0, AVISO 3** (T-A6M, T-A6P, T-QW) — `validacao/a6/evidencias/aceite-a6-20261204-095125.txt`: T-A6T (trajetória real copiada) e T-A6V passaram; 32 sinais do I4 (quase todos `DESCONHECIDO`), `INV2.mp4` com 6856 quadros.
- **Vídeo da tela (04/12/2026, rodado na placa em 04/12, ver acima):** o A6 `bc08735` toca `A6_VIDEO_PATH` sincronizado pelo `ods.session.started`; o `.dockerignore` da APL-2 tira os `.mp4` da imagem. O one-shot `a6-videos` copia `A6_VIDEOS` (INV2.mp4) da pasta da SIS-2 para o volume `a6-videos` (`/videos`, só leitura no A6); `A6_VIDEO_PATH=/videos/INV2.mp4`; `./a6.sh video [NOME|CAMINHO]`; `./a6.sh p4 …` repassa à `inf_i4`; `./a6.sh testar` ganhou T-A6V (vídeo servido) e T-A6P (sessão do P4 real; AVISO com o simulado) e liga o P4 real por `A6_TESTE_P4_S` quando a base usa `p4`.
- **Mínimo pelo código:** o A6 consome `ods.i4.sign`, `ods.i4.facial_marker`, `ods.s6.synthesis.reply`, `ods.i4.lexicon_capture.reply` e publica `ods.s6.synthesis.command`. Não consome I5, P5 nem S4 (a 6c os lista).
- **Defeitos do A6 (sem contorno):** a tela usa a resposta do **S6 simulado interno** (`translate_pt_to_libras` chama `mock_service.handle_s6_synthesis_command`); o S6 real só aparece no log. `kafka_connected` do `/api/state` fica `true` mesmo sem broker. Grupo fixo `A6-libras-correcao`. Chave da API Qwen3 pública no repositório.
- **Testes das equipes (03/12):** `./a6.sh repos [s6|a6|i4]`: R-S6 = os `tests/test_s6_*` do repositório `i4` contra o clone do `s6` (o `s6` não tem testes; notebook: 10/1, a falha é de importação dupla `s6.schema` × `schema`), R-A6 = `testar_com_s6.py` da APL-2 (integração pelo Kafka; o A6 não tem testes unitários), R-I4 = `inf_i4.sh repos` (agora sem os `test_s6_*`, que interrompiam a coleta, e com rede para o pip). Ainda não rodado na placa.
- **Testes:** `./a6.sh testar` (T-A6C, T-A6W, T-GRP, T-A6S, T-S6 com o `validate_message` da INV-2 na imagem do S6 (`contrato/validar_s6.py`), T-A6R, T-A6M = AVISO enquanto a tela usar o simulado, T-P4S, T-I4, T-A6I, T-A6D, T-QW); `./a6.sh tocar`, `./a6.sh traduzir "texto"`. Guia: `validacao/a6/GUIA-BUILD-A6.md`.
- **Jetson 03/12/2026, Kafka da placa:** `./a6.sh testar` PASSOU 8, FALHOU 2, AVISO 2 (`validacao/a6/evidencias/aceite-a6-20261203-1806-terminal.txt`): A6 → S6 real → A6 funcionou (T-A6S, T-S6, T-A6R); T-A6M AVISO (tela com o simulado); **T-I4/T-A6I falharam: nenhum `ods.i4.sign`**. Causa (código do I4 + `SignSegmenter` real no notebook): o segmentador do I4 só fecha um sinal ao receber quadro novo (mão abaixada `--end-ms` 5 s, pessoa perdida 1,5 s, 6 s de sinal; o `--gap` é declarado e não usado), e o `INV2.mp4` tem 104 quadros (~3,5 s). **Correção do P3:** `p4_video_sim.py` manda `I4_CAUDA_S` (3 s) de quadros pretos na mesma sessão depois do vídeo; o sinal fecha por pessoa perdida, cortado no último quadro real (notebook: sem cauda nada fecha; com 3 s, 91 quadros, até 3433 ms). Falta rodar na placa (recriar o p4-sim). **2ª execução (03/12, `d3e0457`): 9/1/2**: a cauda funcionou (104 + 91 quadros, 1 `ods.i4.sign`, T-I4 PASSOU); **T-A6I falhou** porque o A6 chama a API Qwen3 **antes** de registrar cada sinal do I4, dentro do laço do consumidor (até 60 s por tentativa), e o teste só esperava 30 s: o teste agora espera até `A6_TESTE_A6I_S` (180 s) e diz se o A6 ainda esperava a Qwen3. **3ª execução (03/12, `e4379c4`): PASSOU 11, FALHOU 0, AVISO 1** (`validacao/a6/evidencias/aceite-a6-20261203-183523.txt`): P4 simulado → I4 (1 sinal, `DESCONHECIDO` conf 0,18: modelo geral) → A6 (frase da Qwen3 "O desconhecido.") e A6 → S6 real → A6; só o AVISO da tela com o S6 simulado. `./a6.sh repos` (`repos-a6-20261203-183654.txt`): R-S6 10/1 (importação dupla, como no notebook), **R-I4 66 passed** (pyarrow 17.0.0, numpy 1.26.4), R-A6 sem resposta no prazo: o script da APL-2 assina com `latest` e um poll de 1 s antes de mandar o comando; o R-A6 agora confere no Kafka se o S6 respondeu ao `correlation_id` dele (AVISO se respondeu e o script perdeu; FALHOU se não). Placa (`bb3b5a5`): **R-A6 AVISO**, o S6 respondeu e o script perdeu (`repos-a6-20261203-193307.txt`). **I5 fora do `repos` (usuário, 03/12):** o A6 não consome o I5 (só a 6c o lista); o R-I5 rodou uma vez na placa (`repos-a6-20261203-201220.txt`: 28 passaram; 2 falhas pelo `librosa` ausente e 4 erros porque a imagem Jetson não abre o `.ogg` Opus dos testes do VAD, nenhuma de comunicação) e saiu do `a6.sh`. Manual de operação: `builds/a6/MANUAL.md`.
- **Validado só no notebook (03/12):** S6 real offline; A6 ↔ S6 e I4 → A6 com o código real das equipes (validadores das duas pontas); servidor real do A6 respondendo à API; `./a6.sh testar` com `docker`/`curl` falsos (bom: 11/0/1; com defeitos: aponta as falhas); `bash -n`, YAML e interpolação. **Falta:** `docker compose config` real, `shellcheck`, construção e execução na placa.

### Build "a8_min" (removida em 03/12/2026)

- Só o A8 (MySQL, backend, frontend) sobre o I7 da `inf_a8`, para a demonstração de sexta; Jetson 02/12: 10/0/0 no Kafka da nuvem. **Removida por decisão do usuário (03/12):** pasta fora do Git, `base_de`/`convivem_com` tirados do `ods.sh`. Na placa, o `./limpar.sh --imagens` dela roda **antes** de atualizar o `/opt/ods/p3-main`. Evidências e guia ficam em `validacao/a8_min/`.
- **Clone da placa:** `/opt/ods/p3` foi deixado na branch `provas` por outra pessoa (commit local `11fb3b2`); as builds novas rodam do worktree da `main` em `/opt/ods/p3-main`.

**Tags no p3:** `a8-minimo-v1` (A8 + I7). A cadeia foi validada em 12/11/2026; a tag `a8-cadeia-v1` foi proposta e precisa ser conferida com o usuário.

### Composição

| Serviço | Origem | Observação |
|---|---|---|
| `a8-mysql` | `mysql:8.4` | Schema de `a8/database.sql` aplicado na primeira subida |
| `a8-backend` | `a8/backend` | Consome `ods.i7.plate_read` (grupo `A8-acesso`); porta 3000; `/api/health` |
| `a8-frontend` | `a8/frontend` | Servidor de desenvolvimento do Expo (porta 8081); `EXPO_PUBLIC_API_URL=http://JETSON_IP:3000` |
| `i7` | `i7` | Perfil `i7`, sob demanda: lê imagens de `I7_IMAGENS_DIR` e publica placas |
| `kafka-topicos` | `cp-kafka` | One-shot: cria os tópicos da cadeia no Kafka da turma (`--if-not-exists`) |
| `p4` | `p4` + Dockerfile do P3 (`dockerfile_inline`) | Perfil `video`: toca `VIDEO_DIR/cam0.mp4` uma vez (source_id `file_cam0`) e termina |
| `i1` | `i1` (develop; validado com `cb5c381`, fixado em `3b2a9cc` desde 23/11/2026, `Dockerfile.jetson`) | Perfil `video`; lê os quadros do P4 por SHM (`ipc: service:p4` + volume `p4-shm` em `/tmp`); **GPU/TensorRT via P2** (`ods-i1-gpu:<ref>` sobre `l4t-tensorrt:r10.3.0-runtime`, `runtime: nvidia`, `P2_BACKEND=trt`). Teste individual na Jetson em 14/11/2026: 8,1 ms/quadro na GPU × 261 ms na CPU. Dentro do `a8.sh testar` (14/11/2026): 245 detecções na sessão; `artifact_version` `app-plates-1.0.0-fp16` conferido no container |
| `i1-engine` | imagem do `i1` | One-shot (perfil `video`): `builds/comum/i1/preparar-engine.sh` compila a engine FP16 em `I1_ENGINES_DIR` só se ela faltar ou não carregar; o `p4` espera por ele |
| `i2` | `i2` | Contínuo; consome `ods.i1.detections` |
| `i3` | `i3` | Perfil `i3`, sob demanda (precisa de CSV de correspondências) |
| `s1` | `s1` | Contínuo; zonas de exemplo do P3 em PIXELS |
| `s4` | `s4` (target `production`) | Contínuo; lê o próprio MP4; teto de mídia de 1 GB; API em `127.0.0.1:18084` |
| `s5` | `s5` | Contínuo; API em `127.0.0.1:8000` |
| `aceite` | `aceite/` | Perfil `aceite`: o "A8 simulado" do teste de aceitação |

**De fora:** o S2, porque a `develop` lê e grava arquivos JSON e não usa Kafka.

**Uso na Jetson:**

```bash
cd /opt/ods/p3/builds/a8
./a8.sh            # confere a placa, baixa código, constrói só o que falta (em etapas, com limpeza), sobe e espera
./a8.sh testar     # A8 simulado + I7 + vídeo + pedidos ao S4/S5/S2 → resultados/aceite-a8-*.txt|json
./a8.sh status
./a8.sh parar      # down sem -v
```

**Validado na Jetson em 12/11/2026:**
- **Cadeia, por contagem no Kafka:** P4 → I1 (52 detecções) → I2 (52) → S1 (52 posições, 7 transições, 7 ocupações) → S5 (métricas).
- **APIs:** o S5 respondeu pela API com dados, e o S4 gerou um clipe pela API.
- **A8:** o I7 → Kafka → A8 decidiu `liberado (veiculo_vinculado)` e `negado (nao_cadastrado)`.
- **Script de validação da API:** `validacao/a8/validar-a8-fluxo.sh` passou.

**Rodado na Jetson em 14/11/2026:** `./ods.sh trocar a8` (~2 h, todas as imagens reconstruídas) e `./a8.sh testar` com o `cam0.mp4`: PASSOU 11, FALHOU 2 (C14, C18), BLOQUEADO 3, AVISO 2, como esperado. Evidências: `validacao/a8/evidencias/aceite-a8-20261114-172501.txt` (1º teste) e `aceite-a8-20261114-175800.txt` (com os contornos de memória e de partida do I1: 1 reinício, só o do fim do vídeo).

### Resultado esperado do teste de aceitação hoje

| Item | Esperado | Motivo |
|---|---|---|
| C01–C08, C11–C13 | PASSOU | Cadeia e APIs funcionando |
| C14 | FALHOU | Data dos clipes do S4 ~50 h à frente (soma o uptime) |
| C18 | FALHOU | O P4 publica com o envelope do guia (`occurred_at`), sem `published_at`, `captured_at` e `sequence` |
| C09, C15 | AVISO | O I7 não lê o P4; o S4 responde em `ods.s4.clip.query.reply` (a spec diz `ods.s4.clip.reply`) |
| C10, C16, C17 | BLOQUEADO | S2 fora do Kafka; zonas em pixels, sem calibração |

---

## 6. Lições aprendidas (evite repetir)

- **`.env` do Compose:** um comentário na mesma linha de uma variável vazia **vira o valor**. Comentários sempre em linha própria.
- **Variáveis obrigatórias:** no compose, use `${VAR:?mensagem}` para a build parar com mensagem clara.
- **Kafka e containers:** o cliente usa o endereço **anunciado** pelo broker, não o configurado.
  - A porta 9092 anuncia `localhost` e falha dentro de containers.
  - Use a 9093 (PRIVATE).
  - Teste com `kafka-broker-api-versions` antes de culpar o código.
- **Contagem por tópico** (prova de cada elo): `kafka-get-offsets --bootstrap-server 172.18.4.56:9093 --topic <t>`. A função `contar` está no `~/.bashrc` da Jetson.
- **`sudo echo x >> arquivo` não funciona,** porque o redirecionamento é do shell do usuário. Use `| sudo tee -a`, ou corrija o dono com `chown -R ods:docker /opt/ods/p3`.
- **Arquivos editados à mão na Jetson** quebram o `git pull`. Compare com `git diff origin/main -- <arq>` antes de descartar com `git checkout --`.
- **`depends_on` só vale no `up`.** Depois de reiniciar a placa, o Docker religa tudo junto, e o Kafka da turma não volta sozinho.
- **`docker logs … | grep -q` com `pipefail`** dá falso negativo: o `grep -q` sai na 1ª linha, o `docker logs` leva SIGPIPE (141) e o pipeline falha (03/12: "I4 ainda não lê o P4 simulado" com o I4 pronto). Use `grep … >/dev/null`, que lê tudo. Corrigido em `a6`, `inf_i4`, `i1`, `inf_a4` e `inf_i5`; ainda há casos em `inf`, `a5`, `a8`, `inf_a8`, `comum/lib.sh` e `validacao/`.
- **Docker desabilitado no boot (01/12/2026):** depois da queda de energia de 30/11, a placa religou, mas `docker`, `docker.socket` e `containerd` estavam `disabled` (alguém desabilitou; o journal não é persistente). Nada voltou, nem os `unless-stopped`. Conferir com `systemctl is-enabled docker containerd`. Subir: `sudo systemctl start containerd docker`. Reabilitar (`enable`) só depois de combinar com quem desabilitou. O `/var/lib/docker` tem só 1,6 GB e não tem `overlay2`: as imagens devem estar no store do containerd (`/var/lib/containerd`); a confirmar com `docker info` (Storage Driver / driver-type) quando o Docker voltar.
- **Disco com o containerd (01/12/2026):** as imagens ficam em `/var/lib/containerd` (21 GB). O `du` de `/var/lib/docker/rootfs` mostra ~11 GB, mas são as montagens dos containers rodando, contadas em dobro: use `du -x` (8 KB). Os volumes ficam em `/var/lib/docker/volumes`. Para ver o que dá para remover: `docker system df -v`, e o laço "EM_USO/livre" de `docker images` × `docker ps -a`. Dados de Kafka que não sejam os do container `kafka` rodando podem sair (usuário, 01/12/2026); o volume anônimo `8d30c9ac…` (Kafka antigo) já não existia. Limpeza de 01/12: 4,2 → 12 GB livres.
- **Cartão SD lento depois de muita gravação (02/12/2026):** depois do dia do I5 (limpeza de ~8 GB de imagens, imagem nova, ONNX e engines gravados e apagados), a placa ficou "absurdamente lenta": gravação síncrona de 4 KB a ~71 ms (57 KB/s), `wa` 70–80%, com CPU, memória e temperatura normais. `sudo fstrim -v /` liberou 3,8 GiB e voltou a ~9 ms (462 KB/s). O cartão aceita TRIM (`lsblk --discard`), mas o `fstrim.timer` é semanal. **Depois de remover imagens ou arquivos grandes, ou de builds/compilações pesadas, rodar `sudo fstrim -v /`.** Medir: `dd if=/dev/zero of=$HOME/.t bs=4k count=200 oflag=dsync; rm $HOME/.t`. O `wa` da placa fica alto mesmo em repouso (~64% de média desde o boot): não serve sozinho como sinal.
- **Componente sem Dockerfile** (P4): use `build.dockerfile_inline` no compose, com contexto no clone.
- **Memória compartilhada P4 → I1:** volume nomeado montado em `/tmp` nos dois, mais `ipc: shareable` no P4 e `ipc: "service:p4"` no I1. O P4 recusa subir com socket velho, então o comando dele remove `/tmp/p4_file_shm` antes.
- **Contorno do I1** (`30df178`): o `run_detector.py` usa `os` e `BROKER_ENV_VAR` sem importar. O compose roda o script via `python3 -c` com os dois nomes em `builtins`. O `pyflakes` confirmou que não há outros nomes faltando.
- **O I1 sai com código 1 no fim do vídeo** ("Control socket has closed"). O `restart: on-failure:5` tenta algumas vezes; é esperado.
- **O S4 esvazia o buffer a cada `ods.session.started`.** Como lê o MP4 só na partida, reinicie o S4 depois de tocar o vídeo do P4. O `a8.sh testar` já faz isso.
- **O S5 só publica janelas com dados,** e uma vaga fica "ocupada" depois do fim do vídeo, até a próxima sessão.
- **P2 / TensorRT:** o I1 do A8 roda na GPU (teste individual `validacao/i1/testar-i1-gpu.sh` passou na Jetson em 14/11/2026; engine FP16 compila em ~7 min na primeira vez).
  - As imagens `l4t-*` da NVIDIA imprimem um aviso "== CUDA ==" no stdout de todo container: para ler a saída num script, use `docker run --entrypoint ""` ou só a última linha. A3/A4 ainda usam o I1 antigo em CPU (o A5 passou para a GPU em 17/11/2026, com o modelo `app-epi`); o I7 continua em CPU.
  - O I1 roda `--backend ultralytics` (ONNX Runtime CPU) e instala `p2[cpu]`; o I7 usa PyTorch CPU.
  - **Base da imagem com TensorRT:** a `l4t-jetpack:r36.4.0` (padrão do `Dockerfile.jetson` do I1) gerou uma imagem de **16,5 GB** e encheu o disco (13/11/2026). Use a `nvcr.io/nvidia/l4t-tensorrt:r10.3.0-runtime` (4,5 GB, mesmo TensorRT 10.3, já na placa) via `ARG BASE_IMAGE` (`I1_BASE_IMAGE` no `a8.env`). O BuildKit embute a base na imagem: ela não aparece separada no `docker images`.
  - **Testes do próprio I1 no serviço** (`validacao/i1/testar-i1-servico.sh`, Jetson 14/11/2026): 39 de 40 da suíte `I1/tests` passam dentro do serviço `i1` da build (o `test_05` precisa do `ultralytics`, ausente na imagem Jetson), e o `CMD` padrão do `Dockerfile.jetson` roda com código 0 e `-fp16`.
  - Prova de TensorRT: `artifact_version` terminando em `-fp16`, `libnvinfer` em `/proc/1/maps` do container, `GR3D_FREQ` > 0% no `tegrastats` e `P2_BACKEND=trt`, para impedir a queda silenciosa para CPU.
  - **Desempenho em tempo real** (`validacao/i1/testar-i1-tempo-real.sh`, Jetson 14/11/2026, vídeo 1280x720): no modo 25W com relógios dinâmicos, o I1 faz **25 quadros/s** (inferência 25 ms; acompanha câmera de 10 quadros/s, não de 30). Com `sudo jetson_clocks` faz **64 quadros/s** (inferência 8,3 ms). A GPU fica ociosa entre um quadro e outro, e o `schedutil` não sobe os relógios. Na cadeia do A8, o atraso P4 → I1 é de 34 ms, e o I1 perde os primeiros ~3,5 s do vídeo (35 quadros) enquanto carrega a engine. Para testar com relógios no máximo: `jetson_clocks --store <arq>`, depois `--restore <arq>`.
  - **Memória (Orin Nano Super, 7,4 GB divididos entre CPU e GPU):** com a pilha do A8 e o Kafka da turma (2 GB), sobram ~200 MB livres e 2 GB de swap em uso. O TensorRT do I1 falhou ao criar o contexto (`OUT_OF_MEMORY`, `NvMap ... error 12`) e só entrou depois de 2 reinícios, no quadro 23 (14/11/2026). O `a8.sh testar` esvazia o cache de páginas (`drop_caches`, pede sudo) antes de subir o I1: no 2º teste a memória livre foi de ~500 MB para ~2000 MB e não houve mais `OUT_OF_MEMORY`. Os reinícios que sobraram eram o I1 partindo antes do socket do P4 existir (o compose agora espera o `/tmp/p4_file_shm`, até 60 s) e a saída com código 1 no fim do vídeo. Para conferir: `docker inspect -f {{.RestartCount}}` do container `i1` e `grep OUT_OF_MEMORY` no log.
- **Portas:** o Docker publica em todas as interfaces e passa por cima do `ufw`. As APIs internas (S4, S5) ficam em `127.0.0.1`. Ainda falta saber se 3000 e 8081 aparecem pelo IP público (teste com o celular em dados móveis).
- **Padrão de nomes do p3** (`image-base-v1/padronizacao/PADRAO-NOMES.md`, formato `ods/<serviço>:<versão>-jp6.2.1-b<ID>`): o usuário decidiu **manter** `ods-<serviço>:<commit>` por enquanto.

---

## 7. Como fazer a pasta de uma nova aplicação

Para cada aplicação, nesta ordem, registrando cada passo em `temp/PROGRESSO.md`:

1. **Levantar o que a aplicação consome de fato.** Clone o repositório da aplicação e procure os tópicos `ods.*`, as variáveis de ambiente (`KAFKA_*`), o banco, as portas e o Dockerfile.
2. **Comparar com a árvore da 6c** (tabela abaixo) e decidir com o usuário: só o mínimo pelo código, ou a cadeia do plano.
3. **Para cada componente:**
   - verificar se tem Dockerfile, o comando de entrada, as variáveis do Kafka, os tópicos, a entrada de dados e as portas;
   - rodar `pyflakes` ou o equivalente para pegar defeitos óbvios antes do build.
4. **Escrever os arquivos:**
   - `docker-compose.yml`, com `name: ods-<app>`;
   - `<app>.env`, com os commits completos;
   - `preparar-codigo.sh`;
   - `<app>.sh` e `limpar.sh`, a partir dos do A8;
   - artefatos de exemplo, se a aplicação ainda não publicou os reais. Marque como exemplo do P3.
5. **Validar localmente:**
   - `docker compose --env-file … config --quiet`, com clones reais;
   - `bash -n` e `shellcheck`;
   - lógica de teste contra um Kafka simulado, se houver.
6. **Na Jetson,** com o usuário: `./<app>.sh`, contagem por tópico, o fluxo da aplicação e `./<app>.sh testar`.
7. **Registrar a evidência** em `validacao/<app>/` e marcar uma tag no p3 (`<app>-minimo-v1`, `<app>-cadeia-v1`).

### `limpar.sh`: especificação (vale para todas as aplicações)

- **Padrão (sem opções):** `docker compose … --profile <todos> down --remove-orphans`. Remove os containers da build e mantém os volumes.
- **`--imagens`:** também remove as imagens da build, listadas no próprio `<app>.env` (`ods-<svc>:<REF>`), e roda `docker builder prune -af`.
- **`--dados`:** também remove os volumes da build (`docker compose down -v`). Antes, exige que o usuário **digite o nome da aplicação** para confirmar, e lembra de fazer backup do banco (ex.: `mysqldump`).
- **`--codigo`:** remove os clones que só essa build usa em `SRC_DIR`, com cuidado para não remover clones usados por outras builds.
- **Ao final:** mostra `df -h /` antes e depois.
- **Nunca toca** no container `kafka`, nas imagens do SIS-1, em recursos de outras aplicações nem na pasta `resultados/` (evidência).

### Árvore de dependências pela 6c (leitura recomendada)

P2 é biblioteca dentro das imagens de inferência, não um container. "Opcionais" são consumos marcados como opcionais no mapa.

| App | Squad | Componentes (6c) | Opcionais |
|---|---|---|---|
| A1 Indústria | VER-1 | I1 I8 P2 P4 P7 S4 S5 | S3 |
| A2 Acesso | VER-2 | I6 P4 S4 | S3 |
| A3 Monitoramento | VER-6 | I1 I2 P2 P4 S1 S2 S3 S4 S5 | — |
| A4 Esporte | INV-1 | I1 I2 I3 P2 P4 P7 S1 S4 | S5 |
| A5 EPI | VER-3 | I1 I2 I3 I9 P2 P4 S1 S2 S3 S4 | — |
| A6 Libras | APL-2 | I4 I5 P2 P4 P5 S4 S6 | — |
| A7 Restaurante | VER-4 | I5 P2 P5 S3 S5 | S4 I6 |
| A8 Estacionamento | VER-5 | I1 I2 I3 I7 P2 P4 S1 S2 S4 S5 | I6 |

**Observações para as próximas aplicações:**
- **A1 e A4 usam o mesmo P7 (pan-tilt),** sem arbitragem entre aplicações: não podem rodar juntas na mesma placa.
- **P5 (áudio)** entra em A6 e A7 e ainda não foi composto.
- **S2 está fora do Kafka,** o que bloqueia A3 e A5 nos eventos.
- **S3 nunca foi composto.**
- **Lacunas da 6c:** o S5 não tem fonte de eventos para A1 e A7, e o A4 usa o S1 sem publicar ZONES.
- **Começar pelo A2** pode ser o caminho mais curto: são só três componentes, sem GPU.
- **O A1** tem containers `a1-db-1` e `a1-kafka-1` na placa. É uma build de outro grupo, com broker paralelo; não mexa sem combinar.

---

## 8. Pendências com as equipes (atualize quando mudar)

| Equipe | Pendência |
|---|---|
| MOD-1 (I1) | Tratar o fechamento do socket do P4 como fim normal (código 0); o P4 começa a tocar sem esperar o I1 carregar a engine (perde ~35 quadros no início): combinar com a SIS-2 um sinal de "pronto" ou o P4 esperar o consumidor; orquestrador (`3b2a9cc`): `ods.i1.command` sem contrato na 6c/B1 (JSON livre, sem envelope); broker padrão da nuvem e vídeos em `/home/sys2/SIS-2/videos` fixos; TTL conta a carga da engine; auto-commit reexecuta comandos enviados com o I1 parado; erros fora de FileNotFound/Runtime/P2Execution/Value derrubam o processo e perdem a fila; START da equipe ativa ignora parâmetros novos; nenhum aviso de pedido aceito/encerrado no Kafka; um modelo por vez NÃO é bloqueio (as aplicações são testadas uma de cada vez, usuário 30/11); só o A4 manda `START`: no teste do A5/A3, o P3 pede o VER3/VER6 (`./inf.sh i1`), porque a pasta da SIS-2 não tem vídeo VER3/VER6 |
| MOD-2 (S4) | Data dos clipes soma o uptime; tópico de resposta `ods.s4.clip.query.reply` (spec: `ods.s4.clip.reply`) |
| SIS-2 (P4) e MOD-2 (S4) | Formato da memória compartilhada (P4 manda cabeçalho `P4R1`, S4 espera quadro puro); envelope do P4 fora da 6c; modo arquivo manda `timestamp` nulo (`src/p4.py`, ramo `file_playback_raw`: o I1 cai na hora da leitura como `captured_at`; recado escrito em 27/11); socket fixo no código (`/tmp/p4_file_shm`, sem variável) e `source_id` do modo arquivo fixo em `file_<arquivo>` (o A4 espera `INV1`; o I1 usa o do P4 e ignora o do pedido) |
| VER-6 (S1, S2) | S2 no Kafka; S1 não "esvazia" zonas no fim da sessão |
| VER-5 (A8, I7) | (01/12/2026, e-mail da VER-5; conferido nos repos) **Resolvido:** I7 `development` e A8 `develop` mescladas nas `main` (I7 `7cd86d2`: só docs além do `9e24056` da `inf_a8`; A8 `c2fe14c`); saída com regra própria; filtro por empresa e câmeras pelo `source_id` (`<CNPJ>/cam-entrada`; `cam-entrada` sem CNPJ continua aceito); imagens sem root; uma decisão por carro (janela de 10 s do I7); `baixa_confianca` não chega (I7 contínuo só publica >= 0,9); I7 já lê o P4 (`--p4`). **Fora do escopo da VER-5:** cancela real (simulada, `CANCELA_DRIVER` pronto), registro de acessos no banco, zonas, S1, S2, S4, S5 e o vínculo com I1/I2 (`MUDANCAS_VER5.md` do I7). **Ainda aberto:** câmera real do P4 (SIS-2); frontend no servidor de desenvolvimento do Expo |
| SIS-1 (P2) | Imagem base com TensorRT e engines compilados (`p2-build`) para I1 e I7; SSD NVMe para a placa; o `p2-build` cria a pasta da engine com `mkdtemp` (0700, dona root): só root lê, então um container sem root não carregaria a engine e o usuário `ods` não confere a pasta; decidir se a placa roda com `jetson_clocks` (I1: 25 → 64 quadros/s em 14/11/2026); (01/12) engines do Whisper nunca publicadas e o `fddf028` (decoder só `logits`) nunca rodou na placa (T11); backend ORT do 0.2.0a3 quebra com `onnxruntime` 1.20.1 (`onnxruntime_pybind11_state.NotFound`, notebook); (02/12) o `p2-build` não compila o decoder do Whisper na Orin Nano nem com 5,4 GB livres; o P3 compilou com o `compilar_baixa_memoria.py` (API do P2: `parse_from_file`, workspace 256 MB, nível 1): sugerir isso no `p2-build`; (02/12) a engine FP16 do decoder (e/ou encoder) degrada o português: na placa o `audio4.ogg` repete até 448 tokens, e no notebook o mesmo código em ONNX FP32 para certo (56 tokens). O TensorRT avisa LayerNorm em FP16 com risco de overflow: o `p2-build` deveria forçar as normalizações/Reduce/Pow em FP32 (precisão mista) ou exportar com `INormalizationLayer` (opset ≥ 17) |
| TRA-1 (B3) | Kafka da turma sem `restart`, sem autenticação, listeners mudando sem aviso, repo `b3` vazio |
| VER-1 (A1, I8) | (03/12, I8 `02f41dc`, A1 `276cd43`) **Resolvidos:** modelo treinado (sprint 4, caixas de papelão), serviço contínuo I1 + quadros, tópico `ods.i8.piece_analysis` da 6c/B1 (o A1 consome os dois). **Ainda aberto:** `I8_ARTIFACT_VERSION` sem valor definido para a sprint 4 (o P3 usa `composition-sprint4-001`); o exemplo de compose do README aponta para os artefatos `csv-001`, e a VER-1 pediu os `sprint4-001`; rótulos sem revisão humana, política provisória, sem `ANOMALY` rotulada, licença das imagens a confirmar; o `app-industry` (`peca`) do I1 nunca foi testado no vídeo deles; a VER-1 quer a latência medida na placa (`./inf_a1.sh testar`/`latencia`); (04/12) o `Dockerfile.servico` não constrói: o pip 23.0.1 do venv do Debian bookworm descarta o `typing_extensions` do índice do PyTorch e cai no código-fonte (sem `flit_core`); pôr `pip install --upgrade pip` (ou `pip==26.3`) logo depois de criar o venv (o P3 faz isso no compose) |
| VER-2 (A2, I6) | (main `19ead4e`, 17/11) Web-app com chave AES fixa (`b"a"*32`), caminho do banco fixo ao lado do código (a build usa link para volume) e painel com `admin/admin123` sem variável; nada no A2 chama `/access-event` (painel de telemetria sem dados); padrão `S4_CAPTURE_REPLY_TOPIC` errado (S4 responde em `ods.s4.capture.reply`); I6 espera socket TCP que o P4 não oferece (main `89143c9`, 25/11, já lê o P4 pela memória compartilhada: `I6_SOURCE_MODE=video|camera|ambos`; a build inf ainda fixa `86ae5d7`); (27/11) main `89143c9` procura o socket do P4 em `/tmp/VER2` (o P4 cria `/tmp/p4_file_shm`); `test_i6.py` 18/18; (02/12) o fluxo de `ods.i6.image_analysis` (1,2 milhão) **não é da placa**: a `inf_a2` roda só o `DetectorQR/leitor.py` (`ods.i6.code_read`); a VER-2 limitou o "Analisador de imagem" na `develop` `ffc2043` (2 envios/60 s), que está 6 commits atrás da `main`: pedir para levar à `main`. Chave AES: o web-app emite os QR com `b"a"*32` fixo e o leitor da catraca lê `A2_AES_KEY` com o mesmo padrão, então a chave da nuvem é a de teste que a `inf_a2` usa |
| VER-6 (A3) | Broker fixo no código (`34.66.235.91:9093`); sem Dockerfile/requirements; código novo só na `dev`; (02/12) `main` `056e710` (30/11) passou a `dev` (18/11) e já tem `safety_app/Dockerfile`; consome `ods.i2.tracks`, `ods.i9.ppe_compliance`, S1, S2 e S3; não manda `ods.i1.command` (o P3 pede o VER6 no teste) |
| INV-1 (A4) | Sem Dockerfile no back e no front |
| VER-3 (I9, A5) | (27/11) I9 `249ac83` já tem Dockerfile (o P3 passou a usar); A5 `fe2b9a1` lê `ods.i3.calibration` por câmera, sem calibração publicada das câmeras dele; A5 não pede o I1 VER3 (no teste dele, o P3 pede) |
| MOD-1 (B5) | (17/11) O pacote `app-epi` 1.0.0 (pessoa, capacete, colete) já está na develop do I1 e no B5: o A5 usa; o A3 ainda usa o de placas (pode passar a usar o `app-epi` pela classe `pessoa`). Falta engine compilada publicada (`p2-build`) |
| INV-2 (I4, S6) | (27/11: `d6a2185` trouxe o modelo final e `ao_vivo_local.py`, sem fixar `pyarrow`/`mediapipe`) Repo `s6` vazio (S6 está em `i4/s6_synthesis`); I4 ao vivo depende de servidor C++ próprio (`503f64b` já o containeriza); `webcam.py` só abre câmera por índice (a build inf manda o vídeo com script do P3); `mediapipe` sem versão fixa; `requirements-i4.txt` fixa `numpy<2` mas deixa `pyarrow>=15` sem teto: o pip instala o 26.0.1, que exige numpy 2 e não importa (3 testes de parquet falham na Jetson, 24/11; o ao vivo não usa parquet). Sugerir teto, ex. `pyarrow==17.0.0` como no S6 do A6; (02/12, `main` `34d436c`) feito: leitura do P4 por memória compartilhada (`p4_smh_reader.py`, `P4R1`, sockets `imx519`/`imx477`/`file`), calibração de uma pessoa (`lucas`, 76 palavras), compose com perfis `jetson`/`dev`/`s6`; **ainda falta:** `abrir_fonte` (o modo CALIBRADO não parte), versões de `pyarrow`/`mediapipe`, repo `s6`, vídeo de teste (o `teste.mp4` saiu); defeito novo: `--p4-source` × `--source` no `ao_vivo.py` (só `--source file` falha); o perfil `jetson` usa o modelo geral em CPU; **(03/12, I4 `d003f95`, S6 `6cac9d6`) resolvidos:** `abrir_fonte` (`camera_local.py`, só webcam/stream local; recusa arquivo) e repositório `s6` com código, Dockerfile e léxico de 20 sinais (S6 testado no notebook: resposta conforme; A6 ↔ S6 compatíveis). **Ainda aberto:** perfil `jetson` passa `--expr-model models/expression_model_v1.pt` relativo a `/app` (os modelos ficam em `/models`: cai na partida; a build usa `--expr-rules`); `pyarrow`/`mediapipe` sem versão; 3 testes `tests/test_s6_*` importam o pacote `s6`, inexistente no `i4`; câmera IMX519 pelo P4 nativo não confirmada; (03/12, placa) o `SignSegmenter` só fecha um sinal ao receber quadro novo e o `--gap` do `ao_vivo.py` não é usado: com a fonte parada (fim de vídeo, câmera caída) o último sinal nunca sai — sugerir fechar por tempo sem quadros (o `--gap`) |
| APL-2 (A6) | (04/12, S6 `d06db83`) o S6 passou a mandar a trajetória pelo Kafka (`ods.s6.synthesis.trajectory`, com `trajectory_id` na reply, sem `trajectory_ref`): o A6 `534db9c` só busca a trajetória pelo `trajectory_ref` e não assina o tópico novo, então não recebe a real (a APL-2 vai atualizar, segundo o usuário); (04/12, `534db9c`) **a tela lê a trajetória do S6 simulado, não a do real:** `translate_pt_to_libras` monta a resposta com `mock_service.handle_s6_synthesis_command` (grava `traj_*.json` falso em `avatar/entry/`) e lê os quadros dele na hora; a trajetória real (`<hex12>.json`) é copiada depois para a mesma pasta pelo `buscar_trajetoria` (a cópia funciona; o P3 montou o volume do S6 com `S6_TRAJECTORY_DIR`), mas a tela não a lê, e o `.glb` depende do Blender, fora da imagem; o `buscar_trajetoria` gera trajetória simulada em silêncio se não achar a real; `A6_CONTAINER`/`S6_CONTAINER` do `.env` com nome de imagem, e `docker cp` de dentro do container (sem cliente docker). Sugestão: esperar a reply pelo `correlation_id` (prazo) e ler `frames` do arquivo real; Blender na imagem ou `.glb` gerado fora. (03/12, `main` `f9bd2d8`) `testar_com_s6.py` perde a resposta do S6 (assina `ods.s6.synthesis.reply` com `auto.offset.reset=latest` e só um `poll(1.0)` antes de mandar o comando; e sai sempre com 0): esperar a atribuição da partição (`on_assign`) ou ler a partir do offset de antes do envio; a Qwen3 é chamada antes de registrar cada sinal do I4, no laço do consumidor; **A tela do A6 usa o S6 simulado interno:** `translate_pt_to_libras` publica o comando ao S6 real, mas monta a resposta com `mock_service.handle_s6_synthesis_command` (a resposta real só vai ao log; esperar a reply pelo `correlation_id` e ler a trajetória do volume do S6); captura de léxico também pelo simulado; `kafka_connected` fica `true` sem broker; grupo do Kafka fixo (`A6-libras-correcao`, sem variável); **chave da API Qwen3 pública** no repositório (`.env`, `qwen3-frases-deploy/api_key.txt`, padrão no código): trocar a chave; chamada ao Qwen3 dentro do laço do consumidor (timeout padrão 270 s segura os sinais; a build usa 60 s) |
| VER-4 (A7, I5) | (27/11) main `aabe73b`: P2 0.2.0a3 real e sem texto fixo (corrigido); falta P5 (memória compartilhada `jetson_audio_stream_raw`, ou `P5_INPUT_MODE=kafka`), engines `whisper-small-*` compiladas pelo P2 na placa; sem torch o VAD cai para energia (sem Silero; 2 testes falham); `librosa` não declarado; A7 escuta `ods.s5.event.metrics` (6c: `ods.s5.event_metrics`); (01/12, build `inf_i5`) `Dockerfile.jetson`/`1_principal` sem `P2_BACKEND=trt` e sem `/usr/lib/python3.10/dist-packages` no `PYTHONPATH` (P2 não acha o `tensorrt`); consumidor SHM não reconecta se o segmento for recriado (o mock da equipe apaga o segmento a cada arquivo); `mock_p5_producer.py` (Kafka) com `librosa` e envelope diferente do contrato do B1; (02/12) os áudios de exemplo `data/*.ogg` são Opus e não abrem pelo `soundfile` na imagem Jetson (libsndfile do Ubuntu 22.04): o `mock_p5_shm_producer.py` e o cenário 3 falham com eles na placa (usar `ffmpeg` ou WAV); (02/12) repetição da transcrição na placa NÃO é da decodificação (em FP32 o mesmo código para certo): é da engine FP16 (ver SIS-1). Sugestão de robustez, não bloqueio: limite de tokens proporcional à duração do áudio; **(02/12, `main` `3ecb7fa`) resolvidos:** P2_BACKEND/PYTHONPATH no `Dockerfile.jetson`, reconexão por inode, anel do P5 (`jetson_audio_ring_shm`, padrão), `ffmpeg` para Opus, Silero em ONNX puro (sem torch), `librosa` opcional, mock Kafka no B1, limite de tokens e corte de repetição; A7 `247e568` já usa `ods.s5.event_metrics`. **Ainda aberto:** o processo do I5 apaga o segmento do P5 ao sair (`resource_tracker` do Python 3.10, reproduzido no notebook: o I5 reiniciado fica surdo; corrigir com `resource_tracker.unregister`); reamostragem 44,1→16 kHz bloco a bloco (emendas a cada 23 ms, deriva de 0,13%); `test_vad_acceptance` 1 falha com o Silero (5 s de fala → 2 lotes); Silero baixado sem conferência de sha256 |
| SIS-2 (P5, P7) | Só scripts de hardware, sem Kafka: A6/A7 ficam sem P5 e A1/A4 sem P7; (27/11, conferido de novo em 01/12: sem commit desde 04/11) o repo `p5` só tem script que grava 6 s em WAV, sem Kafka nem memória compartilhada: bloqueia o I5 `aabe73b`; (02/12) o `p5` ganhou `produtor_shm_ring.py`/`consumidor_shm_ring.py` (01/12): microfone USB, segmento `jetson_audio_ring_shm` com cabeçalho global (último `frame_id`, uint64) + 8 posições de 8 KB, 44,1 kHz, metadados `timestamp_sistema_ns`/`horario_iso`, sem contrato B1. **Incompatível com o I5 `aabe73b`**, que lê uma posição só no byte 0 de `jetson_audio_stream_raw`: SIS-2 e VER-4 precisam combinar o formato (a `inf_i5` segue com o P5 simulado); **(02/12, `ba277fd`) compatível com o I5 `3ecb7fa`** (metadados `ods.p5.audio_chunk` em UTC; simulado no notebook, 0 saltos); ainda sem `message_id`/`producer`/`session_id`/`duration_ms` do B1, sem modo de arquivo e sem serviço (roda à mão, nativo, com microfone USB) |

---

## 9. Referências rápidas

```bash
# Na Jetson, dentro de builds/<app>
alias dc='docker compose --env-file a8.env --env-file a8.secrets.env'   # troque a8 pela app
dc ps -a --format '{{.Name}}  {{.Status}}'
dc logs --tail 30 <serviço>
contar                         # mensagens por tópico da cadeia (função do ~/.bashrc)
ver <tópico>                   # primeira mensagem de um tópico
docker system df ; df -h /
```

**Documentos:** `ods-6cfinal.html` (Especificação 1.0 e mapa da 6c) e `Guia_Kafka_B2.pdf` (guia de uso do Kafka da turma). Os dois estão com o usuário.

**Repositórios úteis:**
- `ods-26-2/b4`: validador de contrato em `tests/integration/contract_validation.py`, usado pelo teste de aceitação.
- `ods-26-2/p2`: `docs/guia-rapido.md` explica como usar TensorRT.