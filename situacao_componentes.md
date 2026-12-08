# Situação dos componentes da build `inf` (P3 · SIS-1)

**04/12/2026 — estado atual da placa (§0) e A's atendidos (§6).** De pé: `inf_a4` (I1 `0aa2c55` + I2), `inf_a1` (I8 real),
`inf_a8` (I7), `inf_a2` (I6), `inf_i4` (I4 + P4 simulado) e `a6` (A6 + S6). Parados: `inf_i5` (I5) e o I9 (container
removido; o I9 roda na nuvem). Cada build em uso tem um `GUIA-RAPIDO.md` na própria pasta (disparar, testar, onde verificar).

**03/12/2026 (I8):** a `inf_a1` passou ao **I8 real** (`02f41dc`, serviço `i8-serve`, modelo `sprint4-001`) em `ods.i8.piece_analysis`, com o vídeo do I8 e o I1 VER1 da `inf_a4`; os eventos sintéticos saíram. **Placa 03/12: 7/0/0.**

**03/12/2026:** a `a8_min` foi **removida** (decisão do usuário) e a cadeia do A6 passou a ter build própria **inteira na placa** (`a6` sobre a `inf_i4`, Kafka da placa; ainda não rodada): ver §6 e as linhas do I4 e do A6.

**Revisão de 02/12/2026 (histórico):** estado da Jetson pelo `./inf.sh status` desse dia (§0), situação da SIS-2 e da VER-4 (§5) e
A's atendidos pelo que está de pé (§6). Os commits de todas as builds ativas foram conferidos em 02/12 contra a ponta de todas
as branches de cada repositório: **nenhuma build precisa ser atualizada**. Os testes de aceitação mais recentes estão em §0.1.

A build `inf` reúne todas as inferências da Jetson. Desde 27/11 ela roda sobre as builds das
aplicações da nuvem:

| Build | O que sobe |
|---|---|
| `inf_a4` | I1 + I2 |
| `inf_a1` | I8 |
| `inf_a2` | I6 |
| `inf_a8` | I7 |
| `inf_i5` | I5 contínuo (Whisper na GPU) + P5 simulado pelo P3 (01/12/2026; validada na placa em 02/12; **parada desde 02/12**) |
| `inf` | I9 contínuo e I3 sob demanda |

O comando `./ods.sh trocar inf` sobe as seis (a `inf_i5` é opcional: sem as engines do Whisper, a troca
avisa e segue). O I4 está fora da build, por decisão do usuário.

## 0. Estado na placa em 04/12/2026 (Jetson)

Fonte: `docker ps -a`, `docker image ls` e `df -h` trazidos pelo usuário em 04/12, depois da limpeza de disco
(4,1 → 4,9 GB livres) e dos testes de 03/12 à noite.

| Build | Serviço | De pé? | Último teste na placa | Atende |
|---|---|---|---|---|
| `inf_a4` | I1 `0aa2c55` (orquestrador, GPU; `app-industry` 1.1.0; `/tmp` da placa só leitura para o P4) + I2 `5f4957c`; I3 sob demanda | **sim**, 0 reinícios | **10/0/0** (03/12 22:46, nuvem); sessões longas 78–84 quadros/s | **A4** sozinho; A5, A3 e A1 quando alguém pede o I1 |
| `inf_a1` | I8 `02f41dc` real (`i8-serve`, CPU) | **sim** | **7/0/0** (03/12 23:39): 467 eventos válidos no validador do A1; latência I1 → I8 p50 65 s (fila) | **A1**, só com sessão do I1 pedida |
| `inf_a8` | I7 `9e24056` contínuo (GPU), `cam0.mp4` em laço | **sim** (há 2 dias) | 5/0/0 (02/12) | **A8** sozinho |
| `inf_a2` | I6 `89143c9` contínuo (QR do A2, `cam0`) | **sim** (há 2 dias) | 5/0/0 (02/12) | **A2** sozinho |
| `inf_i4` | I4 **`4252c0a`** (08/12; **modo calibrado**, `hugo,lucas,giulia`; antes `d003f95`, modelo geral) + P4 simulado, **Kafka da placa**; imagem base + código | **sim** | dentro do `a6` (03/12, com o `d003f95`); `4252c0a` a rodar | base do A6 |
| `a6` | A6 **`9b6f0fa`** (08/12; assina a trajetória, tela sem o S6 simulado; antes `534db9c`, `bc08735`, `f9bd2d8`) + S6 **`1f71c26`** (05/12; imagem = `d06db83`; antes `6cac9d6`), **Kafka da placa** | **sim** | **11/0/1** com o `f9bd2d8` (03/12; AVISO = tela com o S6 simulado); `9b6f0fa` a rodar (esperado 15/0/1) | **A6**, inteiro na placa |
| `inf_i5` | I5 `aabe73b` + P5 simulado | **não** (parada de propósito) | 7/0/0 (02/12), texto com repetição (FP16) | ninguém |
| `inf` | I9 `249ac83` | **não**: container removido em 04/12 (o I9 roda na nuvem desde 02/12); imagem mantida | 8/0/2 (02/12) | — |

**Recursos (04/12):** disco **4,9 GB livres (92%)**; memória disponível ~2,8 GB. Imagens sem container, mantidas porque
ainda serão usadas: `ods-i3:0a7f944` (I3 sob demanda), `ods-i5-gpu:aabe73b`, `ods-i9:249ac83`, as bases `l4t-*` e
`ods/base-gpu` (SIS-1), `python:3.11-slim` e `apache/kafka` (origem não conferida). Removidas em 03–04/12: `ods-i1-gpu`
`3b2a9cc` e `768881c`, `ods-i2:5283d60`, `ods-i3:ac28d374`, `ods-i6:86ae5d7`, `ods-i8-publisher:051851f`, a engine
`app-industry-1.0.0` e as revisões desativadas dos snaps.

### 0.0 Estado anterior, 02/12/2026 (histórico)

Fonte: `./inf.sh status` rodado pelo usuário no `/opt/ods/p3-main` em 02/12, depois da limpeza do disco, do `fstrim` e da
compilação do Whisper. Os serviços com 0 reinícios foram parados e religados pelo `./inf_i5.sh engines --parar-ods` nessa
madrugada (o I9 aparece "Up About an hour"). **Testados de novo na mesma madrugada (02/12, 00:40–00:45),** pela sequência de
testes no `/opt/ods/p3-main`: `a8_min` 10/0/0, `inf_a1` 3/0/0, `inf_a2` 5/0/0, `inf_a8` 5/0/0, `inf` 8/0/2 e `inf_a4` 9/1. A falha do
`inf_a4` (T-I1S) foi do teste: o log do I1 tem `Sessão 'INV1' encerrada (max_frames_reached) | quadros publicados: 150` 21 s depois
do pedido. Com o teste corrigido (fim da sessão também pelo Kafka), **`inf_a4` 10/0/0** às 01:33. **Todas as builds de pé passaram.**

| Build | Serviço | De pé? | Funciona como deveria? | Atende quem consome? |
|---|---|---|---|---|
| `inf_a4` | I1 `0aa2c55` (branch `feat/cpu-gpu-prefetch`, desde 03/12 à noite: `app-industry` 1.1.0; **aceite 10/0/0 na placa** (`aceite-inf_a4-20261203-224515.txt`); o `768881c` teve aceite **10/0/0 em 03/12**; era `3b2a9cc`); desde 03/12 vê o `/tmp` da placa, só leitura, para o socket do P4 nativo (era `/var/lib/ods/p4-shm`: 0 quadros do P4) (orquestrador, GPU) + I2 `5f4957c` | **sim**, 0 reinícios | Sim: aceite **10/0/0** (02/12, 01:33), 150 detecções e 150 trilhas no contrato, `-fp16`; I1 também atendeu VER3 e VER6 (150 quadros cada) | **A4:** sim (o A4 manda `START`/`HEARTBEAT` para o INV1). **A5/A3:** só quando o P3 pede o I1 (`./inf.sh i1 VER3`/`VER6`) |
| `inf_a8` | I7 `9e24056` contínuo (GPU), `cam0.mp4` em laço | **sim**, 0 reinícios | Sim: aceite 5/0/0 (02/12), `-fp16`, captura → publicação 0,2 s, 2652 voltas sem reinício | **A8 da nuvem** e o `a8_min` da placa (o `a8_min` decidiu sobre leitura nova do I7 em 01/12) |
| `inf_a2` | I6 `89143c9` contínuo (QR do A2, `cam0`) | **sim**, 0 reinícios | Sim: aceite 5/0/0 (02/12), QR aceito pelas regras do A2 (válido até 27/12/2026) | **A2:** sim. A chave de teste (`"a"` × 32) é a do A2 da nuvem, porque o web-app dele emite os QR com ela fixa (conferido em 02/12) |
| `inf_a1` | I8 `051851f` contínuo (4 eventos de exemplo a cada 60 s) | **sim**, 0 reinícios | Sim, como previsto: aceite 3/0/0 (02/12), 4/4 no validador do A1 | **A1:** sim, com eventos **SINTÉTICOS** (sem modelo treinado no I8). **03/12:** no p3 já é o I8 real (`02f41dc`), ainda não construído na placa |
| `inf` | I9 `249ac83` contínuo; I3 sob demanda | **sim** (I9 "Up About an hour") | Sim: aceite 8/0/2 (02/12; avisos = I4 fora e I5 parado): I1 VER3 → 300 conformidades do I9, I3 publicado | **A5** (e A3 pela classe pessoa): só quando o P3 pede o I1 VER3/VER6. I3: a `cal-INV1-1` do A4 já está publicada |
| `inf_i5` | I5 `aabe73b` (Whisper na GPU) + P5 simulado | **não** (parada de propósito em 02/12) | Validada: aceite **7/0/0** (02/12), `-fp16`; **o texto em português entra em repetição** (engine FP16) | **A7: não, no momento.** Parada porque, de pé, a placa ficou no limite da memória; sem P5 real, só transcreve o que o P3 tocar (`./inf_i5.sh falar`) |
| `a8_min` | **removida em 03/12/2026** (decisão do usuário): `./limpar.sh --imagens` na placa antes de atualizar o clone | — | Último aceite: 10/0/0 (02/12) | — |
| `a6` + `inf_i4` | A6 `f9bd2d8` + S6 `6cac9d6` (`a6`) sobre I4 `d003f95` + P4 simulado (`inf_i4`), Kafka da placa (03/12) | **sim** (03/12) | Placa 03/12: **8/2/2**: A6 ↔ S6 real ok; o I4 não publicou sinais (o `INV2.mp4` curto deixava o sinal aberto; corrigido no P4 simulado com cauda de quadros pretos, a rodar) | **A6 na placa** (a tela usa o S6 simulado do A6: defeito da APL-2) |


**Recursos (02/12):** memória disponível 2,9 GB com a `inf_i5` parada (com ela de pé, chegou a ~2,1 GB e a primeira carga do
Whisper falha por memória). **Disco: 8,5 GB livres (86%)**, depois da limpeza de 01/12 (4,2 → 12 GB) e das engines do Whisper
(~1,6 GB). Em 02/12 a placa ficou muito lenta: o cartão SD gravava a ~71 ms por gravação síncrona depois de vários GB gravados e
apagados; `sudo fstrim -v /` liberou 3,8 GiB e voltou a ~9 ms (lição no CLAUDE.md §6).

### 0.1 Testes de aceitação mais recentes

| Build | Serviço | Estado | Teste de aceitação | Evidência |
|---|---|---|---|---|
| `inf_a1` (03/12 23:39) | I8 real `02f41dc` + I1 VER1 da `inf_a4` | de pé | **7/0/0**: 467 `peca`, 467 eventos válidos (A1); C 224 / NC 225 / U 18; latência p50 65 s | `validacao/inf_a1/evidencias/aceite-inf_a1-20261203-233536.txt` |
| `inf_a4` (03/12 22:46) | I1 `0aa2c55` + I2 | de pé, 0 reinícios | **10/0/0**, `-fp16` | `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-224515.txt` |
| `a6` (03/12) | A6 + S6 sobre a `inf_i4` (Kafka da placa) | de pé | **11/0/1** (AVISO: tela com o S6 simulado) | `validacao/a6/evidencias/aceite-a6-20261203-183523.txt` |
| `inf_a4` | I1 (orquestrador, GPU) + I2 | de pé, 0 reinícios | dentro da `inf`: T-I1, T-I1M e T-I2 PASSOU (150 detecções, 150 trilhas) | `validacao/inf/evidencias/aceite-inf-20261128-120314.txt` |
| `inf_a8` | I7 `9e24056` contínuo (GPU) | de pé, 0 reinícios, 933 voltas do `cam0.mp4` | **5/0/0** (9 placas, `-fp16`, 0,1 s, 9/9 no contrato) | `validacao/inf_a8/evidencias/aceite-inf_a8-20261128-120413.txt` |
| `inf_a2` | I6 contínuo (QR do A2, `cam0`) | de pé, 0 reinícios | **5/0/0**, 1ª vez na placa (QR aceito pelas regras do A2, válido até 27/12/2026) | `validacao/inf_a2/evidencias/aceite-inf_a2-20261128-120509.txt` |
| `inf_a1` | I8 contínuo (eventos de exemplo) | de pé, 0 reinícios | **3/0/0**, 1ª vez na placa (4/4 no validador do A1) | `validacao/inf_a1/evidencias/aceite-inf_a1-20261128-120553.txt` |
| `inf` | I9 `249ac83` contínuo; I3 sob demanda | I9 de pé há 15 h | **8/0/2** (os 2 AVISOS são o I4 e o I5, fora) | `validacao/inf/evidencias/aceite-inf-20261128-120314.txt` |
| `inf_a1` (01/12) | I8 contínuo | de pé depois da queda de energia | **3/0/0** | `validacao/inf_a1/evidencias/aceite-inf_a1-20261201-181656.txt` |
| `inf_i5` (02/12) | I5 + P5 simulado | de pé no teste; parada depois | **7/0/0**, `-fp16`, contrato 1/1; texto com repetição | `validacao/inf_i5/evidencias/aceite-inf_i5-20261201-232531.txt` |
| **sequência de 02/12** (00:40–00:45, `p3-main`) | todas as builds de pé | de pé, 0 reinícios | `a8_min` **10/0/0**, `inf_a1` **3/0/0**, `inf_a2` **5/0/0**, `inf_a8` **5/0/0**, `inf` **8/0/2**, `inf_a4` 9/1 → **10/0/0** às 01:33, com o T-I1S aceitando o fim da sessão pelo Kafka (150 de 150 quadros). **Aberto:** dentro do script a leitura do log do I1 vem vazia (0 linhas), com a linha presente no `docker logs` feito à mão; por isso o T-I1M hoje só confere reinícios (a contagem de `OUT_OF_MEMORY` sai desse log) | `validacao/{a8_min,inf_a1,inf_a2,inf_a4,inf_a8,inf}/evidencias/aceite-*-20261202-*.txt` |

**Fora da placa:** o I4, por decisão do usuário; ele depende de uma fonte de vídeo que não seja webcam
(ver a tabela geral). O I5 está pronto na `inf_i5` (engines compiladas e aceite 7/0/0 em 02/12), mas parado.

**Recursos (28/11):** RAM disponível 2,5 GB; o I7 é o maior consumidor (516 MiB), seguido do I1
(344 MiB). Disco 4,8 GB livres (92%) nessa data; as imagens sem uso saíram na limpeza de 01/12.

**Observado no Kafka da nuvem durante os testes:**
- `ods.i6.image_analysis` tem 1,2 milhão de mensagens (+233 em ~1 min). **Não é da placa** (conferido em
  02/12): a `inf_a2` roda só o `DetectorQR/leitor.py`, que publica `ods.i6.code_read`. É um "Analisador de
  imagem" do I6 rodando fora; a VER-2 limitou a taxa na `develop` `ffc2043` (28/11), ainda fora da `main`;
- `ods.p5.audio_chunk` tem 734 mensagens, de alguém fora do P3, sem novas durante o teste. O I5 da
  `inf_i5` não usa esse caminho (lê a memória compartilhada), e o consumidor Kafka do I5 exige outro envelope;
- `ods.i1.command` cresce sem pedido do P3 (5069 → 5081 em 4 min): alguém na nuvem, provavelmente o
  A4, está comandando o I1.

**Branch usada.** Vale a branch com o código mais apto, não necessariamente a `main` (regra do
usuário, 27/11/2026). Conferido em 27/11 com `git rev-list` contra todas as branches de cada repo:

- **I1:** `develop` (a `main` só tem merges antigos);
- **I7:** `development` `9e24056`, que continha toda a `main`. Em 01/12 a `main` (`7cd86d2`) recebeu a
  `development`; do `9e24056` para o `7cd86d2` mudou só documentação. Nenhuma outra branch tem código
  além da `main` (só `bugfix/correcao-merge` e `revert-8-feat/run-ps1`, de 04/11, antigas);
- **I2, I3, I4, I5, I9:** só têm `main`;
- **I6:** `main` (a `develop` está 6 commits atrás);
- **I8:** `main` (a `develop` e a `Feature-i8-similiaridade`, de 3 e 4/11, divergiram antes da sprint 3
  e apagam o `validacao-local`).

**Onde cada resultado foi obtido.** Ao lado de cada resultado está o lugar em que ele foi medido:

- **Jetson:** na placa, com a data;
- **notebook:** suíte rodada em venv no computador do P3, sem GPU;
- **simulação:** scripts do P3 contra um `docker` falso.

## 1. Tabela geral

Legenda da coluna "Sobe?": **sim** = subiu na placa no arranjo indicado; **não testado** = imagem ou
build ainda não rodada na placa; **fora** = fora da build por decisão do usuário.

| Componente | Onde / modo | Commit | Sobe? | Testes automatizados | Passam? | Pendência das equipes que impede subir ou atender o A da nuvem | Solução sugerida |
|---|---|---|---|---|---|---|---|
| **I1** detecção (MOD-1) | `inf_a4`, orquestrador contínuo na GPU; atende por pedido (`ods.i1.command`) | `feat/cpu-gpu-prefetch` `0aa2c55` (03/12: +2 commits, pacote `app-industry` 1.1.0 para VER1/A1 e `realtime_sync` corrigido; suíte no notebook 54/55; **Jetson: aceite `inf_a4` 10/0/0**; sessões longas 78–84 quadros/s). Antes `768881c` (02/12, pedido do usuário: `develop` `140ac9d` + prefetch CPU/GPU; pacotes de modelo iguais; **Jetson 03/12: aceite `inf_a4` 10/0/0**, infer 18,8 ms/quadro; suíte no notebook 52/53, `test_05` como antes). Era `develop` `3b2a9cc` | **sim** (Jetson 25/11, 27/11 e 28/11, Kafka da nuvem) | `I1/tests` + CMD da imagem (`validacao/i1/testar-i1-servico.sh`); aceite `inf_a4` (T-I1…) | 45/46 (Jetson 24/11). **Falha esperada:** `test_05` precisa do `ultralytics`, que a imagem da Jetson não leva (usa TensorRT). Aceite `inf_a4` 10/10 (25/11); T-I1/T-I1M da `inf` PASSOU (Jetson 28/11) | **Não impede subir.** Um modelo por vez **não é problema**: as aplicações são testadas uma de cada vez (usuário, 30/11). O que falta: (a) **o A5 e o A3 não mandam `START`** (só o A4 comanda o I1), e a pasta de vídeos que o orquestrador procura (`/home/sys2/SIS-2/videos`) **não tem vídeo do VER3 nem do VER6** (em 04/12 **já tem** `VER3.mp4` e `VER6.mp4`: `./inf_a4.sh i1 VER3`/`VER6` usa os da SIS-2). Um `START` sem `"source"` cai nas fixtures do pacote ou falha (`FileNotFoundError`); (b) o `INV1.mp4` tem 32 s: a sessão acaba, e os `HEARTBEAT` do A4 passam a ser ignorados; (c) `ods.i1.command` sem contrato na 6c/B1 | (a) Durante o teste do A5 ou do A3, o P3 pede o I1 com o vídeo dele: `./inf.sh i1 VER3` (ou `VER6`) manda `"source": "/videos-p3/VER3.mp4"` (`epi.mp4`). A longo prazo, a VER-3 e a VER-6 mandarem o próprio `START`, e a SIS-2 pôr os vídeos `VER3`/`VER6` na pasta dela; (b) o A4 reenviar `START` a cada 20 s (o orquestrador já renova o lease) ou o I1 tocar o vídeo em laço. Com o P4 `2b136d1` (MP4 em laço), `"source": "video"` daria fluxo contínuo, mas com `source_id` `file_INV1`; (c) B1 publicar o schema do comando |
| **I2** rastreio (INV-1) | `inf_a4`, contínuo | `5f4957c` (sem mudança) | **sim** (Jetson 25/11, 27/11, 28/11) | `I2/tests` (unittest) | 35/35 (Jetson 24/11); T-I2 PASSOU (Jetson 28/11) | Nenhuma | — |
| **I3** calibração (INV-1) | `inf`, **sob demanda** (artefato: publica uma vez por câmera e versão) | `0a7f944` (sem mudança) | **sim** (Jetson 27/11 e 28/11, T-I3) | `I3/tests` (unittest); T-I3 do aceite | 33/33 (Jetson 24/11); T-I3 PASSOU (27/11, 28/11) | **Não impede subir.** O A5 (`fe2b9a1`, 27/11) agora lê `ods.i3.calibration` por câmera. Ninguém publicou a calibração das câmeras do A5: as zonas dele vão em pixels | VER-3 enviar as correspondências (ou a imagem do piso) das câmeras do A5 com o `source_id` delas; o P3 roda o I3 com `--source-id`/`--versao` dessas câmeras |
| **I4** Libras (INV-2) | **fora** da `inf`; build `inf_i4` (pyarrow fixado, `INV2.mp4` pelo P4 simulado), **base da `a6` desde 03/12, Kafka da placa**; de pé | **`d003f95`** (03/12; o `ao_vivo` e o `ods_bus` iguais ao `34d436c`; o `s6_synthesis/` saiu para o repositório `s6`; `abrir_fonte` em `camera_local.py`) | **sim** (Jetson 03/12, dentro do `a6` 11/0/1: 1 sinal publicado; `repos` 66 passed) | `tests/` (pytest) | 74/77 com o `503f64b` (Jetson 24/11; 3 de parquet por `pyarrow` × numpy). No `d003f95`, 3 testes do S6 importam o pacote `s6`, que não existe no `i4` | **Não impede subir** com os contornos da `inf_i4`: perfil `jetson` da INV-2 cai na partida (`--expr-model models/…` relativo a `/app`; a build usa `--expr-rules`); `pyarrow`/`mediapipe` sem versão (a build fixa o pyarrow); modelo geral acerta pouco ao vivo; modo calibrado só com webcam local e para o Lucas; câmera IMX519 pelo P4 nativo não confirmada | INV-2: corrigir o caminho do `--expr-model`, fixar `pyarrow`/`mediapipe`, ajustar os testes do S6; dizer o modo da demonstração. O P3 sobe com o `INV2.mp4` pelo P4 simulado (`./a6.sh`) |
| **I5** fala (VER-4) | `inf_i5`, contínuo, Whisper-small FP16 na GPU, **P5 simulado pelo P3**; **parada desde 02/12** | Build em `aabe73b`; **`main` andou para `3ecb7fa` (02/12)**: lê o anel do P5 real, reconecta, Silero em ONNX, guarda de repetição. Não refixado (decisão do usuário) | **sim** (Jetson 02/12, nuvem, `aabe73b`): engines compiladas pelo P3 (`--pouca-memoria`), aceite **7/0/0**, `-fp16`, `jfk.wav` certo. As engines servem ao `3ecb7fa` (`whisper_setup.py` igual) | `tests/` (pytest, 37); aceite `inf_i5` (T-I5C, T-P5S, T-I5V, T-I5, T-I5G, T-I5O, T-C1) | `3ecb7fa` no **notebook** (02/12): **36/37** com o `silero_vad.onnx` (o teste de 5 s de fala gera 2 lotes); P5 real simulado → I5: 669 blocos, 0 saltos; o I5 novo ainda lê o `p5_sim` (modo posição única). `aabe73b`: repetição até 448 tokens na engine FP16 (placa) | (a) **defeito novo do I5:** ao sair, o processo apaga o segmento do P5 (`resource_tracker` do Python 3.10); o P5 segue gravando sem nome, e o I5 reiniciado fica surdo (reproduzido no notebook; vale também para o `p5_sim`); (b) reamostragem de 44,1 para 16 kHz bloco a bloco (23 ms): deriva de 0,13% e ruído nas emendas (SNR local 17,9 dB); efeito na transcrição não medido; (c) a guarda de repetição corta o laço FP16, mas não corrige a precisão (só a placa confirma); (d) memória da placa com o I5 de pé | (a) VER-4: `resource_tracker.unregister` depois de abrir o segmento; o P3 pode contornar fazendo o `p5_sim` recriar o segmento (o I5 novo reconecta); (b) VER-4: reamostrar com estado (ou pedir 16 kHz ao P5); (c) refixar `3ecb7fa` na `inf_i5` e testar na placa conferindo o texto; precisão mista segue anotada |
| **I6** QR (VER-2) | `inf_a2`, contínuo (vídeo de QR do A2 em laço, `cam0`) | main `89143c9` (sem mudança; a `develop` é mais antiga) | **sim** (Jetson 28/11, `inf_a2`, Kafka da nuvem) | `DetectorQR/test_i6.py` (unittest, desde 25/11; o P3 passou a rodar como R-I6) | 18/18 (**notebook** 27/11); aceite `inf_a2` **5/0/0** (Jetson 28/11) | **Não impede subir** em modo teste. (a) ~~Chave AES do A2 da nuvem~~: resolvida em 02/12 (o web-app emite com `b"a"*32` fixo, a mesma da `inf_a2`); (b) no modo P4, o `leitor.py` da main procura o socket `/tmp/VER2`, mas o P4 cria `/tmp/p4_file_shm`; (c) `ods.i6.image_analysis` (1,2 milhão) **não vem da placa**: é o analisador de imagem rodando fora | (b) VER-2: voltar a `"video": "/tmp/p4_file_shm"` ou ler de variável; (c) VER-2: levar o limite de taxa da `develop` `ffc2043` para a `main` |
| **I7** placas (VER-5) | `inf_a8`, contínuo, detector na GPU (`cam0.mp4` em laço, `cam-entrada`) | **development `9e24056`** (26/11; antes main `1441bbb`). A `development` contém toda a main e acrescenta validação do contrato antes de publicar, `SALVAR_MOSAICOS` e leitura ao vivo | **sim** (Jetson 28/11, `9e24056`, nuvem; 933 voltas sem reinício) | Sem suíte no repo; aceite `inf_a8` (T-I7C, T-I7, T-I7G, T-I7T, T-C1) | Aceite `inf_a8` **5/0/0** com o `9e24056` (Jetson 28/11: 9 placas, `-fp16`, 9/9 no contrato); 5/0/0 com o `1441bbb` (27/11) | Nenhuma que impeça. O `VER5.mp4` da SIS-2 tem placas estrangeiras, e o I7 descarta todas (por isso o P3 usa o `cam0.mp4`); a câmera real do P4 não funciona | VER-5 (01/12): `development` mesclada na `main` (`7cd86d2`, só docs além do `9e24056`, conferido em 01/12: **não justifica refazer a imagem**; a troca fica para uma reconstrução planejada). O `source_id` `<CNPJ>/cam-entrada` (filtro por empresa no A8) é opcional e só muda o compose, sem reconstruir. Vídeo com placas brasileiras enviado à SIS-2 |
| **I8** peças (VER-1) | `inf_a1`, contínuo (`i8-serve`; publica quando o I1 VER1 roda o vídeo do I8) | main `02f41dc` (03/12; antes `051851f`) | **sim** (Jetson 03/12, 7/0/0: 467 eventos válidos; latência I1 → I8 p50 65 s por fila) | `./inf_a1.sh testar`: T-I1 (peças no vídeo), T-I8, T-C1 (validador do A1 `276cd43`), T-I8R (resultados), T-I8L/T-I8B (latência na placa); R-I8 `tests/` na imagem | Notebook: 37 passed + 1 skipped (`test_service`, `test_kafka_publisher`); eventos 1.0/2.0 do builder do I8 aceitos pelo A1 | **Modelo real** (`caixa_papelao`, 7/7 caixas do vídeo no replay da VER-1), mas rótulos sem revisão, política provisória, sem `ANOMALY` rotulada; o `app-industry` do I1 nunca foi testado no vídeo do I8 | VER-1: confirmar o `artifact_version` (`composition-sprint4-001`, do P3), atualizar o exemplo do README (artefatos `csv-001`); MOD-1: `peca` no vídeo do I8 |
| **I9** EPI (VER-3) | **fora da placa desde 04/12** (container removido; o I9 roda na nuvem desde 02/12); imagem `249ac83` mantida | `8ae3933` → **`249ac83`** (27/11: Dockerfile da equipe, lotes, B3 externo) | **sim** (Jetson 28/11, `249ac83`, de pé há 15 h) | `I9/tests` (unittest) | 138/138 (**notebook** 27/11, `249ac83`); T-I9 PASSOU, 300 mensagens (Jetson 28/11) | **Não impede subir.** Só publica quando o I1 roda VER3 ou VER6. Hoje só o P3 pede essas equipes (veja o I1, item a) | No teste do A5, o P3 pede o I1 VER3 (`./inf.sh i1 VER3`); depois, a VER-3 mandar o `START` |

### Dependências de P e de B na placa

| Componente | Quem usa | Situação | Impede subir? |
|---|---|---|---|
| **P2** runtime (SIS-1) | I1 e I7 (biblioteca dentro da imagem, 0.2.0a1 [trt]); I5 (0.2.0a3) | Release 0.2.0a3 já tem Whisper. As imagens do I1 e do I7 seguem na 0.2.0a1, que funciona | Não (o I5 depende das engines do Whisper) |
| **B5** artefatos (MOD-1) | I1 e I7 (pacotes `app-*` da develop do I1; engines compiladas na placa pela `inf_a4`) | Engines prontas em `/var/lib/ods/engines` | Não |
| **P4** vídeo (SIS-2) | Opcional para I1, I6 e I7 (todas leem arquivo nas builds do P3) | `2b136d1` (27/11; sem mudança em 02/12) toca MP4 em laço; não está rodando na placa (conferido em 02/12). Pendências: `timestamp` nulo no modo arquivo, socket fixo `/tmp/p4_file_shm`, `source_id` fixo `file_<arquivo>` | Não |
| **P5** áudio (SIS-2) | I5 (memória compartilhada ou `ods.p5.audio_chunk`) | `ba277fd` (02/12): anel `jetson_audio_ring_shm` com metadados `ods.p5.audio_chunk` em UTC; **o I5 `3ecb7fa` lê** (simulado no notebook) | **Sim, para o I5 com áudio real** (precisa de microfone USB e do I5 `3ecb7fa`). A `inf_i5` usa o P5 simulado do P3 |
| **P7** pan-tilt (SIS-2) | A1 e A4 (6c) | `a4698d9` (09/10): só o driver `pantilt_driver.py`, sem Kafka | Não sobe nada na placa; A1 e A4 ficam sem mover a câmera |
| **B3** barramento (TRA-1) | Todos (Kafka da nuvem `34.66.235.91:9093`) | Caiu em 23 e 25/11; sem autenticação | Não, enquanto estiver ligado |

## 2. Sob demanda × contínuo: revisão de 27/11/2026

O critério é o que cada A da nuvem consome hoje, no código.

| I | Antes, na `inf` | Agora | Por quê |
|---|---|---|---|
| I1 | pedido por comando | pedido por comando (`inf_a4`) | O A4 comanda o I1 (START/HEARTBEAT/STOP). Contínuo seguraria o único modelo da GPU |
| I2 | contínuo | contínuo (`inf_a4`) | Consome o I1 |
| I3 | sob demanda | sob demanda | É artefato: os consumidores leem a última calibração do tópico |
| I6 | contínuo, QR do P3 (`cam-inf-qr`) | contínuo, QR do A2 (`inf_a2`) | O A2 só reconhece `cam0` e um QR cifrado no formato dele |
| I7 | sob demanda, 20 quadros | **contínuo** (`inf_a8`) | O A8 decide a cancela a cada leitura recente |
| I8 | sob demanda | **contínuo** (`inf_a1`) | O A1 espera eventos chegando |
| I9 | contínuo | contínuo (`inf`) | Consome o I1; só há saída quando o I1 roda VER3/VER6, o que o P3 pede no teste do A5 |
| I4 | fora | contínuo na `inf_i4` (03/12), tocando o `INV2.mp4` quando pedido | Base da `a6` (cadeia do A6 na placa, Kafka da placa) |
| I5 | fora | **contínuo** (`inf_i5`, 01/12); **parado desde 02/12** | O A7 espera transcrições a qualquer momento. A fonte é o P5 simulado, que só toca áudio quando pedido (`./inf_i5.sh falar`), para não mandar pedidos falsos ao A7. Parado por memória e pela repetição do texto |

## 3. O que falta

Na placa (P3, com o usuário):
1. ~~Disco~~: feito em 01–02/12 (limpeza 4,2 → 12 GB; `fstrim`; hoje 8,5 GB livres).
2. Rodar as suítes das equipes nas imagens novas: `validacao/inf/testar-inf-repos.sh` (I9 `249ac83` e
   R-I6 ainda não rodados na placa).
3. ~~`ods.i6.image_analysis`~~: não é da placa (02/12).
4. **I5:** recompilar o decoder (e talvez o encoder) do Whisper em precisão mista (anotado, não feito) e decidir se a `inf_i5`
   volta a ficar de pé e com quais outros I's, por causa da memória.
5. ~~Conferir o `a8_min`~~ (build removida em 03/12/2026).

Com as equipes (recados ainda não enviados): VER-3 e VER-6 (mandar o `START` ao I1, quando quiserem
dispensar o P3), SIS-2 (vídeos VER3/VER6 na pasta lida pelo I1), VER-3 (calibração das câmeras do A5), VER-2 (socket `/tmp/VER2`, levar o limite do `image_analysis` para a `main`), VER-4 e SIS-2 (formato do P5 × I5; §5), INV-2 (`pyarrow`,
`mediapipe`, `abrir_fonte` e calibrações do `29ddb21`), VER-1 (modelo do I8). (A VER-5 mesclou a `development` do I7 em 01/12.)

## 4. Aplicações prontas, em teoria, para rodar na nuvem

"Pronta em teoria" quer dizer que tudo o que a aplicação consome da Jetson, pelo código atual dela,
está de pé e já foi visto no Kafka da nuvem, ou pelo menos tem build pronta para isso. O P3 não roda
as aplicações nem os S's da nuvem, e não sabe se as equipes estão com elas de pé. Conferido no código
das aplicações em 27/11/2026.

| App | Branch mais apta (27/11) | O que consome da Jetson | Quem entrega | Situação | O que falta |
|---|---|---|---|---|---|
| **A8** Estacionamento (VER-5) | `main` `c2fe14c` (01/12: `develop` mesclada; CNPJ no `source_id`, saída própria, filtro por empresa, sem root) | `ods.i7.plate_read` (`cam-entrada`) | `inf_a8` | **Pronta.** I7 `9e24056` de pé na placa, 5/0/0 no Kafka da nuvem (28/11) | Nada da placa (o `cam-entrada` sem CNPJ continua aceito). **01/12:** Docker da placa parado depois da queda de energia: sem leituras na nuvem até religar. Para sexta, `builds/a8_min` (A8 na placa, grupo `A8-acesso-jetson`) |
| **A4** Esporte (INV-1) | `main` `c280dea` (a `a4-campeonato` ainda tem 1 commit fora) | `ods.i1.command` → `ods.i1.detections` (INV1), `ods.i2.tracks`, `ods.i3.calibration`; o `ods.s1.position` vem do S1 da nuvem | `inf_a4` (I1 + I2) e `inf` (I3) | **Pronta.** I1 e I2 de pé (28/11); `inf_a4` 10/10 no Kafka da nuvem (25/11); a `cal-INV1-1` já foi publicada | O `INV1.mp4` tem 32 s: o A4 precisa reenviar `START` para a sessão continuar. P7 (pan-tilt) não existe: o A4 fica sem mover a câmera |
| **A2** Acesso (VER-2) | `main` `72cedda` (a `develop` está 2 commits atrás) | `ods.i6.code_read` (`cam0`, QR cifrado no formato do A2) | `inf_a2` | **Pronta.** I6 de pé, 5/0/0 no Kafka da nuvem (28/11), QR aceito pelas regras do A2. A chave é a do A2 da nuvem (o web-app emite com `"a"` × 32 fixo; 02/12) | A decisão da catraca só aparece no log do A2 da nuvem |
| **A1** Indústria (VER-1) | `main` `276cd43` (consome `ods.i8.piece_analysis` 1.0 e `ods.industria.defeito_classificado` 2.0) | `ods.i8.piece_analysis` 1.0 (desde 03/12) | `inf_a1` | **Pronta, sob demanda.** I8 real 7/0/0 na placa (03/12); 467 eventos válidos no validador do A1; latência p50 65 s (o I8 leva 116 ms por peça na CPU) | Eventos só quando o I1 VER1 roda o vídeo do I8 (`./inf_a1.sh i1`). Sem P7 |
| **A5** EPI (VER-3) | `main` `fe2b9a1` | Nada direto da Jetson além do `ods.i3.calibration`: lê `ods.s3.alert` e `ods.s2.*`, que dependem de I1 VER3 → I9 → S2 | `inf` (I9) e `inf_a4` (I1) | **Parte da placa pronta, com o P3 pedindo o I1.** I1 VER3 → I9 validado na placa (T-I1 e T-I9, 28/11: 150 detecções, 300 conformidades). O A5 não manda `START`: no teste dele, o P3 roda `./inf.sh i1 VER3 <quadros>`. **Falta a calibração** das câmeras do A5 (sem ela, as zonas ficam em pixels). O resto (S2, S3) é da nuvem | VER-3: enviar as correspondências das câmeras (`source_id` delas) para o P3 rodar o I3. Combinar o horário do teste para o P3 disparar o I1 |
| **A3** Monitoramento (VER-6) | **`main` `056e710`** (30/11; passou a `dev`, já tem `safety_app/Dockerfile`; consome também `ods.i2.tracks` e `ods.i9.ppe_compliance`) | `ods.s1.zone_occupancy`, `ods.s2.*`, `ods.s3.*`, que dependem de I1 VER6 → I2 → S1 | `inf_a4` (I1 + I2) | **Parte da placa pronta, com o P3 pedindo o I1.** I1 + I2 de pé; o A3 não manda `START`: no teste dele, o P3 roda `./inf.sh i1 VER6 <quadros>` (mesmo modelo `app-epi`, classe pessoa, e mesmo `epi.mp4`). Não rodado com VER6 na placa. O S1, o S2 e o S3 são da nuvem | Rodar `./inf.sh i1 VER6` uma vez na placa. Combinar o horário do teste |
| **A6** Libras (APL-2/INV-2) | `main` `f9bd2d8` (01/12; Qwen3 na nuvem) | `ods.i4.sign`, `ods.i4.facial_marker`, `ods.s6.synthesis.reply` (e publica `ods.s6.synthesis.command`) | `a6` (A6 + S6) sobre a `inf_i4` (I4), **tudo na placa** (03/12) | **De pé na placa, 11/0/1 (03/12).** A cadeia I4 → A6 ↔ S6 funciona. **A tela do A6 usa o S6 simulado interno** (o S6 real só no log) | APL-2: usar a resposta real do S6 (`correlation_id`) e trocar a chave pública da API Qwen3. P3: rodar `./a6.sh` e `./a6.sh testar` na placa |
| **A7** Restaurante (VER-4) | `main` `cdaf316` (27/11: consome `ods.i5.transcript`; sem mudança em 02/12) | `ods.i5.transcript` | `inf_i5` | **Não atendida agora:** a `inf_i5` passou no teste (7/0/0, 02/12), mas está parada; o texto em português sai com repetição (engine FP16); sem P5 real, só há áudio quando o P3 toca | Precisão mista no Whisper; decidir a memória da placa com o I5 de pé; SIS-2/VER-4 combinarem o P5 (§5) |

**Resumo de 28/11 (substituído pelo §6, de 02/12):**
- **Prontas, com a parte da placa validada no Kafka da nuvem:** A8, A4, A2 e A1 (A1 com eventos
  sintéticos).
- **Prontas na parte da placa, com o P3 disparando o I1 no teste:** A5 e A3. O A5 ainda depende da
  calibração das câmeras dele; o A3 ainda não teve o VER6 rodado na placa.
- **Não prontas:** A6 e A7 (I4/I5 fora e P5 inexistente).

Como os testes são feitos uma aplicação de cada vez, o I1 atender uma equipe por vez não é bloqueio.
Só o `./ods.sh trocar` para uma aplicação derruba a `inf_a4`: no arranjo da nuvem, use sempre
`./ods.sh trocar inf`, que mantém todas as builds de pé.

## 5. Situação da SIS-2 e da VER-4 (02/12/2026)

Conferida nos repositórios em 02/12, contra a ponta de todas as branches.

### SIS-2 (P4, P5, P7)

| Componente | Commit | Situação | Efeito na placa e nas aplicações |
|---|---|---|---|
| **P4** vídeo | `main` `2b136d1` (27/11; sem mudança) | Toca câmera IMX519/IMX477 ou MP4 (agora em laço) e entrega quadros por memória compartilhada (`/tmp/p4_<fonte>_shm`, protocolo `P4R1`). Roda **à mão**, em primeiro plano (`scripts/p4_demo.sh`), da pasta `/home/sys2/SIS-2/p4`; para com `Ctrl+C` (SIGINT; o SIGTERM deixa socket velho). **Não está rodando na placa** (02/12) | Nenhuma build do P3 depende dele (todas leem arquivo). Pendências: `timestamp` nulo no modo arquivo, socket e `source_id` fixos no código, envelope fora da 6c, sincronização com o P5 não homologada, câmera real não funcionou (27/11), vídeos VER3/VER6 ausentes da pasta que o I1 lê, `VER5.mp4` com placas estrangeiras |
| **P5** áudio | `main` `ba277fd` (02/12) | `produtor_shm_ring.py` (microfone USB por ALSA/pyaudio, 44,1 kHz mono S16LE, blocos de 1024 amostras, ~23 ms; segmento `jetson_audio_ring_shm` de 65.544 bytes: cabeçalho `<Q` com o último `frame_id` + 8 posições de 8 KB, cada uma `<II` + JSON + PCM). Desde 02/12, metadados no `ods.p5.audio_chunk` (`schema`, `source_id` `p5-mic-usbc-01`, `frame_id`, `captured_at` UTC, `payload` com `chunk_index`, `sample_rate`, `channels`, `sample_format`). Roda à mão, nativo; recria o segmento na partida e o apaga ao sair | **Compatível com o I5 `3ecb7fa`** (simulação no notebook, 02/12: produtor sem alteração, com `pyaudio` falso, → consumidor do I5: 669 blocos, 0 saltos). Falta: `message_id`, `producer`, `session_id` e `duration_ms` do envelope B1; modo de arquivo (testar sem microfone); serviço/container; os 44,1 kHz obrigam o I5 a reamostrar bloco a bloco. Na placa: microfone USB e `ipc: host` no I5 |
| **P7** pan-tilt | `main` `a4698d9` (09/10) | Só o driver (`pantilt_driver.py`), sem Kafka | A1 e A4 ficam sem mover a câmera |

**Recado à SIS-2:** combinar com a VER-4 o formato da memória compartilhada do P5 (ou o I5 aprende o buffer circular, ou o P5
oferece também a posição única que o I5 lê), seguir o contrato `ods.p5.audio_chunk` do B1 nos metadados e oferecer um modo de
arquivo (para testes sem microfone, como o P4 faz com MP4).

### VER-4 (I5, A7)

| Componente | Commit | Situação | O que falta (da VER-4) |
|---|---|---|---|
| **I5** fala | `main` `aabe73b` (27/11; única branch, sem mudança) | Roda na placa pela `inf_i5`: Whisper-small FP16 pelo P2, publica `ods.i5.transcript` no contrato da 6c (7/0/0, 02/12). A repetição do texto é da engine FP16 (P3/SIS-1), não do código da VER-4 | (a) `Dockerfile.jetson`/`scripts/1_principal` sem `P2_BACKEND=trt` e sem `/usr/lib/python3.10/dist-packages` no `PYTHONPATH` (o P2 não acha o `tensorrt`; a `inf_i5` contorna no compose); (b) o consumidor da memória compartilhada não reconecta se o segmento for recriado; (c) os `.ogg` de exemplo são Opus e não abrem pelo `soundfile` na Jetson; (d) VAD sem Silero na imagem (cai para energia); (e) `librosa` fora dos requirements; (f) `mock_p5_producer.py` (Kafka) com envelope diferente do contrato B1; (g) combinar o formato do P5 com a SIS-2. Sugestão de robustez: limite de tokens proporcional à duração do áudio |
| **A7** restaurante | `main` `cdaf316` (27/11; sem mudança) | Consome `ods.i5.transcript` (contrato 6c) | Escuta `ods.s5.event.metrics` (6c: `ods.s5.event_metrics`) |

## 6. A's atendidos pelos serviços de pé (Jetson, 04/12/2026)

Pelo que está de pé na placa em 04/12 (§0) e pelo código de cada aplicação. "Atendida" quer dizer que tudo o que a
aplicação consome da Jetson está sendo publicado no Kafka; o P3 não roda as aplicações nem os S's da nuvem (a exceção é o A6,
que roda inteiro na placa).

| App | Atendida? | Por quem | Observação |
|---|---|---|---|
| **A4** Esporte | **Sim** | I1 + I2 (`inf_a4`), pelos `START` do próprio A4; I3 sob demanda (`cal-INV1-1` publicada) | 10/0/0 em 03/12 com o I1 `0aa2c55`. Sem P7 |
| **A8** Estacionamento | **Sim** | I7 contínuo (`inf_a8`) | Placas do `cam0.mp4` em laço, `cam-entrada` |
| **A2** Acesso | **Sim** | I6 contínuo (`inf_a2`) | QR de teste aceito pelas regras do A2 (chave de teste, a mesma do web-app dele); vale até 27/12 |
| **A6** Libras | **Sim, inteiro na placa** (Kafka da placa, não o da nuvem) | P4 simulado + I4 (`inf_i4`), A6 + S6 (`a6`) | 11/0/1 em 03/12. A tela usa o S6 simulado do A6; o modelo geral do I4 reconhece pouco (`DESCONHECIDO`) |
| **A1** Indústria | **Só quando alguém pede a sessão** | I1 VER1 (`inf_a4`) → I8 real (`inf_a1`) | O A1 não pede: só há eventos com `../inf_a1/inf_a1.sh i1` ou `testar`. 7/0/0 em 03/12; latência p50 65 s |
| **A5** EPI | **Só com o P3 disparando o I1** | I1 VER3 → I2 (`inf_a4`); I9, S2 e S3 na nuvem | O A5 não manda `START`. Disparo: `./inf_a4.sh i1 VER3 5000` (o `VER3.mp4` já está na pasta da SIS-2). O I9 saiu da placa: a parte de EPI depende do I9 da nuvem |
| **A3** Monitoramento | **Só com o P3 disparando o I1** | I1 VER6 → I2 (`inf_a4`) → S1 da nuvem; I9 na nuvem | Igual ao A5, com `./inf_a4.sh i1 VER6 5000` (conferido em 02/12 com o `./inf.sh i1 VER6`) |
| **A7** Restaurante | **Não** | (`inf_i5` parada) | Texto em português repete (engine FP16 do Whisper); falta recompilar em precisão mista ou passar ao I5 `3ecb7fa` |

**Resumo:** A4, A8, A2 e A6 atendidos sem o P3; A1, A5 e A3 só com uma sessão do I1 pedida (as aplicações não mandam
`START`); A7 não. Para A1, A5 e A3 ficarem sozinhos: cada equipe mandar o próprio `START` (recado às equipes) ou o P3 deixar
um pedido recorrente, que ocuparia o I1 e disputaria com o A4.
