# Build "inf_i4": I4 (Libras ao vivo) com o pyarrow fixado, lendo um vídeo pelo P4 simulado

Guia de execução e de teste da build `builds/inf_i4` (P3 · SIS-1), montada em 02/12/2026 a pedido do usuário. O vídeo
de teste é o `INV2.mp4` da pasta da SIS-2 (`/home/sys2/SIS-2/videos`).

> **03/12/2026 (decisão do usuário):** a build passou a ser a **base da `builds/a6`** (cadeia do A6 inteira na placa,
> guia em [`../a6/GUIA-BUILD-A6.md`](../a6/GUIA-BUILD-A6.md)): **Kafka da placa** (`172.18.4.56:9093`; o da nuvem nunca,
> nem por `inf_i4.local.env`: o script recusa) e I4 `d003f95` (**desde 08/12: `4252c0a`, modo calibrado; ver a seção 0**) (o `s6_synthesis/` saiu do repositório e do Dockerfile; o `ao_vivo` e o
> `ods_bus` não mudaram). Onde este guia diz "Kafka da nuvem", leia "Kafka da placa": a cadeia do A6 não usa o da nuvem (09/12/2026). O `./a6.sh` sobe esta build.
>
> **Cauda de quadros pretos (03/12/2026):** depois do vídeo, o P4 simulado manda `I4_CAUDA_S` (padrão 3 s) de
> quadros pretos na mesma sessão. Motivo: o I4 só fecha um sinal ao receber quadro novo, e o `INV2.mp4` (104
> quadros) acabava com o sinal aberto (placa, 03/12: nenhum `ods.i4.sign`). O sinal fecha por "pessoa perdida"
> (1,5 s) e termina no último quadro real. `I4_CAUDA_S=0` desliga.

## 0. Atualização de 09/12/2026: I4 `b8b1ba0`, calibrado com expressões faciais (não rodada na placa)

- `ao_vivo_calibrado_shm` com `--expr-model`/`--expr-rules`: `I4_CAL_EXPR=modelo` (padrão, `/models/$I4_EXPR_MODELO`
  = `expression_model_v1.pt`, como o compose da INV-2), `regras` (`I4_EXPR_REGRAS`) ou `nao` (como o `4252c0a`).
  Volta a publicar `ods.i4.facial_marker`. O `face_landmarker.task` é baixado na construção da imagem.
  Requirements e Dockerfile iguais: a base `ods-i4-base:py311-1` vale; só a imagem do código é refeita.
- T-C2: PASSOU com marcadores; AVISO sem marcador no vídeo ou com `I4_CAL_EXPR=nao`.
- O texto abaixo (08/12) diz que o calibrado não publica `facial_marker`: valia até o `4252c0a`.

## 0.1 Atualização de 08/12/2026: I4 `4252c0a`, modo calibrado, imagem em duas partes (não rodada na placa)

- **I4 `4252c0a`** (05/12): calibrações da Giulia e do Hugo, `pipeline/live/ao_vivo_calibrado_shm.py` (o modo
  CALIBRADO, DTW com exemplos de cada pessoa, lendo o P4 pela memória compartilhada; é o que o perfil `jetson` da
  INV-2 roda desde o `39ccd93`) e o cache do reconhecedor versionado (`rec_786f175b….npz` = usuários
  `hugo,lucas,giulia`; partida de ~100 s para ~5 s). `requirements-i4.txt`, `dockerfile.python`, `ao_vivo` e
  `ods_bus` iguais ao `d003f95`.
- **`I4_MODO=calibrado`** (padrão) roda `ao_vivo_calibrado_shm --usuarios $I4_USUARIOS --publish --socket …`.
  Diferenças do modo geral: publica **só o sinal reconhecido** (o rejeitado pelo DTW vai só ao log como
  `NAO RECONHECIDO`), **não publica `ods.i4.facial_marker`**, e reconhece só as pessoas calibradas. O compose da
  equipe passa `joao,maria,lucas`, mas só o `lucas` existe; a build usa `hugo,lucas,giulia`, que tem o cache.
  Volume `i4-cache` em `pipeline/libre_se/cache` guarda um recálculo. `I4_MODO=geral` (no `inf_i4.local.env`)
  volta ao `ao_vivo` com o modelo treinado. Conferido no notebook: o `ods.i4.sign` montado como o calibrado monta
  (`keypoint_frames` vazios, `publish_keypoints=False`) passa no `validate_message` EV-SINAL da INV-2, e a assinatura
  do cache com os três usuários é a do arquivo versionado.
- **Testes:** `T-I4V` conta os sinais fechados dos dois modos (`[FIM sinal` e `>> sinal de`); no calibrado, sinal
  fechado sem reconhecimento deixa **T-I4 e T-C1 em AVISO** (antes FALHOU), e T-C2 é AVISO (sem marcadores).
- **Imagem em duas partes:** `ods-i4-base:<I4_BASE_VERSAO>` (apt + torch + requirements com as restrições do pip,
  perfil `base`, construída uma vez) e `ods-i4-p3:<I4_REF>` (`FROM` a base + `pipeline/`, `ods_bus/`, `lexicon/` e o
  modelo do MediaPipe; segundos). O `inf_i4.sh` avisa se o `requirements-i4.txt` ou o `dockerfile.python` da INV-2
  mudarem (`I4_REQS_BLOB`, `I4_DOCKERFILE_BLOB`): copie a mudança no `i4-base` e suba `I4_BASE_VERSAO`.
- **`kafka-topicos`:** uma listagem e `create` só do que falta (cada chamada é uma JVM).

**Estado (02/12/2026): ainda não rodada na Jetson.** No notebook, foram validados:
- `bash -n`, YAML e interpolação das variáveis, e `pyflakes`;
- o `p4_video_sim.py`, com uma ponte P4R1 falsa no lugar do GStreamer e vídeos MP4 gerados: dois pedidos tocados em
  ordem, cada um numa sessão nova; o 2º vídeo redimensionado para o tamanho do socket; o socket velho apagado na
  partida e fechado no fim;
- o `validar_i4.py`, com mensagens montadas pelo `build_message` do próprio `ods_bus` da INV-2: 3 de 4 válidas (a
  incompleta recusada) e 2 da sessão do teste.

Ainda não foram feitos: a construção da imagem, a execução na placa, o `docker compose config` real e o `shellcheck`.

## 1. O que a build sobe

| Peça | Como fica | Por quê |
|---|---|---|
| Imagem `ods-i4-p3:<I4_REF>` | `dockerfile.python` da INV-2 (`34d436c`) copiado sem mudança, com o `pip install -r requirements.txt` usando **restrições do pip** (`-c`, `I4_RESTRICOES_PIP`, padrão `pyarrow==17.0.0`) | O `requirements-i4.txt` deles tem `pyarrow>=15` sem teto e `numpy<2`: o pip instala um pyarrow que exige numpy 2, e o parquet quebra (3 testes falharam na Jetson em 24/11). O requirements deles não é editado |
| `p4-sim` (do P3) | Usa a ponte P4R1 da própria INV-2 (`web_shm_publish.py`: `ShmBgrPublisher`, `criar_cabecalho_p4r1`). Abre o socket `/run/ods/p4_file_shm` uma vez e toca o vídeo **quando pedido**, no ritmo dele, numa sessão P4 nova a cada vez | O I4 `34d436c` lê o P4 pela memória compartilhada. Assim não depende do P4 nativo da SIS-2. Sem pedido não toca nada, para não mandar sinais repetidos ao A6 |
| `i4` | O `pipeline.live.ao_vivo` do perfil `jetson` do compose da INV-2: modelo geral (`model_versao_final.pt`), `--publish`, `--expr-rules padrao` | É o único modo que parte hoje: o modo CALIBRADO importa `abrir_fonte`, que não existe |

## 2. Contornos (sem editar o código do I4)

| Contorno | Motivo | Como desfazer |
|---|---|---|
| `dockerfile_inline` com as restrições do pip | O Dockerfile deles só declara o `ARG REQS`; a restrição não entra por build-arg | Usar o `dockerfile.python` deles quando o requirements fixar o pyarrow |
| `--socket /run/ods/p4_file_shm` | O `ao_vivo.py` confere o socket do `--p4-source` (padrão `imx519`) e abre o do `--source`; só `--source file` falha. Com o `--socket`, os dois são o mesmo | Quando a INV-2 unificar os argumentos |
| `--save-frames-dir ""` | Sem isso, o I4 grava PNGs de cada trecho em `capturas/`, que crescem no cartão SD | Montar um volume com limpeza, se a equipe quiser as imagens |

## 3. Subir e testar

Na placa, do worktree da `main`:

```bash
cd /opt/ods/p3-main && git fetch -q && git checkout --detach origin/main && git log -1 --oneline
df -h / | tail -1                     # a imagem (torch CPU + MediaPipe) ocupa uns 2–3 GB
cd builds/inf_i4
./inf_i4.sh                           # constrói (vários minutos na 1ª vez) e sobe o p4-sim e o i4
sudo fstrim -v /                      # depois da 1ª construção (CLAUDE.md §6)
./inf_i4.sh repos                     # suíte da INV-2 na imagem: prova a fixação do pyarrow
./inf_i4.sh testar                    # toca o INV2.mp4 e confere os sinais no Kafka da placa
./inf_i4.sh sinais                    # os sinais que o I4 fechou
```

### Resultado esperado

| Item | Esperado | O que confere |
|---|---|---|
| `repos` | Todos os testes passando (os `tests/test_s6_*.py` ficam fora: importam o pacote `s6`, que não existe no `i4`, e a falha de importação interromperia a suíte; rodam contra o `s6` no `../a6/a6.sh repos s6`), com `pyarrow 17.0.0` e `numpy 1.x` na linha de versões | Na Jetson em 24/11 eram 74/77: os 3 de parquet falhavam com o pyarrow novo |
| T-I4C | PASSOU | `i4` e `p4-sim` em `running`, sem reinício |
| T-P4S | PASSOU | O P4 simulado tocou o vídeo até o fim |
| T-I4V | PASSOU | O I4 fechou sinais (`[FIM sinal …]` no log) |
| T-I4 | PASSOU | `ods.i4.sign` com o `session_id` da sessão do teste no Kafka da placa |
| T-C1 | PASSOU | Contrato pelo `validate_message` da própria INV-2 (perfil EV-SINAL) |
| T-C2 | PASSOU ou AVISO | `ods.i4.facial_marker`; AVISO se não houver marcador (o NEUTRO não é publicado) |

**O texto dos sinais não é conferido.** A própria INV-2 diz que o modelo geral acerta "quase zero ao vivo". O relatório
lista os sinais e a confiança para avaliar com a equipe.

## 3.1 Com o P4 REAL da SIS-2 (`I4_FONTE=p4`, desde 04/12/2026; ainda não rodado na placa)

O simulado continua o padrão. Para o I4 ler o P4 nativo da SIS-2 (`/home/sys2/SIS-2/p4`, `p4_demo.sh` em modo
`kafka`):

```bash
cd /opt/ods/p3-main/builds/inf_i4
echo 'I4_FONTE=p4' >> inf_i4.local.env   # só nesta placa (fora do Git); para voltar, apague a linha
./inf_i4.sh subir                        # recria o i4: IPC da placa e o /tmp da placa só leitura em /p4host
./inf_i4.sh testar                       # liga o P4 real por I4_TESTE_P4_S (60 s), confere e o para no fim
./inf_i4.sh p4 iniciar [VIDEO]           # ou: deixa o P4 real tocando em laço (pede o sudo; roda como sys2)
./inf_i4.sh p4 status                    # PID, sessão, socket, fonte do i4
./inf_i4.sh p4 parar
```

**Como o P4 real difere do simulado** (comparado no código: P4 `3be61c2`, I4 `d003f95`):

| | P4 real | P4 simulado |
|---|---|---|
| O que o I4 recebe | `shmsink`, `P4R1`, BGR8, no ritmo do vídeo | igual (ponte `web_shm_publish.py` da INV-2) |
| Carimbo de tempo | `timestamp` nulo, só `received_at_monotonic_raw_ns` | `timestamp` e `timestamp_monotonic_raw_ns` (o I4 trata os dois) |
| Sessão | uma só; o vídeo **em laço** sem pausa | uma por toque, com 3 s de pretos no fim |
| Kafka | `ods.session.started` (uma vez) e `ods.p4.frame` (um por quadro) | nada |
| Socket | `/tmp/p4_file_shm` da placa, trava `/tmp/p4_demo_file.lock` (um P4 de arquivo por vez) | volume da build |
| Processo | nativo, `sudo -b -u sys2`, não volta depois de reiniciar a placa | container `unless-stopped` |

**Cuidados:**

- **O I4 não reconecta.** O `ao_vivo.py` abre o socket uma vez. Se o P4 cair ou for reiniciado, o I4 fica sem quadros
  até o container ser reiniciado. O `p4 iniciar` reinicia o `i4` depois que o socket aparece.
- **O sinal pode não fechar em laço.** O segmentador do I4 fecha um sinal por mão abaixada, por pessoa perdida
  (1,5 s) ou por duração (6 s). Com o simulado, o que fechou o sinal na placa foi a cauda de pretos. Em laço, o vídeo
  volta ao início sem pausa. O **T-I4V** do teste responde a isso.
- **Sinais sem parar:** em laço, o I4 publica o tempo todo, e o A6 chama a Qwen3 a cada frase fechada. Pare o P4
  quando não estiver usando.
- **Trava e socket:** se a SIS-2 (ou o `./inf_a4.sh p4`) estiver com um P4 de arquivo rodando, o `p4 iniciar`
  recusa. Socket velho de outra execução não é apagado (regra do `sys2`): o comando avisa.
- **Log:** `estado/p4-real.log` (fora do Git). O P4 imprime um evento a cada 30 quadros: cresce ~1 linha/s.

Resultado esperado do `./inf_i4.sh testar` com o P4 real:

| Item | Esperado | O que confere |
|---|---|---|
| T-I4C | PASSOU | `i4` de pé depois do reinício, sem queda |
| T-P4R | PASSOU | o P4 real tocou a janela inteira, com sessão |
| T-P4K | PASSOU | `ods.session.started` do P4 (producer `P4`, a sessão dele) no Kafka da placa; e quantos `ods.p4.frame` |
| T-I4V | **a descobrir** | o I4 fechou sinais com o vídeo em laço |
| T-I4, T-C1, T-C2 | como no simulado | sinais da sessão do P4 real e contrato |

## 4. Pendências da INV-2 (34d436c, 02/12; revistas no d003f95, 03/12)

- ~~`abrir_fonte` não existe~~ (resolvido no `fb0c0fc`: `camera_local.py`; o modo CALIBRADO só abre webcam/stream local e recusa arquivo).
- Perfil `jetson` do compose deles (`d003f95`): `--expr-model models/expression_model_v1.pt` relativo a `/app`, mas os modelos ficam em `/models`: o container cai na partida (esta build usa `--expr-rules`).
- Três testes do S6 (`tests/test_s6_*.py`) importam o pacote `s6`, que não existe no repositório `i4`.
- A calibração é de uma pessoa só (`lucas`).
- `pyarrow` e `mediapipe` sem versão fixa (esta build contorna o pyarrow).
- `--p4-source` × `--source` no `ao_vivo.py`.
- ~~Repo `s6` vazio~~ (resolvido em 03/12: `s6` `6cac9d6`, que a `builds/a6` sobe).
- Dizer qual modo vai na demonstração e com que fonte; o `INV2.mp4` da SIS-2 é o vídeo de teste.

## 5. Remover

```bash
./limpar.sh                 # containers (volumes mantidos)
./limpar.sh --imagens       # e a imagem ods-i4-p3:<I4_REF>; depois: sudo fstrim -v /
```

Não toca nos vídeos da SIS-2 nem no Kafka da turma.
