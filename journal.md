# Journal — P3 (SIS-1) · builds ODS 2026/2

Estado do P3, pedidos, pendências, tarefas recentes, mensagens às equipes e resultados. **Atualizado a
cada pedido** (o mais novo em cima em cada seção).

- **Este arquivo:** o retrato do projeto, para quem chega agora.
- **`CLAUDE.md`:** regras e contexto técnico (Jetson, Kafka, lições, pendências por equipe na §8).
- **`temp/PROGRESSO.md`:** o diário detalhado, passo a passo (o antigo está em `temp/PROGRESSO-arquivo-*.md`).

Última atualização: **09/12/2026**.

---

## 1. Estado atual

### Arranjo (desde 23/11/2026)

- As aplicações rodam na nuvem; a Jetson roda as inferências (os I's).
- Kafka da nuvem: `34.66.235.91:9093`. O container `kafka` da placa (de outro grupo) tem de continuar
  de pé, mesmo sem as builds o usarem.
- O A4, o S1 e o I3 de registro do A4 rodam na nuvem; a placa entrega ao A4 o I1, o I2 e o I3 pela
  build `inf_a4`.
- Placa: `jetson_clocks` aplicado em 26/11 (CPU 1,728 GHz, GPU 1020 MHz, ventoinha no máximo; modo 25W;
  **não persiste** depois de reiniciar). Disco: ~4 GB livres (no limite).

### Builds

| Build | O que sobe | Kafka | Estado | Última validação na placa |
|---|---|---|---|---|
| `inf_a4` (era `inf_restrita`) | I1 próprio (GPU; `feat/cpu-gpu-prefetch` **`0aa2c55` desde 03/12** (`app-industry` 1.1.0; **10/0/0 na placa em 03/12 22:46**) + I2; I3 sob demanda | nuvem | De pé | 25/11: `testar` PASSOU 10/0/0 (nuvem). 27/11: `./inf_a4.sh p4` (P4 da SIS-2 → I1): 150 detecções e 150 trilhas, relatório `.txt` não conferido |
| `i1` (permanente) | orquestrador do I1 | nuvem | **Fica parado** (decisão de 27/11: a `inf` usa o I1 da `inf_a4`) | 24/11: `testar` PASSOU 16, AVISO 1 |
| `inf_a1` | **Desde 03/12 (sem rodar na placa): I8 real** (`02f41dc`, `i8-serve`, modelo `sprint4-001` em CPU) → `ods.i8.piece_analysis` 1.0; analisa as caixas do I1 VER1 (`inf_a4`) no vídeo do I8 (`VER1-i8.mp4`); só publica quando o I1 é pedido (`./inf_a1.sh i1` / `testar`). Eventos sintéticos removidos | nuvem | Na placa ainda a versão antiga (sintéticos) | 28/11: `testar` 3/0/0 (versão antiga). **Nova: falta construir e testar** |
| `inf_a2` | I6 **contínuo**: **câmera do P4 (`imx519`) desde 04/12** (antes vídeo de QR do P3, `cam0`; volta com `I6_SOURCE_MODE=direto`) | nuvem | **De pé na placa** | **28/11: `testar` PASSOU 5/0/0** |
| `inf_a8` | I7 **contínuo** (`main` `d7e39ed` desde 08/12, com envio de mosaicos ao A8 e `source_id` `12312312312312/cam-entrada`; antes `development` `9e24056`; cam0.mp4 em laço, no ritmo do vídeo) para o A8 da nuvem; I1 VER5 sob demanda pela `inf_a4` | nuvem | **De pé na placa** (I7 `9e24056`) | **28/11: `testar` PASSOU 5/0/0** (27/11: 5/0/0 com o `1441bbb`) |
| `inf_i5` (01/12; placa 02/12: 7/0/0) | I5 **contínuo** (`aabe73b`, Whisper-small FP16 no TensorRT) + **P5 simulado pelo P3** (silêncio contínuo; toca áudio com `./inf_i5.sh falar`) para o A7 da nuvem; base opcional da `inf` | nuvem | **Escrita, nunca rodada.** Falta compilar as engines (`./inf_i5.sh engines`, pede 8 GB livres) | — (simulação no notebook com o código real do I5: 2 áudios → 2 transcrições, contrato 2/2) |
| `inf` | **Desde 27/11 (tarde) sobre as builds da nuvem**: I1/I2 da `inf_a4`, I8 da `inf_a1`, I6 da `inf_a2`, I7 da `inf_a8`; aqui só o I9 contínuo (`249ac83`, Dockerfile da equipe) e o I3 sob demanda; **I4 e I5 fora** | nuvem | **Parada:** container do I9 removido em 04/12 (o I9 roda na nuvem); imagem `249ac83` mantida | **28/11 (nuvem): `testar` PASSOU 8/0/2** |
| `a8_min` (01/12) | Só o A8 `main` `c2fe14c` (MySQL, backend, frontend), sobre o I7 da `inf_a8`; grupo `A8-acesso-jetson`; para a demonstração de sexta. Desenho confirmado pela VER-5 (e-mail de 01/12, noite) | nuvem | **Não está de pé:** removida em 03/12 (pasta fora do Git, imagens apagadas da placa); o I7 da `inf_a8` atende só o A8 da nuvem | 01/12: `testar` PASSOU 9, FALHOU 1 (T-A3 só por tempo do Expo; correção `esperar_http` não rodada) |
| `a8` | A8 + cadeia P4 → I1 → I2 → S1 → S4/S5 + I7 | placa | Referência | 14/11: PASSOU 11, FALHOU 2 (esperados). Imagens guardadas no PC em 25/11 |
| `a5` | A5 + P4 → I1 (EPI) → I9/I2 → S1, S3, S4 | placa | Validada com falhas conhecidas | 18/11: PASSOU 9, FALHOU 2, BLOQUEADO 1, AVISO 1 |
| `a2` | A2 + I6 + S4 | placa | Preparada em 17/11, **alterações sem commit**, nunca rodada | — |
| `a1`, `a3`, `a6`, `a7` | (13/11) | placa | Escritas, nunca rodadas | — |
| `a4` | (13/11) | placa | **Superada**: o A4 roda na nuvem e usa a `inf_a4` | — |

---

## 2. Pedidos do usuário (mais recentes primeiro)

- **09/12 — A6 `184228b` (não rodado na placa).** O Dockerfile da APL-2 instala o Blender e o A6 gera o `.glb` de
  cada trajetória (thread, até 120 s; a tela troca depois). Contorno no compose: `ybot.fbx` do clone montado (o
  `.dockerignore` da APL-2 o tira da imagem; sem ele o Blender falha). Testes aceitam o JSON em
  `entry/_processados/`; T-A6M relê a tela depois do `.glb`; T-A6G novo. Esperado 16/0/1 (ou 13/0/4). Risco: disco
  (imagem do A6 bem maior). Recado à APL-2: tirar `avatar/*.fbx` do `.dockerignore` (ou passar `--model ybot.glb`).
- **09/12 — Cadeia do A6 nos últimos commits do GitHub (não rodado na placa).** A6 `9b6f0fa` já era a `main`.
  S6 `1f71c26` → **`330d69b`**: léxico `calibragem/` (94 sinais; `S6_LEXICON_DIR=calibragem` no compose; imagem
  nova); cobre 92 das 94 glosas do A6 (`E-MAIL`/`e_mail` e `OSCELAR`/`oscilar` por grafia: recado). I4 `4252c0a`
  → **`b8b1ba0`**: calibrado com expressões faciais (`I4_CAL_EXPR`, padrão `modelo`), volta a publicar
  `ods.i4.facial_marker`; detector de rosto baixado na construção; base `py311-1` vale. `verificar_s6.py` lê o
  léxico novo (corrigida a leitura dos nomes sem hífen). Notebook: `bash -n`, YAML, `pyflakes`, léxico real.
- **09/12 — Cadeia do A6 só no Kafka da placa (nunca o da nuvem).** Análise: compose, `.env` e scripts já
  usavam `172.18.4.56:9093`; os riscos eram o `.local.env` (o exemplo da `inf_i4` oferecia a nuvem) e os padrões
  das equipes, que caem na nuvem quando falta a variável (`ods_bus` do I4/S6: `DEFAULT_BOOTSTRAP` 34.66…; `ENV` do
  Dockerfile do A6). Feito: `a6.sh` e `inf_i4.sh` recusam qualquer comando com `KAFKA_BROKER` fora do
  `JETSON_IP` (testado com um `.local.env` apontando para a nuvem); `ODS_KAFKA_BOOTSTRAP` explícito nos
  `docker run` de testes/verificadores (antes, sem a variável, iriam para a nuvem se tocassem o Kafka); opção da
  nuvem tirada do `inf_i4.local.env.exemplo`, comentários e guia. Só notebook (`bash -n` + docker falso). Na
  placa: conferir que não há `KAFKA_BROKER` no `a6.local.env`/`inf_i4.local.env` do `/opt/ods/p3-main`.
- **08/12 — Cadeia do A6 nos commits novos + subida mais rápida (não rodado na placa).** A6 `9b6f0fa` (assina
  `ods.s6.synthesis.trajectory`, grava `traj_<id>.json`, tela sem o S6 simulado com `--no-mock`; léxico de 94
  sinais), S6 `1f71c26` (só parquets fora da imagem: tag reaproveitada, sem build), I4 `4252c0a` no **modo
  calibrado** da INV-2 (`ao_vivo_calibrado_shm`, `hugo,lucas,giulia`, cache versionado; só publica sinal
  reconhecido, sem `facial_marker`; `I4_MODO=geral` volta ao de antes). Testes: T-A6T/T-A6M esperam PASSOU; T-I4/T-A6I
  em AVISO se o DTW não reconhecer a pessoa do `INV2.mp4`. Rapidez: imagem do I4 em base + código (`ods-i4-base`),
  `reaproveitar_imagem` e gancho `antes_de_construir` na `lib.sh`, `preparar-codigo.sh` sem `fsck` quando já está no
  commit, `kafka-topicos` com uma listagem só. Esperado no `./a6.sh testar`: 15/0/1 (ou 12/0/4).
- **04/12 — `inf_a2` com o I6 `442b3cd`** (último da `main`, 12:12: só QR/CODE128/EAN13; Dockerfile igual, base vale).
- **04/12 — Build do I6 lenta: imagem em base + commit (não rodado na placa).** Análise: o pip só baixa wheels
  (arm64/cp311 para os quatro pacotes, ~65 MB); o peso é o `apt` do GStreamer `plugins-bad` no cartão SD, refeito a
  cada commit porque o `builder prune -af` apaga o cache. O `--system-site-packages` **fica** (o `gi` do modo câmera
  vem do apt). Agora `ods-i6-base:bookworm-1` (uma vez, pip com `opencv-contrib-python-headless<5`) + `ods-i6:<ref>`
  (só o `leitor.py`). Falta fixar as versões com o `pip freeze` da imagem que funcionou.
- **04/12 — `inf_a2` com o I6 `bf7bb9a` (último da `main`; não rodado na placa).** Corrige a conversão RG10 da
  câmera do P4 (`>> 2` → `>> 8`, como o `p4_ler.sh`) e traz `I6_SHOW_VIDEO` (desligado no compose). Dockerfile igual;
  imagem nova `ods-i6:bf7bb9a` construída pelo `./inf_a2.sh`. A `develop` só muda o "Analisador de imagem", fora.
- **04/12 — Como subir os containers depois que a Jetson desliga (só resposta, nada alterado).** Ordem: conferir/ligar o Docker (`systemctl is-enabled docker containerd`; `sudo systemctl start containerd docker`), conferir o container `kafka` (restart: no; é de outro grupo: avisar o dono), `jetson_clocks` se usado, e `./<build>.sh` (subir) de cada build em uso a partir de `/opt/ods/p3-main/builds`: `inf_a4`, `inf_a8`, `inf_a1`, `inf_a2` (a câmera precisa do P4 nativo da SIS-2) e `a6` (sobe a `inf_i4`); depois `status`/`testar`.
- **04/12 — I6 da `inf_a2` passa a ler a câmera do P4 (não rodado na placa).** `I6_SOURCE_MODE=camera`
  (`imx519`, socket `/tmp/p4_imx519_shm`, `ipc: host`, `/tmp` só leitura); mesma imagem, só recria o container.
  O vídeo de QR fica como `I6_SOURCE_MODE=direto` (por `inf_a2.local.env`). `inf_a2.sh`: QR só no modo direto,
  T-P4S (socket), teste filtra pelo `source_id` da câmera, T-I6Q vira AVISO com QR qualquer. O A2 ficou intocado:
  ele só liga `cam0` à catraca, então com a câmera o A2 da nuvem não abre a catraca. Validado só no notebook
  (`bash -n`, YAML e interpolação, funções de fonte).
- **04/12 13:18 — Trajetória do S6 no A6 confirmada na placa.** O A6 `534db9c` copiou a do S6 real
  ("Trajetoria copiada de /data/trajectories/a0ff578721ed.json"); `./a6.sh trajetoria`: IGUAL. A tela segue com a do
  S6 simulado (`traj_673b404049.json`): defeito da APL-2. O `/opt/ods/p3-main` tinha sido trocado para a branch `main`
  local em `9f409db` (01/12, 43 commits atrás); voltou para `--detach origin/main` (`a5aab55`).
- **04/12 — S6 `d06db83`: trajetória pelo Kafka.** Pedido: "Atualize a build de s6. S6 recebeu uma atualização.
  Logo a6 também receberá." O S6 novo não grava arquivo: publica a trajetória como evento em
  `ods.s6.synthesis.trajectory` (EV-SERVICO) e a resposta traz `trajectory_id` (sem `trajectory_ref`, sem
  `--trajectory-dir`). Feito: `S6_REF` `d06db83`; saíram o volume `s6-trajetorias` e o `S6_TRAJECTORY_DIR`; o
  `kafka-topicos` cria o tópico novo com `max.message.bytes` 5 MB (só o tópico); `validar_s6.py` confere o evento
  (T-S6J novo); T-A6R pelo histórico do A6; T-A6T vira AVISO enquanto o A6 `534db9c` não assinar o tópico (hoje ele
  não recebe a trajetória real); `./a6.sh trajetoria [ID]` lê do Kafka e faz `docker cp` para o A6. Esperado
  13/0/3. Validado só no notebook (`bash -n`, `shellcheck`, YAML, validador e leitura do evento com o `ods_bus` real
  do S6). Na placa: `docker volume rm ods-a6_s6-trajetorias` depois de subir.
- **04/12 — "O arquivo da trajetória não está sendo lido adequadamente" (análise, sem mudanças).** Causa no
  código do A6 `534db9c`: a tela (`translate_pt_to_libras`, `servidor_a6.py` 197–211) monta a resposta com o S6
  **simulado** (`mock_service.handle_s6_synthesis_command`), que grava uma trajetória falsa `traj_*.json` em
  `/app/avatar/entry/`, e lê os quadros **desse** arquivo, na hora, antes de o S6 real responder. A trajetória real
  (`<hex12>.json`) chega depois pelo Kafka e é copiada para a mesma pasta pelo `buscar_trajetoria` (conferido
  rodando a função do A6 com uma pasta no papel do volume: copia certo), mas nada da tela a lê; só o Blender a
  usaria (gera o `.glb`), e ele não está na imagem (`.dockerignore` tira `envs/`/`.venv/`). Sem contorno sem editar
  o código: recado à APL-2 (esperar o `ods.s6.synthesis.reply` pelo `correlation_id`, ler os quadros do arquivo real
  e só cair no simulado depois de um prazo).
- **04/12 — A6 `534db9c` e nomes dos containers.** O A6 novo copia a trajetória do S6 a cada resposta
  (pasta `S6_TRAJECTORY_DIR` → HTTP → `docker cp S6_CONTAINER:…`; se nada der certo, gera uma **simulada** no lugar).
  O `.env` da APL-2 traz `A6_CONTAINER`/`S6_CONTAINER` com o nome da imagem. Feito: `A6_REF` `534db9c`; containers
  com nome fixo `ods-a6`/`ods-s6` (`container_name`, variáveis no `a6.env`); volume `s6-trajetorias` também no A6 (só
  leitura) com `S6_TRAJECTORY_DIR`, porque o `docker cp` de dentro do A6 não roda (sem cliente docker; o socket não
  é montado de propósito); `./a6.sh trajetoria` faz a cópia em dois passos pela placa; T-A6T no teste. Só notebook.
- **04/12 — P4 real como opção na `inf_i4`/`a6` e vídeo da tela do A6.** Pedido: preparar o teste com o P4 real
  da placa, mantendo o simulado, e copiar o `INV2.mp4` para dentro do container do A6. Feito (só notebook: `bash -n`,
  `shellcheck` sem avisos novos, YAML, laços do compose em `sh`, parsers com eventos do código do P4 e respostas no
  formato do A6): `I4_FONTE=sim|p4` na `inf_i4` (padrão `sim`); com `p4`, o i4 usa o IPC e o `/tmp` da placa (só
  leitura) e `./inf_i4.sh p4 iniciar|parar|status` roda o `p4_demo.sh kafka` da SIS-2 (`sudo -b -u sys2`) com o
  vídeo em laço e reinicia o i4 (o I4 não reconecta); `./inf_i4.sh testar` e `./a6.sh testar` ganharam o modo P4
  real (T-P4R, T-P4K; T-A6V, T-A6P). No A6, o one-shot `a6-videos` copia `A6_VIDEOS` da pasta da SIS-2 para o
  volume `a6-videos` (`/videos`, só leitura), `A6_VIDEO_PATH=/videos/INV2.mp4`, `./a6.sh video`. Achados: o
  `.dockerignore` da APL-2 tira os `.mp4` da imagem (a tela ficava sem vídeo); o T-QW procurava a linha antiga da
  Qwen3 (corrigido). Falta rodar na placa.
- **04/12 — Simulado × P4 real (análise, sem mudanças).** Para o I4, iguais (shmsink, `P4R1`, BGR8, ritmo do
  vídeo); diferem na sessão (o real toca em laço numa sessão só, sem a cauda de pretos), no Kafka (o real publica
  `ods.session.started` e `ods.p4.frame`), no socket (`/tmp` da placa, uma instância) e na operação (nativo, `sys2`).
- **04/12 — A6 no último commit nas builds da placa.** Só a `a6` usa o repositório `a6`: `A6_REF`
  `f9bd2d8` → **`bc08735`** (`main`, 03/12 18:47, "update"). Mudanças do A6: a frase da Qwen3 sai numa
  thread quando a frase fecha (3,5 s sem sinal), não mais antes de registrar cada sinal; assina
  `ods.session.started` (vídeo da tela sincronizado; o P3 cria o tópico no `kafka-topicos`); mesmo
  Dockerfile e mesmos argumentos; a tela continua com o S6 simulado e `kafka_connected` sem prova. Validado
  só no notebook (diff, YAML, `bash -n`). Na placa: `./a6.sh` (reconstrói só `ods-a6`) e `./a6.sh testar`.

- **03/12 (noite) — Outros I's têm o defeito do socket do P4 da `inf_a4`?** Análise (sem mudanças):
  `builds/i1` (I1 permanente) tem **o mesmo defeito** (`I1_P4_DIR=/var/lib/ods/p4-shm`, onde nada cria
  socket). I7 (`inf_a8`), I8 (`inf_a1`) e I6 (`inf_a2`) leem o P4 pelo mesmo `shmsrc` em
  `/tmp/p4_file_shm`, mas as builds rodam de vídeo/arquivo, sem `ipc: host` nem `/tmp`: latente, só ao
  passar para o P4 nativo (o I6 ainda procura `/tmp/VER2`). I4 (`inf_i4`/`a6`, P4 simulado no mesmo
  compose), I5 (P5 em `/dev/shm`, sem socket), I2/I3/I9 (não leem quadros) e as apps `a3/a4/a5/a8`
  (P4 próprio) não são afetados.

| Data | Pedido | Resultado |
|---|---|---|
| 04/12 | Quais A's o que está de pé atende; atualizar o `situacao_componentes.md`; guia rápido em cada build em uso | **A4, A8, A2 e A6** atendidos sem o P3 (o A6 inteiro na placa, no Kafka da placa); **A1, A5 e A3** só quando alguém pede uma sessão ao I1 (as aplicações não mandam `START`; o I9 saiu da placa e roda na nuvem); **A7 não** (`inf_i5` parada; texto com repetição). `situacao_componentes.md`: §0 novo (estado de 04/12; o de 02/12 virou histórico), testes de 03/12 no §0.1, linhas do I4, I8, I9, A1 e A6, §6 refeito. **`GUIA-RAPIDO.md`** novo em `inf_a4`, `inf_a1`, `inf_a8`, `inf_a2`, `inf_i4` e `a6`: está tudo bem?, disparar, onde verificar, testar, problemas comuns. Para A5/A3 o disparo é `./inf_a4.sh i1 VER3`/`VER6` (a pasta da SIS-2 já tem os vídeos) |
| 04/12 | Trouxe o `./inf_a1.sh testar` (I8 real) e a remoção da `ods-i8-publisher`; dá para subir a `a8_min` com o disco que sobrou? | **`inf_a1` PASSOU 7/0/0** (Kafka da nuvem; `validacao/inf_a1/evidencias/aceite-inf_a1-20261203-233536.txt`): I1 VER1 com o `app-industry` 1.1.0 achou 467 `peca` em 240 quadros (69 quadros/s); I8 publicou 467 eventos, 467/467 válidos no validador do A1; CONFORMING 224, NON_CONFORMING 225 (`FURADO_AMASSADO`), UNCERTAIN 18. **Latência alta:** o I8 leva 116 ms por peça na CPU (benchmark, p50) e faz 3,5 eventos/s, enquanto o I1 entrega 467 detecções em 3,5 s: a fila leva a p50 de 65 s e máximo de 129 s entre o I1 e o I8. Disco depois: 4,1 GB livres. **`a8_min`:** não cabe sem liberar mais (ver resposta) |
| 04/12 | Trouxe a 1ª construção da `inf_a1` (I8 real) na placa | **Build falhou** no `Dockerfile.servico` da VER-1: o pip 23.0.1 do venv do Debian bookworm descarta o `typing_extensions` 4.16.0 do índice do PyTorch ("inconsistent Name": `typing-extensions` × `typing_extensions`), tenta o código-fonte e não acha o `flit_core` lá. Nada mudou na placa (o `i8` antigo segue de pé). Reproduzido no notebook com o pip 23.0.1; com o pip 26.3 baixa normal, e a resolução para aarch64/Python 3.11 dá `torch 2.15.0+cpu` e `torchvision 0.29.2+cpu`. **Contorno no compose:** a receita da VER-1 copiada (`dockerfile_inline`, conferida linha a linha) com uma linha a mais, `pip==26.3`. Recado à VER-1 na pendência. Na placa: `./inf_a1.sh` de novo |
| 04/12 | Conferir as mudanças sem commit, commitar as concluídas e dar o procedimento na Jetson | Três grupos, todos concluídos no repositório (só notebook): **`inf_a1`** (I8 real `02f41dc`, 03/12) com os ajustes da `inf` (T-I8 pede a sessão VER1) e do `testar-inf-repos.sh` (R-I8 com `tests/` do I8); **`a2`** (preparada em 17/11 na `main` `19ead4e`, Dockerfile do web-app da VER-2, banco em volume; nunca rodada na placa, ficou sem commit quando o foco passou ao A5); a análise "Outros I's têm o defeito do socket do P4" (de outra sessão, sem mudanças em build). `bash -n` e YAML conferidos de novo. Ficaram fora: `temp/` e o clone `s6.git/` |
| 04/12 | Limpeza de disco e 2ª subida da `inf_a4` com o I1 `0aa2c55` | **PASSOU 10/0/0** (Kafka da nuvem; `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-224515.txt`): 150/150 detecções e trilhas no contrato, `-fp16`, 0 reinícios; 1ª sessão do container 150 quadros em 5,8 s com a carga da engine (era 10,2 s no `768881c`). Engine `app-industry-1.1.0` compilada; `i1` recriado. Removidas as imagens `ods-i1-gpu:3b2a9cc`, `ods-i2:5283d60`, `ods-i3:ac28d374`, `ods-i6:86ae5d7`, `ods-i1-gpu:768881c` e a engine `app-industry-1.0.0`; `fstrim` 2 GiB: **6,2 GB livres** (era 2,6). Falta: `./inf_a4.sh status` confirmar o `/tmp` da placa no `i1`, e `./inf_a4.sh p4` com o P4 tocando |
| 04/12 | Trouxe a subida da `inf_a4` com o I1 `0aa2c55` | **Parou no disco:** imagem `ods-i1-gpu:0aa2c55` construída, mas só 2,6 GB livres (mínimo 4): o `i1` não foi recriado (segue o `768881c`, com o `/tmp` antigo, como o `status` avisou) e a engine `app-industry-1.1.0` não foi compilada. `builder prune` 0 B, `fstrim` 544 MiB. **Medida do prefetch** (sessões longas no `768881c`): 78–84 quadros/s (VER3 1536 quadros 80–81 fps, VER6 3325 quadros 83,7 fps; infer 9,2 ms), contra ~25 do `3b2a9cc` em 14/11. Próximo: liberar disco (lista de imagens pedida ao usuário) |
| 03/12 | Recado de um grupo: o I1 da `inf_a4` (`ods-inf_a4-i1-1`) publica 0 quadros do P4 porque monta `/var/lib/ods/p4-shm:/tmp`, e o socket `/tmp/p4_file_shm` do P4 nativo fica invisível; pedem `I1_P4_DIR=/tmp`, recriar o container e conferir a permissão do socket | **Feito no repositório, falta a placa.** O diagnóstico confere: o I1 lê o P4 pelo `shmsrc` do GStreamer (socket no `/tmp` + segmento em `/dev/shm`, que já vinha pelo `ipc: host`), e o `/tmp` dele era a pasta `/var/lib/ods/p4-shm`; o `/tmp` da placa só entrava pelo contorno do `./inf_a4.sh p4`. Agora `I1_P4_DIR=/tmp` é o padrão do `inf_a4.env`, montado **só leitura** (o container é root; assim não apaga nem cria nada no `/tmp` da placa, regra do sys2). `connect()` num socket atrás de montagem `ro` funciona (provado no notebook com `unshare`: recebe do servidor, escrita recusada). Permissão: o I1 roda como root (sem `USER` no `Dockerfile.jetson`, sem `user:` no compose), então o dono/modo do socket não o barra. `./inf_a4.sh status` e o fim do `subir` mostram o socket (modo, dono, hora), a montagem do `/tmp` no container e se o I1 o enxerga; o `./inf_a4.sh p4` deixou de perguntar pelo contorno (`--desfazer` só limpa as linhas antigas do `.local.env`, que repetem o padrão). `builds/i1` (parado) não mudou. Validado só no notebook: `bash -n`, YAML, função de conferência com `docker` falso e socket real. **Na placa:** junto com o I1 `0aa2c55`, `./inf_a4.sh` (recria o `i1`) e `./inf_a4.sh status`; com o P4 tocando, `./inf_a4.sh p4` |
| 03/12 | Atualizar a build do I1 com o commit mais recente da `feat/cpu-gpu-prefetch` | **Feito no repositório, falta a placa.** HEAD `0aa2c55` (03/12, 21:54) = `768881c` + 2 commits: (1) pacote **`app-industry` 1.1.0** (ONNX novo, sha256 `822cfc0d…` confere com o metadata; entrada 640 e saída `[1,5,8400]` iguais às do 1.0.0; 2 classes da VER-1 projetadas em `peca`), que o orquestrador passa a usar para VER1/A1; (2) `realtime_sync` (opcional, desligado) agora espera quando está adiantado; modo benchmark no `demo_kafka_bus.py` (fora do serviço). `Dockerfile.jetson` igual. `I1_REF` e `I1_PACOTES` (`app-industry/1.1.0`) trocados no `builds/i1` e na `inf_a4` (mesma imagem). Notebook: suíte do I1 54/55 (`test_05` pede o `ultralytics`, como antes), `bash -n`. **Na placa:** `./inf_a4.sh` constrói `ods-i1-gpu:0aa2c55` e compila a engine `app-industry-1.1.0` (~7 min; conferir `df -h /`, `docker builder prune -af`, `fstrim`); `./inf_a4.sh testar`; depois `./inf_a1.sh testar` (T-I1 mostra se o 1.1.0 acha as caixas do vídeo do I8). A engine `app-industry-1.0.0` e a imagem `ods-i1-gpu:768881c` podem sair depois |
| 03/12 | Trouxe o `./a6.sh repos i5` da placa; perguntou se o A6 consome o I5; pediu para tirar o I5 | Placa: 28 passaram, 2 falharam, 4 erros, **nenhum de comunicação**: as 2 falhas são o `librosa` ausente na imagem (no notebook, com ele, os 12 do consumidor passam) e os 4 erros vêm do VAD, cujo `setUpClass` lê um `.ogg` (Opus) que o `soundfile` da imagem Jetson não abre. **O A6 não consome o I5** (conferido no `f9bd2d8`: só tópicos do I4 e do S6; a 6c lista o I5, mas a APL-2 não implementou a entrada por fala). **R-I5 retirado** do `./a6.sh repos`, do manual e do guia; o resumo por grupo (comunicação × modelo), feito no meio e não commitado, também saiu. Evidência mantida: `validacao/a6/evidencias/repos-a6-20261203-201220.txt` |
| 03/12 | Incluir os testes do I5 no script do A6 e escrever, na pasta do A6, um manual de como testar e rodar o vídeo | **`./a6.sh repos i5`** (R-I5): suíte `tests/` da VER-4 dentro da imagem `ods-i5-gpu:aabe73b` da `inf_i5` (CPU, sem GPU nem Kafka; avisa se a imagem faltar). No notebook, no mesmo commit: **30 passam, 4 falham** (2 pelo `librosa` não declarado, 2 do VAD sem `torch`; já anotados à VER-4); simulado com `docker` falso. **`builds/a6/MANUAL.md`:** subir, abrir o tradutor, `tocar` (padrão, outro vídeo, arquivo da placa, laço), acompanhar sinais, `testar` e `repos` com o esperado, problemas comuns, limites e remoção. Falta rodar o R-I5 na placa |
| 03/12 | Trouxe o `./a6.sh repos a6` com a conferência pelo Kafka | **R-A6 AVISO:** o S6 respondeu ao `correlation_id` do script (conferido no Kafka) e o `testar_com_s6.py` da APL-2 perdeu a resposta, como previsto. Cadeia do A6 fechada na placa: `testar` 11/0/1, R-I4 66 passed, R-S6 10/1, R-A6 AVISO. Evidência: `validacao/a6/evidencias/repos-a6-20261203-193307.txt` |
| 03/12 | Trouxe o 3º `./a6.sh testar` e o `./a6.sh repos` | **Cadeia do A6 inteira na placa: PASSOU 11, FALHOU 0, AVISO 1** (AVISO = tela com o S6 simulado, defeito do A6). P4 simulado → I4 (1 sinal, `DESCONHECIDO` 0,18, modelo geral) → A6 → Qwen3 ("O desconhecido.") e A6 → S6 real → A6. `repos`: R-S6 10/1 (importação dupla `s6.schema` × `schema`, como no notebook), **R-I4 66 passed** (pyarrow 17 resolveu os de parquet), R-A6 "tempo esgotado": o script da APL-2 assina com `latest` e poll de 1 s antes de enviar. O R-A6 agora confere no Kafka se o S6 respondeu ao `correlation_id` do script (AVISO se o script perdeu; FALHOU se o S6 não respondeu); simulado. Evidências: `validacao/a6/evidencias/aceite-a6-20261203-183523.txt` e `repos-a6-20261203-183654.txt` |
| 03/12 | Trouxe o 2º `./a6.sh testar` (com a cauda) | **PASSOU 9, FALHOU 1, AVISO 2.** A cauda funcionou: o I4 publicou 1 `ods.i4.sign` (T-I4 PASSOU). **T-A6I falhou:** o A6 chama a API Qwen3 antes de registrar cada sinal do I4, no laço do consumidor (até 60 s por tentativa), e o teste só esperava 30 s. Corrigido no teste: espera até `A6_TESTE_A6I_S` (180 s) e diz se o A6 ainda esperava a Qwen3; simulado com `docker` falso. O `./a6.sh repos` não rodou (encadeado com `&&` depois da falha). Evidência: `validacao/a6/evidencias/aceite-a6-20261203-1829-terminal.txt` |
| 03/12 | Corrigir o mesmo `grep -q` no `i1`, `inf_a4` e `inf_i5`; e, se algum repositório da cadeia do A6 tiver testes unitários, poder rodá-los pelo script | **Feito.** `i1`, `inf_a4` e `inf_i5`: todo `… \| grep -q` virou `grep … >/dev/null` (`docker logs`, `docker info`, `logs_desde`). **`./a6.sh repos [s6\|a6\|i4]`:** o `s6` e o `a6` não têm testes unitários; os do S6 ficaram no repositório `i4` (`tests/test_s6_*`, importam o pacote `s6`): R-S6 os roda contra o clone do `s6` na imagem do S6 (notebook: **10 passam, 1 falha** por importação dupla `s6.schema` × `schema`, não por defeito da síntese); R-A6 roda o `testar_com_s6.py` da APL-2 (integração pelo Kafka com o S6 real); R-I4 chama o `inf_i4.sh repos`. Nele, dois defeitos do P3 corrigidos: rodava com `--network none` mas instala o pytest pela rede (nunca teria rodado), e os `test_s6_*` interromperiam a coleta (agora `--ignore-glob`). Simulado com `docker` falso (PASSOU, FALHOU e argumento inválido). Falta a placa |
| 03/12 | Trouxe a subida da `inf_i4` com a cauda e o `./a6.sh testar` | O teste parou na conferência com "o I4 da inf_i4 ainda não lê o P4 simulado", com o I4 pronto. **Defeito do P3:** `docker logs \| grep -q` com `pipefail` (o `grep -q` sai cedo, o `docker logs` leva SIGPIPE 141). Corrigido no `a6.sh` e no `inf_i4.sh` (`60e6d82`, com push); sem recriar nada na placa |
| 03/12 | Trouxe a 1ª subida e o `./a6.sh testar` na placa | **PASSOU 8, FALHOU 2, AVISO 2** (Kafka da placa): A6 → S6 real → A6 funcionou; tela com o S6 simulado (AVISO, esperado). **I4 sem nenhum `ods.i4.sign`:** o segmentador do I4 só fecha um sinal ao receber quadro novo, e o `INV2.mp4` tem 104 quadros (~3,5 s); com o vídeo parado o sinal ficava aberto. Reproduzido com o `SignSegmenter` real. **Corrigido no P3:** o P4 simulado manda 3 s de quadros pretos depois do vídeo (`I4_CAUDA_S`), e o I4 fecha o sinal no último quadro real. Recado à INV-2: fechar por tempo sem quadros (o `--gap` não é usado). Evidência: `validacao/a6/evidencias/aceite-a6-20261203-1806-terminal.txt` |
| 03/12 | VER-1 avisou que o I8 tem modelo treinado (`i8-serve`): analisar e atualizar a build que sobe o I8 | **`inf_a1` refeita (só notebook).** I8 `main` `02f41dc`: o serviço lê `ods.i1.detections` (`peca`) e os quadros (SHM do P4 ou arquivo), recorta, classifica (modelo `caixa_papelao` `sprint4-001`, ResNet18 em CPU) e publica um evento por detecção; o tópico escolhe o contrato. Decisões do usuário: **`ods.i8.piece_analysis`** (o A1 `main` `276cd43` consome os dois tópicos; evento do builder do I8 passa no validador do A1: nenhuma equipe muda código), **vídeo do I8** no modo arquivo (`VER1-i8.mp4`, o do treino; o `assets/VER1.mp4` 4K é outro) com o I1 da `inf_a4` pedido com o mesmo arquivo (`source_id` `VER1-esteira`, `session_id` UUID), **eventos sintéticos removidos**. `./inf_a1.sh testar` mede a **latência na placa** (I1 → I8 pelo broker, `captured_at` → `published_at`, vazão) e roda o benchmark da VER-1 na imagem (`./inf_a1.sh latencia`). A `inf` pede a sessão do I8 no T-I8; R-I8 roda `tests/` do I8 na imagem nova. Riscos: o `app-industry` do I1 nunca viu esse vídeo; `I8_ARTIFACT_VERSION` = `composition-sprint4-001` (nome do P3, confirmar). Guia: `validacao/inf_a1/GUIA-BUILD-INF-A1.md` |
| 03/12 | Eliminar a `a8_min` (com as imagens); refazer a `a6` reaproveitando o que existe; Kafka da placa; `INV2.mp4` | **`builds/a8_min` removida do Git** e tirada do `ods.sh`; na placa, `./limpar.sh --imagens` dela **antes** de atualizar o `/opt/ods/p3-main` (guia do A6, passo 1). **`builds/a6` refeita:** A6 `f9bd2d8` + S6 `6cac9d6` (repositório próprio, Dockerfiles das equipes) **sobre a `inf_i4`** (I4 `d003f95` + P4 simulado tocando o `INV2.mp4`), as duas no **Kafka da placa**; o `./a6.sh` sobe a `inf_i4` antes e recusa brokers diferentes; `./a6.sh testar` prova A6 → S6 real → A6 e vídeo → I4 → A6. `inf_i4`: I4 `d003f95` (tirado o `COPY s6_synthesis/`), Kafka da placa, fora de `NUVEM`. Achado novo: o `kafka_connected` do A6 fica `true` sem broker (o teste usa o grupo no broker). **Validado só no notebook** (código real das equipes; `testar` com `docker` falso: 11/0/1). Guia: `validacao/a6/GUIA-BUILD-A6.md` |
| 03/12 | Analisar I4, S6, "A4" e S4 no GitHub (as equipes dizem que estão prontos) e ver se a cadeia inteira sobe só na Jetson | I4 e S6 são da cadeia do **A6** (o A4 não os consome): analisado o A6; perguntado ao usuário se era o A6. Commits: I4 `d003f95`, S6 `6cac9d6` (repositório novo, com código), A6 `f9bd2d8`, S4 `298e3de` (sem mudança no serviço desde 13/11). **S6 pronto** (testado no notebook: resposta conforme ao contrato, léxico de 20 sinais). **Dá para subir, com contornos:** o A6 mostra na tela a resposta do **mock interno**, não a do S6 real (que só aparece no log); o perfil `jetson` do I4 falha na partida (`--expr-model` aponta para um caminho que não existe no container) e depende da câmera IMX519 pelo P4 nativo (não confirmada); o `pyarrow` do I4 continua sem teto; o grupo do A6 é fixo; a chave da API Qwen3 está pública no repositório do A6. O A6 não consome I5, P5 nem S4. Nada alterado nas builds; decisões pedidas ao usuário (broker, fonte de vídeo) |
| 03/12 | Trouxe o `./inf_a4.sh testar` com o I1 `768881c` | **PASSOU 10/0/0** (Kafka da nuvem): 150 detecções e 150 trilhas, `app-sports-1.2.0-fp16`, 0 reinícios, contratos 150/150. A linha do log voltou a ser lida (a correção do container resolveu o "log vazio"): `150 quadros | 10.19s (14.7 fps) | decode=12.3ms pre=7.6ms infer=18.8ms pub=1.9ms`. **Desempenho ainda não comparável:** os 10,2 s contam a carga da engine na 1ª sessão de um container novo, e 150 quadros são poucos. Com o prefetch, a decodificação e o pré-processamento (~20 ms) correm junto com a inferência (~19 ms): o teto seria ~45–50 quadros/s. Medir com duas sessões de 900 quadros. Evidência: `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-120016.txt` |
| 03/12 | 3ª subida da `inf_a4` (I1 `768881c`) e `testar` | **Imagem `ods-i1-gpu:768881c` construída** (clone do I1 refeito). O Kafka da nuvem caiu às 14:21, no meio da subida: o `kafka-topicos` desistiu em 1 min e o `i1` novo ficou `Created` (A4 sem I1 por ~30 min). Ligado à mão (`docker start`), "Aguardando comandos" no broker da nuvem, que voltou. O `testar` saiu calado logo depois da conferência: **defeito do P3 de 03/12** — o `container_i1`/`container_de` novo (`{ ps -q; ps -aq; } \| head -1`) morria com SIGPIPE e, com `pipefail`, o `set -e` encerrava o script. Afetava `inf_a4`, `i1`, `inf`, `inf_a1`, `inf_a8`, `inf_i4`, `inf_i5` e `a8_min` (o `testar` da demonstração de sexta incluso). **Corrigido** com `awk 'NR == 1'`; testado com `docker` falso sob `set -euo pipefail`. Pendente: `kafka-topicos` não barrar o I1 quando o broker cai (sugestão) |
| 03/12 | Trouxe a 2ª subida da `inf_a4` (`p3-main` `1e21a9b`) | **Build falhou:** `open Dockerfile.jetson: no such file or directory`. O clone `/opt/ods/src/i1` ficou **quebrado** pelo `fetch` interrompido por permissão: o commit `768881c` chegou sem as árvores (`Could not read 8011444…`, `unable to read tree cb74c9d…`); o `preparar-codigo.sh` viu o commit, pulou o `fetch` e o `checkout` deixou a árvore incompleta. Nada mudou na placa (I1 `3b2a9cc` segue de pé). **Corrigido no `comum/preparar-codigo.sh`:** o `checkout`, um `git fsck --connectivity-only` no commit e a árvore limpa são conferidos; se falharem, a build para e diz como clonar de novo. Simulado no notebook: clone bom passa; árvore faltando e arquivo apagado param com a orientação. **Na placa:** `mv /opt/ods/src/i1 /opt/ods/src/i1.quebrado-20261203` e `./inf_a4.sh` (clona de novo; nenhum container monta o clone) |
| 03/12 | Trouxe a subida da `inf_a4` com o I1 `768881c` (placa, `p3-main` `bbbb550`) | **Não subiu, nada mudou na placa.** (1) O `git fetch` do clone `/opt/ods/src/i1` falhou: `insufficient permission … .git/objects` (algum objeto com outro dono, provavelmente `git` rodado com `sudo`); o script parou antes de construir. (2) Há **dois containers do serviço `i1`** da `inf_a4`: o `ods-inf_a4-i1-1` tem log de 28–30/11, e o que o script lia (`ps -aq \| head -1`) tem o de hoje. O `head -1` sobre containers parados também explica o "log do I1 vazio" do T-I1S. Na 1ª tentativa, sem a linha "Aguardando comandos", que já tinha saído do log (rotação de 10 MB × 3), deu "não ficou pronto em 1 minuto". **Corrigido nos scripts:** `container_i1`/`container_de` (inf_a4, i1, inf, inf_a1, inf_a8, inf_i4, inf_i5, a8_min) preferem o container em execução; a espera do I1 aceita container de pé há mais de 2 min. Só `bash -n` (sem shellcheck aqui). **Na placa:** conferir e corrigir o dono do clone do I1, listar os containers da `inf_a4` e subir de novo |
| 03/12 | Trouxe o `./inf_a4.sh testar` da placa (09:22) | **PASSOU 10/0/0, mas com o I1 antigo `3b2a9cc`**: a troca para o `768881c` (02/12) não tinha commit nem push, e a placa não a recebeu. Vale como referência do I1 antigo (150 detecções, 150 trilhas, `-fp16`, 0 reinícios, contratos 150/150). A linha "Sessão … encerrada" de novo não veio na leitura do log pelo script (0 linhas). Evidência: `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-092214.txt`. Falta: commit e push da troca, depois `./inf_a4.sh` e `testar` na placa |
| 02/12 | Análise do I4 com o S6 (dentro do I4), atualizações de hoje, se o S6 está correto (campos no barramento), A6 inteiro na Jetson e o que falta a cada componente da placa | **Análise feita, nada alterado nas builds.** S6: envelope e resposta batem com a 6c; faltam o léxico (20 de 100 glosas do A6 têm trajetória), o marcador `INTENSIDADE`, leitura do artefato LEXICON, `trajectory_ref` acessível ao A6 (pasta comum ou HTTP) e o repo `s6` (vazio). I4: `ods.i4.sign` sem `alternatives`, `lexicon_capture` não implementado, vocabulário calibrado cobre ~23 das 100 glosas e só do Lucas; `fb0c0fc` (hoje) corrige o modo calibrado; `inf_i4` (fixada em `34d436c`) nunca rodou na placa. A6 na placa: sem build do P3; precisa de `--no-mock`, Blender para o avatar (fora da imagem), internet para o Qwen3 (chave de API exposta no código: trocar). Commits de hoje que pedem refixar: I5 (`d53eaba`/`650b2d9`/`d65a3e9`/`3ecb7fa`: lê o anel do P5 real, reconecta, Silero sem torch, freio de repetição FP16), P5 (`de5658b`: produtor SHM com `ods.p5.audio_chunk`; **agora compatível com o I5**), I8 (`d2651f0`/`4a2a416`: `ods.i8.piece_analysis` e modelo real; serviço I1+P4), I9 (catálogo do registro; deploy em VM). Fixações não trocadas sem o usuário |
| 02/12 | Atualizar o I1 que está de pé na placa (`inf_a4`) para a branch nova de desempenho | **Feito no repositório, falta a placa.** Branch `feat/cpu-gpu-prefetch` `768881c` (02/12) = `develop` `140ac9d` + 1 commit. Muda: prefetch (uma thread decodifica e faz o letterbox do próximo quadro na CPU enquanto a GPU infere; fila de 2, `I1_PREFETCH_BUFFER`); letterbox por `cv2.copyMakeBorder` + `blobFromImage`; decodificação da saída do YOLO sem cópias; tempos por etapa e quadros/s na linha `Sessão … encerrada`; logs em stdout, em UTC; `realtime_sync` opcional (desligado; o pedido pode ligar). Da `develop`: pré-cria `ods.i1.command` e `ods.i1.detections` na partida. **Não muda:** pacotes de modelo (as engines da placa valem), comandos, contrato, `Dockerfile.jetson` (só `PYTHONUNBUFFERED`), formato das linhas que os testes do P3 leem. `I1_REF` trocado na `inf_a4` e no `builds/i1` (mesma imagem). Notebook: suíte do I1 52/53 com numpy 1.26 e OpenCV 4.11 (as faixas da imagem; `test_05` pede o `ultralytics`, como antes), `test_orchestrator` 13/13; YAML e `bash -n`. Na placa: imagem nova (`ods-i1-gpu:768881c`), `./inf_a4.sh testar` e comparar os quadros/s |
| 02/12 | Build do I4 com o pyarrow fixado antes de instalar; vídeo `/home/sys2/SIS-2/videos/INV2.mp4` | **Build `builds/inf_i4`** (I4 `34d436c`): imagem = `dockerfile.python` da INV-2 + `pip -c` com `pyarrow==17.0.0` (requirements deles intacto); `p4-sim` do P3 com a ponte P4R1 da própria INV-2 toca o `INV2.mp4` (pasta da SIS-2, só leitura) quando pedido; `i4` = `ao_vivo` com o modelo geral, `--socket` (contorna o defeito `--p4-source`×`--source`), sem PNGs. `./inf_i4.sh repos` prova a fixação (esperado todos os testes, eram 74/77) e `./inf_i4.sh testar` confere os sinais da sessão e o contrato pelo `ods_bus` deles. Validado só no notebook (simulador com ponte falsa, validador com mensagens do `build_message`). No `ods.sh` (NUVEM), fora da `inf` |
| 02/12 | O I4 fez as alterações necessárias? | **Em parte; ainda não pronto.** `main` `34d436c` (02/12): **feito:** lê o P4 pela memória compartilhada (dá para usar vídeo pelo modo arquivo do P4), calibração de uma pessoa (Lucas, 76 palavras), compose com perfis `jetson`/`dev`/`s6`. **Falta:** `abrir_fonte` (o modo CALIBRADO continua sem partir), versões de `pyarrow`/`mediapipe`, repo `s6`, vídeo de teste; **defeito novo** na escolha do socket (`--p4-source` × `--source`). O perfil `jetson` usa o modelo geral (a equipe diz que acerta quase zero ao vivo). Recado em `situacao_componentes.md` e CLAUDE.md §8 |
| 02/12 | Quais A's o P3 está atendendo? | Pelos testes de 02/12 na placa: **sem intervenção do P3:** A8, A4, A2 e A1 (sintético); **com o P3 disparando o I1:** A5 e A3; **não:** A7 e A6. O P3 prova a entrega no Kafka da nuvem com contrato válido; o funcionamento das aplicações na nuvem é com as equipes (o A8 também foi provado na placa, pelo `a8_min`) |
| 02/12 | Rodar o `inf_a4` de novo depois da correção | **10/0/0** (01:33): o T-I1S passou pelo Kafka (150 de 150 quadros). Todas as builds de pé passaram em 02/12. **Aberto:** a leitura do log do I1 de dentro do script vem vazia (0 linhas); o T-I1M só confere reinícios até isso ser explicado |
| 02/12 | Conferir o A3 com o VER6 | **Conferido:** `./inf.sh i1 VER6 150` → `ods.i1.detections` +150, `ods.i2.tracks` +150, `ods.i9.ppe_compliance` +300 no Kafka da nuvem. O A3 fica atendido quando o P3 pede o I1. O T-I1S do `inf_a4` falhou de novo (01:02): há um só container do I1; logo depois da sessão do VER6, o `docker logs` do I1 não mostrava a linha. Suspeita de saída atrasada (buffer) no container criado a partir do `/opt/ods/p3`; em diagnóstico |
| 02/12 | Sequência para testar tudo na placa, e os resultados | Rodada no `p3-main` (00:40–00:45): `a8_min` **10/0/0** (correção do Expo confirmada), `inf_a1` 3/0/0, `inf_a2` 5/0/0, `inf_a8` 5/0/0, `inf` 8/0/2 (I4 fora, I5 parado; I1 VER3 → 300 do I9), `inf_a4` 9/1. A falha do `inf_a4` (T-I1S) é do teste: o I1 encerrou a sessão em 21 s, com 150 quadros. Corrigido: o `inf_a4.sh` lê o log com `--timestamps` filtrado pelo início, em vez do `--since` (causa exata do `--since` não confirmada). O I1 VER6 (A3) também rodou, com 150 quadros. Evidências em `validacao/*/evidencias/aceite-*-20261202-*.txt` |
| 02/12 | Atualizar a SIS-2 e a VER-4 no `situacao_componentes.md`, com o estado da Jetson e os A's atendidos | Feito. §0: estado da placa (`./inf.sh status`): I1, I2, I6, I7, I8 e I9 de pé, sem reinícios; `inf_i5` parada; `a8_min` a conferir; 2,9 GB de memória; 8,5 GB de disco. §5 nova: SIS-2 (P4 sem mudança e parado; P5 novo e incompatível com o I5; P7 só driver) e VER-4 (I5 e A7 sem mudança; pendências). §6 nova: **atendidos agora:** A8, A4, A2 e A1 (sintético); A5 e A3 só com o P3 disparando o I1; A7 e A6 não |
| 02/12 | Conferir de novo os repositórios: alguma build precisa ser atualizada? | **Nenhuma build ativa precisa mudar.** I1, I2, I3, I5, I6, I8, I9, P2 e o A8 do `a8_min` estão nas pontas das branches que usamos. O I7 novo (`main` `7cd86d2`, `development` `1f58890`) é só documentação. A `develop` do I6 só mexe no analisador de imagem, que não rodamos. Aplicações: A2 (API e testes; formato do QR igual), A4 (já atendida), A5/A6 (interface), A7 (igual), A8 `develop` (só um log de teste). **Novidades:** (1) o P5 ganhou produtor/consumidor por memória compartilhada (01/12), mas num formato de buffer circular que o I5 não lê: recado à SIS-2 e à VER-4, e a `inf_i5` segue com o P5 simulado; (2) o fluxo de `ods.i6.image_analysis` não é da placa; (3) a chave AES do A2 da nuvem é a de teste (o web-app emite com ela, fixa); (4) a `main` do A3 (30/11) passou a `dev` e tem Dockerfile |
| 02/12 | Ainda há atraso para digitar | A placa está normal (carga 0,11, sem swap ativo, cartão a 457 KB/s depois do `fstrim`). O atraso é da **rede**: o acesso é pelo IP externo `200.17.66.56`, e a negociação do SSH variou de 0,36 a 3,9 s (o `ping` é bloqueado pela universidade). Sugerido: chave SSH, `ControlMaster`, colar blocos inteiros e `mosh` se a UDP passar |
| 02/12 | Placa "absurdamente lenta" depois de subir o I5 | **Causa: o cartão SD.** CPU, memória, temperatura e relógios estavam normais, mas cada gravação síncrona levava ~71 ms (57 KB/s): o dia do I5 gravou e apagou vários GB sem TRIM. `sudo fstrim -v /` liberou 3,8 GiB, e a gravação voltou a ~9 ms (462 KB/s). A `inf_i5` ficou parada (engines no disco). Lição no CLAUDE.md §6: `fstrim` depois de limpezas ou builds pesados. Visto também: `playitd` (túnel playit.gg, usuário `playit`) rodando na placa, de dono desconhecido |
| 02/12 | Deixar anotada a sugestão da precisão mista | Anotada no journal (§3, pendências do P3), no CLAUDE.md (§5, `inf_i5`), no guia da `inf_i5` e no diário. Não implementada |
| 02/12 | Testar no notebook se a repetição vem do FP16 | **Vem do FP16.** O mesmo código do I5 (`generate`, mel, tokenizer), com o ONNX em **FP32** na CPU, transcreve o `audio4` certo e para no fim do texto: "Oi gente, estou testando aqui o almoço. E eu quero fazer um pedido… uma batata frita de 30 reais…" (36–56 tokens, 5–8 s). Na placa, em FP16, o texto repetiu até 448 tokens. O `jfk.wav` sai igual nos dois. Recados corrigidos: não é a VER-4; é a engine FP16 (P3 compilou; `p2-build` do SIS-1). Correção do lado do P3: precisão mista (normalizações em FP32) |
| 02/12 | Rodar de novo o teste do I5 | **`./inf_i5.sh testar` PASSOU 7/0/0** na placa (Kafka da nuvem): P5 simulado tocou o `audio4.ogg` pelo `ffmpeg`, Whisper na GPU (`-fp16`), 1 transcrição em `ods.i5.transcript`, contrato 1/1. **Qualidade ruim:** o texto começa certo ("Oi gente, tô tentando aqui…") e repete até 448 tokens (20 s para 14,7 s de áudio): decodificação gulosa do `whisper_demo.py` (P2/I5) sem proteção contra repetição. Recados à VER-4 e ao SIS-1 no CLAUDE.md §8. Evidência em `validacao/inf_i5/evidencias/` |
| 02/12 | Compilar o decoder e testar o I5 na placa | **Whisper compilado na placa** com `--parar-ods --pouca-memoria` (compilador do P3 com a API do P2): encoder e decoder carregam em `-fp16`, e o `jfk.wav` foi transcrito certo (conf 0,90, 929 ms, 1,2 GB de GPU). 1º `./inf_i5.sh testar`: FALHOU 6, porque o `p5-sim` não leu o `audio4.ogg` (Opus; `libsndfile` antiga na Jetson). Corrigido com o `ffmpeg` (commit `3e22d37`). A 1ª partida do I5 deu falta de memória ao carregar o decoder, enquanto I1 e I7 eram religados; a 2ª carregou. Falta rodar o teste de novo |
| 01/12 | Compilar as engines do Whisper na placa; como ver e parar o P4 | Imagem `ods-i5-gpu:aabe73b` construída. **Encoder compilado** (`whisper-small-encoder-1.0.0`). **Decoder falhou por memória** (TensorRT pediu 773 MB, `NvMap error 12`), mesmo com `--parar-ods`: memória unificada de 7,4 GB, o `p2-build` segura cópias do ONNX no Python, e há o Kafka, a sessão gráfica e o VS Code. Corrigidos no `inf_i5`: `--parar-ods`, espera antes de medir e download com novas tentativas (o decoder caiu na 1ª vez). Usuário escolheu desligar a sessão gráfica e o VS Code remoto durante a compilação. P4 (`2b136d1`): roda à mão em primeiro plano (`p4_demo.sh` → `python -m src.main`, pasta `/home/sys2/SIS-2/p4`); detecta-se pela trava `/tmp/p4_demo_<fonte>.lock` e pelo socket `/tmp/p4_<fonte>_shm`; para com SIGINT (o SIGTERM deixa socket velho). É da SIS-2: parar com eles cientes |
| 01/12 | Resposta da VER-5 sobre o A8 na Jetson: o que temos cobre? | **Cobre tudo**, conferido no A8 `c2fe14c`. A VER-5 confirma o desenho da `a8_min`: só o repositório do A8 (`main`), com MySQL, backend e frontend, e o I7 da `inf_a8` como entrada no Kafka da nuvem. Ponto a ponto: (1) `backend/.env` com `KAFKA_ATIVO=true`, broker da nuvem e **grupo próprio `A8-acesso-jetson`**: na `a8_min`, as variáveis estão no compose (`A8_KAFKA_GROUP_ID`), sem `backend/.env`; (2) `EXPO_PUBLIC_API_URL` (no repositório, `.env` da raiz a partir do `rodar-local.env.example`; sem ele, o app usa o backend da nuvem `34.95.227.33`): na `a8_min`, `http://JETSON_IP:3000` (`172.18.4.56`, dentro do Dcomp). De fora, `JETSON_IP=200.17.66.56` no `a8_min.local.env`. O Expo lê a variável no `expo start`, sem precisar refazer a imagem; (3) `database.sql` (no repositório, `docker exec -i a8-mysql mysql … < database.sql`, só na 1ª vez): na `a8_min`, aplicado sozinho pelo `docker-entrypoint-initdb.d` quando o volume é criado; (4) conferência `[KAFKA] consumidor ativo … (group.id A8-acesso-jetson …)` e `câmera cam-entrada -> negado/liberado`: são o T-A4 e o T-A7 do `./a8_min.sh testar`, que passaram na placa em 01/12 (`OXG8134 -> negado`). Portas 3000 e 8081: iguais. `docker-compose.ponte.yml` e `.rede.yml`: não usados, como a VER-5 diz. **Para a demonstração:** cadastrar pela interface (8081) uma empresa e uma placa do `cam0.mp4` (a VER-5 sugere a **`OVK7900`**). Essa placa passa a sair `liberado`, e a cancela simulada aparece no log (`./a8_min.sh decisoes`). Esse passo é manual, fora do `testar`; o exemplo foi acrescentado ao guia. Nada a mudar na build |
| 01/12 | Limpeza de disco na placa (para compilar o Whisper) | **4,2 → 12 GB livres.**; Removidas as imagens antigas do P3 que nenhuma build usa: `ods-i7-gpu:1441bbb`, `ods-i4`/`ods-i4-server:503f64b`, `ods-i4-video:p3-1` e `ods-i3:c3d876e` (+4,6 GB).; Com autorização do usuário, saiu também a build própria antiga do I5: imagem `ods-i5:4d79472`, volume `ods-i5_i5-cache` e container `ods-i5-kafka-topicos-1` (+3,2 GB).; **Ficam:**; ~~o volume anônimo `8d30c9ac…`~~ (dados de um Kafka antigo): o usuário autorizou a remoção, mas o volume já não existia (espaço já contado nos 12 GB); `apache/kafka:3.9.1` (dono desconhecido); as imagens das builds `a2`–`a8` antigas.; `/var/lib/docker/rootfs` (11 GB no `du`) era contagem em dobro das montagens: 8 KB com `du -x`.; O clone da placa está na branch `provas`, com o commit local `11fb3b2`, e não na `main` |
| 01/12 | Confirmar o nome da pasta da engine no `p2-build` e fazer uma build específica do I5, parte da `inf` geral | **Confirmado** (código do P2 `fddf028`): pasta = `<artifact_id>-<artifact_version>`, e o `p2.load` procura `P2_ENGINE_DIR/<engine_ref>`: `whisper-small-encoder-1.0.0` e `whisper-small-decoder-1.0.0` = nomes do I5. **Build `builds/inf_i5`**: `i5` contínuo, `Dockerfile.jetson` da equipe; `p5-sim` (P5 simulado pelo P3, mesmo protocolo de memória compartilhada; silêncio contínuo; toca na fila); `./inf_i5.sh engines [--parar-gpu]` (compila com o `whisper_setup` do I5 = cópia do P2, confere `-fp16`, transcreve o `jfk.wav`); `falar`, `textos` e `testar` (7 itens, contrato pelo validador do I5).; Entra na `inf` como base opcional (`ods.sh`), e o `./inf.sh testar` toca o áudio (T-I5). **Achados:**; o I5 não acha o `tensorrt` (sem `P2_BACKEND`, `PYTHONPATH=/app`): contorno no compose; o consumidor de memória compartilhada não reconecta; o backend ORT do P2 0.2.0a3 quebra com o `onnxruntime` 1.20.1.; Validado só no notebook: sintaxe, YAML e simulação com o código real do I5 (2/2). **Na placa: liberar disco (8 GB), `./inf_i5.sh engines`, subir e testar** |
| 01/12 | O I5 tem tudo para o P2 compilar? | Não fornece nada nem precisa: o `whisper_setup.py` do P2 baixa os ONNX do Hugging Face (sha256 fixo) e gera os pacotes. O I5 `aabe73b` é compatível com o resultado (nomes, entradas, saída `logits`, tokenizer, 448 tokens). Falta só compilar o decoder na placa |
| 01/12 | O I5 tem pendência com o P2? | **Sim, uma: as engines do Whisper.** O I5 `aabe73b` usa o P2 certo (wheel `p2[trt]` 0.2.0a3, a última; `load`/`info`/`infer`/`release`; `whisper_demo.py` copiado do P2 com ajustes só no tokenizer), mas carrega `whisper-small-encoder-1.0.0` e `whisper-small-decoder-1.0.0` de `/opt/ods/engines`, que **ninguém publicou nem compilou na placa**. No P2, o encoder FP16 compilou na Jetson em 05/11; o decoder deu falta de memória (`CUDA error 2`), e a correção (`fddf028`, decoder só com `logits`) nunca rodou na placa (T11 da spec 009 aberto; release 0.2.0 também). Correção não muda o wheel (é o `examples/whisper_setup.py`). Imagem do I5 roda como root: o problema da pasta 0700 do `p2-build` não o atinge |
| 01/12 | Ler o `p5` de novo e ver se fornece o serviço | **Não fornece.** Repo sem commit desde 04/11 (`0b90556`), só `meu_script.py` + README vazio, uma branch. O script grava 6 s do microfone USB (pyaudio, 48 kHz mono S16) em `gravacao_audio.wav` + JSON de tempos e termina: sem Kafka (`ods.p5.audio_chunk`), sem memória compartilhada (`/dev/shm/jetson_audio_stream_raw`, que o I5 `aabe73b` lê por padrão), sem laço contínuo, `session_id`, `source_id`, Dockerfile ou dependências. Nenhum outro repo da organização implementa o P5 (P4/P6/S4/A6/A7/I4/B1 conferidos em todas as branches). Contrato existe só no B1 (`schemas/P5/audioChunkEvent.schema.json`). A6 e A7 seguem sem P5 |
| 30/11 | Correção: o I1 não precisa atender várias equipes ao mesmo tempo; cada aplicação é testada separadamente | Retirado o "um modelo por vez" como bloqueio (`situacao_componentes.md`, CLAUDE.md §8). O que sobra para A5 e A3: eles não mandam `START`, e a pasta da SIS-2 que o I1 lê não tem vídeo VER3/VER6 (sem `"source"`, cai nas fixtures ou falha). No teste deles, o P3 pede o I1 (`./inf.sh i1 VER3`/`VER6`, com o `epi.mp4`). A5 e A3 passam a "prontos na parte da placa" (A5 ainda sem calibração das câmeras; VER6 não rodado na placa) |
| 28/11 | Trouxe os 4 testes e o status da placa; listar o que está de pé, o que falta e os A's prontos; atualizar `situacao_componentes.md` | **Tudo de pé, 0 reinícios (Kafka da nuvem):** `inf` 8/0/2 (I4/I5 fora), `inf_a8` 5/0/0 com o I7 `9e24056`, `inf_a2` 5/0/0 e `inf_a1` 3/0/0 (as duas pela 1ª vez na placa). Evidências em `validacao/{inf,inf_a1,inf_a2,inf_a8}/evidencias/`. **A's prontos:** A8, A4, A2, A1 (sintético); não prontos A5, A3, A6, A7. Disco 4,8 GB (92%). Vistos na nuvem: `ods.i6.image_analysis` 1,2 milhão; `ods.p5.audio_chunk` 734 de outra origem; `ods.i1.command` cresce sem o P3 |
| 27/11 | Trouxe o `./ods.sh trocar inf` e o `./inf.sh status` da placa | **Arranjo novo de pé na placa:** I9 `249ac83` construído e rodando; I1/I2 (`inf_a4`), I6 (`inf_a2`), I7 (`inf_a8`) e I8 (`inf_a1`) rodando, 0 reinícios. RAM disponível 2,6 GB. **Disco 4,8 GB livres (92%), perto do limite de 4 GB.** Falta: conferir se o I7 é o `9e24056`, `docker builder prune -af`, `./inf.sh testar`, `./inf_a8.sh testar`, `./inf_a2.sh testar`, `./inf_a1.sh testar` |
| 27/11 | Regra: se o código mais apto está numa branch diferente da `main`, a build usa essa branch. Commit e listar no documento os A's prontos, em teoria | Conferidas todas as branches de cada I: só o **I7** tinha branch mais apta (`development` `9e24056`, que contém toda a `main`): a `inf_a8` passou a usá-la (validação do contrato antes de publicar, `SALVAR_MOSAICOS=publicados`); compila e o evento dela passa no `validar_i7.py` (notebook); **imagem nova a construir na placa**. I1 já na `develop`; a `develop` do I6 e a do I8 são mais antigas. Seção 4 do [`situacao_componentes.md`](situacao_componentes.md): **prontas A8 e A4** (validadas na placa), **em teoria A2 e A1** (A1 com eventos sintéticos), **não prontas A5, A3, A6, A7**. Commit feito |
| 27/11 | Grupos postaram correções: atualizar a `inf`; rever o que fica sob demanda (como o I7 do A8, que precisava ser contínuo); garantir que as infs atendam aos A's da nuvem; ver se algum I depende de P ou B na placa; falhas no journal; gerar `situacao_componentes.md` | Mudaram I4 (`d6a2185`), I5 (`aabe73b`), I9 (`249ac83`), P4 (`2b136d1`, MP4 em laço) e A5 (`fe2b9a1`). Decisões do usuário: **a `inf` roda sobre as `inf_aX`** (o `trocar inf` sobe `inf_a4`, `inf_a1`, `inf_a2`, `inf_a8`; a `inf` fica com I9 contínuo + I3 sob demanda) e **I4/I5 atualizados nos comentários, mas fora**. Feito: `inf.env`, compose (I9 com o Dockerfile da equipe), `inf.sh` (testar espera os contínuos da nuvem), `ods.sh`, `guardar-no-notebook.sh`, `testar-inf-repos.sh` (R-I6 com o `test_i6.py`; R-I2 corrigido), guia, README e [`situacao_componentes.md`](situacao_componentes.md). Validado só no notebook e em simulação. **Falhas encontradas: §5.1** |
| 27/11 | `subir-do-notebook.sh` da `inf_a8` rodado com a pasta da `inf_a4` | Recusou por acaso (I7_REF vazio), sem enviar nada. Os 4 `subir-do-notebook.sh` agora leem o manifesto e recusam pasta de outra build, indicando o script certo (sem commit) |
| 27/11 | A `inf_a4` serve o A4 tão bem quanto a `inf_a8` serve o A8? | O modelo está certo: sob demanda, porque o A4 comanda o I1 (START no início da partida, HEARTBEAT a cada 20 s, STOP no fim, envelope CMD que o orquestrador `3b2a9cc` aceita), e ele cronometra pelo `frame_index` (dispensa o ritmo). **Falha:** o INV1.mp4 tem 32 s (963 quadros); quando acaba, o I1 encerra a sessão, ignora os HEARTBEATs, e a partida fica sem detecções. Correção mais simples: o A4 mandar START no lugar do HEARTBEAT (o START da equipe ativa já renova o lease). Também: os testes do P3 com INV1 e os `i1` de outras builds disputam a fila durante uma partida |
| 27/11 | Fazer a `inf_a2` e a build da próxima melhor aplicação (o usuário está guardando a `inf_a8` no notebook) | `inf_a2`: I6 contínuo com um QR gerado pelo P3 no formato do A2 (validado com o código da VER-2), validada no notebook. Próxima aplicação: **A1** (`inf_a1`: o publicador oficial do I8 com os 4 eventos de exemplo dele, SINTÉTICOS porque o I8 não tem imagens, em laço; os eventos passaram 4/4 no validador do A1). O A3 e o A5 só consomem serviços, e o A6 e o A7 dependem do I4 e do I5, que estão fora. As duas builds foram validadas só no notebook |
| 27/11 | Trouxe o `./inf_a8.sh testar` com o `cam0.mp4` | **PASSOU 5, FALHOU 0, AVISO 0**: 9 placas válidas no Kafka da nuvem, na GPU, captura→publicação em 0,1 s, sem reinício. Falta guardar a `inf_a8` no notebook |
| 27/11 | A pasta da SIS-2 só tem INV1, INV2, VER2, VER2_2 e VER5; a câmera real do P4 não funciona | O `cam0.mp4` está na pasta do P3 (`/var/lib/ods/videos`) e passou a ser o padrão da `inf_a8` (`I7_VIDEO_DIR`/`I7_VIDEO`), com o VER5.mp4 só para o I1. Sem commit |
| 27/11 | Trouxe o log do I7 da `inf_a8` | Ritmo e GPU OK: VER5.mp4 tem 300 s a 60 q/s e o I7 lê 2 q/s com `-fp16`. As placas do VER5.mp4 não são brasileiras (ex.: `34A36837`): todas saem "Inválida" e nada é publicado. Proposto trocar para o `cam0.mp4` da VER-5 (aguarda o usuário); espera do teste subiu para 420 s |
| 27/11 | Trouxe o 1º `./inf_a8.sh testar` da placa | PASSOU 1, FALHOU 3, AVISO 2: o I7 ficou de pé sem reinício, mas não publicou nenhuma placa em 300 s (ainda na 1ª volta). Causa a apurar pelo log. O T-I7G passou a ler a versão do log quando não há mensagens, e o relatório mostra o progresso do I7 quando não há leitura (sem commit) |
| 27/11 | `inf_a8` está rodando na placa; ver que outra aplicação pode receber uma build de inferência | Anotado: falta guardar a `inf_a8` no notebook. Indicado o **A2** (`inf_a2`: I6 contínuo em CPU, `source_id` `cam0`); falta um QR que o A2 aceite (AES, CPF de teste, janela de validade). Depois vem o A1 (I8 por replay, com modelos no repo, mais o I1 VER1; P7 ausente). O A3 e o A5 só consomem serviços (S1–S4), e o A6 e o A7 dependem do I4 e do I5, que estão fora |
| 27/11 | Criar a `inf_a8`: I7 contínuo com o VER5.mp4 e Kafka da nuvem; ver como as outras inferências atendem melhor o A8; script para guardar no notebook; os scripts deixam arquivos comprimidos na placa? | `builds/inf_a8` (I7 contínuo em laço, no ritmo do vídeo, `cam-entrada`; I1 VER5 sob demanda pela `inf_a4`; I2/I3/I6 fora); `guardar-no-notebook.sh` e `subir-do-notebook.sh`; `ods.sh`: `inf_a4` e `inf_a8` convivem. Validado só em simulação. Nenhum script grava arquivo comprimido na placa: tudo passa pelo ssh |
| 27/11 | O que deixaria o I7 contínuo? O P3 pode fazer? | Sim, só com compose, sem mexer no código do I7 `1441bbb`. Ele já tem `--p4 video\|imx519\|imx477`, que roda até ficar `P4_ESPERA_S` sem quadros e reconecta sozinho, e `--video`, que termina no fim do arquivo. Contínuo = `--p4` sem `-n`, com `P4_ESPERA_S` alto e `restart: unless-stopped`, `ipc: host` e o `/tmp` da placa; ou vídeo em laço pelo restart. Fica fora do P3: o P4 da SIS-2 ligado o tempo todo e a câmera |
| 27/11 | Qual aplicação está mais perto de uma build completa? O A8 antigo ainda funciona? | Indicado o **A4**: a INV-1 integrou com o I1 da Jetson (24–26/11), tem Dockerfiles, roda na nuvem e a `inf_a4` já passou 10/10; falta o ponta a ponta real, o S4 e o P4 como câmera; o P7 está bloqueado. **A8 na placa:** deve funcionar como em 14/11 (mesmos caminhos do I1, o código do A8 só mudou o broker), mas reconstrói ~8 imagens (~2 h), pesa no disco e o `trocar a8` derruba a `inf_a4`, deixando o A4 da nuvem sem I1. A homologação do A8 hoje é na nuvem e só precisa do I7 da placa publicando lá |
| 27/11 | Garantir I4 e I5 fora da `inf`; script para guardar a `inf` no notebook, como o da `inf_a4` | `I4_REF`/`I5_REF` e variáveis comentados no `inf.env` (não clona mais); guia sem I4 ativo; `builds/inf/guardar-no-notebook.sh` (imagens I3, I6, I7, I8, I9; `--com-engine`, `--comprimir-na-placa`), validado só em simulação |
| 27/11 | Trouxe o `testar` da `inf` no arranjo novo (e antes o `git pull` barrado por edições à mão) | PASSOU 8, FALHOU 0, AVISO 2; evidência versionada. Edições à mão na placa (I5 `4d79472` religado) guardadas em `git stash` |
| 27/11 | Confirmar se a `inf` sobe tudo o que os I's precisam (sem I4/I5) | Sim: I1/I2 e engines pela `inf_a4`; I3, I6, I7, I8, I9 pela `inf`; P4 não entra (vídeo de arquivo) |
| 27/11 | Pergunta: com a placa vazia, o que sobe? O que dispara o I3, o I7 e o I8? | Respondido: só o `./ods.sh trocar inf` sobe a `inf_a4` junto (o `./inf.sh` sozinho, não); I3, I7 e I8 só rodam por comando (`./inf.sh i3/i7/i8` ou `./inf.sh testar`) |
| 27/11 | I4 e I5 fora da build por enquanto | I4 comentado no compose (como o I5), fora do teste (T-I4 = AVISO) e das suítes; commit de 27/11 ("inf: roda sobre a inf_a4…") |
| 27/11 | Decisões para levantar todas as infs: I5 fora com recado; a `inf` usa o I1 da `inf_a4`; I2, I3 e I6 atualizados | Feito e commitado: `inf` sem I1/I2 próprios, pedido ao I1 com `"source"` do P3, `ods.sh trocar inf` mantém e sobe a `inf_a4`, `--manter` com várias builds; recado à VER-4 escrito (§4.2). **Falta rodar na placa** (§3, item 1) |
| 27/11 | Levantar todas as infs; checar se o I4 e o I5 fizeram as alterações pendentes; criar este journal | Levantamento feito (§5). Journal criado |
| 27/11 | Recado à MOD-1 (I1 e o `timestamp` nulo do P4) | **Deixado para depois** (registrado em §3) |
| 27/11 | Recado à SIS-2 sobre o `timestamp` nulo do P4 | Escrito (texto no §4.1). Envio: com o usuário |
| 26/11 | Regra: o P3 não altera nada do P4 nem das pastas do `sys2` | Aplicada ao `./inf_a4.sh p4` e registrada no CLAUDE.md §4 (`a3edb8d`) |
| 26/11 | `./inf_a4.sh p4` para conferir o P4 e a ligação com o I1 | Feito (`a3edb8d`); 1ª execução na placa em 27/11 |
| 26/11 | Comprimir na placa para guardar/subir de casa | `--comprimir-na-placa` / `--descomprimir-na-placa` (`de28d12`) |
| 26/11 | Renomear `inf_restrita` → `inf_a4`, scripts de guardar/subir pelo notebook, I3 `0a7f944` | Feito (`61597b1`) |
| 26/11 | Modo mais performático da placa | `jetson_clocks` aplicado pelo usuário (MAXN SUPER não aplicado) |
| 26/11 | O que falta para os I's do A4; o P6 deveria estar na placa? | Análise: nada a acrescentar na `inf_a4` no arranjo atual (P4 só para câmera ao vivo); o P6 não entrega quadros |
| 25/11 | Build só com I1, I2 e I3, Kafka da nuvem, vídeos da pasta original da SIS-2 | `inf_restrita` (`7ea744f`, `434a542`, `e1476e2`) |
| 24/11 | Build única com todas as inferências; I7 na GPU; I5 fora | `inf` (`73564ba`, `b9fa5a7`, `e105e37`, `b879079`, `9153d5c`, `771a237`) |
| 23/11 | Build dedicada do I1 (sempre de pé) | `i1` (`ff7f7e4`, `576536f`, `80d2b67`, `9eb1ea4`) |
| 17–18/11 | Preparar o A2; trocar o foco para o A5 | A2 sem commit; A5 validado na placa |
| 13–14/11 | Builds A1–A8, estrutura comum, I1 na GPU no A8 | A8 validado na placa; demais escritas |

---

## 3. Pendências do P3 (próximos passos)

0. **I5 / `inf_i5`: precisão mista no Whisper.** **Sugestão anotada (02/12/2026), não feita:** recompilar o decoder (e, se preciso, o encoder) do Whisper em **precisão mista**. No `compilar_baixa_memoria.py`, depois do `parse_from_file`, percorrer a rede e pôr em FP32 as camadas de normalização (LayerNorm/`INormalizationLayer`), `Reduce`, `Pow` (elementwise) e `Softmax` (`layer.precision` e `set_output_type` em `trt.float32`, com `BuilderFlag.OBEY_PRECISION_CONSTRAINTS`, ou `PREFER_…` se a primeira falhar), mantendo o resto em FP16. Motivo: em FP16 o português entra em repetição até 448 tokens, e em FP32 (ONNX no notebook) o mesmo código para certo; o TensorRT avisa overflow de LayerNorm em FP16. Custos: outra janela de manutenção na placa (tela e VS Code desligados, `--parar-ods`, ~20–30 min); engine um pouco maior e mais lenta; a memória da compilação pode voltar a apertar. Alternativa: decoder inteiro em FP32 (mais garantido na qualidade, mais provável de não caber). Validar com `./inf_i5.sh testar` e conferindo o texto, não só se há texto. Também vale para o `p2-build` do SIS-1.
0. **Feito em 28/11** (todos os testes passaram). Sobra: liberar disco (imagens `ods-i9:8ae3933…`, `ods-i7-gpu:1441bbb…`, volumes `ods-inf_i7-*`) e rodar `validacao/inf/testar-inf-repos.sh`. Texto antigo:
   `git pull`, `./ods.sh trocar inf`, `./inf.sh testar`, `validacao/inf/testar-inf-repos.sh`; remover a
   imagem órfã `ods-i9:8ae3933…` e os volumes `ods-inf_i7-*` se faltar disco. As `inf_a1` e `inf_a2`
   sobem pela primeira vez na placa nessa troca, e a `inf_a8` constrói o I7 `9e24056` (~1,9 GB: conferir o disco;
   a `ods-i7-gpu:1441bbb…` sai depois de o `./inf_a8.sh testar` passar).
0. **Recados novos (§5.1):** MOD-1 (A3/A5 sem `START`; um modelo por vez não é bloqueio, 30/11), VER-4 (P5, Silero, librosa),
   SIS-2 (P5 sem serviço), VER-2 (socket `/tmp/VER2`), VER-3 (calibração das câmeras do A5), INV-2
   (`pyarrow`/`mediapipe`), VER-5 (mesclar a `development` do I7, que o P3 já usa). Escrever e enviar com o usuário.
0. **`inf_a8` de pé na placa (27/11):** comprimir e copiar para o notebook (`builds/inf_a8/guardar-no-notebook.sh`, no notebook); trazer o `./inf_a8.sh testar`.
1. **Infs na placa: feito em 27/11** (PASSOU 8/0/2). Sobras:
   - imagens órfãs `ods-i4:503f64b…`, `ods-i4-server:503f64b…` e `ods-i4-video:p3-1` (remover à mão só se o
     usuário quiser); os clones `i4`/`i5` já feitos em `SRC_DIR` ficam (o `inf.env` não os lista mais);
   - na placa: `git stash` com o I5 `4d79472` religado à mão (não portado: contraria a decisão e o I5
     devolve transcrição falsa), `builds/i5/` staged sem commit, backups `*.bak-*`, `inf.local.env.placa`
     (a lib não lê) e `builds/inf/.docker-compose.yml.swp`;
   - ~~`ods.i6.image_analysis` com ~625 mil mensagens na nuvem~~: **não é da placa** (02/12): a `inf_a2` só
     publica `ods.i6.code_read`; é um analisador de imagem rodando fora (a VER-2 limitou na `develop` `ffc2043`).
2. **Fechar o teste do P4:** trazer `resultados/p4-i1-*.txt` e a faixa de `frame_index`; rodar
   `./inf_a4.sh p4 --desfazer`; copiar a evidência para `validacao/inf_a4/evidencias/`.
3. **Evidências da `inf_a4`:** copiar `aceite-inf_restrita-20261125-161228.txt` e `-162407.txt` da placa
   para `validacao/inf_a4/evidencias/`.
4. **Recado à MOD-1** (a fazer): o I1 ler o `received_at_*` quando o `timestamp` do P4 vier nulo, e
   combinar o relógio (o I1 converte como `CLOCK_MONOTONIC`, e o P4 usa `CLOCK_MONOTONIC_RAW`).
5. **Recado à VER-4 (I5):** escrito em 27/11 (§4.2); falta enviar.
6. **Teste de ponta a ponta com o A4 real:** criar uma partida no A4 e contar `ods.i1.detections` →
   `ods.i2.tracks` → `ods.s1.position` na nuvem.
7. **Guardar a `inf_a4` no notebook:** de casa, só se `ssh ods@200.17.66.56` responder.
8. **A2:** alterações de 17/11 sem commit (`builds/a2`, `validacao/a2`).
9. **Placa:** decidir com a SIS-1 sobre MAXN SUPER e `jetson_clocks` permanente.
10. Volume órfão `ods-inf_restrita_i3-registro` na placa (pequeno; remover só se o usuário pedir).
11. Tag `a8-cadeia-v1`: proposta, a conferir com o usuário.
12. Opcional, cadeia da 6c: validar pelo contrato central (B4/B1) e compor o P4 na `inf_a4`.

---

## 4. Mensagens às equipes

| Data | Para | Assunto | Estado |
|---|---|---|---|
| 27/11 | SIS-2 (P4) | `timestamp` nulo no modo arquivo | Escrita (§4.1); envio com o usuário |
| — | MOD-1 (I1) | I1 com `timestamp` nulo do P4; relógio MONOTONIC × MONOTONIC_RAW | A fazer (decisão de 27/11) |
| 27/11 | VER-4 (I5) | Imagem da Jetson devolve transcrição fixa | Escrita (§4.2); envio com o usuário |
| 26/11 | TRA-2 (P6) | O que falta no P6 (quadros, gravação real, SEEK/RESTART, broker) | Lista pronta; recado não escrito |
| 24/11 | INV-2 (I4) | Teto para o `pyarrow` (ex.: `17.0.0`), `mediapipe` sem versão | Sugerido; **sem mudança no repo até 27/11** |

### 4.1 SIS-2: `timestamp` nulo no modo arquivo (27/11)

> **Assunto: P4 no modo arquivo envia `timestamp` nulo, e o I1 passa a usar a hora da leitura como `captured_at`**
>
> Testamos o P4 (`/home/sys2/SIS-2/p4`, modo `video` com `INV1.mp4`) alimentando o I1 pela memória
> compartilhada, na Jetson, em 27/11 às 01:18 UTC. A ligação funcionou: o I1 leu 150 quadros e adotou o
> `source_id` (`file_INV1`) e a sessão do P4.
>
> - No modo arquivo, o P4 envia `"timestamp": null` em todos os quadros, no cabeçalho da memória
>   compartilhada e no `ods.p4.frame`. A causa está em `src/p4.py`, no ramo
>   `timestamp_origin == "file_playback_raw"` (`captured_at_ns = None`). As câmeras preenchem o campo.
> - O I1 lê só o `timestamp`; quando ele vem nulo, usa a hora da leitura como `captured_at`. O tempo que
>   desce pela cadeia (I1 → I2 → S1 → A4) deixa de ser o do quadro, e o A4 já precisou de contorno
>   próprio (`A4_RELOGIO_QUADRO`).
> - Sugestão: no modo arquivo, preencher `timestamp` com o instante de entrega (o código já tem
>   `frame.timestamp_ns` e `received_at_ns`), opcionalmente com `"timestamp_origin": "file_playback"`, e
>   documentar o relógio do campo. Se preferirem manter `null`, avisem, para combinarmos com a MOD-1.
> - O P3 não alterou nada no P4 nem na pasta de vocês.

### 4.2 VER-4: I5 na Jetson devolve transcrição fixa (27/11)

> **Assunto: I5 `4d79472` na Jetson publica transcrição fixa, sem Whisper e sem GPU**
>
> Conferimos o I5 da `main` (`4d79472`, 25/11). A troca do `Dockerfile.jetson` para
> `nvcr.io/nvidia/l4t-tensorrt:r10.3.0-runtime` resolve a base de JetPack 5, e é a mesma base que o I1
> já usa na placa. Mas, com o PyTorch e o Transformers fora do `requirements.txt`, a transcrição deixa
> de existir na imagem:
>
> - O `src/p2_runtime.py` é uma implementação local da interface do P2, não a biblioteca do SIS-1. Sem
>   PyTorch, `_create_local_whisper_backend` devolve `None`, e o `infer` cai em
>   `_default_engine_execution`.
> - Essa função devolve sempre o texto **"Transcrição processada via engine acelerado P2"**, com uma
>   confiança calculada pela energia do áudio (0,55 a 0,96). Ou seja, a imagem publicaria em
>   `ods.i5.transcript` um texto fixo com aparência de resultado real, e não usa GPU nem TensorRT.
> - O pacote real do P2 não é instalado. A versão 0.2.0a3 já traz Whisper (veja `ods-26-2/p2`,
>   `docs/guia-rapido.md`).
>
> Sugestões:
> 1. Usar o P2 do SIS-1 (instalar o wheel na imagem) para o Whisper na GPU, com a engine publicada
>    pelo B5/P2. Ou, enquanto ele não estiver pronto, manter o Whisper local em CPU na imagem.
> 2. Quando nenhum backend real carregar, **falhar** (erro na partida ou `ERROR` no evento), em vez de
>    publicar o texto fixo.
> 3. Fixar as versões do `requirements.txt` (hoje todas `>=`) e permitir trocar o broker por variável de
>    ambiente (hoje `34.66.235.91:9093` fica fixo no YAML e no código).
>
> Enquanto isso, o P3 mantém o I5 fora da build de inferências da placa. O P3 não alterou nada no
> repositório de vocês.

---

## 5. Levantamento de 27/11: as inferências frente aos repositórios

Commits fixados na `inf` × ponta atual de cada repositório:

| I | Fixado | Repo | O que mudou | Pendência antiga |
|---|---|---|---|---|
| I2 | `5283d60` | `5f4957c` (25/11) | Só o `HOW_TO_RUN.md` (roteiro da Jetson, Kafka da nuvem) | — |
| I3 | `c3d876e` (`inf`) / `0a7f944` (`inf_a4`) | `0a7f944` | Só documentação | — |
| **I4** | `503f64b` | `503f64b` | **Nada desde 17/11** | **Nenhuma resolvida:** `pyarrow>=15` sem teto (com `numpy<2`, 3 testes falham), `mediapipe>=0.10.14` sem versão fixa, `webcam.py` só abre câmera por índice, repo `s6` vazio |
| **I5** | `d7b1379` | `4d79472` (25/11) | `Dockerfile.jetson` passou para `l4t-tensorrt:r10.3.0-runtime` (JetPack 6, a mesma base do I1, já na placa); PyTorch e Transformers saíram do `requirements.txt` | Base JetPack 5: **resolvida**. **Novo defeito:** veja abaixo |
| I6 | `86ae5d7` | `89143c9` (25/11) | Lê o P4 pela memória compartilhada (`I6_SOURCE_MODE=video\|camera\|ambos`), além do TCP; `I6_TEST_MODE=false` no exemplo | "Espera socket TCP que o P4 não oferece": **resolvida em parte** (falta testar) |
| I7 | `1441bbb` | igual | — | Não lê o P4 |
| I8 | `051851f` | igual | — | Sem modelo treinado (mocks) |
| I9 | `8ae3933` | igual | — | Sem Dockerfile |

**I5, defeito novo (`4d79472`):**
- O `src/p2_runtime.py` do I5 **não é o P2 do SIS-1**: é uma imitação local da interface.
- Sem PyTorch na imagem, o "Whisper local" não carrega, e o `infer` cai em `_default_engine_execution`.
  Essa função devolve sempre o texto **"Transcrição processada via engine acelerado P2"**, com uma
  confiança calculada pelo volume do áudio.
- Ou seja: a imagem nova da Jetson publica transcrições falsas e não usa a GPU nem o TensorRT. O
  `d7b1379` ainda transcrevia de verdade, na CPU.
- Também: o broker padrão da nuvem continua fixo no YAML e no código, as dependências não têm versão
  fixa (`>=`), e o pacote real do P2 (0.2.0a3 já traz Whisper) não é instalado.

### 5.1 Revisão de 27/11 (tarde): falhas encontradas por componente

Tabela completa, com solução sugerida: [`situacao_componentes.md`](situacao_componentes.md).

| Componente | Falha | Impede subir? |
|---|---|---|
| I1 (MOD-1) | (corrigido em 30/11: um modelo por vez não é bloqueio, os testes são separados) Só o A4 pede o I1: no teste do A5/A3 o P3 pede o VER3/VER6. O `INV1.mp4` (32 s) encerra a sessão do A4, que depois fica sem detecções | Não; impede atender o A3 e o A5 |
| I3 (INV-1 / VER-3) | O A5 `fe2b9a1` lê `ods.i3.calibration` por câmera, mas ninguém calibrou as câmeras dele | Não |
| I4 (INV-2) | `d6a2185` (modelo final) sem teto no `pyarrow` (3 testes falham) nem versão do `mediapipe`; o ao vivo só recebe webcam (o `ao_vivo_local.py` não abre arquivo) | Fora da build |
| I5 (VER-4) | `aabe73b` corrigiu a transcrição falsa (recado de 27/11 atendido), mas precisa de **P5 de pé** (o repo `p5` só tem um script de gravação) e das engines do Whisper; sem torch o VAD cai para energia (sem Silero): 2 testes falham; 2 testes pedem `librosa`, não declarado. Notebook: 30/34 | Fora da build; o P5 impede |
| I6 (VER-2) | No modo P4 a `main` procura `/tmp/VER2` (o P4 cria `/tmp/p4_file_shm`); chave AES do A2 da nuvem não confirmada; `ods.i6.image_analysis` com ~625 mil mensagens. Suíte nova `test_i6.py`: 18/18 no notebook | Não |
| I7 (VER-5) | `development` (`9e24056`, validador e ao vivo) não mesclada na `main`; `VER5.mp4` com placas estrangeiras | Não |
| I8 (VER-1) | Sem modelo nem imagens: os eventos da `inf_a1` são sintéticos | Não |
| I9 (VER-3) | `249ac83` OK (138/138 no notebook); só publica quando o I1 roda VER3/VER6 | Não |
| P5 (SIS-2) | Sem serviço (nem memória compartilhada nem Kafka) | Sim, para o I5 |
| P3 | `testar-inf-repos.sh` da `inf` dava R-I2 FALHOU desde 27/11 (o I2 saiu do compose da `inf`) e dizia que o I6 não tinha suíte: **corrigido** | — |

---

## 6. Resultados e evidências

| Data | Build | Resultado | Onde |
|---|---|---|---|
| 03/12 23:39 | `inf_a1` (nuvem, I8 `02f41dc` real, I1 `0aa2c55`) | PASSOU 7, FALHOU 0: 467 eventos válidos; latência I1 → I8 p50 65 s (fila; 116 ms/peça na CPU) | `validacao/inf_a1/evidencias/aceite-inf_a1-20261203-233536.txt` |
| 03/12 22:46 | `inf_a4` (nuvem, I1 `0aa2c55`) | PASSOU 10, FALHOU 0: 150/150, `-fp16`, 0 reinícios | `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-224515.txt` |
| 03/12 | `inf_a4` (nuvem, I1 `768881c`, prefetch) | PASSOU 10, FALHOU 0: 150/150, `-fp16`, 0 reinícios; 1ª sessão 150 quadros em 10,2 s (com carga), infer 18,8 ms | `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-120016.txt` |
| 03/12 | `inf_a4` (nuvem, I1 `3b2a9cc`, antes da troca de branch) | PASSOU 10, FALHOU 0: 150/150 detecções e trilhas, `-fp16`, 0 reinícios; log do I1 ainda vazio na leitura do script | `validacao/inf_a4/evidencias/aceite-inf_a4-20261203-092214.txt` |
| 01/12 | `inf_a1` (nuvem, depois da queda de energia) | PASSOU 3, FALHOU 0: I8 de pé, 0 reinícios, 4/4 no validador do A1 (eventos sintéticos) | `validacao/inf_a1/evidencias/aceite-inf_a1-20261201-181656.txt` |
| 01/12 | `a8_min` (nuvem, grupo `A8-acesso-jetson`, sobre o I7 da `inf_a8`) | PASSOU 9, FALHOU 1 (T-A3: Expo em 8081 sem resposta, HTTP 000); decisão `OXG8134 -> negado (nao_cadastrado)` | `validacao/a8_min/evidencias/aceite-a8_min-20261201-180316.txt` |
| 27/11 | `inf_a8` (nuvem, `cam0.mp4`) | PASSOU 5, FALHOU 0, AVISO 0: 9 placas válidas, `-fp16`, 0,1 s, RAM 3,8 GB livres | `validacao/inf_a8/evidencias/aceite-inf_a8-20261127-020650.txt` |
| 27/11 | `inf_a8` (nuvem) | PASSOU 1, FALHOU 3, AVISO 1: I7 de pé, sem placa publicada em 300 s | `validacao/inf_a8/evidencias/aceite-inf_a8-20261127-014819.txt` |
| 27/11 | `inf` sobre a `inf_a4` (nuvem) | PASSOU 8, FALHOU 0, AVISO 2 (I4, I5 fora); I7 `-fp16`; I1 sem reinício; RAM 3,9 GB livres | `validacao/inf/evidencias/aceite-inf-20261127-005013.txt` |
| 27/11 | `inf_a4` + P4 | P4 → I1: 150 detecções e 150 trilhas; sessão e `source_id` do P4 propagados; I1 perdeu ~616 quadros na partida (~13,5 s de carga) e processou ~18 quadros/s com o P4 a 30 | Logs trazidos pelo usuário (relatório `.txt` pendente) |
| 25/11 | `inf_restrita` (nuvem) | PASSOU 10, FALHOU 0 | Na placa: `resultados/aceite-inf_restrita-20261125-162407.txt` |
| 25/11 | `inf_restrita` (placa) | PASSOU 10, FALHOU 0 | Na placa: `resultados/aceite-inf_restrita-20261125-161228.txt` |
| 25/11 | `inf` | PASSOU 9, FALHOU 0, AVISO 1 | `validacao/inf/evidencias/aceite-inf-20261125-080428.txt` |
| 24/11 | suítes das equipes (`inf`) | I1 45/46, I2 35, I3 33, I8 139, I9 130; I4 74/77 | `validacao/inf/evidencias/inf-repos-20261124-2228.txt` |
| 24/11 | `i1` | PASSOU 16, FALHOU 0, AVISO 1 | `validacao/i1/evidencias/aceite-i1-20261124-011649.txt` |
| 18/11 | `a5` | PASSOU 9, FALHOU 2, BLOQUEADO 1, AVISO 1 | `validacao/a5/evidencias/aceite-a5-20261118-131217.txt` |
| 14/11 | `a8` | PASSOU 11, FALHOU 2 (C14, C18), BLOQUEADO 3, AVISO 2 | `validacao/a8/evidencias/aceite-a8-20261114-175800.txt` |
| 14/11 | I1 (GPU) | 25 quadros/s (64 com `jetson_clocks`); suíte 39/40 no serviço | `validacao/i1/evidencias/` |

**Tag:** `a8-minimo-v1`.

---

## 7. Pendências com as equipes (resumo; a tabela completa está no CLAUDE.md §8)

- **SIS-2 (P4):** `timestamp` nulo no modo arquivo; socket e `source_id` fixos no código; envelope fora
  da 6c; P5 e P7 sem serviço.
- **MOD-1 (I1):** fim do vídeo com código 1; sem sinal de "pronto" ao P4; `ods.i1.command` sem contrato;
  erros que derrubam a fila; tratar o `timestamp` nulo do P4.
- **VER-4 (I5):** a transcrição falsa saiu no `aabe73b` (27/11); faltam o P5, as engines do Whisper, o
  Silero sem torch e o `librosa` nos requirements (§5.1). O recado de 27/11 (§4.2) já não precisa ser enviado como está.
- **INV-2 (I4):** `pyarrow` e `mediapipe` sem versão fixa (o `d6a2185`, de 27/11, trouxe o modelo final, mas não fixou as versões).
- **MOD-1 (I1):** o A3 e o A5 não mandam `START` (o P3 pede no teste deles); um modelo por vez não é bloqueio (30/11).
- **SIS-2 (P5):** sem serviço (conferido de novo em 01/12: repo parado desde 04/11, só script de gravação de 6 s em WAV). Desde 01/12 o P3 o simula na `inf_i5`.
- **VER-4 (I5), 01/12:** `P2_BACKEND=trt` e `/usr/lib/python3.10/dist-packages` no `PYTHONPATH` do `Dockerfile.jetson`/`1_principal`; consumidor de memória compartilhada que reconecte; `librosa` e envelope do B1 no `mock_p5_producer.py`.
- **SIS-1 (P2), 01/12:** engines do Whisper (o `fddf028` nunca rodou na placa); backend ORT do 0.2.0a3 × `onnxruntime` 1.20.1.
- **TRA-2 (P6):** não entrega quadros nem grava de verdade.
- **TRA-1 (B3):** Kafka da turma sem `restart` e sem autenticação; o da nuvem já caiu (23 e 25/11).
- **VER-6 (S2):** S2 fora do Kafka (bloqueia A3 e A5 nos eventos).

---

## 8. Histórico deste arquivo

- **09/12/2026 (3):** A6 `184228b` (Blender na imagem; contorno do `ybot.fbx`; T-A6G).
- **09/12/2026 (2):** cadeia do A6 no S6 `330d69b` (léxico de 94) e no I4 `b8b1ba0` (calibrado com expressões).
- **09/12/2026:** cadeia do A6 travada no Kafka da placa (guarda no `a6.sh`/`inf_i4.sh`, broker explícito nos testes).
- **08/12/2026 (4):** evidência trazida pelo usuário: `./a6.sh testar` de **04/12 09:51** (placa, Kafka da placa; A6 `534db9c`, S6 `6cac9d6`, I4 `d003f95` modelo geral) **PASSOU 12, FALHOU 0, AVISO 3** (T-A6M tela com o S6 simulado; T-A6P P4 simulado sem `ods.session.started`; T-QW nenhuma frase fechada). Cadeia inteira: P4 simulado (6856 quadros do `INV2.mp4` + 90 pretos) → I4 (32 sinais, 129 marcadores; quase tudo `DESCONHECIDO`, 1 `AMARELO` 0,81) → A6 (32 recebidos, 0 descartados); A6 → S6 real (257 quadros) → A6, trajetória real copiada (T-A6T). É a versão de 04/12, não a de 08/12 (A6 `9b6f0fa`, S6 `1f71c26`, I4 `4252c0a` calibrado), ainda não rodada. Arquivo: `validacao/a6/evidencias/aceite-a6-20261204-095125.txt`.
- **08/12/2026 (3):** placa: `inf_a8` de pé no I7 `d7e39ed` (imagem já existia), `source_id` `12312312312312/cam-entrada`, Kafka da nuvem; log: `[MOSAICOS] envio ao A8 ligado` e `Mosaicos enviados ao A8: 9 (falhas: 0, descartados: 0)` em cada volta. Falta o `./inf_a8.sh testar` e conferir o Relatório/Estatísticas no A8 da nuvem (VER-5).
- **08/12/2026 (2):** `inf_a8` no I7 `main` `d7e39ed` (envio opcional dos mosaicos ao A8: `MOSAICO_ENVIO_URL`/`MOSAICO_TOKEN` no compose, valores no `inf_a8.local.env`, fora do Git), `I7_SOURCE_ID=12312312312312/cam-entrada` (o envio exige CNPJ). Só notebook (YAML, `bash -n`, código do I7 conferido); na placa: `./inf_a8.sh` (imagem nova `ods-i7-gpu:d7e39ed`) e `./inf_a8.sh testar`.
- **08/12/2026:** cadeia do A6 atualizada (A6 `9b6f0fa`, S6 `1f71c26`, I4 `4252c0a` calibrado) e subida mais rápida (base do I4, tag reaproveitada, `preparar-codigo` e `kafka-topicos` mais leves). Só notebook.
- **05/12/2026 (9):** placa: decoder misto COMPILADO depois do esvaziamento do cache (166 s). Encoder e decoder em precisão mista; jfk.wav certo, conf 0,912, GPU 830 MB. Falta o `testar` (T-I5Q).
- **05/12/2026 (8):** swap de 2 GB não resolveu (decoder misto, mesma falha). Causa provável: só 2 GB livres de fato (3,8 GB em cache de arquivos, que o NvMap não toma). Correção: cache esvaziado sempre antes de compilar e ONNX soltos do cache pelo compilador. Não rodado na placa.
- **05/12/2026 (7):** pedido: tentar o decoder misto com swap. `./inf_i5.sh engines --swap[=GB]`: swap temporário em disco só durante a compilação, apagado no fim com `fstrim`; tamanho limitado pela regra dos 4 GB livres (com 7 GB livres, 1 GB). Não rodado na placa.
- **05/12/2026 (6):** `inf_i5` no I5 `1b6ae3e` (só Python: corte de frases repetidas no decodificador e no texto, aliases de "Lexie"); conferido no notebook (pyflakes, corte com textos da placa); falta rodar na placa.
- **05/12/2026 (5):** decoder misto falhou de novo com 5,7 GB (mais memória que o FP16 puro); encoder misto sozinho não corrigiu o texto. Parado por decisão do usuário; swap temporário em disco anotado para depois. Passo a passo de teste da cadeia do A7 entregue.
- **05/12/2026 (4):** placa, `engines --mista`: encoder compilado em precisão mista (187 camadas FP32); decoder falhou por falta de memória (a mesma alocação de 386 MB de 01/12), não pela precisão. Na placa: encoder misto + decoder FP16. Próximo: testar assim e recompilar o decoder com a tela e o VS Code desligados. Log em `validacao/inf_i5/evidencias/`.
- **05/12/2026 (3):** Whisper em precisão mista (pedido do usuário): `./inf_i5.sh engines --parar-ods --mista` recompila encoder e decoder em FP16 com LayerNorm e Softmax em FP32 (`compilar_baixa_memoria.py --precisao mista`); teste novo T-I5Q confere o texto do `audio4.ogg` (palavras esperadas e repetição). Conferido no notebook no grafo ONNX real (só LayerNorm e Softmax marcados) e com `tensorrt` falso; o efeito no texto só na placa. Troca para o P5 real confirmada: `./inf_i5.sh p5-sim parar` + produtor da SIS-2, sem mudar o I5.
- **05/12/2026 (2):** limpeza das builds `a6`, `inf_i4`, `inf`, `inf_a1`, `inf_a2`, `inf_a8`, `inf_a4` entregue ao usuário (sem Kafka da turma, sem `l4t-*`; a imagem do I1 fica pela build permanente). `inf_i5` no I5 `266c658`, com o P5 simulado reescrito para entregar exatamente o formato do P5 real (`produtor_shm_ring.py`, `ba277fd`; anel `jetson_audio_ring_shm`, 44,1 kHz, `ipc: host`); conferido no notebook com o consumidor do I5. Falta rodar na placa.
- **05/12/2026:** pedido: só o que o A7 (nuvem) precisa na Jetson, demais imagens fora, engines mantidas. Análise: A7 `e88e4c8` consome só `ods.i5.transcript` (métricas locais, sem S5; Ollama vai com o A7 na nuvem) → na placa ficam I5 (`266c658`, GPU) + P5. Engines do Whisper valem. Falta decidir P5 real × simulado.
- **04/12/2026:** porta 8080 conferida do notebook (rede do lab): nada escuta na 8080 da Jetson (172.18.4.56 recusa); pelo 200.17.66.56 nenhuma porta responde (nem 22/9094): inconclusivo de dentro da rede.

- **03/12/2026 (noite):** `inf_a4`: I1 vê o `/tmp` da placa (só leitura) por padrão, para ler o socket do P4 nativo; conferência do socket no `status`.
- **03/12/2026 (noite):** I1 da `inf_a4` e do `builds/i1` no `0aa2c55` (`app-industry` 1.1.0, `realtime_sync` corrigido); falta construir na placa.
- **03/12/2026 (noite):** 1º `./a6.sh testar` na placa 8/2/2 (A6 ↔ S6 ok; I4 sem sinais); cauda de quadros pretos no P4 simulado.
- **03/12/2026 (noite):** `a8_min` removida; `a6` refeita (A6 + S6 sobre a `inf_i4`, Kafka da placa, `INV2.mp4`); `inf_i4` no I4 `d003f95` e no Kafka da placa. Validado só no notebook.
- **03/12/2026 (tarde):** análise da cadeia do A6 só na Jetson (I4 `d003f95`, S6 `6cac9d6`, A6 `f9bd2d8`; S4 sem mudança). S6 pronto; A6 usa o mock interno na tela; perfil `jetson` do I4 quebra na partida; chave da API Qwen3 pública no repositório do A6. Aguardando decisões do usuário.

- **02/12/2026 (noite):** reanálise do I5 e do P5. I5 `3ecb7fa` e P5 `ba277fd` falam o mesmo formato (anel `jetson_audio_ring_shm`); simulado no notebook: 669 blocos, 0 saltos. Pytest do I5: 36/37. Achado: o I5 apaga o segmento do P5 ao sair (`resource_tracker`, Python 3.10) e fica surdo ao reiniciar; o mesmo vale para o `p5_sim` da `inf_i5`. Reamostragem bloco a bloco com ruído nas emendas. `inf_i5` segue em `aabe73b`: refixar fica com o usuário.
- **02/12/2026:** I1 da `inf_a4` (e do `builds/i1`) passa para a branch `feat/cpu-gpu-prefetch` `768881c` (prefetch CPU/GPU); falta construir e testar na placa.
- **02/12/2026:** I9 vai rodar na nuvem: parar o da placa com `docker stop ods-inf-i9-1` (imagem mantida). Tirar da `inf` de vez ainda não feito.
- **01/12/2026 (noite):** a resposta da VER-5 confirma o desenho da `a8_min`, que já cobre os 4 passos do e-mail. Entraram no journal a linha da `a8_min` na tabela de builds, o endereço externo `200.17.66.56` e a placa de exemplo `OVK7900` para a demonstração.
- **01/12/2026 (noite):** limpeza de disco na placa: 4,2 → 12 GB livres.
- **01/12/2026 (18h20):** `inf_a1` conferida depois da queda de energia: 3/0/0 no Kafka da nuvem; VER-1 roda, com eventos sintéticos.
- **01/12/2026 (noite):** confirmado o nome da pasta das engines no `p2-build`; build `inf_i5` (I5 na GPU + P5 simulado), base opcional da `inf`; validada só no notebook.
- **01/12/2026 (18h):** `a8_min` rodada na placa: 9/1 (T-A3, interface Expo sem resposta, em diagnóstico). O clone `/opt/ods/p3` está na branch `provas` de outra pessoa (commit local `11fb3b2`, sem push); o A8 roda a partir de um worktree da `main` em `/opt/ods/p3-main`.
- **01/12/2026 (noite):** I7 `main` `7cd86d2`: só docs além do `9e24056` → não refazer a imagem. I4 `main` `29ddb21` (modo CALIBRADO por DTW): **não pronto** — importa `abrir_fonte`, que não existe no repo (ImportError), e nenhuma calibração commitada; requirements sem mudança. `situacao_componentes.md` atualizado (I7 e I4).
- **01/12/2026 (noite):** I5 × P2: a única pendência são as engines do Whisper (decoder não compilou na placa em 05/11; correção `fddf028` não testada).
- **01/12/2026 (noite):** `p5` relido: continua sem serviço (só gravação de 6 s em WAV, sem Kafka nem memória compartilhada); nenhum outro repo implementa o P5.
- **01/12/2026:** e-mail da VER-4 (I5): resposta redigida. Bloqueio principal no P5 (SIS-2) e nas engines do Whisper (SIS-1/P3); da VER-4, Silero sem torch e `librosa`. I5 `main` segue `aabe73b`, `p5` só com script.
- **01/12/2026 (tarde):** Docker religado na placa, I7 da `inf_a8` de pé de novo (usuário respondeu à VER-5); `a8_min` commitada para rodar na Jetson.
- **01/12/2026:** e-mail da VER-5 analisado (conferido nos repos): I7 e A8 mesclados na `main` (I7 `7cd86d2`, só docs além do `9e24056`, mantido na `inf_a8`; A8 `c2fe14c`); pendências da VER-5 atualizadas (CLAUDE.md §8, `faltaA8.md`, `situacao_componentes.md`); nova build `builds/a8_min` (MySQL, backend e frontend do A8 sobre o I7 da `inf_a8`, Kafka da nuvem com grupo `A8-acesso-jetson`) para sexta; ainda não rodada na placa.
- **01/12/2026:** Docker parado na Jetson após reinício (~22:00 de 30/11): docker, docker.socket e containerd estão `disabled`; disco 5,9 GB livres. Em diagnóstico (data-root e quem desabilitou).
- **30/11/2026:** I1 com uma equipe por vez deixa de ser bloqueio; A5/A3 prontos na parte da placa com o P3 disparando o I1.
- **28/11/2026:** inf e inf_aX validadas na placa (nuvem); evidências; A's prontos atualizados.
- **27/11/2026 (noite):** regra da branch mais apta (I7 `development` na `inf_a8`); A's prontos em `situacao_componentes.md` §4; commit.
- **27/11/2026 (tarde):** `inf` sobre as builds da nuvem; revisão sob demanda × contínuo; `situacao_componentes.md`; §5.1.
- **27/11/2026:** build `inf_a8` (I7 contínuo para o A8).
- **27/11/2026:** I4/I5 fora também do `inf.env`; `inf/guardar-no-notebook.sh`.
- **27/11/2026:** `inf` validada na placa no arranjo novo (PASSOU 8/0/2).
- **27/11/2026:** I4 fora da build `inf`; tudo de 27/11 commitado ("inf: roda sobre a inf_a4…").
- **27/11/2026:** decisões para levantar as infs aplicadas; recado à VER-4.
- **27/11/2026:** criado (pedido do usuário), com o estado até o levantamento das inferências.
