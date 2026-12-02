# Situação dos componentes da build `inf` (P3 · SIS-1)

**Atualizado em 28/11/2026,** com os testes rodados na Jetson nesse dia (I7 e I4 revistos nos repos em 01/12). Os commits foram conferidos
em 27/11 contra a ponta de todas as branches de cada repositório.

A build `inf` reúne todas as inferências da Jetson. Desde 27/11 ela roda sobre as builds das
aplicações da nuvem:

| Build | O que sobe |
|---|---|
| `inf_a4` | I1 + I2 |
| `inf_a1` | I8 |
| `inf_a2` | I6 |
| `inf_a8` | I7 |
| `inf_i5` | I5 contínuo (Whisper na GPU) + P5 simulado pelo P3 (01/12/2026; ainda não rodada na placa) |
| `inf` | I9 contínuo e I3 sob demanda |

O comando `./ods.sh trocar inf` sobe as seis (a `inf_i5` é opcional: sem as engines do Whisper, a troca
avisa e segue). O I4 está fora da build, por decisão do usuário.

## 0. Estado na placa em 28/11/2026 (Jetson, Kafka da nuvem)

| Build | Serviço | Estado | Teste de aceitação (28/11) | Evidência |
|---|---|---|---|---|
| `inf_a4` | I1 (orquestrador, GPU) + I2 | de pé, 0 reinícios | dentro da `inf`: T-I1, T-I1M e T-I2 PASSOU (150 detecções, 150 trilhas) | `validacao/inf/evidencias/aceite-inf-20261128-120314.txt` |
| `inf_a8` | I7 `9e24056` contínuo (GPU) | de pé, 0 reinícios, 933 voltas do `cam0.mp4` | **5/0/0** (9 placas, `-fp16`, 0,1 s, 9/9 no contrato) | `validacao/inf_a8/evidencias/aceite-inf_a8-20261128-120413.txt` |
| `inf_a2` | I6 contínuo (QR do A2, `cam0`) | de pé, 0 reinícios | **5/0/0**, 1ª vez na placa (QR aceito pelas regras do A2, válido até 27/12/2026) | `validacao/inf_a2/evidencias/aceite-inf_a2-20261128-120509.txt` |
| `inf_a1` | I8 contínuo (eventos de exemplo) | de pé, 0 reinícios | **3/0/0**, 1ª vez na placa (4/4 no validador do A1) | `validacao/inf_a1/evidencias/aceite-inf_a1-20261128-120553.txt` |
| `inf` | I9 `249ac83` contínuo; I3 sob demanda | I9 de pé há 15 h | **8/0/2** (os 2 AVISOS são o I4 e o I5, fora) | `validacao/inf/evidencias/aceite-inf-20261128-120314.txt` |

**Fora da placa:** o I4, por decisão do usuário; ele depende de uma fonte de vídeo que não seja webcam
(ver a tabela geral). O I5 voltou em 01/12 pela build `inf_i5` (escrita e simulada no notebook; falta
compilar as engines do Whisper na placa e rodar o teste).

**Recursos (28/11):** RAM disponível 2,5 GB; o I7 é o maior consumidor (516 MiB), seguido do I1
(344 MiB). **Disco: 4,8 GB livres (92%), perto do limite de 4 GB.** Imagens sem uso que podem sair:
`ods-i9:8ae3933…` e `ods-i7-gpu:1441bbb…`.

**Observado no Kafka da nuvem durante os testes:**
- `ods.i6.image_analysis` tem 1,2 milhão de mensagens (+233 em ~1 min): o I6 publica uma análise por
  quadro do vídeo em laço;
- `ods.p5.audio_chunk` tem 734 mensagens, de alguém fora do P3, sem novas durante o teste. Isso abre
  um caminho para o I5 (`P5_INPUT_MODE=kafka`), a confirmar com a VER-4 e a SIS-2;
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
| **I1** detecção (MOD-1) | `inf_a4`, orquestrador contínuo na GPU; atende por pedido (`ods.i1.command`) | develop `3b2a9cc` (sem mudança) | **sim** (Jetson 25/11, 27/11 e 28/11, Kafka da nuvem) | `I1/tests` + CMD da imagem (`validacao/i1/testar-i1-servico.sh`); aceite `inf_a4` (T-I1…) | 45/46 (Jetson 24/11). **Falha esperada:** `test_05` precisa do `ultralytics`, que a imagem da Jetson não leva (usa TensorRT). Aceite `inf_a4` 10/10 (25/11); T-I1/T-I1M da `inf` PASSOU (Jetson 28/11) | **Não impede subir.** Um modelo por vez **não é problema**: as aplicações são testadas uma de cada vez (usuário, 30/11). O que falta: (a) **o A5 e o A3 não mandam `START`** (só o A4 comanda o I1), e a pasta de vídeos que o orquestrador procura (`/home/sys2/SIS-2/videos`) **não tem vídeo do VER3 nem do VER6**. Um `START` sem `"source"` cai nas fixtures do pacote ou falha (`FileNotFoundError`); (b) o `INV1.mp4` tem 32 s: a sessão acaba, e os `HEARTBEAT` do A4 passam a ser ignorados; (c) `ods.i1.command` sem contrato na 6c/B1 | (a) Durante o teste do A5 ou do A3, o P3 pede o I1 com o vídeo dele: `./inf.sh i1 VER3` (ou `VER6`) manda `"source": "/videos-p3/VER3.mp4"` (`epi.mp4`). A longo prazo, a VER-3 e a VER-6 mandarem o próprio `START`, e a SIS-2 pôr os vídeos `VER3`/`VER6` na pasta dela; (b) o A4 reenviar `START` a cada 20 s (o orquestrador já renova o lease) ou o I1 tocar o vídeo em laço. Com o P4 `2b136d1` (MP4 em laço), `"source": "video"` daria fluxo contínuo, mas com `source_id` `file_INV1`; (c) B1 publicar o schema do comando |
| **I2** rastreio (INV-1) | `inf_a4`, contínuo | `5f4957c` (sem mudança) | **sim** (Jetson 25/11, 27/11, 28/11) | `I2/tests` (unittest) | 35/35 (Jetson 24/11); T-I2 PASSOU (Jetson 28/11) | Nenhuma | — |
| **I3** calibração (INV-1) | `inf`, **sob demanda** (artefato: publica uma vez por câmera e versão) | `0a7f944` (sem mudança) | **sim** (Jetson 27/11 e 28/11, T-I3) | `I3/tests` (unittest); T-I3 do aceite | 33/33 (Jetson 24/11); T-I3 PASSOU (27/11, 28/11) | **Não impede subir.** O A5 (`fe2b9a1`, 27/11) agora lê `ods.i3.calibration` por câmera. Ninguém publicou a calibração das câmeras do A5: as zonas dele vão em pixels | VER-3 enviar as correspondências (ou a imagem do piso) das câmeras do A5 com o `source_id` delas; o P3 roda o I3 com `--source-id`/`--versao` dessas câmeras |
| **I4** Libras (INV-2) | **fora** (comentado no compose) | `503f64b` → `d6a2185` (27/11: modelo final, `--min-confidence`, `ao_vivo_local.py`) → **`29ddb21`** (01/12: modo CALIBRADO por DTW, `pipeline/libre_se/`, `pipeline/live/ao_vivo_calibrado.py` e `calibrar_libre_se.py`; a equipe diz no código que o `model_versao_final.pt` acerta "quase zero ao vivo") | **fora**, e **não pronto** (conferido no repo em 01/12, sem rodar). O `503f64b` subiu na placa em 24/11; o `d6a2185` e o `29ddb21` não foram construídos | `tests/` (pytest) | 74/77 com o `503f64b` (Jetson 24/11). **Falha esperada:** os 3 testes de parquet falham, porque o `pyarrow` 26 exige numpy 2. O `requirements-i4.txt` não mudou no `d6a2185`, então a falha continua | (a) `pyarrow>=15` sem teto (com `numpy<2`) e `mediapipe>=0.10.14` sem versão fixa; (b) o A6 precisa de sinais contínuos, mas o ao vivo só recebe quadros de uma webcam pelo websocket (`webcam.py`). O `ao_vivo_local.py` só abre câmera por índice ou URL `http/rtsp`, não arquivo; (c) repo `s6` vazio (o S6 está em `i4/s6_synthesis`); (d) **`29ddb21` não parte:** `ao_vivo_calibrado.py` e `calibrar_libre_se.py` importam `abrir_fonte` de `pipeline.live.ao_vivo_local`, que não existe em nenhum commit (ImportError); (e) nenhuma calibração no repo (`pipeline/libre_se/calibracao/<usuario>/` não existe): o modo para com "Calibre primeiro". A calibração é interativa (webcam + teclado, 65 palavras × 5 por pessoa), feita no PC de cada um; (f) `requirements-i4.txt`, `dockerfile.python` e `docker-compose.yml` iguais aos do `d6a2185`: o compose da equipe ainda sobe o modo antigo | (a) INV-2: fixar `pyarrow==17.0.0` (como no S6) e a versão do `mediapipe`; (b) aceitar caminho de arquivo no `ao_vivo_local.py` (o `cv2.VideoCapture` já abre), ou o P3 manter o `i4-video` em laço como fonte; (c) mover o S6 para o repo `s6`; (d) INV-2: commitar a `abrir_fonte` no `ao_vivo_local.py`; (e) INV-2: commitar as calibrações e dizer qual modo vai na demonstração (calibrado ou modelo geral) e com que vídeo; depois disso o P3 monta um serviço contínuo do `ao_vivo_calibrado --publish` com vídeo em laço |
| **I5** fala (VER-4) | `inf_i5` (01/12/2026), contínuo, Whisper na GPU, **P5 simulado pelo P3**; **placa 02/12: 7/0/0**, texto com repetição | `d7b1379` → `aabe73b` (27/11) | **sim** (Jetson 02/12, `aabe73b`, nuvem): engines compiladas pelo P3 (`--pouca-memoria`), aceite 7/0/0, `-fp16`; transcrição entra em repetição até 448 tokens por causa da engine FP16 (em ONNX FP32 o mesmo código transcreve certo, notebook 02/12) | `tests/` (pytest, 34) | 30/34 (**notebook** 27/11, Python 3.10, sem torch, como a imagem da Jetson). **Falhas:** 2 testes de VAD (sem torch, o Silero não carrega e o VAD cai para energia: a imagem da Jetson roda **sem Silero**) e 2 de `captured_at`, que pedem `librosa`, ausente dos requirements | (a) **P5 sem serviço**: o I5 lê o áudio por memória compartilhada (`/dev/shm/jetson_audio_stream_raw`), e o repo `p5` só tem um script de gravação, sem memória compartilhada nem Kafka; (b) engines `whisper-small-encoder/decoder-1.0.0` não compiladas na placa; (c) VAD sem Silero na imagem; (d) `librosa` não declarado | (a) SIS-2: publicar o P5 como serviço (ou, até lá, o P3 sobe o I5 com `P5_INPUT_MODE=kafka` e o `mock_p5_producer.py` em laço); (b) SIS-1/P3: `examples/whisper_setup.py` do P2 na placa (~1 GB, FP16), com disco e RAM medidos antes; (c) VER-4: carregar o Silero ONNX pelo `onnxruntime`, já instalado, sem torch, ou falhar na partida em vez de cair para energia; (d) VER-4: pôr `librosa` no `requirements-dev.txt` |
| **I6** QR (VER-2) | `inf_a2`, contínuo (vídeo de QR do A2 em laço, `cam0`) | main `89143c9` (sem mudança; a `develop` é mais antiga) | **sim** (Jetson 28/11, `inf_a2`, Kafka da nuvem) | `DetectorQR/test_i6.py` (unittest, desde 25/11; o P3 passou a rodar como R-I6) | 18/18 (**notebook** 27/11); aceite `inf_a2` **5/0/0** (Jetson 28/11) | **Não impede subir** em modo teste. (a) Falta confirmar a chave AES que o A2 da nuvem usa; (b) no modo P4, o `leitor.py` da main procura o socket `/tmp/VER2`, mas o P4 cria `/tmp/p4_file_shm` (a `develop` tinha o certo); (c) `ods.i6.image_analysis` já tem 1,2 milhão de mensagens na nuvem (publica por quadro, +233/min em 28/11) | (a) VER-2 informar a chave (o P3 põe no `inf_a2.secrets.env`); (b) VER-2: voltar a `"video": "/tmp/p4_file_shm"` ou ler de variável; (c) VER-2: publicar análise só com código lido, ou com limite de taxa |
| **I7** placas (VER-5) | `inf_a8`, contínuo, detector na GPU (`cam0.mp4` em laço, `cam-entrada`) | **development `9e24056`** (26/11; antes main `1441bbb`). A `development` contém toda a main e acrescenta validação do contrato antes de publicar, `SALVAR_MOSAICOS` e leitura ao vivo | **sim** (Jetson 28/11, `9e24056`, nuvem; 933 voltas sem reinício) | Sem suíte no repo; aceite `inf_a8` (T-I7C, T-I7, T-I7G, T-I7T, T-C1) | Aceite `inf_a8` **5/0/0** com o `9e24056` (Jetson 28/11: 9 placas, `-fp16`, 9/9 no contrato); 5/0/0 com o `1441bbb` (27/11) | Nenhuma que impeça. O `VER5.mp4` da SIS-2 tem placas estrangeiras, e o I7 descarta todas (por isso o P3 usa o `cam0.mp4`); a câmera real do P4 não funciona | VER-5 (01/12): `development` mesclada na `main` (`7cd86d2`, só docs além do `9e24056`, conferido em 01/12: **não justifica refazer a imagem**; a troca fica para uma reconstrução planejada). O `source_id` `<CNPJ>/cam-entrada` (filtro por empresa no A8) é opcional e só muda o compose, sem reconstruir. Vídeo com placas brasileiras enviado à SIS-2 |
| **I8** peças (VER-1) | `inf_a1`, contínuo (4 eventos de exemplo a cada 60 s) | main `051851f` (sem mudança; `develop` `c182e21`) | **sim** (Jetson 28/11, `inf_a1`, Kafka da nuvem) | Suíte de contrato e do publicador (CMD da imagem); T-C1 da `inf_a1` com o validador do A1 | 139 passed (Jetson 24/11); aceite `inf_a1` **3/0/0**, 4/4 no validador do A1 (Jetson 28/11) | **Não impede subir**, mas **os eventos são SINTÉTICOS**: o repo não tem imagens nem manifesto do modelo (sprint 3). O A1 consome `ods.industria.defeito_classificado` (na 6c: `ods.i8.piece_analysis`) | VER-1: publicar o modelo treinado e um replay com imagens reais (o `replay.py` já faz a inferência pelo P2), e alinhar o tópico com a 6c/B1 |
| **I9** EPI (VER-3) | `inf`, contínuo | `8ae3933` → **`249ac83`** (27/11: Dockerfile da equipe, lotes, B3 externo) | **sim** (Jetson 28/11, `249ac83`, de pé há 15 h) | `I9/tests` (unittest) | 138/138 (**notebook** 27/11, `249ac83`); T-I9 PASSOU, 300 mensagens (Jetson 28/11) | **Não impede subir.** Só publica quando o I1 roda VER3 ou VER6. Hoje só o P3 pede essas equipes (veja o I1, item a) | No teste do A5, o P3 pede o I1 VER3 (`./inf.sh i1 VER3`); depois, a VER-3 mandar o `START` |

### Dependências de P e de B na placa

| Componente | Quem usa | Situação | Impede subir? |
|---|---|---|---|
| **P2** runtime (SIS-1) | I1 e I7 (biblioteca dentro da imagem, 0.2.0a1 [trt]); I5 (0.2.0a3) | Release 0.2.0a3 já tem Whisper. As imagens do I1 e do I7 seguem na 0.2.0a1, que funciona | Não (o I5 depende das engines do Whisper) |
| **B5** artefatos (MOD-1) | I1 e I7 (pacotes `app-*` da develop do I1; engines compiladas na placa pela `inf_a4`) | Engines prontas em `/var/lib/ods/engines` | Não |
| **P4** vídeo (SIS-2) | Opcional para I1, I6 e I7 (todas leem arquivo nas builds do P3) | `2b136d1` (27/11) toca MP4 em laço. Pendências: `timestamp` nulo no modo arquivo, socket fixo `/tmp/p4_file_shm`, `source_id` fixo `file_<arquivo>` | Não |
| **P5** áudio (SIS-2) | I5 (memória compartilhada ou `ods.p5.audio_chunk`) | Repo só com script de gravação | **Sim, para o I5** |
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
| I4 | fora | fora | O A6 precisa dele **contínuo**. Quando voltar, sobe como serviço contínuo, com uma fonte em laço |
| I5 | fora | **contínuo** (`inf_i5`, 01/12) | O A7 espera transcrições a qualquer momento. A fonte é o P5 simulado, que só toca áudio quando pedido (`./inf_i5.sh falar`), para não mandar pedidos falsos ao A7 |

## 3. O que falta

Na placa (P3, com o usuário):
1. **Disco:** remover as imagens sem uso `ods-i9:8ae3933…` e `ods-i7-gpu:1441bbb…`, e os volumes
   antigos `ods-inf_i7-*`, para sair do limite de 4,8 GB.
2. Rodar as suítes das equipes nas imagens novas: `validacao/inf/testar-inf-repos.sh` (I9 `249ac83` e
   R-I6 ainda não rodados na placa).
3. `ods.i6.image_analysis` cresce sem parar. Se a VER-2 não limitar, parar o `i6` da `inf_a2` quando o
   A2 não estiver em teste.

Com as equipes (recados ainda não enviados): VER-3 e VER-6 (mandar o `START` ao I1, quando quiserem
dispensar o P3), SIS-2 (vídeos VER3/VER6 na pasta lida pelo I1), VER-3 (calibração das câmeras do A5), VER-2 (chave do A2 na nuvem, socket `/tmp/VER2`, taxa do
`image_analysis`), VER-4 e SIS-2 (P5; quem publica o `ods.p5.audio_chunk`), INV-2 (`pyarrow`,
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
| **A2** Acesso (VER-2) | `main` `72cedda` (a `develop` está 2 commits atrás) | `ods.i6.code_read` (`cam0`, QR cifrado no formato do A2) | `inf_a2` | **Pronta.** I6 de pé, 5/0/0 no Kafka da nuvem (28/11), QR aceito pelas regras do A2 com a chave de teste (`"a"` × 32, padrão do A2) | Confirmar com a VER-2 se a nuvem mudou a `A2_AES_KEY`. A decisão da catraca só aparece no log do A2 da nuvem |
| **A1** Indústria (VER-1) | `main` `5e0f07e` (a build fixa `5d17305`, com o mesmo contrato) | `ods.industria.defeito_classificado` 2.0 | `inf_a1` | **Pronta, com dados SINTÉTICOS.** I8 de pé, 3/0/0 no Kafka da nuvem (28/11), 4/4 no validador do A1 | O I8 não tem modelo treinado: o A1 recebe sempre os mesmos 4 eventos. Sem P7 |
| **A5** EPI (VER-3) | `main` `fe2b9a1` | Nada direto da Jetson além do `ods.i3.calibration`: lê `ods.s3.alert` e `ods.s2.*`, que dependem de I1 VER3 → I9 → S2 | `inf` (I9) e `inf_a4` (I1) | **Parte da placa pronta, com o P3 pedindo o I1.** I1 VER3 → I9 validado na placa (T-I1 e T-I9, 28/11: 150 detecções, 300 conformidades). O A5 não manda `START`: no teste dele, o P3 roda `./inf.sh i1 VER3 <quadros>`. **Falta a calibração** das câmeras do A5 (sem ela, as zonas ficam em pixels). O resto (S2, S3) é da nuvem | VER-3: enviar as correspondências das câmeras (`source_id` delas) para o P3 rodar o I3. Combinar o horário do teste para o P3 disparar o I1 |
| **A3** Monitoramento (VER-6) | `dev` (4 commits fora da main; a main tem 1 fora da `dev`) | `ods.s1.zone_occupancy`, `ods.s2.*`, `ods.s3.*`, que dependem de I1 VER6 → I2 → S1 | `inf_a4` (I1 + I2) | **Parte da placa pronta, com o P3 pedindo o I1.** I1 + I2 de pé; o A3 não manda `START`: no teste dele, o P3 roda `./inf.sh i1 VER6 <quadros>` (mesmo modelo `app-epi`, classe pessoa, e mesmo `epi.mp4`). Não rodado com VER6 na placa. O S1, o S2 e o S3 são da nuvem | Rodar `./inf.sh i1 VER6` uma vez na placa. Combinar o horário do teste |
| **A6** Libras (APL-2/INV-2) | `main` `5ad584c` | `ods.i4.sign`, `ods.i4.keypoints`, `ods.i4.facial_marker` | nenhuma (I4 fora) | **Não pronta.** I4 fora da build, por decisão do usuário; ao vivo só com webcam | Ver o I4 na tabela geral |
| **A7** Restaurante (VER-4) | `main` `cdaf316` (27/11: consome `ods.i5.transcript`) | `ods.i5.transcript` | `inf_i5` (01/12, não rodada na placa) | **Pronta na parte da placa, com ressalva:** I5 de pé na GPU, 7/0/0 no Kafka da nuvem (02/12); o texto entra em repetição por causa da engine FP16 (a corrigir pelo P3/SIS-1: camadas de normalização em FP32); P5 real sem serviço (áudio só pelo `./inf_i5.sh falar`) | Ver o I5 na tabela geral |

**Resumo (28/11):**
- **Prontas, com a parte da placa validada no Kafka da nuvem:** A8, A4, A2 e A1 (A1 com eventos
  sintéticos).
- **Prontas na parte da placa, com o P3 disparando o I1 no teste:** A5 e A3. O A5 ainda depende da
  calibração das câmeras dele; o A3 ainda não teve o VER6 rodado na placa.
- **Não prontas:** A6 e A7 (I4/I5 fora e P5 inexistente).

Como os testes são feitos uma aplicação de cada vez, o I1 atender uma equipe por vez não é bloqueio.
Só o `./ods.sh trocar` para uma aplicação derruba a `inf_a4`: no arranjo da nuvem, use sempre
`./ods.sh trocar inf`, que mantém todas as builds de pé.
