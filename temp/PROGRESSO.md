# Progresso — builds ODS (P3)

## Estado atual
- Aplicação em foco: (05/12) A7 da nuvem: na placa só a inf_i5 (I5 266c658 + P5 simulado igual ao real), escrita e simulada no notebook; limpeza das outras builds entregue ao usuário
- Fase: (05/12) inf_i5 no I5 266c658 com P5 simulado igual ao real: notebook ok, placa pendente. Antes: inf_i5 escrita e simulada no notebook (sem commit, não rodada na placa); a8_min commitada; Docker religado, I7 da inf_a8 de pé (usuário, 01/12)
- Último resultado: (02/12 noite) reanálise I5 3ecb7fa + P5 ba277fd: compatíveis (simulação, 0 saltos); pytest I5 36/37; defeito resource_tracker (I5 apaga o segmento do P5 ao sair, vale p/ p5_sim); reamostragem bloco a bloco com ruído nas emendas. Nada alterado nas builds. (01/12 noite) I7 7cd86d2 só docs → sem rebuild; I4 29ddb21 não pronto (abrir_fonte inexistente, sem calibrações). Antes: inf 8/0/2, inf_a8 5/0/0 (I7 9e24056), inf_a2 5/0/0, inf_a1 3/0/0; tudo running, 0 reinícios; evidências versionadas; situacao_componentes.md, journal e CLAUDE.md atualizados (sem commit)
- Próximo passo: (05/12) commit/push da inf_i5 (usuário); na placa: saída da limpeza, ./inf_i5.sh e ./inf_i5.sh testar, remover ods-i5-gpu:aabe73b. Antes: (04/12) inf_a4 com I1 0aa2c55 PASSOU 10/0/0 na placa; falta conferir o /tmp no i1 (./inf_a4.sh status) e ./inf_a4.sh p4 com o P4 tocando; commit da evidência (usuário). Antes: (03/12 noite) na placa, junto com o I1 0aa2c55: ./inf_a4.sh recria o i1 com /tmp:/tmp:ro; ./inf_a4.sh status (socket + montagem); com o P4 tocando, ./inf_a4.sh p4. (03/12 noite, I1 0aa2c55) na placa: ./inf_a4.sh (imagem ods-i1-gpu:0aa2c55 + engine app-industry-1.1.0, ~7 min; df/prune/fstrim) e ./inf_a4.sh testar; depois ./inf_a1.sh testar. Commit pendente (usuário). Antes: (03/12, I8) na placa: ./inf_a1.sh (constrói ods-i8-servico; df antes/depois, builder prune, fstrim) e ./inf_a1.sh testar com a inf_a4 de pé (guia validacao/inf_a1); devolver a latência à VER-1; confirmar com a VER-1 o I8_ARTIFACT_VERSION. Commit pendente (usuário). Antes: (03/12 noite) na placa: a8_min/limpar.sh --imagens ANTES de atualizar o p3-main; depois ./a6.sh e ./a6.sh testar (guia validacao/a6/GUIA-BUILD-A6.md). Commit pendente (usuário). Antes: (03/12) medir o I1 768881c com 2 sessões de 900 quadros (./inf_a4.sh i1 INV1 900, duas vezes) e decidir se remove a imagem ods-i1-gpu:3b2a9cc; sugestão pendente: kafka-topicos com tentativas e só aviso. Outros (02/12): build a6, refixar I5/P5 real na inf_i5, I8 piece_analysis na inf_a1, I4 fb0c0fc na inf_i4; Whisper em precisão mista
- Bloqueios / perguntas abertas ao usuário: disco 12 GB livres desde a limpeza de 01/12 (era 4,2 GB); clone da placa na branch "provas" (commit local 11fb3b2) — decidir; commit da inf_i5 — decidir; chave AES do A2 da nuvem = a de teste (02/12, web-app fixo); quem publica ods.p5.audio_chunk; P5 sem serviço (relido 01/12): simulado na inf_i5, recado à SIS-2 pendente; i6.image_analysis não é da placa (02/12); builds/a2 com alterações antigas sem commit
- Continuidade: journal.md (raiz) = retrato do projeto, atualizar a cada pedido; situacao_componentes.md (raiz) = estado por componente da inf.

## Registro

> Entradas de 13/11 a 18/11/2026 arquivadas em [PROGRESSO-arquivo-2026-11-27.md](PROGRESSO-arquivo-2026-11-27.md).

### 2026-11-23 — pedido: build dedicada ao I1 (sempre pronto na Jetson) + guia de teste
- Pedido do usuário: ler o feito (sobretudo A8), preparar build especial só do I1, analisar as mudanças novas do repo, guia de teste. Será usada junto com uma futura build "todas as inferências do plano".
- Máquina: "argenti" (computador do usuário, não a Jetson): só edição e validação local.
- I1 develop andou: cb5c381 → 3b2a9cc (20/11, girafinos). Novo: I1/detector/orchestrator.py + I1/run_orchestrator.py (daemon FIFO que escuta ods.i1.command; START/STOP/HEARTBEAT; 1 modelo por vez no P2, release antes do load; TTL padrão 60 s sem heartbeat; force=true preempta), serviço i1-orchestrator no compose do I1 (ipc host, network host, /tmp:/tmp), tests/test_orchestrator.py. Dockerfile.jetson e pipeline/ingestão NÃO mudaram.
- Perfis fixos no código: INV1/A4 app-sports-1.2.0 (1280, ball), VER1/A1 app-industry-1.0.0 (peca), VER3/A5 app-epi-1.0.0, VER5/A8 app-plates-1.0.0, VER6/A3 app-epi-1.0.0 (só pessoa). Vídeo por equipe em I1_VIDEOS_DIR (<SQUAD>.mp4 etc.) ou "source" explícito (caminho, video/imx519/imx477 = SHM do P4). source_id padrão = nome da equipe.
- Atenção: broker padrão do orquestrador = 34.66.235.91:9093 (nuvem; doc diz "apps na nuvem, inferência na Jetson") — conflita com o Kafka da Jetson do CLAUDE.md: perguntar ao usuário. Consumer group com auto commit: comandos enviados com o I1 parado são reprocessados na volta.
- Validado aqui: unittest tests.test_orchestrator 6/6 OK (venv no scratchpad); pyflakes só imports não usados.
- Próximo: escrever builds/i1/ (compose name ods-i1, i1.env, i1.sh, limpar.sh, preparar-codigo.sh, engines de todos os pacotes) e o guia validacao/i1/GUIA-BUILD-I1.md; conferir ods.sh/lib.sh para a build do I1 não ser derrubada no "trocar".
- Decisões de desenho (builds/i1, projeto ods-i1):
  - Serviço i1 = run_orchestrator.py do 3b2a9cc, imagem ods-i1-gpu:<ref> (Dockerfile.jetson + l4t-tensorrt, igual A8/A5), restart unless-stopped, logs com rotação (10m x 3), broker da Jetson por ODS_KAFKA_BROKER (padrão do código é a nuvem).
  - Vídeos: VIDEO_DIR montado em /videos (I1_VIDEOS_DIR=/videos): <SQUAD>.mp4 ou "source" explícito no comando.
  - SHM do P4 de outra build: ipc host + pasta do host I1_P4_DIR (/var/lib/ods/p4-shm) montada em /tmp (a build de inferências faz o mesmo no P4). /tmp do host não serve: some no boot e o bind falharia.
  - i1-engine (perfil engine) compila/confere TODOS os pacotes de I1_PACOTES; i1.sh roda depois do up (o daemon só carrega engine quando chega START).
  - kafka-topicos cria ods.i1.command e ods.i1.detections.
  - Teste: serviço aceite com a própria imagem do I1 (confluent-kafka + jsonschema + schema do I1, sem build extra) + ods_aceite.py; i1.sh entrega o log do i1 ao teste (passo "log") para conferir motivos de encerramento.
  - lib.sh: imagens das builds permanentes (i1) protegidas no limpar --imagens das apps; ods.sh lista mostra o i1. apps() já ignora i1 no trocar.
- 2026-11-23 escritos: builds/i1/{i1.env,docker-compose.yml,i1.sh,limpar.sh,preparar-codigo.sh,aceite/aceite_i1.py}; comum/lib.sh (ODS_PERMANENTES=(i1): imagens do i1 protegidas no limpar --imagens de outras builds); ods.sh (lista mostra i1; trocar não mexe). bash -n ok; pyflakes do aceite ok.
- Próximo: validar compose (pyyaml + interpolação), simular o aceite contra orquestrador real em modo mock (venv) e Kafka falso; escrever validacao/i1/GUIA-BUILD-I1.md.
- 2026-11-23 simulação (scratchpad/sim-i1/rodar.sh): orquestrador REAL do 3b2a9cc + p2 falso (engine_version <ref>-fp16) + Kafka falso em arquivo + aceite_i1.py + validador B4 bb2ea8c. Cenário ok: PASSOU 15, AVISO 2 (VER1/INV1 sem vídeo próprio), código 0. Cenário sem engine do sports: T1-INV1 e T40 FALHOU (esperado). Corrigido: T22b contava o JSON quebrado que o próprio teste manda; caminhos do teste configuráveis por env. awk do "ocupado" conferido no log real.
- Próximo: validacao/i1/GUIA-BUILD-I1.md, README de validacao/i1, builds/README.md, CLAUDE.md (seções 5 e 8).
- 2026-11-23 docker/git falsos (scratchpad/sim-sh, cópia de builds/): i1.sh subir (sem imagem: build i1 → prune → up → i1-engine → espera "Aguardando comandos"), testar (aceite, log entregue, limpeza de .passo/.i1-log), status, comando (run --rm --no-deps aceite com --send-command) ok; a8/limpar.sh --imagens mostra "mantida (o i1 usa)"; i1/limpar.sh --imagens remove a própria. Corrigido: comando cria resultados/ antes do run.
- Escrito validacao/i1/GUIA-BUILD-I1.md (passos, itens esperados, resiliência R1–R3, contrato para outras builds, validação feita, pontos em aberto).

### 2026-11-23 — respostas do usuário: nuvem, A8/A5 no I1 novo, vídeos em assets/, commit
- Usuário: aplicações migraram para a nuvem; na Jetson rodam as inferências (I's). → broker do I1 = nuvem 34.66.235.91:9093 (padrão do orquestrador). Checagem do container "kafka" local deixa de valer para o I1 (lib: KAFKA_CONTAINER vazio pula).
- A8 e A5: I1_REF → 3b2a9cc (não serão rodados agora). Foco: testar o I1.
- Vídeos: assets/ na raiz do p3 (INV1.mp4, VER1.mp4, epi.mp4; 53 MB) → versionar e ./i1.sh videos copia para VIDEO_DIR com os nomes do orquestrador (VER3/VER6 → epi.mp4, VER5 → cam0.mp4 se existir).
- Commit pedido (só I1 + A8/A5 + assets + docs; A2 continua fora). Usuário faz pull depois.
- Feito (23/11): a8.env/a5.env I1_REF 3b2a9cc; lib.sh checar_kafka com KAFKA_CONTAINER (vazio = broker remoto; testado com docker falso nos 3 casos); i1.env KAFKA_BROKER nuvem, I1_VIDEOS (substitui I1_TESTE_VIDEOS); i1.sh videos (copia assets/ → VIDEO_DIR, links <SQUAD>.mp4; testado 2× numa cópia) e status com vídeos; guia e CLAUDE.md atualizados.
- Vídeos (ffprobe): INV1 1920x1080 29,97 fps 963 quadros; VER1 3840x2160 29,97 fps 255 quadros; epi 1920x1080 24 fps 192 quadros; todos H.264.
- Broker da nuvem: list_topics a partir do computador do usuário → Connection refused na 9093.
- Commit (só I1, A8/A5 env, lib, ods.sh, assets, docs; A2 fora). Sem push.

### 2026-11-23 — Kafka da nuvem não responde (Jetson e computador do usuário)
- Jetson: kafka-broker-api-versions em 34.66.235.91:9093 sem saída. Daqui: 9092/9093/9094/29092/19092 recusadas (RST: a máquina responde, nada escutando).
- Repos da turma (s4 DEMO/PLANO, a7, i4, a2) confirmam 34.66.235.91:9093 como broker da TRA-1 no GCP; i4/z_script.sh: "não deixe nada rodando: gasta crédito do GCP" → broker provavelmente só ligado sob demanda.
- Próximo: usuário pede à TRA-1 para ligar o broker (ou decide testar o I1 no Kafka da placa, trocando KAFKA_BROKER/KAFKA_CONTAINER).
- Notebook do usuário: /dev/tcp 34.66.235.91:9093 → Connection refused (confirma). Usuário: esse Kafka não está na Jetson (é o do GCP/TRA-1).

### 2026-11-23 — decisão: testar o I1 no Kafka da placa
- Usuário: seguir com o teste no Kafka local. Feito: suporte genérico a <app>.local.env (fora do Git) na lib (source depois do <app>.env e --env-file por último no dc) + builds/i1/i1.local.env.exemplo (172.18.4.56:9093, KAFKA_CONTAINER=kafka).
- Testado com docker falso: sem local.env → erro com dica do i1.local.env; com local.env → checa container kafka e compose recebe --env-file i1.local.env por último.

### 2026-11-23 — Jetson: git pull barrado por temp/PROGRESSO.md alterado na placa; A8 de pé com s4/s5 'Created' (127.0.0.1:8000 já ocupado)
- Orientação: guardar cópia do PROGRESSO da placa, git checkout -- temp/PROGRESSO.md, pull; ver quem ocupa a 8000; parar o A8 antes do teste do I1 (I2 do A8 consome ods.i1.detections no Kafka da placa).

### 2026-11-23 — Jetson: ./i1.sh parou no checar_disco (2 GB livres; mínimo 4 + ~2,5 da imagem nova)
- Orientação: diagnóstico (docker system df, imagens por tamanho, ods.sh lista, du de /var/lib/ods) e passos seguros: builder prune -af; ods-i1-gpu:cb5c381 obsoleta (A8/A5 agora em 3b2a9cc) sai depois do ./a8.sh parar. Remover imagens de apps só com decisão do usuário.
- Observação: a dica da lib '../ods.sh trocar i1' não serve bem para build permanente (corrigir depois).
- Saída da Jetson: 2,0 GB livres; ods-i1-gpu:3b2a9cc JÁ EXISTE (não precisa construir); ods-i1-gpu:cb5c381 obsoleta; ods-i1:30df178 (CPU, só A3/A4, nunca rodados na placa); ods-i5-gpu/ods-i5/ods-aceite-i5 d7b1379 não vêm de nenhum .env do repo (trabalho feito na placa? perguntar); volumes 1,6 GB reclamáveis (não mexer). Recomendado: rmi cb5c381 + 30df178 e conferir df.

### 2026-11-23 — 1º ./i1.sh na Jetson (Kafka da placa via i1.local.env): I1 PRONTO
- Disco: ods-i1:30df178 removida (2,0 → 4,8 GB); fim da subida com 7 GB livres (cb5c381 removida também, presumivelmente).
- Imagem ods-i1-gpu:3b2a9cc já existia (sem build). drop_caches: 363 → 2858 MB livres.
- Engines: plates e epi conferidas; industry compilada sem erro; sports (1280) compilada, mas o TensorRT pulou 3 táticas por falta de memória da GPU (pedia 485 MB; NvMap error 12) → engine válida (passou na entrada zerada), possivelmente não a mais rápida. Recompilar com mais memória livre se o desempenho do INV1 ficar ruim.
- Orquestrador: "Aguardando comandos em 'ods.i1.command' (broker='172.18.4.56:9093', backend='p2', mode='kafka', videos_dir='/videos')".
- Próximo: ./i1.sh status, pedido manual VER5, ./i1.sh testar.

### 2026-11-23 — pergunta: ./i1.sh testar roda os testes do repo do I1? Não.
- testar-i1-servico.sh passa a aceitar --build i1|a8 (padrão i1): lê i1.env (+ i1.local.env), sem segredos/perfil; o bind de I1_P4_DIR em /tmp fica fora do teste. S03 continua em stdout (run_detector só lê o broker do ambiente).
- Suíte do 3b2a9cc fora da placa (venv): 46 testes, só test_05 com erro (ultralytics) → S02 deve passar com 45/46.

### 2026-11-24 — Jetson: ./i1.sh testar PASSOU 16, FALHOU 0, AVISO 1
- Kafka da placa (i1.local.env). Troca de modelo 0,2–0,8 s; START→1ª msg 5,2–12,1 s (fila de 5); ~25 q/s no cam0; T33 = vídeo cam0 inteiro (270 quadros; T31–T33 usam o vídeo do VER5); B4 150 válidas; RestartCount 0→0; sem OOM.
- AVISO T1-INV1 (app-sports, classe única "ball"): ONNX original na CPU (scratchpad/tools/bola.py) também não vê bola nos quadros 0–29 do INV1.mp4 (máx. 0,063); aparece a partir do ~120 (12/32 amostras >= 0,5). Conclusão: vídeo, não a engine com táticas puladas.
- Arquivos: aceite_i1.py (I1_TESTE_QUADROS_EQUIPE), docker-compose.yml (repassa), i1.env (INV1=150), evidencias/aceite-i1-20261124-011649.txt, GUIA (estado, tabela, seção 9), CLAUDE.md seção 5. Validado: py_compile, YAML, source do .env. Sem commit.

### 2026-11-24 10:19 — Jetson: R1 (kill -9 no processo do I1)
- RestartCount 0 → 1, running, "Aguardando comandos" de novo (broker 172.18.4.56:9093).
- Pedido VER5 teste-r1 entregue, mas sem "Carregando app-plates"/"VER5 encerrada" nos 20 s seguintes. Hipótese: após kill -9 o membro morto segura a partição do grupo até o session.timeout do librdkafka (45 s); o pedido deve ter sido atendido depois. Pedido ao usuário: docker logs --since 5m | grep VER5.
- Linhas VER3 p3-teste-heartbeat de 10:19:33 no log: provavelmente o ./i1.sh testar rodado de novo de manhã (confirmar com ls resultados/); se não foi, é replay de comando antigo.
- Pergunta do usuário: URL/porta do I1? Resposta: não tem; só Kafka (ods.i1.command / ods.i1.detections).

### 2026-11-24 — pedido: builds das inferências e build única "inf"
- Usuário: analisar o código dos repositórios I e montar os builds deles, com alvo final um único build "inf" que sobe todas as inferências.
- Decisão anterior (CLAUDE.md): a build de todas as inferências NÃO tem i1 próprio; pede ao orquestrador de builds/i1 por ods.i1.command.
- Ambiente local: docker sem compose plugin e sem acesso ao socket; sem shellcheck/pyflakes. Validação local fica em bash -n + checagem Python.
- Próximo: levantamento i2..i9 (Dockerfile, entrada, tópicos, broker, dados de entrada, GPU).

### 2026-11-24 — levantamento dos repositórios I (clones em scratchpad/src)
- I1 develop 3b2a9cc (= builds/i1): orquestrador lê arquivo (VIDEO_DIR/<SQUAD>.mp4) ou socket do P4 (/tmp/p4_*_shm). A inf NÃO tem i1: pede por ods.i1.command.
- I2 main 5283d60 (sem mudança): Dockerfile; --i1/--kafka/--fps; contínuo.
- I3 main c3d876e (novo; builds usam ac28d37): --kafka agora EXIGE --registro (6c ciclo de vida); calibração sem clique pela quadra do A4 (dados/quadra_mediana.png + padroes/quadra-volei-fivb.json) → one-shot autocontido.
- I4 main 503f64b (novo; A6 usa 61b39a1): compose próprio com server C++ (dockerfile.server, websocket 18080, grava /dev/shm/frames_cam) + i4 ao vivo (dockerfile.python, REQS=requirements-i4.txt, mediapipe+torch CPU, ipc service:server) + s6. webcam.py só aceita índice de câmera → P3 precisa de um enviador de vídeo (teste.mp4 do repo) por websocket.
- I5 main d7b1379 (novo; A7 usa cdb00d2): agora tem Dockerfile/Dockerfile.jetson (Jetson usa l4t-pytorch r35 = JetPack 5, incompatível com JP 6.2.1). Modo produção: --kafka consome ods.p5.audio_chunk (broker só pelo YAML) + mock_p5_producer.py (arquivo → audio_chunk). Sem --wake-word = modo contínuo.
- I6 main 86ae5d7 (= A2): modo teste lê arquivo em laço; nenhum vídeo com QR em lugar nenhum → P3 gera um com cv2.QRCodeEncoder (opencv-contrib da própria imagem).
- I7 main 1441bbb (novo; A8 usa a4da4b0): Dockerfile com P2 CPU (p2-build no build, DETECTOR=p2), --video nativo (substitui o extrair_quadros do P3), --p4 video|imx519.
- I8 main 051851f (= A1): sem modelo; publisher dos mocks 2.0 com taxonomia do A1 (precisa do clone do a1).
- I9 main 8ae3933 (= A5): sem Dockerfile (P3 inline); catálogo opcional (política padrão).
- Desenho: builds/inf (projeto ods-inf), um compose com seção por I, scripts de apoio em inf/<iX>/; contínuos: i2, i4-server, i4, i5, i6, i9; sob demanda: i3, i4-video, i5-audio, i7, i8; I1 externo (builds/i1).

### 2026-11-24 — build inf: arquivos (1ª parte)
- Criados: builds/inf/inf.env, docker-compose.yml (kafka-topicos, i2, i3, i4-server, i4, i4-video, i5, i5-audio, i6, i6-gerar-video, i7, i8, i9), i4/enviar_video.py, i6/gerar_video_qr.py, i5/pipeline_config.yaml (broker __KAFKA_BROKER__ trocado na partida).
- Movido: builds/a1/i8 → builds/comum/i8 (git mv); a1/docker-compose.yml monta ../comum/i8.
- Imagem do I5 com nome ods-i5-cpu:<ref> para não colidir com ods-i5:d7b1379 que já existe na placa (origem desconhecida).
- Próximo: inf.sh, limpar.sh, preparar-codigo.sh, inf.local.env.exemplo, ods.sh (inf trocável), testar.

### 2026-11-24 — build inf completa (validada só fora da Jetson)
- Arquivos: builds/inf/{inf.sh, limpar.sh, preparar-codigo.sh, inf.local.env.exemplo}; ods.sh (apps() inclui inf; cabeçalho); builds/README.md (seção inf); validacao/inf/GUIA-BUILD-INF.md; CLAUDE.md (seção 5 e pendências INV-2/VER-4); comum/preparar-codigo.sh passa a ler o <app>.local.env (antes ignorava um SRC_DIR local).
- Validação local: docker compose v2.32.4 e shellcheck 0.10 baixados em scratchpad/bin. config --quiet OK com clones reais; caminhos de COPY/volumes conferidos nos commits; shellcheck só SC2034 (variáveis da lib); py_compile dos scripts do P3.
- Simulação (docker falso em scratchpad/sim): subir (etapas de build na ordem; gera vídeo de QR), testar sucesso (PASSOU 10) e falha (I7 código 3, I5 sem transcrição → FALHOU 2, rc 1), broker diferente do I1 → recusa, i1 com quadros inválidos → erro, contar, status, limpar --imagens, ods.sh lista (inf aparece).
- Sem commit.
- Próximo: usuário decide o commit; na Jetson: git pull; builds/i1/i1.sh status; cd builds/inf; (cp inf.local.env.exemplo inf.local.env se o I1 estiver no Kafka da placa); ./inf.sh; ./inf.sh testar.

### 2026-11-24 — commits
- 9eb1ea4 (I1: aceite 16/0/1 e INV1=150) e 73564ba (build inf). A2 fora (segue sem commit). Sem push.

### 2026-11-24 — Jetson: ./ods.sh trocar inf em andamento (construindo; ~7,9 GB livres)
- Containers fora do p3: ods-i5-kafka-topicos-1 (projeto ods-i5, 4 dias, origem desconhecida, mesmo das imagens ods-i5*:d7b1379); a8-mysql (projeto "a8", compose da própria VER-5, anterior à nossa build; volume a8_mysql_data 197 MB). Não mexer sem os donos; candidatos se o disco apertar.
- Imagens da placa no containerd (/var/lib/containerd). docker system df -v falha durante build (corrida com o apt); usar df -h /.

### 2026-11-24 — Jetson: DISCO CHEIO no build da inf ("no space left on device" ao gravar o metadata do compose build)
- Começou com ~7,9 GB livres. checar_disco só roda entre etapas; uma etapa (provável imagem com torch) passou do limite. Hipótese: containerd snapshotter guarda blobs comprimidos + camadas descompactadas (~2x).
- Orientação: conferir Kafka da turma; docker builder prune -af; ver etapa no ~/build-inf.log; não usar system/image prune -a.
- Imagens após a falha: todas da inf construídas MENOS ods-i7:1441bbb (a última etapa). ods-i5-cpu 3,16 GB, ods-i4 2,55, ods-i4-server 1,42, ods-i1-gpu 6,08.
- Fora do p3 (projeto ods-i5, origem desconhecida, nomes no padrão do p3: ods-aceite-i5:1): ods-i5:d7b1379 3,17 GB + ods-i5-gpu:d7b1379 5,99 GB + ods-aceite-i5:1 0,3 GB = ~9,5 GB. Pedido ao usuário: de quem é (working_dir do ods-i5-kafka-topicos-1).
- O grep do build-inf.log não acha "Construindo": o cabeçalho da etapa vai só para o terminal (a lib faz tee só da saída do build).

### 2026-11-24 — decisão do usuário: I7 da inf na GPU (P3, base l4t-tensorrt como o I1, P2 trt, sem torch)
- Próximo: conferir API do P2 0.1.0 (I7) x 0.2.0a1 (I1), deps do fast-alpr, receita do Dockerfile.jetson do I1.
- Feito: builds/inf i7 → imagem do P3 ods-i7-gpu (dockerfile_inline, base TRT_BASE_IMAGE = l4t-tensorrt r10.3.0, P2 0.2.0a1 [trt], sem torch/ultralytics; opencv-headless 4.11.0.86 e onnxruntime 1.23.2 fixados por causa de numpy<2 e cp310 aarch64), runtime nvidia, engine ENGINES_DIR/app-plates-1.0.0 do I1 em :ro (mesmo ONNX, sha256 b698a519…; metadata idêntico; API do P2 0.1.0→0.2.0a1 compatível com detector_p2.py).
- inf.sh: checar_gpu_i7 (runtime nvidia + engine), aviso no subir; no testar o I7 roda depois do I1/I9 e o T-I7 exige artifact_version -fp16 (prova de TensorRT).
- Validado fora da placa: compose config (v2.32.4), shellcheck, simulação (GPU ok → PASSOU; fp32 → FALHOU; sem nvidia → FALHOU sem abortar; ./inf.sh i7 sem engine → erro com dica).
- Observação: P2 v0.2.0a3 já traz Whisper (whisper_setup) → possível caminho para o I5 na GPU depois.
- Próximo: commit; na placa: liberar disco (ods-i5* de origem desconhecida, ~9,5 GB, após confirmar dono), git pull, ./inf.sh subir (constrói só o ods-i7-gpu), ./inf.sh testar.

### 2026-11-24 — decisão do usuário: I5 fora da build inf (comentado) e manter só a imagem I5 mais recente
- Imagens na placa (lista do usuário): ods-i5-cpu 24/11 (nossa), ods-i5-gpu 20/11, ods-aceite-i5:1 19/11, ods-i5 19/11. O usuário chama de "meu i5" a build própria dele (projeto ods-i5); "mais recente" = ods-i5-gpu (confirmado pelo usuário).
- Feito: compose com i5, i5-audio e volume i5-cache comentados (cabeçalho explica como voltar); inf.sh sem i5 em ETAPAS, aceite_conferir, disparo e comando (erro claro); T-I5 vira AVISO "fora da build". GUIA, README, CLAUDE.md atualizados.
- Validado: compose config (serviços kafka-topicos i2 i4-server i4 i6 i9), shellcheck, simulação PASSOU 9 / AVISO 1 (T-I5).
- Placa: remover ods-i5-cpu (não usada), ods-i5:d7b1379 e ods-aceite-i5:1 (mais antigas); manter ods-i5-gpu.
- Confirmado pelo usuário: das imagens de I5 fica só a ods-i5-gpu:d7b1379 (saem ods-i5-cpu, ods-i5:d7b1379 e ods-aceite-i5:1).
- Commit pedido pelo usuário (I7 GPU + I5 fora).

### 2026-11-24 — pedido: script que roda as suítes das equipes nas imagens da inf (validacao/inf/testar-inf-repos.sh)
- Feito: validacao/inf/testar-inf-repos.sh (R-I1 via testar-i1-servico.sh; R-I2/R-I3 testes já na imagem, I3 com dados/ por volume; R-I4 tests/ por volume + pytest instalado na hora; R-I8 CMD da imagem do publicador; R-I9 tests/ por volume; I6/I7 sem suíte = AVISO). Imagens lidas do docker compose config da inf; --network none (menos I4). Relatório em validacao/inf/resultados/.
- Validado: bash -n, shellcheck, simulação com docker falso (unittest e pytest, sucesso e falha; extração dos testes com problema corrigida). I9 local: 130 testes OK (Python 3.10). GUIA seção 4.
- Próximo: commit; na placa: ./testar-inf-repos.sh (depois do ./inf.sh subir).
- Commit do testar-inf-repos.sh pedido pelo usuário.

### 2026-11-24 22:28 — Jetson: 1ª execução do testar-inf-repos.sh
- R-I1 PASSOU (45/46, CMD -fp16), R-I8 PASSOU (139), R-I9 PASSOU (130), R-I6/R-I7 AVISO.
- R-I2/R-I3 FALHOU: .dockerignore das equipes tira I2/tests e I3/tests (e dados/ do I3) da imagem → erro meu (afirmei que estavam na imagem). Corrigido: testes do clone por volume.
- R-I4: 74 passed, 3 failed (parquet: pandas não acha pyarrow na imagem, embora o requirements-i4 peça pyarrow>=15; existe roda cp311 aarch64). Não afeta o ao vivo. Diagnóstico pedido ao usuário (pip show / import pyarrow).
- Script: clone_no_commit (item FALHA se o clone de SRC_DIR não está no <REPO>_REF do inf.env). testar-i1-servico.sh: título dizia "build do A8" sempre → usa $NOME_BUILD.
- Evidência: validacao/inf/evidencias/inf-repos-20261124-2228.txt. Validado: shellcheck, simulação (inclusive clone fora do commit).
- Diagnóstico I4 (Jetson): pyarrow 26.0.1 instalado; import falha "requires NumPy 2.0 or newer, found 1.26.4". Causa: requirements-i4 numpy<2 + pyarrow>=15 sem teto (pyarrow não declara numpy, o pip não acusa). Pendência INV-2 (sugestão: pyarrow==17.0.0, como o S6 do A6). Sem contorno na build: o ao vivo não usa parquet.
- Commit pedido pelo usuário (correção I2/I3, clone_no_commit, evidência, pyarrow).
- Jetson (2ª execução, i2 i3, script b879079): R-I2 35 OK, R-I3 33 OK. Placar das suítes: PASSOU 5 (I1 I2 I3 I8 I9), FALHOU 1 (I4 pyarrow), AVISO 2 (I6 I7). Evidência e guia atualizados (sem commit).
- Jetson: ods-i7-gpu:1441bbb construída em 24/11 21:56, 1,86 GB (tamanho lógico; camadas da base l4t-tensorrt divididas com o ods-i1-gpu). Disco: 6,4 GB livres (89%). Próximo: ./inf.sh status e ./inf.sh testar.

### 2026-11-25 — Jetson: ./inf.sh testar travou no I3
- Causa: rodar() usa "docker compose run -T"; o stdin continua ligado ao terminal, mas não é TTY; o I3 com --linhas faz sys.stdin.read() quando stdin não é TTY (run_calibracao.py:115) e espera EOF para sempre. O HOW_TO_RUN do I3 usa < /dev/null.
- Correção: rodar() com < /dev/null (todos os disparos). shellcheck ok. Simulação não pegava (docker falso não lê stdin).
- Na placa: docker rm -f ods-inf-i3-run-117239d82196; depois do commit/pull, ./inf.sh testar de novo.
- Commit pedido pelo usuário (rodar com < /dev/null + evidência/guia da 2ª execução das suítes).

### 2026-11-25 10:31 — Jetson: Kafka da nuvem (34.66.235.91:9093) de dentro da rede ods-inf_default
- kafka-broker-api-versions: "Bootstrap broker ... disconnected"; kafka-topics --list: "Connection to node -1 could not be established" em laço. Mesmo quadro de 23/11. Causa a distinguir: broker desligado (recusa), firewall (tempo esgotado) ou listener com TLS/SASL (porta abre e o broker derruba).
- Mantém o Kafka da placa (i1.local.env / inf.local.env). Pedido ao usuário: teste TCP puro da placa e do notebook; perguntar à TRA-1 se o broker está ligado e como é o listener.
- Notebook do usuário (25/11): /dev/tcp 34.66.235.91:9093 → Connection refused (RST imediato: a máquina responde e nada escuta na porta; firewall do GCP costuma descartar em silêncio). Conclusão provável: broker da nuvem desligado. Troca só depois de a TRA-1 ligar.

### 2026-11-25 07:25 — Jetson: 1º ./inf.sh testar completo (Kafka da placa)
- PASSOU 8 (I1, I1M, I2, I3, I4 sign+1, I6 28, I8 +4, I9 150), AVISO 1 (I5 fora), FALHOU 1: T-I7 código 139 = SIGSEGV na imagem ods-i7-gpu (P3).
- Evidência: validacao/inf/evidencias/aceite-inf-20261125-072508.txt.
- Próximo: diagnosticar o segfault do I7 (import cv2/numpy, p2.load da engine, fast_alpr, script completo com saída).
- Diagnóstico I7 (Jetson, 25/11 11:01): numpy 1.26.4 / cv2 4.11.0 ok; p2.load → app-plates-1.0.0-fp16 (TensorRT na GPU) ok; fast_alpr ok (aviso inofensivo do onnxruntime "GPU device discovery failed"); I7 completo: 20 quadros, 20 com placa (OVK7900, ODI9001, ODA4357, PPY1001), 4 eventos entregues em ods.i7.plate_read, versão -fp16. O OCR foi baixado nesta execução (cache vazio) → no testar o I7 caiu ANTES de baixar o OCR e de publicar (plate_read 341→341). Falha intermitente/de contexto. Pedido: código de saída desta execução, dmesg (segfault/NvMap) da hora do testar, repetir ./inf.sh i7 e ./inf.sh testar.

### 2026-11-25 08:05 — Jetson: 2º ./inf.sh testar: PASSOU 9, FALHOU 0, AVISO 1 (T-I5)
- I7 na GPU: 4 leituras (-fp16). A queda 139 do 1º teste não se repetiu (OCR já no cache; dmesg sem registro).
- Observação: I4 publica sign sem keypoints/facial_marker.
- Evidência: validacao/inf/evidencias/aceite-inf-20261125-080428.txt. CLAUDE.md (seção inf) e GUIA atualizados. Sem commit.
- Próximo: commit; propor tag inf-v1 (CLAUDE §7.7); troca para o Kafka da nuvem quando a TRA-1 ligar.
- Jetson 25/11 (11:10 nos logs do container): ./inf.sh i7 sozinho → código 0, 4 eventos, OCR do cache (sem download). O dmesg não rodou (erro de sintaxe na colagem: comentário junto do comando).
- dmesg (segfault|nvmap) vazio: nenhum registro do kernel. Queda 139 do 1º teste fica como ocorrência única sem causa (o anel do dmesg pode ter girado; se voltar, coletar dmesg e docker logs na hora).

### 2026-11-25 — Balanço "está tudo de pé?"
- Feito: GUIA-BUILD-INF.md corrigido (linha "nenhuma imagem construída na Jetson" estava velha; testar sem I5).
- Resultado: inf validada só com o Kafka da placa; nuvem, I5, A1–A7 na placa e keypoints do I4 seguem em aberto.
- Próximo: commit das evidências/docs + tag inf-v1 (aguarda o usuário).

### 2026-11-25 — A8 reconstruída na placa (~2 h) e imagens salvas no PC
- Feito: `./ods.sh trocar a8` levou quase 2 h (build do zero). As 11 imagens da A8 (sem cp-kafka e ods-i1-gpu)
  foram salvas no PC do usuário por `ssh … docker save | zstd`: ~/ods-imagens/a8-20261125.tar.zst (2,2 GB),
  lista + a8.env em a8-20261125.lista.txt. Conferido: tar íntegro, 11 tags no manifest.json = lista.
- Restaurar: `zstd -dc … | ssh ods@172.18.4.56 'docker load'` (≈2,4 GB na placa) e `./a8.sh`.
- Próximo: resultado do ./a8.sh testar (não informado); oferta de `ods.sh guardar/restaurar <app>`.

### 2026-11-25 — pedido: build "inf_restrita" (I1, I2, I3), conteúdo mais novo, Kafka local sempre
- Levantamento (ls-remote/clones no scratchpad): I1 develop 3b2a9cc (20/11, mais nova que todas as feat/*), I2 main 5283d60, I3 main c3d876e: iguais aos da inf/i1.
- Arquitetura: I1 <- P2 (wheel 0.2.0a1 no Dockerfile.jetson), B5 (pacotes em I1/artifacts; B5 main 04/11 só tem app-plates/app-epi, mesmo sha do plates), P4 (opcional: SHM; o orquestrador lê vídeo). I2 <- ods.i1.detections. I3 <- dados/ do clone; publica calibration + artifact.published. B4 só para validação.
- Decisão (minha, a confirmar): I1 PRÓPRIO na build (mesma imagem ods-i1-gpu:<I1_REF> do builds/i1, não reconstrói), KAFKA_BROKER=172.18.4.56:9093 no .env (o builds/i1 fica para a nuvem). Se o I1 permanente estiver no MESMO broker, a subida recusa (dois orquestradores na GPU).
- Ambiente local: python3 do asdf sem versão nesta pasta; usar /usr/bin/python3.
- Feito: builds/inf_restrita/{docker-compose.yml, inf_restrita.env, inf_restrita.sh, limpar.sh, preparar-codigo.sh, contrato/validar.py}; validacao/inf_restrita/GUIA-BUILD-INF-RESTRITA.md; testar-inf-repos.sh ganhou --build inf|inf_restrita (resultados em validacao/<build>/resultados); testar-i1-servico.sh aceita --build inf_restrita (e lê <build>.local.env); ods.sh lista inf_restrita; builds/README.md e CLAUDE.md §5.
- Validação local: docker-compose v2.32.4 e shellcheck 0.10.0 copiados do scratchpad de 24/11 para o desta sessão. Defeito achado e corrigido antes da simulação: contrato() com pipefail somava uma 2ª linha "CONTRATO 0 0" quando o validador saía com 1.
- Simulação (docker falso em scratchpad/sim): testar sucesso PASSOU 10; I2 inválido + I1 fp32 → T-C2 e T-I1G FALHOU; I1 sem resposta + I3 código 2 → 7 FALHOU após 5 min; subir encadeia (videos via ../i1/i1.sh videos, engines, "Aguardando comandos"); repos chama testar-i1-servico.sh --build inf_restrita; repos i4 recusado; inf padrão inalterada.
- Commits pedidos pelo usuário: 771a237 (inf: evidência 25/11 + guia) e 7ea744f (inf_restrita). Sem push. A2 segue sem commit.

### 2026-11-25 19:xx — Jetson: inf_restrita de pé e testada (Kafka da placa)
- ./inf_restrita.sh status: i1 e i2 running, 0 reinícios; sessão INV1 encerrada (max_frames_reached, 150 quadros); último teste resultados/aceite-inf_restrita-20261125-161228.txt: PASSOU 10, FALHOU 0, AVISO 0. I1 permanente não aparece de pé.
- Disco: 3,7 GB livres (94%), ABAIXO do mínimo de 4 GB: próxima build vai parar (checar_disco).
- Pergunta do usuário: a build considera o Kafka da nuvem? Não: KAFKA_BROKER=172.18.4.56:9093 por desenho (pedido de 25/11, "kafka local sempre"). Oferecido: inf_restrita.local.env com a nuvem (só na placa) ou mudar o .env.
- Falta: copiar o relatório para validacao/inf_restrita/evidencias/ (pedir ao usuário).

### 2026-11-25 — esclarecimento: "manter o kafka local" = container da placa sempre de pé; build na nuvem
- Feito: inf_restrita.env (nuvem; KAFKA_LOCAL_CONTAINER=kafka), inf_restrita.local.env.exemplo (placa), inf_restrita.sh (checar_kafka_local no subir/testar; status mostra o container e a origem do broker; mensagem de conflito pede ../i1/i1.sh parar), compose (comentários), guia, README, CLAUDE.md; memória kafka-local-significado.
- Validado: shellcheck, compose config (nuvem e com o .exemplo → placa), simulação dos 4 cenários.
- Commit pedido pelo usuário: 434a542 (inf_restrita na nuvem). Sem push. Pedido seguinte do usuário: tirar o I1 permanente (escopo a combinar; pergunta interrompida).

### 2026-11-25 16:25 — Jetson: inf_restrita na NUVEM: PASSOU 10, FALHOU 0, AVISO 0
- ./inf_restrita.sh testar com KAFKA_BROKER=34.66.235.91:9093 (nuvem respondeu: id 1); container kafka da placa Up 19 h; I1 permanente parado. 150 detecções (-fp16), 150 trilhas, contrato 100%. Relatório na placa: resultados/aceite-inf_restrita-20261125-162407.txt.
- Do notebook (fora da placa, só leitura, confluent-kafka): os 5 tópicos existem na nuvem com as mesmas contagens (command 1, detections 150, tracks 150, calibration 1, artifact.published 1) → acessíveis de fora.
- Disco 4 GB livres (no limite).

### 2026-11-25 — I1 volta a ler a pasta original dos vídeos (/home/sys2/SIS-2/videos)
- Placa (usuário): a pasta existe (dono sys2; INV1 76 MB, INV2, VER2, VER2_2, VER5 19 MB). Antes o I1 lia INV1.mp4 de assets/ do p3 (VIDEO_DIR montado em /videos + I1_VIDEOS_DIR).
- Feito: compose monta I1_VIDEOS_ORIGINAL no MESMO caminho, só leitura, create_host_path false; tirado I1_VIDEOS_DIR (vale o padrão do código); vídeos do P3 em /videos-p3. inf_restrita.sh: listar_originais via docker --mount (ods pode não ler /home/sys2), aviso se faltar a equipe do teste; status lista as duas pastas. Guia e CLAUDE.md.
- Validado fora da placa: shellcheck, compose config, simulação subir/status. Falta na placa: parar && subir && testar.
- Commit pedido pelo usuário: e1476e2 (pasta original dos vídeos). Sem push.

### 2026-11-25 20:04 — Jetson: I1 lendo a pasta original confirmado
- Log de partida: videos_dir='/home/sys2/SIS-2/videos', broker nuvem. Sem I1_VIDEOS_DIR. Montagens: /home/sys2/SIS-2/videos (rw=false), /var/lib/ods/videos -> /videos-p3 (rw=false).
- START INV1 (source_id conferencia-video): fd 51 -> /home/sys2/SIS-2/videos/INV1.mp4 (76764171 bytes). STOP enviado.
- Falta: ./inf_restrita.sh testar com a pasta original (não informado).

### 2026-11-26 — análise do P6 e das dependências (P's) da inf_restrita (só leitura, sem mudança de arquivos)
- P6 (main 0abc81e, 25/11; develop 50f0eb6 = main menos src/a.txt): listener Python (scripts/p6_listener.py) em python:3.12-slim, sem GPU; README diz que já roda na GCP. Replay publica em Kafka ods.session.started, ods.p4.frame (SÓ metadados, sem pixels: não há SHM/stream) e ods.p6.replay.state, a partir de gravacao_p6.mp4 (vtest.avi do OpenCV, 640x480, 795 quadros) embutido; "gravação" é simulada (só grava linha no SQLite, não consome P4/P5). Sem reply em replay.command. Broker: Dockerfile 200.17.66.56:9093 (IP público da Jetson; CLAUDE.md diz EXTERNAL 9094), kafka_client padrão 34.66.235.91:9093, README cita 172.18.4.56:9092 (anuncia localhost).
- Conclusão: pela 6c o P6 é camada 1 e substitui P4/P5 como fonte (pixels pelo pipeline de streaming) → deveria estar onde está o P4 (Jetson). Do jeito que está, não entrega quadros a ninguém; colocá-lo na placa não muda nada para o I1 (que lê SHM do P4 ou arquivo, não Kafka).
- inf_restrita: P2 sim (wheel 0.2.0a1 dentro da imagem do I1; existe 0.2.0a3); B5 sim (pacotes na develop do I1); P4 NÃO (orquestrador lê MP4 de /home/sys2/SIS-2/videos; I1_P4_DIR montado mas nenhum P4 na build); P6 não; P5/P7 não se aplicam. I2/I3 não consomem ods.session.started no código (grep). Sem P4, ninguém publica ods.session.started; o I1 gera o session_id sozinho.
- Próximo: resposta ao usuário; se ele quiser, compor P4 (perfil video, como no A8) na inf_restrita.

### 2026-11-26 — pergunta: inf_restrita está incompleta frente aos P's e B's?
- Resposta: completa para o "mínimo pelo código" pedido em 25/11; incompleta para a cadeia da 6c. Faltam P4 (quadros, captured_at, ods.session.started) e a validação pelos contratos centrais B1/B4 (hoje contrato/validar.py usa o schema do próprio repositório). P2, B5 e B3 (Kafka) presentes; B2 só parcial (sem fonte de sessão); P6 não funcional como fonte.
- Próximo: usuário decide se compõe o P4 (perfil video) e troca a validação para o B4/ods-validator.

### 2026-11-26 — pergunta: o que falta no P6
- DB: 1 cenário (rec-001 → videos/rec-001.mp4 inexistente), 795 linhas de frame_timestamps de UMA sessão (20/11), usadas para qualquer recording. Sem SEEK/RESTART/previous_session_id; LOOP não gera sessão nova. 3 testes (contrato, banco, estado).
- Resposta: lista de lacunas (pixels/streaming, gravação real, controle, sessão, replies, broker, empacotamento) → recado para TRA-2; P3 só compõe quando houver saída de quadros.

### 2026-11-26 — pergunta: modo mais performático da Jetson
- Resposta (comandos para o usuário rodar na placa): nvpmodel -q / conferir id do MAXN SUPER no /etc/nvpmodel.conf, nvpmodel -m <id> (pode pedir reboot), jetson_clocks (com --store antes; não persiste: serviço systemd se quiser), ventoinha; memória: modo texto (multi-user.target) libera RAM. Avisos: placa compartilhada (Kafka de outro grupo), fonte/temperatura, decisão pendente com SIS-1. Nada rodado.

### 2026-11-26 — Jetson: jetson_clocks aplicado (usuário)
- Estado salvo em /home/ods/clocks-original.conf. Depois: CPU 6× 1,728 GHz fixo, GPU 1020 MHz fixo (8 TPCs), EMC 3199 MHz, ventoinha 255 (máx.), modo NV 25W (MAXN SUPER não aplicado).
- Leitura: relógios já no teto do Orin Nano Super; o MAXN SUPER só tira o limite de potência (evita redução sob carga longa). Não persiste após reboot. Desfazer: sudo jetson_clocks --restore ~/clocks-original.conf.
- Próximo sugerido: medir (validacao/i1/testar-i1-tempo-real.sh ou ./inf_restrita.sh testar) e tegrastats; decidir MAXN SUPER e persistência (serviço systemd).

### 2026-11-26 — recapitulação: o que falta para os I's funcionarem plenamente
- Conferido: builds inf e inf_restrita SEM P4 (cada I lê arquivo). Recap por I (I1–I9) + transversais (P4, P2/engines, P5, P6, B1, Kafka nuvem, disco/memória, jetson_clocks). Só resposta; nenhum arquivo do repo alterado.

### 2026-11-26 — recorte: só os I's do A4 (I1, I2, I3)
- Descoberto: A4 main c280dea (26/11; build a4 do p3 fixa 9d6cbd4 de antes) roda na VM da GCP (compose.nuvem.yml: back, front, i3 p/ registro) e diz "O I1, o I2 e o I3 rodam na Jetson (camadas 1-2, homologação); o S1, o S4 e o P7 usam o mesmo broker". A4 manda ods.i1.command START/HEARTBEAT(20 s)/STOP, câmera INV1 (source_id = equipe); A4_RELOGIO_QUADRO contorna o captured_at do I1 (carimbo na leitura). Consome ods.s1.position, ods.i3.calibration, ods.p7.state, ods.s4.clip, ods.session.started.
- I3 main agora 0a7f944 (25/11: "quadra do A4 com source_id INV1"); inf_restrita fixa c3d876e e calibra source_id inf-restrita-quadra (só teste).
- I1 develop: app-sports 1.2.0 (classe ball, 1280) já em I1_PACOTES.
- Lacunas: S1 (entre I2 e A4) em nenhuma build da placa (quem roda?); I3 desatualizado e sem calibração INV1; onde roda o I3 (VM e/ou Jetson); teste com START real do A4 nunca feito; captured_at do I1; sem P4 (arquivo INV1.mp4); I2 não reinicia por sessão; builds/a4 do p3 desatualizada.

### 2026-11-26 — inf_restrita: I3 atualizado para 0a7f944
- Usuário: S1 roda na nuvem; A4 já existe (na nuvem). Pedido: atualizar o I3 e dizer o que mudou.
- c3d876e → 0a7f944: só HOW_TO_RUN.md (roteiro da Jetson, Kafka da nuvem 34.66.235.91:9093, quadra do A4 com source_id INV1; cal-INV1-1 já publicada pelo INV-1). Código idêntico; Dockerfile não copia o .md → imagem com o mesmo conteúdo.
- Arquivos: builds/inf_restrita/inf_restrita.env (I3_REF), docker-compose.yml (comentário: I3 daqui calibra só o source_id do teste, para não concorrer com a cal-INV1-1), GUIA-BUILD-INF-RESTRITA.md, CLAUDE.md §5. builds/inf continua em c3d876e.
- Validado só local: YAML ok (python yaml), ref confere com ls-remote, diff de código vazio. Sem docker compose config (download do binário negado pelo modo auto).
- Na placa: em vez de reconstruir, docker tag ods-i3:c3d876e… ods-i3:0a7f944… (mesma imagem, 0 bytes); depois ./inf_restrita.sh testar.
- Próximo: commit (aguarda usuário); teste de ponta a ponta com partida real do A4.

### 2026-11-26 — levantamento: build inf × dependências P/B da 6c (pergunta do usuário)
- Feito: lido o mapa "Entradas de cada componente" da 6c (ods-6cfinal.html, seção 9) e o código dos I's nos commits do inf.env (clones no scratchpad).
- Resultado: P2 só no I1 (build i1) e no I7 (GPU); nenhum I da inf lê o P4 hoje (todos por arquivo); I8 em mocks (sem I1/P4/P2); I9 sem P4/P2 (só stdlib); teste da inf conta mensagens, não valida contrato (B1/B4).
- P4 nativo (usuário: P4 roda na placa fora de container): o P4 grava o socket fixo em /tmp/p4_file_shm; o I1 permanente monta I1_P4_DIR=/var/lib/ods/p4-shm em /tmp → não enxerga. Precisa I1_P4_DIR=/tmp. I7 precisaria de ipc host + /tmp + --p4. I6 espera TCP, não lê P4.
- Próximo: aguardar o usuário decidir se liga P4 no I1/I7.

### 2026-11-26 — pergunta: falta incluir algum componente na inf_restrita para I1/I2/I3?
- Resposta: não, no arranjo de hoje (vídeo em arquivo, A4/S1/I3-registro na nuvem). P2/B5 já dentro da imagem do I1. Só o P4, se quiserem câmera ao vivo (cadeia da 6c). Pré-condições fora da build: Kafka da nuvem ligado, I1 permanente parado, INV1.mp4 na pasta da SIS-2, engine app-sports em /var/lib/ods/engines.

### 2026-11-26 — pedido: renomear inf_restrita → inf_a4 + scripts guardar/subir pelo notebook + commit
- Plano: git mv builds/inf_restrita → builds/inf_a4 e validacao/inf_restrita → validacao/inf_a4 (guia GUIA-BUILD-INF-A4.md); trocar referências (ods.sh, README, CLAUDE.md, testar-inf-repos.sh, testar-i1-servico.sh); projeto ods-inf_a4, grupo ods-i1-inf-a4 (I1 usa auto.offset.reset=latest: grupo novo não relê comandos), source_id/versão do teste do I3 inf-a4-*.
- Scripts (rodam NO NOTEBOOK, ssh na placa, sem arquivo na placa): builds/inf_a4/guardar-no-notebook.sh (ssh docker save | zstd → ~/ods-imagens/inf_a4-<data>/; engines por tar num container root; manifesto) e builds/inf_a4/subir-do-notebook.sh (confere refs e disco, zstd -dc | ssh docker load, engines, ./inf_a4.sh subir).
- Na placa, antes do git pull: ./inf_restrita.sh parar (projeto antigo); depois mover resultados/.
- Commit: só I3 + renomeação + scripts (A2 continua fora).

### 2026-11-26 — inf_restrita → inf_a4 + scripts do notebook (feito)
- Arquivos: git mv builds/inf_restrita → builds/inf_a4 (inf_a4.sh/.env/.local.env.exemplo), validacao/inf_restrita → validacao/inf_a4 (GUIA-BUILD-INF-A4.md); referências em ods.sh, README, CLAUDE.md, testar-inf-repos.sh, testar-i1-servico.sh. Projeto ods-inf_a4, grupo ods-i1-inf-a4, source_id/versão do teste do I3 inf-a4-quadra / cal-inf-a4-quadra-1. Nome histórico aceite-inf_restrita-20261125-* mantido no guia.
- Novos: builds/inf_a4/guardar-no-notebook.sh e subir-do-notebook.sh (rodam no notebook; ssh com ControlMaster; docker save|zstd e zstd -dc|docker load; engines por tar num container da imagem do I3; manifesto + SHA256SUMS; confere *_REF do p3 da placa; disco = tar + 4 GB, FORCAR=1).
- Achado na simulação: python3 do notebook é atalho do asdf sem versão nesta pasta → scripts sem python (só zstd/tar/awk).
- Validado: bash -n em todos; simulação (scratchpad/sim, ssh e docker falsos): guardar, subir, 2ª subida, commit diferente, placa sem build, imagem ausente, pasta corrompida, disco insuficiente. Sem shellcheck e sem docker compose config (binários ausentes; download negado).

### 2026-11-26 — opção de comprimir/descomprimir na placa (usuário em casa, sem acesso ao lab)
- Contexto: de casa, 172.18.4.56 não responde; sem alias no ~/.ssh/config. Os scripts aceitam JETSON=<endereço> (ex.: ods@200.17.66.56, se o ssh estiver aberto para fora: não testado).
- Feito: guardar-no-notebook.sh --comprimir-na-placa e subir-do-notebook.sh --descomprimir-na-placa: zstd na placa se houver, senão pigz/gzip (nice 19), via bash -o pipefail na placa; pasta no notebook continua .zst; manifesto ganha COMPRESSAO_NA_PLACA. Guia §4.1 e CLAUDE.md.
- Validado só na simulação: placa com zstd e só com gzip (guardar e subir), docker save falhando no meio → erro e pasta .parcial, modo padrão inalterado. Sem commit (aguarda usuário).

### 2026-11-26 — pergunta: como conferir o P4 (/home/sys2/SIS-2/p4) e a ligação P4 → I1
- Lido (GitHub p4 main 640e19e, 06/11; conferir se a pasta da SIS-2 é a mesma): roda nativo com venv (scripts/p4_demo.sh video|imx519|imx477|kafka; p4_ler.sh lê 1 quadro e grava PNG); socket FIXO no código: /tmp/p4_file_shm (arquivo), /tmp/p4_imx519_shm, /tmp/p4_imx477_shm; shmsink wait-for-connection=false (toca sem esperar leitor); vídeo padrão ../videos/cars_extended.mp4 (P4_VIDEO_PATH muda); Kafka desligado no modo video. 20 testes unittest.
- I1 3b2a9cc: START com "source": "video"/"file"/"/tmp/p4_file_shm" → P4GStreamerShmSource (mesmas caps application/x-ods-frame,version=1 e cabeçalho P4R1: formato compatível).
- PROBLEMA: na inf_a4 o /tmp do I1 é /var/lib/ods/p4-shm da placa (I1_P4_DIR), e o P4 nativo cria o socket no /tmp da placa → o I1 não o vê. Contorno sem editar código: inf_a4.local.env com I1_P4_DIR=/tmp (reversível) e ./inf_a4.sh parar && ./inf_a4.sh. ipc: host já dá o /dev/shm.
- Próximo: usuário roda o roteiro (P4 sozinho → P4 + I1) e traz a saída; oferecer ./inf_a4.sh p4 se quiser automatizar.

### 2026-11-26 — ./inf_a4.sh p4 (P4 da SIS-2 → I1), feito
- Arquivos: inf_a4.sh (p4_testar, p4_ligar_tmp, p4_desfazer, parar_p4, resumo_tempos, esperar_i1_pronto extraída do pos_subida; trap encadeado com o da lib; vivo() por /proc porque kill -0 no sudo dá EPERM), inf_a4.env (P4_DIR, P4_USUARIO, P4_VIDEO, INF_P4_EQUIPE, INF_P4_QUADROS), guia §4.0, CLAUDE.md (§5 e pendência SIS-2).
- Achado: com P4 como fonte, o I1 publica com source_id/session_id do cabeçalho do P4 (file_INV1); o A4 espera INV1.
- Validado só em simulação (scratchpad/simp4: docker, sudo e P4 falsos): feliz PASSOU 6; 2ª vez sem recriar; trava ocupada → recusa; socket velho → apagado; P4 não sobe → sem START, FALHOU 5; erro do I1 → T-P4S/I/C/G FALHOU; equipe ocupada → aviso; --desfazer mantém as outras linhas do local.env. Defeitos achados e corrigidos na simulação: python3 falhando derrubava o relatório (set -e); T-P4G passava sem mensagens.
- Próximo: commit (aguarda usuário); na placa: git pull e ./inf_a4.sh p4.

### 2026-11-26 — regra do usuário: nada do P4 nem de /home/sys2 pode ser alterado
- Revisão do ./inf_a4.sh p4: git status regravaria .git/index → git --no-optional-locks; p4_demo/p4_ler gerariam __pycache__ em src/ → PYTHONDONTWRITEBYTECODE=1; socket velho de outra execução era apagado → agora para e avisa (só apaga o socket criado pela própria execução, no /tmp). Regra no CLAUDE.md §4, guia e memória sys2-somente-leitura.
- Simulação: feliz PASSOU 6; socket velho → para sem apagar; PYTHONDONTWRITEBYTECODE=1 chega ao P4.
- Pergunta 2 (salvar imagens de novo?): não — só scripts e .env mudaram; I1/I2/I3_REF iguais (tags e ids das imagens iguais); o subir-do-notebook confere só os *_REF.

### 2026-11-27 01:18 (UTC) — Jetson: 1ª execução do ./inf_a4.sh p4 (logs trazidos pelo usuário; relatório .txt não veio)
- P4 (INV1.mp4, 1280x720, 29,97 q/s, Kafka off) subiu 01:18:27, socket /tmp/p4_file_shm; p4_ler leu o quadro 15 (file_INV1, sessão 07ed21d5…) → RECEBIMENTO VALIDADO.
- I1: START 01:18:34; "Carregando app-sports-1.2.0" 01:18:34 → 1º quadro 01:18:48 (frame_index 616: ~13,5 s de carga; perdeu ~20 s de vídeo); 150 quadros até 01:18:56,5 (~8,3 s → ~18 q/s processados com o P4 a 30: appsink drop=true descarta); sessão encerrada max_frames_reached. source_id/session_id do P4 propagados (file_INV1, 07ed21d5).
- Kafka (nuvem): command +1, detections +150, tracks +150 (I2 rastreou tudo).
- Observações: P4 modo arquivo manda "timestamp": null → I1 usa a hora da leitura como captured_at (B2-OBS: captured_at 2 ms antes do log): o T-P4T mede processamento do I1, não P4→I1. "lsmod/modprobe not found" no container: inofensivo. Carga de 13,5 s possivelmente pelo drop_caches (engine lida a frio do cartão) — não confirmado.
- Próximo: usuário traz resultados/p4-i1-*.txt (T-P4*) e faixa de frame_index; ./inf_a4.sh p4 --desfazer; evidência em validacao/inf_a4/evidencias/.

### 2026-11-27 — recado à SIS-2: timestamp nulo no modo arquivo do P4
- Causa no código (p4 main 640e19e): src/p4.py, ramo timestamp_origin == "file_playback_raw" põe captured_at_ns = None de propósito (comentário: reprodução, não captura física); vai como "timestamp": null no cabeçalho SHM e no ods.p4.frame. Câmeras (driver_*) preenchem. O I1 (ingestion.py) só lê "timestamp" e, nulo, usa a hora da leitura.
- Recado entregue ao usuário (texto para enviar); pendência na tabela §8 do CLAUDE.md (linha SIS-2/MOD-2).

### 2026-11-27 — pedido: levantar todas as infs; checar I4 e I5; criar journal.md
- Registrado como tarefa (não fazer agora): recado à MOD-1 (I1 ler received_at_* quando o timestamp do P4 vier nulo; combinar relógio MONOTONIC × MONOTONIC_RAW).
- Plano: clonar i4/i5 no scratchpad, comparar com I4 503f64b / I5 d7b1379 (build inf) e as pendências do CLAUDE.md §8; criar journal.md na raiz (pedidos, estado, pendências, tarefas, mensagens, resultados).

### 2026-11-27 — levantamento das infs e journal.md (feito)
- I4 main = 503f64b (nada novo; pyarrow/mediapipe/webcam/s6 iguais). I5 main 4d79472 (25/11): base l4t-tensorrt r10.3 (JP6 ok), sem torch → src/p2_runtime.py (imitação local do P2) devolve texto fixo "Transcrição processada via engine acelerado P2": transcrição falsa. I6 main 89143c9: lê P4 por SHM (I6_SOURCE_MODE). I2 5f4957c e I3 0a7f944: só docs. I7/I8/I9 iguais.
- Arquivos: journal.md (novo, raiz), CLAUDE.md (§0 regra do journal; §8 I4/I5/I6), PROGRESSO arquivado (13–18/11 → temp/PROGRESSO-arquivo-2026-11-27.md). Push dos commits de 26/11 já feito (main = origin/main).
- Próximo: decisões do usuário (ver Estado atual).

### 2026-11-27 — decisões do usuário para levantar todas as infs
- I5 fora + recado à VER-4; a inf passa a usar o I1 (e o I2) da inf_a4, sem o I1 permanente; I2 → 5f4957c, I3 → 0a7f944, I6 → 89143c9.
- Plano: inf sem i2 próprio (evita trilhas em dobro), container_i1 = ods-inf_a4/i1, pedido ao I1 com "source": "/videos-p3/<EQUIPE>.mp4" quando o vídeo do P3 existe (VER3 não está na pasta da SIS-2); ods.sh trocar inf mantém e sobe a inf_a4 antes; inf_a4 I2 → 5f4957c (docker tag na placa).

### 2026-11-27 — inf sobre a inf_a4 (feito, sem commit)
- Arquivos: inf/inf.env (I2 5f4957c, I3 0a7f944, I6 89143c9; comentário do VER3), inf_a4/inf_a4.env (I2 5f4957c), inf/docker-compose.yml (i2 comentado com motivo e como desfazer; cabeçalho), inf/inf.sh (container_i1/i2 = ods-inf_a4; checar_i1 confere I2 e avisa do I1 permanente; pedir_i1 com "source": "/videos-p3/<EQUIPE>.mp4" se existir; ETAPAS e aceite_conferir sem i2; status), validacao/inf/testar-inf-repos.sh (R-I1 no i1 da inf_a4), comum/lib.sh (--manter repetível), ods.sh (base_de: trocar inf mantém e sobe a inf_a4), guia da inf, README, CLAUDE.md, journal.md (recado VER-4 em §4.2).
- Validado: bash -n (inf.sh, ods.sh, lib.sh, testar-inf-repos.sh), YAML do compose da inf, simulação do trocar. Não rodado: docker compose config (sem binário), placa.
- Na placa: o I2 da inf_a4 muda de etiqueta (docker tag) → o subir recria o container i2.

### 2026-11-27 — I4 e I5 fora da build inf (pedido do usuário)
- I4 comentado no compose (i4-server, i4, i4-video, com motivo e como voltar), ETAPAS ("i3 i6 i9" "i8" "i7"), aceite_conferir i6 i9, disparo comentado, T-I4 = AVISO, ./inf.sh i4 recusa; testar-inf-repos.sh: i4 fora de TODOS e recusado; inf.env nota; guia, README, CLAUDE.md, journal.
- Validado: bash -n, YAML (serviços: i3 i6 i6-gerar-video i7 i8 i9 kafka-topicos).
- Atenção: imagens ods-i4* já na placa ficam órfãs (nenhum compose as lista): remoção manual, só se o usuário pedir.

### 2026-11-27 — pergunta: com a placa vazia sobe I1–I9 menos I4/I5? O que dispara I3/I7/I8?
- Resposta: só via ./ods.sh trocar inf (base_de sobe a inf_a4: I1 + I2 contínuos, engines); ./inf.sh sozinho só avisa que falta o I1. A inf constrói i3/i6/i8/i9/i7 e deixa de pé i6/i9. I3/I7/I8 = perfis one-shot: rodam só com ./inf.sh i3|i7|i8 ou no ./inf.sh testar (compose run --rm, processam a entrada e saem). I1 também só trabalha com START.

### 2026-11-27 — 1ª subida da inf na placa rodou o código antigo
- Saída trazida pelo usuário: subiram i4-server, i4 e i2 do projeto ods-inf, e a checagem procurou o builds/i1. Isso é o inf.sh de antes do 4dbbb0d: faltou o `git pull` na placa (o commit já está no GitHub).
- Próximo: na placa, `git pull` e depois `./ods.sh trocar inf`. O `up --remove-orphans` e o `limpar --manter` tiram os containers antigos i2/i4 da ods-inf.

### 2026-11-27 — git pull na placa barrado por edições à mão na inf
- O diff trazido mostra que alguém religou o I5 na placa, sob demanda: perfil i5, I5_REF 4d79472, funções rodar_i5/parar_i5, T-I5 com PASSOU/AVISO/FALHOU, áudio audio4.ogg, i5-cache, depois do I7 na sequência.
- Isso contraria a decisão do usuário (I4 e I5 fora). E o I5 4d79472 devolve uma transcrição falsa sem PyTorch, então o T-I5 passaria com texto falso.
- Recomendado: `git stash push -m edicoes-manuais-inf-placa-27-11 -- builds/inf/` e depois `git pull`. Nada portado para o repositório. O stash fica guardado até o usuário decidir.

### 2026-11-27 — git pull na placa OK (4dbbb0d)
- Stash feito e pull concluído. Na placa ficam arquivos fora do Git:
  - builds/i5/ inteiro está staged (A), sem commit: é a build própria do I5 que o usuário tem na placa.
  - Soltos (??): RECADO-VER-4.md, patches/ e provar.sh/servico.sh do i5; backups *.bak-* e inf.sh.backup-antes-i5 na builds/inf; inf.local.env.placa e i1.local.env.placa, que a lib não lê, porque ela só lê <app>.local.env.
  - builds/inf/.docker-compose.yml.swp: um vim aberto ou um vim antigo que caiu.
- Nada foi tocado. Próximo: ./ods.sh trocar inf e ./inf.sh testar.

### 2026-11-27 — inf validada na Jetson (arranjo novo)
- ./inf.sh testar (Kafka da nuvem, I1 VER3 150 quadros): PASSOU 8, FALHOU 0, AVISO 2 (I4/I5 fora). I1 +150, I2 +150, I3 +1/+1, I6 +15, I7 4 placas -fp16, I8 +4, I9 +150. RestartCount 0, RAM 3,9 GB livres.
- Observações: ods.i6.image_analysis 625 mil mensagens (+383 no teste): I6 contínuo publica por quadro. ods.p5.audio_chunk 734 vem de outra build (a do I5 do usuário), sem mudança no teste.
- Arquivos: validacao/inf/evidencias/aceite-inf-20261127-005013.txt, journal.md, CLAUDE.md §5.

### 2026-11-27 — I4/I5 fora do inf.env + guardar-no-notebook.sh da inf
- inf.env: I4_REF/I5_REF e I4_*/I5_* comentados. O preparar-codigo só lê ^X_REF=, então não clona mais os dois. Nada ativo em inf.sh, compose ou testar-inf-repos.sh usa essas variáveis (grep). As imagens da build vêm do `compose config --images`, que não as incluía.
- builds/inf/guardar-no-notebook.sh: molde do inf_a4. Imagens ods-i3/i6/i7-gpu/i8-publisher/i9; --com-engine (app-plates-1.0.0); --comprimir-na-placa. Confere I3–I9_REF da placa. Volta: zstd -dc | ssh docker load (sem script de subir).
- Simulação (ssh e docker falsos): passa com e sem engine, SHA256SUMS ok, erro claro sem o inf.env na placa. bash -n ok; shellcheck e docker compose ausentes no notebook.
- Guia da inf (§1–3 sem o I4 ativo, novo §7) e builds/README.md atualizados.

### 2026-11-27 — análise: melhor app para build completa e A8 antigo
- Commits mais novos, por git ls-remote:
  - apps: A1 5e0f07e, A2 72cedda, A3 2c22c5c (dev 683ce00), A4 c280dea (+8 desde o 9d6cbd4: pede o I1 por ods.i1.command, relógio pelo quadro, Dockerfiles, compose.nuvem.yml), A5 c634433 (igual), A6 5ad584c, A7 0cbb34b, A8 main 2fe94db / develop f50b5a4 (só broker e documentação: nuvem como padrão; a8 "homologação": I7 da Jetson publica na nuvem);
  - serviços: S1 ae566e0, S4 298e3de, S5 1e79ff0.
- I1 cb5c381→3b2a9cc: só orquestrador, HOW_TO_RUN e compose. run_detector, Dockerfile.jetson e artifacts iguais, então o A8 com 3b2a9cc deve se comportar como em 14/11.
- Recomendação: A4. Riscos do A8 na placa: imagens apagadas no trocar inf (~2 h para reconstruir), disco, trocar a8 derruba a inf_a4, listeners do Kafka da placa a conferir.
- Não deu para contar o Kafka da nuvem daqui (sem cliente e sem acesso ao docker no notebook); a porta 9093 respondeu.

### 2026-11-27 — I7 contínuo: análise
- I7 1441bbb, scripts/aplicacaoModelov5-fast+rodosol.py:
  - --p4 lê o SHM P4R1 (fonte_p4.LeitorP4, que reconecta a cada leitura) até P4_ESPERA_S (padrão 30 s) sem quadros; sempre o quadro mais recente; sessão do P4.
  - --video termina no fim; janela de repetição pelo tempo do vídeo.
- Contínuo possível só pelo compose. Aguarda o usuário decidir onde (inf, nova inf_a8) e a fonte (P4 ou vídeo em laço).

### 2026-11-27 — build inf_a8 (I7 contínuo para o A8)
- Pedido: inf_a8 com I7 contínuo, VER5.mp4, Kafka da nuvem; analisar as outras inferências para o A8; script de guardar no notebook; perguntar se os scripts deixam comprimidos na placa.
- Decisões:
  - só o I7 contínuo, porque o A8 develop f50b5a4 consome só ods.i7.plate_read, com cancela por source_id cam-entrada/cam-saida e captured_at recente;
  - I1 VER5 sob demanda pelo orquestrador da inf_a4, porque um contínuo bloquearia o A4;
  - I2, I3 e I6 fora.
- Arquivos (builds/inf_a8/): inf_a8.env, docker-compose.yml (receita do i7 igual à da inf, conferida com diff), i7_continuo.py (ritmo do vídeo por invólucro do cv2.VideoCapture + runpy; I7_SCRIPT só para a simulação), inf_a8.sh, limpar.sh, preparar-codigo.sh, inf_a8.local.env.exemplo, contrato/validar_i7.py (validar_evento do I7), guardar-no-notebook.sh, subir-do-notebook.sh.
- Outros arquivos: ods.sh (NUVEM=(inf_a4 inf_a8), convivem_com; aviso quando uma app derruba as duas), validacao/inf_a8/GUIA-BUILD-INF-A8.md, builds/README.md, CLAUDE.md §5, journal.
- Validação (só no notebook):
  - bash -n e YAML;
  - ritmo do i7_continuo.py com cv2 falso: quadros a 0,5 s como no vídeo, e sem ritmo com I7_TEMPO_REAL=nao;
  - validar_i7.py com eventos do ConstrutorEventos do I7: recusa layout e placa inválidos e filtra o source_id;
  - inf_a8.sh contra docker falso: subir, testar 5/0/0 e falha 1/3/1, i1 (com a recusa por outro broker), status, placas;
  - ods.sh trocar inf_a8/inf_a4/inf mantém as duas; trocar a8 derruba as duas com aviso.
  - Sem docker compose no notebook.
- Comprimidos na placa: nenhum script grava (grep em builds/ e validacao/). Os de guardar/subir passam pelo ssh. Na placa só ficam ~/build-<app>.log, que cresce com tee -a, e o cache de build.
- Próximo: commit (aguarda o usuário); na placa: git pull, ./ods.sh trocar inf_a8, ./inf_a8.sh testar.

### 2026-11-27 — inf_a8 de pé na placa
- O usuário informou que a build inf_a8 está rodando. Pendente: guardar no notebook (guardar-no-notebook.sh, roda no notebook) e trazer o ./inf_a8.sh testar.
- Pedido novo: ver qual outra aplicação pode receber uma build de inferência.
- Análise: tópicos consumidos no HEAD de cada app:
  - A1 5e0f07e: ods.i8.piece_analysis + industria.defeito_classificado, P7, S4, S5; deploy na GCP;
  - A2 72cedda: ods.i6.code_read + S4; broker da nuvem no liberar.py; catracas.json cam0→catraca-01; QR = AES (A2_AES_KEY, padrão 'a'*32) com CPF e janela start<=agora<=end; a geração está em utils/payload.py e web-app/backend/services/payload.py;
  - A3 dev 683ce00 e A5 c634433: só S1/S2/S3/S4;
  - A6/A7: I4/I5, fora.
- I8 main 051851f: replay.py lê quadros e detecções de arquivo e faz inferência real (models/*csv-001.json, P2 CPU); sem consumidor ao vivo de ods.i1.detections.
- Recomendação: A2 primeiro. Depende de um QR válido no vídeo: gerar com o código do próprio A2 ou pedir um à VER-2 (decisão do usuário).

### 2026-11-27 — 1º testar da inf_a8 na placa
- PASSOU 1 (T-I7C), FALHOU 3 (T-I7, T-I7G, T-C1), AVISO 1. Nenhuma ods.i7.plate_read em 300 s; o tópico ficou em 26 (igual ao fim da inf); 1 volta; memória 3,7→3,9 GB.
- Hipóteses: VER5.mp4 longo, com carros depois dos 5 min no ritmo real; leituras abaixo de 0,9 (baixa_confianca) ou repetidas, que não são publicadas; ritmo quebrado; vídeo sem placa legível (a inf usava o cam0.mp4).
- Teste ajustado: o T-I7G lê a artifact_version do log quando não há mensagem; o relatório lista o progresso do I7 sem leitura.
- Evidência copiada para validacao/inf_a8/evidencias/. Próximo: pedir ao usuário o log do I7 e o resultados.csv.

### 2026-11-27 — causa: VER5.mp4 sem placas brasileiras
- Log: 18000 quadros a 60 q/s (300 s), 2 voltas completas, artifact_version app-plates-1.0.0-fp16+cct-s-v2-global. O I7 detecta placas, mas todas saem "Inválida"/"Sem Leitura" (34A36837, BM1111, VW939J…: parecem turcas) e nenhuma é publicada.
- O ritmo do vídeo e a GPU estão OK. O vídeo serve ao I1 (detecção), não ao I7 (formato BR).
- Proposta: I7_VIDEO_DIR=/var/lib/ods/videos e I7_VIDEO=cam0.mp4 (vídeo da VER-5, 4 placas em 20 quadros na inf). Teste no inf_a8.local.env antes de mudar o .env. Aguarda o usuário.
- inf_a8.env: I7_TESTE_ESPERA_S passou de 300 para 420 (uma volta + pausa + folga).

### 2026-11-27 — cam0.mp4 como padrão da inf_a8
- O usuário mostrou que a pasta da SIS-2 só tem INV1/INV2/VER2/VER2_2/VER5 e que a câmera real do P4 não funciona.
- inf_a8.env: I7_VIDEO_DIR=/var/lib/ods/videos, I7_VIDEO=cam0.mp4. Comentários, guia, README e CLAUDE.md ajustados. Sem commit.
- Na placa: testar antes pelo inf_a8.local.env, ou fazer commit + git pull.

### 2026-11-27 — inf_a8 validada na Jetson (cam0.mp4)
- ./inf_a8.sh testar PASSOU 5/0/0: 9 placas válidas (OVK7900…), -fp16, atraso 0,1 s, RestartCount 0, 3 voltas, RAM 3,8 GB. plate_read 44→53 na nuvem.
- Evidência em validacao/inf_a8/evidencias/aceite-inf_a8-20261127-020650.txt. Próximo: guardar-no-notebook.sh (no notebook); commit da evidência (aguarda o usuário).

### 2026-11-27 — build inf_a2 (I6 contínuo para o A2)
- O usuário está guardando a inf_a8 no notebook. Pedido: a inf_a2 e depois a próxima melhor aplicação.
- Arquivos (builds/inf_a2/): inf_a2.env, docker-compose.yml (i6 com a mesma imagem da inf, mais o i6-gerar-video), codigo_a2.py (AES pelo openssl, chave por env), i6/gerar_video_qr_a2.py, contrato/validar_i6.py, inf_a2.sh, limpar.sh, preparar-codigo.sh, secrets e local .exemplo, guardar/subir-do-notebook.
- Outros arquivos: builds/comum/ritmo_video.py (genérico); ods.sh com NUVEM=(inf_a2 inf_a4 inf_a8); guia; README; CLAUDE.md; journal.
- Validação (só no notebook):
  - o código gerado passou no liberar_entrada do A2 72cedda;
  - vídeo gerado com opencv-contrib 5.1 (venv no scratchpad) e lido pelo pyzbar no ritmo do vídeo (2,1 s);
  - validar_i6 com o leitor.py real (code_type QR_CODE);
  - inf_a2.sh contra docker falso: subir, regerar, testar 5/0/0, outra chave, sem leituras, chave curta.
- Pendente: confirmar com a VER-2 a chave do A2 da nuvem; rodar na placa.

### 2026-11-27 — build inf_a1 (I8 contínuo para o A1)
- Próxima aplicação: o A1 (consome ods.industria.defeito_classificado 2.0). O A3 e o A5 só consomem S1–S4; o A6 e o A7 dependem do I4 e do I5, que estão fora.
- O I8 051851f não tem imagens nem manifesto real (docs/sprints/sprint-3.md), então não há inferência real. A build roda em laço o publicador oficial com os 4 mocks 2.0 (comum/i8/publicar_exemplos.py), a cada 60 s.
- Arquivos (builds/inf_a1/): inf_a1.env (I8 051851f e A1 5d17305, o mesmo clone da inf; idêntico ao HEAD 5e0f07e nos arquivos usados), docker-compose.yml (laço sh), inf_a1.sh (testar, i1 VER1 com source /videos-p3, status), contrato/validar_a1.py (o contracts.py do A1 carregado pelo caminho), limpar.sh, preparar-codigo.sh, guardar/subir-do-notebook.
- Outros arquivos: ods.sh com NUVEM=(inf_a1 inf_a2 inf_a4 inf_a8); guia; README; CLAUDE.md; journal.
- Validação (só no notebook): os mocks preparados passaram 4/4 no validate_piece_analysis do A1 (jsonschema no venv); inf_a1.sh contra docker falso: subir, testar 3/0/0, parado 1/2/0, i1, status.

### 2026-11-27 — inf_a4 frente ao A4 (análise)
- A4 c280dea, back/kafka_bridge.py: comandar_i1 manda envelope CMD 6c {action, squad: INV1}, START na abertura, HEARTBEAT a cada 20 s quando ao_vivo, STOP no fim. O orquestrador 3b2a9cc (parse_control_command) aceita o envelope. Sem source: o I1 lê /home/sys2/SIS-2/videos/INV1.mp4 com source_id INV1. O A4 cronometra pelo frame_index (RELOGIO_QUADRO), então não precisa de ritmo.
- Falha: INV1.mp4 tem 32,1 s (963 quadros, 29,97 q/s; cópia em assets/). No fim, a sessão acaba; o HEARTBEAT para equipe não ativa é ignorado (orchestrator.py:511). A partida fica sem detecções depois de ~40 s.
- Correção: o A4 mandar START a cada 20 s (orchestrator.py:518: START repetido da equipe ativa renova o lease; com a sessão encerrada, cria um job novo e o vídeo recomeça). Alternativa: o I1 ter laço. Contorno possível no P3: um vigia na inf_a4 que reenvia o START (não feito; aguarda o usuário).
- Conflitos: o ./inf_a4.sh testar (INV1) durante uma partida renova o lease do A4 em vez de abrir sessão própria; os ./inf_a8.sh i1 e ./inf_a1.sh i1 entram na fila FIFO na frente do A4.

### 2026-11-27 — subir-do-notebook confere a build da pasta
- O usuário passou a pasta inf_a4-20261126-2152 ao script da inf_a8; ele recusou só pelo I7_REF vazio.
- inf_a1/a2/a4/a8 subir-do-notebook.sh: leem o '# Build <app> guardada' do manifesto e recusam pasta de outra build, indicando o script certo. Testado com pastas falsas. Sem commit.

### 2026-11-27 — pedido: atualizar a inf com as correções das equipes; rever sob demanda × contínuo; situacao_componentes.md
- Pedido: grupos anunciaram correções; atualizar a inf; rever se I3/I7/I8 devem ficar sob demanda (como o I7 do A8, que precisava ser contínuo); garantir que as infs atendam aos A's da nuvem; ver se algum I depende de P ou B na placa (P4 já roda); falhas no journal; gerar situacao_componentes.md (tabela por componente: sobe?, testes, passam?, pendências e solução).
- ls-remote 27/11: mudaram I4 503f64b→d6a2185 (27/11), I5 →aabe73b (27/11: P2 0.2.0a3 real, sem fallback falso, SHM do P5), I9 8ae3933→249ac83 (27/11: Dockerfile próprio, lotes), P4 →2b136d1 (27/11: laço contínuo de MP4), A5 c634433→fe2b9a1 (27/11: Kafka da nuvem, I3/P6 reais). Iguais: I1 develop 3b2a9cc, I2 5f4957c, I3 0a7f944, I6 main 89143c9 (develop é mais velha), I7 main 1441bbb (development 9e24056 com ao vivo, não mesclada), I8 main 051851f, P2 0.2.0a3.
- Clones em scratchpad/repos (sessão 4c377f70).
- Respostas do usuário: (1) a inf passa a rodar SOBRE as inf_aX (trocar inf sobe inf_a4, inf_a1, inf_a2, inf_a8; a inf perde I6/I7/I8 próprios; fica I9 contínuo + I3 sob demanda; testar confere todos os tópicos). (2) I4 e I5: atualizar commits (comentados) e manter fora.
- Achados até aqui: I9 249ac83 tem Dockerfile próprio (python 3.12-slim, USER nobody) e 138/138 testes OK no notebook; I5 aabe73b 30/34 no notebook (2 VAD falham sem torch = imagem da Jetson cai no VAD por energia, sem Silero; 2 pedem librosa não declarado); I5 precisa P5 (repo p5 só script de gravação) e engines Whisper do P2; I6 main volta "video": "/tmp/VER2" (P4 usa /tmp/p4_file_shm); A5 fe2b9a1 e A3 dependem de I1 VER3/VER6 contínuo e ninguém manda START (orquestrador 1 modelo por vez).
- Feito (27/11 tarde): inf.env (I9 249ac83; I2/I6/I7/I8/A1 fora; I4 d6a2185 e I5 aabe73b comentados; INF_ESPERA_NUVEM_S=420), docker-compose.yml (só kafka-topicos, i3, i9 com o Dockerfile da equipe), inf.sh (checar_nuvem, espera conjunta só dos contínuos rodando, T-I6/I7/I8 pelos tópicos, T-I7 -fp16 pelo log do i7 da inf_a8; i6/i7/i8 → erro apontando a build), guardar-no-notebook.sh (só I3, I9; --com-engine saiu), limpar.sh (comentários), ods.sh (base_de inf = inf_a4 inf_a1 inf_a2 inf_a8; sobe todas), validacao/inf/testar-inf-repos.sh (na inf, imagens e REFs das builds da nuvem; corrige R-I2, que falhava desde 27/11 por i2 fora do compose), GUIA-BUILD-INF.md, builds/README.md.
- Validado só no notebook: bash -n; YAML; docker falso (scratchpad/sim): testar tudo de pé 8/0/2; sem inf_a8 7/1/2 sem esperar; sem as 3 5/3/2; I7 fp32 → T-I7 FALHOU; status; i7/i8 → erro; ods.sh trocar inf sobe inf_a4, a1, a2, a8, inf. Sem docker compose nem shellcheck aqui.
- Próximo: situacao_componentes.md, journal, CLAUDE.md §5/§8.
- Escritos: situacao_componentes.md (raiz), journal §1/§2/§3/§5.1/§7/§8, CLAUDE.md §5 (inf) e §8 (MOD-1, VER-3, INV-2, VER-4, SIS-2, VER-2, VER-5); R-I6 no testar-inf-repos.sh (test_i6.py 18/18 no notebook). Sem commit.

### 2026-11-27 (noite) — regra da branch mais apta; A's prontos; commit
- Pedido: se o código mais apto estiver noutra branch que não a main, a build usa ela; commit; listar os A's prontos em teoria.
- Conferido (git rev-list contra todas as branches remotas, clones em scratchpad/repos): I1 develop 3b2a9cc (main só merges antigos); I2/I3/I4/I5/I9 só main; I6 develop 6 atrás da main; I8 develop/Feature (3-4/11) divergentes e mais antigas; I7 development 9e24056 contém a main 1441bbb (o commit da main fora dela é só o merge, árvore = 4b0b6b4) e traz validação de contrato antes de publicar, SALVAR_MOSAICOS, ao vivo http/rtsp.
- Feito: inf_a8.env I7_REF=9e24056… (com como voltar), compose SALVAR_MOSAICOS=publicados, docstring do i7_continuo.py, guia inf_a8, situacao_componentes.md (branch usada, linha do I7, §3, §4 A's prontos), journal, CLAUDE.md §2/§5/§8.
- Validado no notebook: py_compile dos scripts do I7 9e24056; evento do ConstrutorEventos dele passa no contrato/validar_i7.py (CONTRATO 1 1). Não construído na placa.
- A's (código de 27/11): A8 develop consome i7.plate_read; A4 main c280dea pede i1.command e lê i3/s1; A2 main lê i6.code_read, chave padrão "a"*32 via A2_AES_KEY; A1 lê defeito_classificado; A5 lê s2/s3 + i3.calibration; A3 dev lê s1/s2/s3; A6 lê i4.*; A7 cdaf316 lê i5.transcript.
- Commit: só os arquivos do P3 desta frente; builds/a2 e validacao/a2 (alterações antigas) ficaram de fora.

### 2026-11-27 (noite) — placa: trocar inf e status
- Resultado (usuário): ods-inf-i9 249ac83 construída e de pé; inf_a4 (i1, i2), inf_a2 (i6), inf_a8 (i7), inf_a1 (i8) running, 0 reinícios. RAM disponível 2637 MB. Disco 4,8 GB livres (92%).
- Próximo: conferir a imagem do i7 (9e24056?), docker builder prune -af, testar inf / inf_a8 / inf_a2 / inf_a1; remover órfãs (ods-i9:8ae3933, ods-i7-gpu:1441bbb) se o usuário quiser.


### 2026-11-28 12:10 — placa: todos os testes da inf e das inf_aX
- Resultado (usuário, ods-pc, Kafka da nuvem): inf 8/0/2 (T-I4/T-I5 fora); inf_a8 5/0/0 com o I7 9e24056 (-fp16, 9 placas, 0,1 s, 933 voltas sem reinício); inf_a2 5/0/0 (1ª vez na placa; QR válido até 27/12/2026, chave de teste); inf_a1 3/0/0 (1ª vez; 4/4 no validador do A1). Status: tudo running, 0 reinícios, i9 up 15 h; RAM 2,5 GB; disco 4,8 GB (92%).
- Observações: ods.i6.image_analysis 1,216 milhão (+233 em ~1 min); ods.p5.audio_chunk tem 734 mensagens na nuvem (alguém publica P5 por Kafka, parado durante o teste); ods.i1.command cresce sem teste nosso (A4 da nuvem ou outros); i7 516 MiB.
- Evidências gravadas em validacao/{inf,inf_a1,inf_a2,inf_a8}/evidencias/.
- Próximo: atualizar situacao_componentes.md, journal, CLAUDE.md §5; remover órfãs com o usuário.
- Feito (12:20): situacao_componentes.md (§0 estado na placa, linhas I1–I9, §3 o que falta, §4 A's), journal (§1, §2, §3, §8), CLAUDE.md §5. Sem commit.
- Commit b658358 (30/11): evidências de 28/11, situacao_componentes, journal, CLAUDE.md. Sem push. builds/a2 e validacao/a2 continuam fora.

### 2026-11-30 — correção do usuário: aplicações testadas uma de cada vez
- O I1 com um modelo por vez não é bloqueio. Conferido no orchestrator.py (develop 3b2a9cc): START sem "source" procura VER3/VER6 em /home/sys2/SIS-2/videos (não há esses vídeos), cai nas fixtures do pacote ou dá FileNotFoundError. Logo, no teste do A5/A3 o P3 pede o I1 com o epi.mp4 (./inf.sh i1 VER3|VER6).
- Atualizados: situacao_componentes.md (I1, I9, §2, §3, §4, resumo), CLAUDE.md §8 (MOD-1, VER-3), journal (§2, §3, §5.1, §7, §8). Memória: testes-uma-app-por-vez.

### 2026-12-01 12:40 — Docker parado na Jetson
- Sintoma: `./inf.sh status` → sem /var/run/docker.sock.
- Diagnóstico (usuário): placa ligada há 14h39 (reinício ~22:00 de 30/11); docker.service, docker.socket e containerd **disabled** e inactive; journal do boot atual sem entradas do docker (não tentou subir); disco 5,9 GB livres (90%), não é disco cheio.
- Estranho: /var/lib/docker só 1,6 GB (as imagens das builds somavam muito mais) → conferir data-root (/etc/docker/daemon.json) e quem desabilitou (journal do boot anterior, apt history).
- Próximo: usuário roda a checagem; decidir start (agora) × enable (permanente; afeta outros grupos).
- 12:50 — daemon.json sem data-root (só runtime nvidia + rotação de log). /var/lib/docker sem overlay2 (tem rootfs/, image/): imagens provavelmente no store do containerd (/var/lib/containerd), o que explica 1,6 GB; /var = 26 GB. Journal volátil: não dá para saber quem desabilitou (sem apt nem bash_history). Próximo: conferir /var/lib/containerd, `systemctl start containerd docker` (sem enable), docker info/images/ps, `docker start kafka`, status das builds.

### 2026-12-01 13:10 — e-mail da VER-5 (I7/A8): análise e decisões
- Conferido nos repos (clones no scratchpad): I7 main 7cd86d2 = development + merge; diff 9e24056..main só em docs (.md, .env.example). A8 main c2fe14c = develop + merge; f50b5a4..main muda código (camera.js com CNPJ, saída própria, filtro por empresa, Dockerfiles sem root, KAFKA_GROUP_ID configurável). database.sql NÃO é aplicado pelo compose do A8 (passo manual 3.3 do docs/docker.md).
- Decisões do usuário: (1) inf_a8 mantém I7 9e24056 (código idêntico, sem reconstruir), só registrar equivalência com a main 7cd86d2; (2) NOVA build mínima do A8 (mysql+backend+frontend da main), sem I7 (vem da inf_a8); builds/a8 antiga fica; (3) A8 da placa no Kafka da nuvem com grupo próprio (A8-acesso-jetson).
- Próximo: ler ods.sh/lib.sh/inf_a8 para o molde; criar a build; atualizar CLAUDE.md §8, situacao_componentes, faltaA8, journal.
- 13:40 — Feito: builds/a8_min/ (a8_min.env, compose, a8_min.sh com testar T-A1–T-A8/decisoes/log, limpar.sh, preparar-codigo.sh, .secrets.env.exemplo, .local.env.exemplo); ods.sh (base_de a8_min → inf_a8; convive com NUVEM); inf_a8.env (comentários: I7 main 7cd86d2 = 9e24056 em código; A8 main c2fe14c; source_id com CNPJ); CLAUDE.md (§2 branches, §5 a8_min, §6 lição do Docker disabled, §8 VER-5); faltaA8.md (itens 5–14 marcados); situacao_componentes.md; builds/README.md; validacao/a8_min/GUIA-BUILD-A8-MIN.md; journal.
- Validação: só `bash -n` (ok). `docker compose config` e shellcheck NÃO rodados: notebook sem compose/permissão no Docker; download das ferramentas negado.
- Próximo: usuário volta com a saída do `systemctl start containerd docker` (imagens presentes?), `docker start kafka`, status das inf*; na placa: `git pull`, `docker compose config` da a8_min e `./ods.sh trocar a8_min` antes de sexta. Responder à VER-5 (I7 parado = Docker desabilitado após a queda).
- 14:30 — Usuário: Docker religado na placa e I7 da inf_a8 de pé de novo (respondeu à VER-5; perguntou se basta subir o A8 do repo escutando o Kafka da nuvem). Pediu commit da a8_min e passo a passo na Jetson. Commit sem as alterações antigas do builds/a2 e validacao/a2 (seguem fora).

### 2026-12-01 15:00 — e-mail da VER-4 (Mateus): o que falta no I5
- Conferido: I5 main segue aabe73b (nada novo desde 27/11); repo p5 segue só com meu_script.py (b1ff919, 0b90556).
- Feito: rascunho de resposta (na conversa): bloqueio principal é o P5 (SIS-2) e as engines do Whisper (SIS-1/P3); do lado da VER-4 só Silero sem torch e librosa; I5 fora da inf por decisão do P3. Perguntas: quem publica ods.p5.audio_chunk; ok usar P5_INPUT_MODE=kafka.
- 15:20 — Pergunta: dá para compilar o Whisper? Levantado: p2 main fddf028 (whisper_setup só com logits, 1 processo por etapa); spec 009: 05/11 na Jetson o encoder FP16 compilou, o decoder deu OOM (CUDA error 2); o fddf028 nunca rodou na placa (T11 aberto). I5 aabe73b espera engines em /opt/ods/engines (P2_ENGINE_DIR). Resposta: dá, com disco (~2–2,5 GB transitórios) e GPU livre (parar I1/I7 durante a compilação); sugerido depois de sexta ou após liberar imagens antigas.
- 15:50 — Whisper, viabilidade (código do P2 main fddf028): compile() lê o ONNX inteiro (bytes) + onnx.load (proto) + SerializeToString → ~3 cópias do decoder (~600 MB cada) na RAM antes do parser; parser/builder seguram os pesos; workspace fixo 1024 MB (WORKSPACE_MB); _inspect e smoke_test desserializam o engine de novo e rodam na forma máxima (448 tokens). copy_sources copia o ONNX para a pasta do engine (disco ×2). Runtime TRT não confere o ONNX. Engine root padrão /opt/ods/engines (P2_ENGINE_DIR); o encoder de 05/11 pode já estar lá.
- Plano proposto: medir (sem mudar nada) → preparar ONNX no notebook e copiar só os 2 necessários → janela de manutenção com I1/I7/I9/I6/I8 parados + drop_caches (+ opcional: desktop desligado) → encoder (ou reaproveitar) → decoder. Se ainda faltar memória: ajustes no P2 (workspace configurável, liberar cópias, max tokens 224), que é do SIS-1.

### 2026-12-01 16:30 — pedido: reler o p5 e ver se fornece o serviço
- Conferido (clone no scratchpad): p5 só main, 2 commits (b1ff919 21/10, 0b90556 04/11), README "# p5", meu_script.py: grava 6 s do microfone USB (pyaudio, 48 kHz mono paInt16, CHUNK 1024) em WAV + JSON de telemetria e sai. Sem Kafka, sem SHM, sem laço, sem session_id/source_id/message_id, sem Dockerfile/requirements. Detalhes: comentário diz 44,1 kHz mas é 48000; horário tirado DEPOIS do read (fim do bloco), datetime.now() sem fuso; inicio_gravacao_iso gravado no fim; enumeração por host API 0 com get_device_count() global.
- Consumidor: I5 aabe73b lê /dev/shm/jetson_audio_stream_raw (padrão, P5_INPUT_MODE=shm) ou ods.p5.audio_chunk (kafka; tem mock_p5_producer.py). Contrato só no B1 (schemas/P5/audioChunkEvent.schema.json: message_id/session_id uuid, captured_at com fuso, payload chunk_index/sample_rate/channels/sample_format/duration_ms).
- Procurado produtor em todas as branches de p4, p6, s4, a6, a7, i4, b1, sis-1 + gh search code: nenhum. P4 docs: sincronização com o P5 pendente. P6 só imprime "Gravando P4/P5".
- Conclusão: P5 não fornece o serviço; A6/A7 (e I5) seguem bloqueados. Contorno possível do P3 (não feito, depende do usuário): publicar ods.p5.audio_chunk a partir de arquivo com o mock_p5_producer do I5, ou escrever um P5 mínimo do P3.
- Arquivos: journal.md (pedido, §7, §8), Estado atual (bloqueios). Próximo: aguardar decisão do usuário sobre contorno/recado à SIS-2.

### 2026-12-01 17:00 — pergunta: o I5 tem pendência com o P2?
- I5 aabe73b: Dockerfile.jetson instala p2[trt] 0.2.0a3 (release mais nova; main fddf028 só mexe em examples/tests/spec); P2_ENGINE_DIR=/opt/ods/engines; WhisperBridge carrega whisper-small-encoder-1.0.0 e whisper-small-decoder-1.0.0 (P2_WHISPER_ENCODER/DECODER); src/whisper_demo.py = cópia do examples/whisper_demo.py do P2 + fallback de import e busca do tokenizer. Sem USER (root).
- P2 spec 009: 05/11 Jetson encoder FP16 ok, decoder CUDA error 2 (memória); T20 fddf028 (decoder só logits) não rodado na placa; T11 e T12 (release 0.2.0) abertos.
- Resposta: pendência única = engines do Whisper (compilar decoder na placa / P2 validar fddf028). API e versão ok.

### 2026-12-01 17:15 — pergunta: o I5 tem tudo para o P2 compilar?
- Conferido: insumos da compilação vêm do P2 (examples/whisper_setup.py, main fddf028): baixa encoder_model.onnx e decoder_model.onnx do HF onnx-community/whisper-small com sha256 fixo, poda o decoder para só `logits`, empacota (artifact_id whisper-small-encoder/decoder, 1.0.0, FP16, perfis mel [1,80,3000], tokens 1..448 opt 64) e compila. O I5 não versiona ONNX nem pacote (não precisa).
- Compatibilidade I5 aabe73b × resultado: refs whisper-small-{encoder,decoder}-1.0.0 iguais; entradas input_features / input_ids + encoder_hidden_states e saída logits iguais; tokenizer com o mesmo sha256 (Dockerfile.jetson baixa); idioma pt; MAX_TOKENS 448 igual.
- Resposta: o I5 não fornece insumos à compilação, nem precisa; está compatível com o que o whisper_setup gera. Falta só rodar a compilação na placa (decoder).

### 2026-12-01 19:00 — pedido: I7 justifica refazer a imagem? I4 pronto para subir?
- I7: main 7cd86d2 (01/12) × 9e24056 da inf_a8: diff só em .env.example, MUDANCAS_VER5.md, README, RODAR_NA_JETSON, COMO_USAR_O_DOCKER (docs). Nenhuma branch tem código além da main (bugfix/correcao-merge e revert-8 têm commits de 04/11, antigos). Novidade só de configuração: SOURCE_ID=<CNPJ>/cam-entrada (opcional; cam-entrada segue aceito) — muda no compose, sem rebuild. Conclusão: NÃO justifica refazer ods-i7-gpu.
- I4: main 29ddb21 (01/12, lucas-sacchi): modo CALIBRADO (DTW, pipeline/libre_se + live/ao_vivo_calibrado.py, calibrar_libre_se.py, teclado.py, trava.py). Commit admite que model_versao_final.pt (d6a2185) acerta "quase zero ao vivo".
  - Defeito: ao_vivo_calibrado.py e calibrar_libre_se.py importam abrir_fonte de pipeline.live.ao_vivo_local, que não existe em nenhum commit → ImportError na partida (arquivo local não commitado?).
  - Sem dados: pipeline/libre_se/calibracao/<usuario>/ não está no repo → SystemExit "Calibre primeiro" mesmo com o import corrigido.
  - Calibração é interativa (câmera ao vivo + teclado, 325 gravações por pessoa): não roda em container sem TTY; feita no PC de cada um e commitada.
  - requirements-i4.txt, dockerfile.python e docker-compose.yml iguais ao d6a2185: pyarrow sem teto continua; compose da equipe ainda roda o ao_vivo com model_versao_final.pt e servidor C++.
  - Conclusão: I4 NÃO está pronto para subir. Recado à INV-2: commitar abrir_fonte (ao_vivo_local) e as calibrações; dizer qual modo vai na demo.
- Próximo: aguardar resposta do usuário/INV-2.

### 2026-12-01 19:20 — situacao_componentes.md: I7 e I4
- Feito: linha do I4 (29ddb21, pendências d–f e soluções), nota de branch do I7 (7cd86d2 só docs; sem outras branches com código), linha do I7 (não justifica rebuild; CNPJ no source_id só no compose), recados INV-2, data no topo. Sem commit.

### 2026-12-01 17:30 — pedido: confirmar nome da engine no p2-build + build específica do I5 (parte da inf geral)
- Plano: (1) ler p2-build/whisper_setup (nome da pasta, CLI, dependências); (2) ler I5 aabe73b (run.sh, consumidor Kafka, mock P5, config); (3) build no molde da inf_a8, entrando na inf por base_de; (4) validar local; (5) docs.

### 2026-12-01 18:10 — a8_min rodada na placa
- Clone /opt/ods/p3 estava na branch `provas` (outra pessoa; commit local 11fb3b2 sem push, alterna a branch). Usuário não quer derrubar nada: sem `ods.sh trocar`; worktree da main em /opt/ods/p3-main + cópia do a8_min.secrets.env; `./a8_min.sh subir`.
- Resultado: ./a8_min.sh testar PASSOU 9, FALHOU 1 (T-A3: Expo 8081 HTTP 000). Decisão OXG8134 -> negado (nao_cadastrado). Evidência: validacao/a8_min/evidencias/aceite-a8_min-20261201-180316.txt
- Próximo: logs do a8-frontend (expo start --host lan, sem TTY) para diagnosticar o 8081.
- 18:00 — CONFIRMADO (código do P2 main fddf028): pasta da engine = <artifact_id>-<artifact_version> (package.py: engine_ref), p2.load procura P2_ENGINE_DIR/<engine_ref>; whisper_setup grava whisper-small-encoder-1.0.0 e whisper-small-decoder-1.0.0 = refs do I5. engine_version = <ref>-fp16 (TRT) ou -fp32 (ORT).
- Achados no I5 aabe73b: (1) src/whisper_setup.py = cópia idêntica do fddf028 → compilar na própria imagem do I5, sem clone do P2; (2) Dockerfile.jetson sem P2_BACKEND=trt e PYTHONPATH=/app só (o I1 põe /usr/lib/python3.10/dist-packages, onde a base l4t-tensorrt guarda o tensorrt) e o scripts/1_principal sobrescreve PYTHONPATH → risco de cair calado no ONNX Runtime (CPU; o p2-build copia o ONNX para a pasta da engine). Contorno: chamar src/pipeline.py direto com PYTHONPATH + P2_BACKEND=trt; (3) consumidor SHM não reconecta (segmento recriado = I5 surdo) → simulador mantém o segmento; (4) mock Kafka do I5 usa librosa (ausente) e envelope diferente do B1; (5) transcrição em thread separada (fila), VAD fecha lote só com silêncio depois da fala → simulador manda silêncio contínuo.
- Desenho builds/inf_i5 (projeto ods-inf_i5, Kafka da nuvem): i5 contínuo (imagem ods-i5-gpu:<ref> do Dockerfile.jetson da equipe, sem mudança) + p5-sim contínuo (P3, mesma imagem, ipc shareable; silêncio contínuo, toca arquivos postos em /fila: ./inf_i5.sh falar) + whisper-engines (perfil engines: whisper_setup + conferência + transcrição de exemplo; ./inf_i5.sh engines [--parar-gpu]). I5_MODO=continuo (padrão da inf antiga) | wake-word. Teste T-I5C/T-P5S/T-I5V/T-I5/T-I5G/T-I5O/T-C1 (validar_envelope_i5 do I5). Entra na inf: base_de inf (opcional: falha só avisa), NUVEM.

### 2026-12-01 18:25 — T-A3: Expo lento no 1º acesso
- Logs: Metro subiu; web bundle 30,8 s no 1º pedido; depois 8081 → 200 (dentro e fora do container). Falha era o curl -m 10.
- a8_min.sh: esperar_http (curl -m 60, repete até ESPERA_WEB_S=120) no pos_subida e no T-A3. bash -n ok; sem shellcheck no notebook. CLAUDE.md §5 a8_min atualizado. Sem commit.

### 2026-12-01 18:35 — 8081 pelo notebook
- Notebook em 192.168.3.130 (fora da rede do laboratório): 172.18.4.56:8081 e :3000 sem resposta (timeout); 200.17.66.56:8081/3000/9094 também. Não dá para provar acesso de fora; a página respondeu 200 de dentro da placa.
- 18:10 — Escritos builds/inf_i5/{inf_i5.env, docker-compose.yml, inf_i5.sh, limpar.sh, preparar-codigo.sh, inf_i5.local.env.exemplo, p5_sim.py, whisper_engines.sh, contrato/validar_i5.py}. bash -n e sh -n OK. Próximo: validar compose (yaml + interpolação), pyflakes, simular p5_sim + consumidor SHM do I5 real no notebook (venv), validar_i5 com evento real do construir_envelope_transcricao; depois ods.sh/inf.sh e docs.
- 18:30 — Validação local (notebook, sem Docker/compose/shellcheck): YAML + interpolação OK (I5_IPC e WHISPER_FORCAR com padrão); bash -n/sh -n OK; pyflakes p5_sim.py e validar_i5.py OK. SIMULAÇÃO (scratchpad/sim-i5, Python 3.10, I5 aabe73b real): p5_sim.py → ShmAudioConsumer + RealtimeSpeechPipeline reais do I5 com P2 falso: 2 arquivos seguidos (audio4 14,4 s, audio9 6,4 s) → 2 transcrições, sem reconectar; 2496 de ~2500 blocos lidos; validar_i5 2/2, origem 2/2, versão -fp16; caso ruim detectado. CLI do whisper_setup/whisper_example confere com o whisper_engines.sh. P2 0.2.0a3: P2_BACKEND=trt sem tensorrt → P2Error claro; sem P2_BACKEND → backend ORT quebra (AttributeError ort_state.NotFound com onnxruntime 1.20.1) = pendência do SIS-1. Não simulado: inf_i5.sh contra docker falso.
- 19:00 — Integração e docs: ods.sh (apps, base_de inf += inf_i5, NUVEM += inf_i5, BASES_OPCIONAIS=(inf_i5) → falha só avisa, app_da_nuvem no aviso); inf.sh (NUVEM_SERVICOS += i5; testar toca INF_I5_AUDIO via ../inf_i5/inf_i5.sh falar; T-I5 PASSOU/FALHOU, AVISO sem a inf_i5; ./inf.sh i5 → falar; status com ods-inf_i5); inf.env (INF_I5_AUDIO; comentários); inf compose (nota histórica). validacao/inf_i5/GUIA-BUILD-INF-I5.md; builds/README.md; situacao_componentes.md (I5, A7, tabelas); CLAUDE.md §5 (subseção inf_i5) e §8 (VER-4, SIS-1); journal.md. bash -n de ods.sh/inf.sh OK.
- Estado: build escrita, NÃO rodada na placa, sem commit. Próximo (usuário, na placa): liberar disco p/ 8 GB, git pull, ./inf_i5.sh engines [--parar-gpu], ./inf_i5.sh, ./inf_i5.sh testar; trazer saídas. Perguntar se faz commit.

### 2026-12-01 18:45 — pergunta: VER-1 roda?
- a1 main 5e0f07e e i8 main 051851f sem mudança (ls-remote). Resposta: parte da placa (inf_a1) pronta, eventos sintéticos, sem P7; conferir se inf_a1 voltou após a queda de energia.

### 2026-12-01 18:50 — inf_a1 conferida
- ./inf_a1.sh testar 3/0/0 (18:18), I8 running 0 reinícios, 4/4 no validador do A1. Evidência validacao/inf_a1/evidencias/aceite-inf_a1-20261201-181656.txt. ods.i1.command +3 no período (outra origem pedindo o I1).

### 2026-12-01 19:30 — pedido: limpeza de disco na placa (para compilar o Whisper: 8 GB livres)
- Placa (saída do usuário): 4,2 GB livres (93%). De pé: a8_min (frontend, backend, mysql c2fe14c), inf (i9 249ac83), inf_a8 (i7 9e24056), inf_a1 (i8 051851f), inf_a2 (i6 89143c9), inf_a4 (i1 3b2a9cc, i2 5f4957c), kafka. Parados: kafka-topicos one-shots (ods-inf*, ods-i5 = build própria do usuário, 11 dias), a1-db-1 (outro grupo, não mexer), a8-mysql (3 semanas, container_name do compose do repo A8; não mexer sem conferir).
- Plano: 1º diagnóstico só leitura (docker system df, imagens por tamanho e se têm container, cache, du de /var/lib/containerd, /var/lib/ods, /opt/ods/src, journal); depois lista de remoção para o usuário aprovar. docker builder prune -af é permitido pela regra.
- 19:50 — Diagnóstico (placa): 4,2 GB livres; imagens 21,5 GB (5,5 GB recuperáveis, conta camadas compartilhadas e as bases do SIS-1), volumes 3,1 GB (2,6 GB sem container), cache de build 0. /var/lib/containerd 21 G, /var/lib/docker 13 G (era 1,6 G de manhã: investigar), /home/sys2 4,4 G (SIS-2, não mexer), /opt/ods/src 1,5 G, /home/ods 1,2 G. git pull na placa: "divergent branches" (placa tem commit local?).
- Classificação das imagens "livres" (grep nos .env): A) sem referência em build ativa → remover: ods-i7-gpu:1441bbb, ods-i4:503f64b, ods-i4-server:503f64b, ods-i4-video:p3-1, ods-i3:c3d876e. B) só builds a3/a4/a5/a8/a2 antigas (paradas): ods-i2:5283d60, ods-i3:ac28d37, ods-i6:86ae5d7 → perguntar. C) não são do P3: ods-i5:4d79472 (6,2 GB, build própria do usuário, projeto ods-i5), apache/kafka:3.9.1 → só com o dono. Protegidas: l4t-cuda, l4t-tensorrt (base do I5 novo), ods/base-gpu, cp-kafka, mysql, postgres. Manter ods-i3:0a7f944 (inf/inf_a4).
- 20:05 — Saída 2 (placa): etapa 1 (rmi) não apareceu na saída (rodada?). driver overlayfs com io.containerd.snapshotter.v1. "du /var/lib/docker/*" vazio: o glob é expandido pelo usuário ods sem permissão (usar sudo sh -c). Volumes sem container: anônimo 8d30c9ac… 1,38 GB (dono desconhecido: conferir), ods-i5_i5-cache 972 MB (build própria do usuário), ods-a8_a8-mysql 206 MB (banco da build a8 antiga: só com backup), ods-inf_i5-cache 0 B (I5 antigo da inf, projeto ods-inf) e pequenos (<15 MB). a8_mysql_data (container a8-mysql) e a1_a1-db-data (outro grupo) em uso: não mexer. /home/ods: .vscode-server 626 MB (pequeno).
- GIT na placa: clone /opt/ods/p3 está na branch "provas" (origin/provas; 1 à frente: 11fb3b2 diagnosticos-de-borda; 1 atrás), NÃO na main. Commits da main (b658358…defa3fd) não estão nela. Não mexer sem o usuário; perguntar de quem é a "provas".
- 20:20 — Etapa 1 FEITA na placa (usuário): ods-i7-gpu:1441bbb, ods-i4:503f64b, ods-i4-server:503f64b, ods-i4-video:p3-1, ods-i3:c3d876e removidas → 4,2 → 8,8 GB livres (85%).
- Volume anônimo 8d30c9ac… (1,38 GB, criado 04/11, último uso 06/11): pasta de dados de um Kafka (KRaft: __cluster_metadata, __consumer_offsets, ods.*), sem container. Provavelmente o Kafka da turma antes de ser recriado (o atual é de ~17/11) → só com o grupo dono (TRA-1/outro grupo). Não apagar.
- /var/lib/docker/rootfs 11 G: com o snapshotter do containerd são os pontos de montagem dos containers rodando; o du sem -x conta o conteúdo montado (já contado em /var/lib/containerd). Conferir com du -x.
- inf_i5.sh engines: checagem de WHISPER_DISCO_MIN_GB movida para DEPOIS do construir (a imagem do I5 ocupa ~1–2 GB); antes, só checar_disco (4 GB). bash -n OK.
- 20:40 — Confirmado: du -x /var/lib/docker/rootfs = 8 K (os 11 G eram montagens dos containers, contadas em dobro). Usuário autorizou e removeu a build própria antiga do I5: container ods-i5-kafka-topicos-1, imagem ods-i5:4d79472, volume ods-i5_i5-cache → 8,8 → 12 GB livres (80%). Limpeza concluída. Ficam: volume anônimo 8d30c9ac (Kafka antigo, dono do Kafka), apache/kafka:3.9.1 (dono desconhecido), imagens das builds a2–a8 antigas (sem decisão).
- Próximo: decisões do usuário sobre a branch "provas" da placa e o commit da inf_i5; depois ./inf_i5.sh engines na placa.
- 20:50 — Usuário: "não precisa dos dados de nenhum Kafka que não seja o que está rodando agora" → autorizado remover o volume anônimo 8d30c9ac (1,38 GB) e outros volumes órfãos (dangling) com dados de Kafka (meta.properties / __cluster_metadata-0). O volume do container "kafka" em uso não entra (dangling exclui volumes referenciados; docker volume rm recusa volume em uso).
- 20:55 — 1ª tentativa: nada removido (12 GB livres). Kafka em uso monta o volume 2e7a4bda… (e um bind sem nome). O laço não listou o 8d30c9ac: investigar (filtro dangling vazio? sudo test?).
- 21:00 — Volume 8d30c9ac (Kafka antigo) NÃO existe mais (inspect falha, pasta ausente); já saiu antes da tentativa (provavelmente na rodada da limpeza do I5 antigo; causa não confirmada), espaço já contado nos 12 GB. Órfãos restantes: todos < 210 MB (maior: ods-a8_a8-mysql, banco da build a8, fica). LIMPEZA ENCERRADA: 12 GB livres.
- 21:05 — Pergunta: como ver se o Kafka da turma está rodando → comandos do CLAUDE.md §3 (docker ps + kafka-broker-api-versions na 9093) e kafka-topics --list; resposta só na conversa.
- 21:10 — Kafka da turma conferido na placa: Up 7 hours; broker responde em 172.18.4.56:9093 (id 1, -> (); lista tópicos (ods.*). Dados dele intactos após a limpeza.
- 21:30 — Usuário: commit só da inf_i5 na main (ele faz o push); a partir de agora a placa usa /opt/ods/p3-main (worktree da main; /opt/ods/p3 na branch provas de outra pessoa). Feito: CLAUDE.md §3 (linha p3-main: daqui, só ./<app>.sh, sem ods.sh trocar) e guia da inf_i5. Journal: 2 linhas da tabela de pedidos com quebra de linha corrigidas. Commit montado a partir do HEAD só com os trechos desta sessão em CLAUDE.md e journal (a8_min 9/1, inf_a1, branch provas e a2 ficaram fora, sem commit; temp/PROGRESSO.md fora).
- 21:40 — Placa: git pull no p3-main falhou ("not currently on a branch": worktree em detached HEAD). Orientado: git checkout --detach origin/main (não prender a main). CLAUDE.md §3 e guia inf_i5 atualizados com o comando (sem commit ainda).
- 21:50 — Passado ao usuário o comando encadeado: checkout --detach origin/main (com guarda de git status vazio) → engines (recai para --parar-gpu) → subir → testar; sugerido tmux por ser longo.
- 21:55 — p3-main já em origin/main (detached). Untracked builds/a8_min/subir-1655.log (log do a8_min) faria a guarda git status --short falhar: comando corrigido para --untracked-files=no.

### 2026-12-01 (noite) — resposta da VER-5 sobre o A8 na Jetson
- Conferido no a8 c2fe14c (clone no scratchpad): docker-compose.yml, backend/.env.example, rodar-local.env.example, frontend/Dockerfile (expo start lê EXPO_PUBLIC_API_URL em tempo de execução), log "[KAFKA] consumidor ativo" (consumidorPlacas.js:80) e "câmera X -> resultado" (processarLeituraPlaca.js:99).
- A a8_min cobre os 4 passos: grupo A8-acesso-jetson; EXPO_PUBLIC_API_URL=http://JETSON_IP:3000 (externo 200.17.66.56 no local.env); database.sql via initdb; T-A4/T-A7 = conferência pedida. Nada muda na build.
- Arquivos: journal.md (linha a8_min na tabela de builds, pedido, histórico); GUIA-BUILD-A8-MIN.md (placa OVK7900 para a demonstração, endereço externo).
- Próximo: rodar de novo ./a8_min.sh testar (T-A3 com esperar_http); cadastrar OVK7900 para a demonstração de sexta.
- 22:30 — Placa (p3-main 57519ef): imagem ods-i5-gpu:aabe73b CONSTRUÍDA (362 s; disco 11 GB livres depois). engines recusou: 2906 MB disponíveis (< 4000). Com --parar-gpu (parou ods-inf_a8-i7-1 e ods-inf_a4-i1-1; drop_caches com sudo) ficou 2898 MB → recusou de novo; os dois foram religados (religar_gpu funcionou). Parar I1+I7 não mudou a memória medida logo em seguida: ou a liberação demora, ou o consumo está em outros (kafka JVM, a8_min/Expo, i9/i6/i8, vscode-server, sessão gráfica). Próximo: diagnóstico de memória; opção --parar-ods (todos os ods-* menos esta build) e espera de alguns segundos antes de medir.
- 22:50 — inf_i5.sh engines: --parar-ods (todos os ods-* menos esta build; nunca kafka/outros grupos), espera 10 s após parar, mostra memória antes/depois e relatório (free, docker stats, ps) se faltar. Testado: bash -n + seleção com docker falso (kafka e a própria build fora). Commit sobre o 823b932 (outra sessão): main 2 à frente do GitHub; usuário faz o push. Próximo na placa: fetch + checkout --detach origin/main, ./inf_i5.sh engines --parar-ods.
- 23:00 — Placa, engines --parar-ods: memória passou (a compilação começou); TensorRT 10.3.0, P2 0.2.0a3 conferidos. Encoder ONNX baixado (336 MB); decoder caiu em 436/586 MB: curl (56) SSL unexpected eof (rede/Hugging Face). O --retry 5 do curl não cobre erro no meio da transferência. Parciais ficam em /var/lib/ods/whisper-modelos (o -C - retoma). Feito: whisper_engines.sh baixa antes os arquivos do FILES do whisper_setup com curl --retry 10 --retry-all-errors -C - em até 5 rodadas (o whisper_setup confere o sha256 e pula).
- 23:20 — Laço de download testado (curl falso: completo pulado; queda retomada; parcial corrompido refeito na 3ª; falha após 5) e FILES do whisper_setup real lido (4 arquivos). Commit b do whisper_engines.sh; main à frente do GitHub (usuário faz o push). Na placa: rodar de novo (encoder já baixado; decoder retoma de 436 MB).
- 23:40 — Placa, 2ª rodada (com --parar-ods): downloads OK (decoder retomou de 457 MB; tokenizer e jfk.wav). ENCODER COMPILADO e gravado (whisper-small-encoder-1.0.0; várias táticas puladas por OOM, sem efeito no resultado). DECODER FALHOU por memória: TensorRT pediu região de 773 MB ('__mye…-consts', pesos do nó fundido) e 386 MB → NvMap error 12 / Cuda out of memory → "Could not find any implementation for node {ForeignNode[...proj_out/MatMul]}". Mesmo ponto de 05/11, agora com o fddf028 (decoder só logits). Causa provável: memória unificada de 7,4 GB; o compile() do P2 segura ~3 cópias do ONNX de 615 MB em RAM do Python antes/durante o builder, mais o Kafka (2 GB), sessão gráfica, vscode-server. Pasta do encoder ficou 0700 root (chmod só roda no fim). Próximo: medir memória/swap e propor (a) swapfile temporário para os processos ociosos e as cópias do Python irem para o disco, (b) parar sessão gráfica/VS Code, (c) recado ao SIS-1 para compilar lendo o ONNX do arquivo (parse_from_file) sem cópias.
- 23:50 — Usuário escolheu a opção B (desligar sessão gráfica e VS Code remoto durante a compilação do decoder) e pediu: ler o P4 para saber como ver se está rodando e como parar (ocupa memória).
- 23:59 — P4 lido (main 2b136d1): roda em primeiro plano (scripts/p4_demo.sh → exec venv/bin/python -m src.main, cwd /home/sys2/SIS-2/p4), sem serviço nem PID; trava /tmp/p4_demo_<fonte>.lock (flock) e socket /tmp/p4_<fonte>_shm (shmsink 32 MB); encerra limpo com SIGINT (KeyboardInterrupt); SIGTERM deixa socket velho (P4 recusa subir depois; regra: não apagar arquivo da SIS-2, avisar). inf_a4.sh p4 para o próprio P4 (INT, depois TERM) → P4 rodando agora é provavelmente da SIS-2: parar só com o usuário ciente/combinado. Opção B: parar gdm (sessão gráfica) e vscode-server do ods durante a compilação, rodando por SSH + tmux; religar gdm no fim.
- 00:10 (02/12) — Placa: P4 NÃO estava rodando (sem processo, trava nem socket). Opção B: gdm parado + vscode-server: disponível 3595 → 3916 MB. engines --parar-ods (f6336c7): parou a8_min (3), i9, i7, i8, i6, i1, i2 → 3922 → 5439 MB disponíveis (o 4000 passou). Encoder CARREGA pelo P2 (whisper-small-encoder-1.0.0-fp16). Downloads pulados (sha256). Decoder compilando (log resultados/engines-20261201-225218.log). Disco 8 GB livres. Pendente: resultado do decoder; religar gdm no fim (sudo systemctl start gdm); os ods-* são religados pelo script.
- 00:30 (02/12) — Decoder FALHOU de novo com 5439 MB disponíveis (gdm, vscode e todos os ods-* parados): NvMap error 12, "CUDA error 2 for 28311808-byte allocation", region 386 MB consts → "Could not find any implementation for node ...proj_out/MatMul". O próprio processo de compilação esgota a memória: o compile() do P2 0.2.0a3 lê o ONNX em bytes do Python (615 MB) e o reescreve (onnx.load + SerializeToString) antes do parser; parser e builder copiam os pesos (FP32 e FP16 na memória unificada); workspace fixo 1024 MB (WORKSPACE_MB); otimização nível padrão (3). Opções: (A) swap temporário em disco com prioridade sobre o zram (≤3 GB: disco 8 GB livres); (E) compilador do P3 de pouca memória usando a API do P2 0.2.0a3 (write_compiled aceita um EngineCompiler): parse_from_file (sem cópias no Python), workspace menor, builder_optimization_level baixo; saída idêntica (manifesto do P2). Recado ao SIS-1 em qualquer caso.
- 00:40 — Decisão minha (sem mudança no sistema): opção E — compilar_baixa_memoria.py do P3 com a API do P2 0.2.0a3 (read_package, validate_package, write_compiled + TrtCompiler com compile() trocado: fixar eixos num subprocesso que grava ONNX temporário, parse_from_file, workspace 256 MB, builder_optimization_level 1, libera builder/rede antes de inspecionar; CUDA_MODULE_LOADING=LAZY). Ativado por ./inf_i5.sh engines --pouca-memoria (WHISPER_COMPILADOR=p3). Swap (A) só com ok do usuário.
- 01:10 (02/12) — compilar_baixa_memoria.py + WHISPER_COMPILADOR=p3 + ./inf_i5.sh engines --pouca-memoria. Testado no notebook (venv Python 3.10, P2 0.2.0a3 real, onnx 1.16.2, tensorrt/cuda falsos): 4 casos OK; pyflakes OK. Commit; main à frente do GitHub (push do usuário). Próximo na placa: gdm parado + vscode fechado, ./inf_i5.sh engines --parar-ods --pouca-memoria; se falhar, swap (A) com ok do usuário.
- 01/12 — Pergunta: clock mais alto (nvpmodel/jetson_clocks) acelera a compilação do Whisper? Resposta: acelera o tempo (tactic timing na GPU + CPU), não resolve a falta de memória do decoder (NvMap error 12). Comandos passados: nvpmodel -q/-m, jetson_clocks --store/--restore.
- 23:19 (01/12, placa) — ./inf_i5.sh subir OK; ./inf_i5.sh testar: FALHOU 6, AVISO 1. p5-sim não registrou "fim de" em 180 s; nenhum lote no log do I5; i5 com 1 reinício antes do teste. Hipóteses: soundfile não lê o .ogg (o p5_sim descarta e loga "não consegui ler"), fila não vista, ou p5-sim/i5 sem ligação de IPC. Pedido ao usuário: logs do p5-sim e do i5, ls da fila, /dev/shm nos dois.
- 02:20 (02/12) — Placa: engines --parar-ods --pouca-memoria → DECODER COMPILADO (a subida passou por checar_engines e o I5 carregou as engines: "I5 escutando o P5 simulado"). ./inf_i5.sh subir OK. ./inf_i5.sh testar: FALHOU 6, AVISO 1 (resultados/aceite-inf_i5-*.txt de 23:18). p5-sim sem "fim de" em 180 s (nem tocou?) → sem lotes, sem transcrição. i5 RestartCount 1 (antes do teste) e 8 linhas de memória no log (provável carga das engines na partida). Memória disponível ~2,76 GB com tudo de pé. Próximo: logs do p5-sim, conteúdo de /fila, IpcMode do i5, /dev/shm nos dois, log do i5, fim do log das engines.
- 02:30 (02/12) — Fim do log das engines (--pouca-memoria): decoder e encoder carregam (-fp16); jfk.wav transcrito corretamente ("And so my fellow Americans, ask not what your country can do for you. Ask what you can do for your country.", conf 0,903, 929 ms, GPU 1,2 GB); ONNX apagados; pastas: encoder 670 MB, decoder 959 MB (com as cópias do ONNX). PRIMEIRA COMPILAÇÃO DO WHISPER NA PLACA. Diagnóstico do teste falhou: o ~/.bashrc da placa tem alias dc (a8.env) que atropela função dc → usar nomes dos containers.
- 02:45 (02/12) — Diagnóstico do teste: (1) p5-sim "não consegui ler audio4.ogg: Supported file format but file is malformed" → soundfile na Jetson (aarch64) usa a libsndfile do Ubuntu 22.04 (o wheel x86 do notebook traz uma nova embutida); o ogg do WhatsApp (48 kHz, provavelmente Opus) não abre. Correção: p5_sim cai para o ffmpeg da imagem (s16le mono 16 kHz). (2) IPC OK: mesmo segmento nos dois; i5 em container:<p5-sim>. (3) 1ª partida do i5: OUT_OF_MEMORY ao desserializar o decoder (386 MB) enquanto I1/I7 eram religados; 2ª partida carregou (Whisper na GPU, escutando). (4) T-I5C contava erros de memória do log inteiro (8, da partida): passar a contar só desde o início do teste.
- 03:00 (02/12) — Commit: p5_sim com alternativa ffmpeg (testada no notebook com o audio4.ogg real: 14,35 s, correlação 0,97) e T-I5C só desde t0; CLAUDE.md §5 (engines compiladas na placa; 1º teste) e §8 VER-4 (.ogg Opus). Próximo na placa: push, fetch/checkout, ./inf_i5.sh parar && ./inf_i5.sh && ./inf_i5.sh testar.
- 03:20 (02/12) — PLACA: ./inf_i5.sh testar PASSOU 7/0/0 (Kafka da nuvem; validacao/inf_i5/evidencias/aceite-inf_i5-20261201-232531.txt): p5-sim tocou (ffmpeg), 1 lote, 1 transcrição em ods.i5.transcript, artifact_version whisper-small-decoder-1.0.0-fp16, source_id mic_balcao_1, contrato 1/1. QUALIDADE: o texto começa certo ("Oi gente, tô tentando aqui…") e entra em repetição até 448 tokens ("tô tentando aqui" × 8, depois "T T T…"); 20,1 s de Whisper para 14,7 s de áudio; conf 0,92 (enganosa). Causa provável: decodificação gulosa do whisper_demo.py (P2, copiado pelo I5) sem proteção contra repetição; possível contribuição do FP16 (aviso de LayerNorm). i5 RestartCount 1 de novo (1ª carga falha por memória com tudo de pé). Memória disponível 2672 → 2114 MB durante o teste.
- 03:40 (02/12) — Pedido: testar FP32 no notebook (isolar FP16 × decodificação). Plano: ONNX do HF (sha256 do whisper_setup), código do I5 aabe73b (whisper_demo.generate, log_mel, tokenizer sem mudança), adaptador p2.infer → onnxruntime CPU FP32; rodar jfk.wav e audio4.ogg (ffmpeg → wav 16 kHz).
- 04:00 (02/12) — TESTE FP32 NO NOTEBOOK (scratchpad/fp32; ONNX do HF com sha256 do whisper_setup; código do I5 aabe73b sem mudança; p2.infer → onnxruntime 1.20.1 CPU FP32): jfk.wav = mesma frase da placa (25 tokens, EOT, 3,7 s). audio4 cru: 56 tokens, EOT, 7,6 s: "Oi gente, estou testando aqui o almoço. E eu quero fazer um pedido, eu quero um almoço, eu quero um xxb, e uma patata frita de 30 reais. Eu estou de dieta, não estou usando o tano." audio4 com o AudioPreprocessor do I5 em blocos de 20 ms: 36 tokens, EOT: "...eu quero o chisbeito e uma batata frita de 30 reais." → a decodificação gulosa NÃO repete em FP32; a repetição da placa vem da engine TensorRT FP16 (o próprio TRT avisou LayerNorm em FP16 com risco de overflow; já diverge nas primeiras palavras: "tô tentando" × "estou testando"). Ressalva: na placa a entrada foi o lote do VAD (com margens) e não o arquivo direto. Recados corrigidos: não é a VER-4; é a engine (P3 compilou; SIS-1/P2 é o dono do p2-build). Correção possível do lado do P3: compilar com as camadas de normalização/Reduce/Pow em FP32 (precisão mista) no compilar_baixa_memoria.py.
- 04:15 (02/12) — Usuário: deixar anotada a sugestão da precisão mista (não implementar agora). Anotada em journal §3 e tabela de pedidos, CLAUDE.md §5 (inf_i5), guia §5.1 e Estado atual.
- 04:25 (02/12) — Usuário: placa "absurdamente lenta". Hipóteses: pressão de memória/swap com a inf_i5 de pé (Whisper 1,2 GB de GPU; disponível caiu a ~2,1 GB no teste) + carga contínua de CPU do p5-sim (50 blocos/s) e do i5 (poll 5 ms + filtro e VAD por bloco em Python). Proposto: diagnóstico (uptime, free, swap, PSI, docker stats, ps) e parar a inf_i5 (nossa, reversível).
- 04:40 (02/12) — Diagnóstico da lentidão: vmstat wa 64–70%, b=7 bloqueados, bo 58–232 blocos/s → gargalo é I/O do cartão SD (latência), não memória (2,3 GB disponíveis; swap 1,5 GB em zram, si/so ≈ 0) nem CPU (load 1,67; i7 63%, i6 30% normais). inf_i5 ainda de pé (i5 720 MiB). Próximo: quem grava (/proc/*/io), processos em D, dmesg do mmc, e parar a inf_i5.
- 04:55 (02/12) — inf_i5 parada (./inf_i5.sh parar): +2,2 GB livres, mas wa segue 65–74% e b=7. Ninguém grava >1 KB/s; dmesg sem erro de mmc/I/O. systemd (PID 1) em estado D. Conclusão: wa alto = tarefas presas no kernel (D), não disco ocupado. Suspeita a confirmar: driver da GPU (nvmap/nvgpu) após os NvMap error 12 de hoje. Próximo: threads em D (ps -eL), /proc/<pid>/task/<tid>/stack, dmesg de 'blocked for more than'/nvgpu/nvmap.
- 05:05 (02/12) — Nenhuma thread em D; dmesg sem hung task, sem erro de nvgpu/nvmap, sem OOM, sem erro de mmc (só veth do docker ao parar a inf_i5). systemd em D foi momentâneo. Hipótese: páginas em swap no zram (1,5 GB, empurradas durante as compilações) voltando sob demanda (si 104–222/s) → wa e lentidão; tende a passar com os 2,2 GB liberados. Próximo: vmstat de novo; se persistir, swapoff/swapon controlado ou reinício planejado (Kafka da turma não volta sozinho; docker/containerd enabled?).
- 05:15 (02/12) — vmstat: 1ª linha (média desde o boot, 1 dia 2 h) já tem wa 64% → wa alto é fundo da placa (provável contabilidade de drivers da Jetson; b=7 sem nenhuma thread em D no ps), não causa da lentidão de hoje. Agora: si/so 0, 3,9 GB disponíveis, CPU 6–18%. Lentidão sentida foi provavelmente durante compilação/teste (memória a ~2 GB, swap no zram). Perguntado ao usuário se ainda está lento e o quê (SSH, desktop, docker). inf_i5 segue parada.
- 05:30 (02/12) — Medidas: docker ps 0,08 s, ls 0,005 s; CPU 1728 MHz (25W, schedutil), 15–25% de uso; 43 °C; RAM 3,6/7,6 GB. dd 200×4 KB oflag=dsync: 57 KB/s (14,3 s, ~71 ms por gravação síncrona) → CARTÃO SD lento para gravação síncrona = gargalo (wa 78%). Provável: cartão chegou a 93% e hoje teve vários GB gravados e apagados sem TRIM (controlador reorganizando blocos). Proposto: lsblk --discard + sudo fstrim -v / (não destrutivo), conferir fstrim.timer; refazer o dd. Longo prazo: SSD NVMe (pendência SIS-1). Visto também: playitd (usuário playit, 6% CPU; túnel de outra pessoa?).
- 05:45 (02/12) — Usuário: a placa só ficou lenta depois de subir o I5. Coerente: a lentidão persiste com a inf_i5 parada → efeito do trabalho do I5 no cartão (imagem desempacotada 261 s, ~1,5 GB de ONNX gravados/apagados, engines + cópias temporárias em 3 tentativas, limpeza de ~8 GB antes) → GC do controlador do SD sem TRIM (~71 ms por gravação síncrona). Antes de concluir: conferir sobras (containers inf_i5, sessões tmux, processos ffmpeg/tegrastats/whisper, pastas temporárias de engine), depois fstrim e novo dd.
- 06:00 (02/12) — RESOLVIDO: cartão aceita TRIM (DISC-GRAN 4M, DISC-MAX 612M); fstrim.timer enabled (semanal). sudo fstrim -v / → 3,8 GiB trimmed; dd dsync 57 → 462 KB/s (14,3 → 1,8 s). Causa da lentidão: GBs gravados e apagados no dia do I5 (imagem, ONNX, engines, limpeza de imagens) sem TRIM. Lição no CLAUDE.md §6: depois de remover imagens/arquivos grandes, rodar sudo fstrim -v /.
- 06:10 (02/12) — Usuário: ainda há atraso entre digitar e aparecer. Hipóteses: rede (SSH/túnel), sessão gráfica (gnome-shell com páginas no zram, gdm reiniciado), swap no zram (1,5 GB) do terminal/sshd/tmux, ou o cartão voltando a ficar lento. Pedido: onde digita + ping do notebook + vmstat/dd na placa; opção de trazer o zram de volta (swapoff/swapon por dispositivo, 4,1 GB disponíveis).
- 06:20 (02/12) — Placa saudável: load 0,11, si/so 0, 4,1 GB disponíveis, dd 457 KB/s (estável após fstrim). Usuário acessa pelo IP externo 200.17.66.56; ping 100% de perda (ICMP bloqueado pela rede da universidade, o SSH funciona). Atraso de digitação = rede (eco de cada tecla vai e volta pela internet), não a placa. Sugerido: medir com time ssh … true, colar blocos inteiros, mosh se a UDP passar.
- 06:30 (02/12) — Negociação SSH até 200.17.66.56 (BatchMode): 2,9 s, 3,9 s, 0,36 s → rede de fora instável (oscilação forte); explica o atraso de digitação. Placa normal. Sugerido: chave SSH, ControlMaster, colar blocos, mosh se UDP passar.
- 06:40 (02/12) — Pergunta: como esvaziar o swap (zram) e voltar tudo para a RAM. Resposta: swapoff/swapon por dispositivo zram (prioridade 5), com guarda de memória disponível > swap usado + 1 GB; swapon -a não religa o zram (é do nvzramconfig, não do fstab).

### 2026-12-02 07:00 — pedido: verificar de novo os repos e se alguma build precisa mesmo ser atualizada
- Plano: *_REF de builds/*/*.env (ativas: inf, inf_a1, inf_a2, inf_a4, inf_a8, inf_i5, a8_min, i1) × ls-remote de todas as branches; para cada diferença, diff de código (fora docs) e decisão.
- 07:20 (02/12) — I7: 9e24056..development/main = só docs (5 arquivos .md/.env.example) → inf_a8 sem mudança. P5 NOVO (01/12, FelipeQuintas): produtor_shm_ring.py/consumidor_shm_ring.py: segmento jetson_audio_ring_shm, cabeçalho global uint64 + 8 slots × 8 KB ('<II'+JSON+PCM), 44,1 kHz mono, microfone USB, meta frame_id/timestamp_sistema_ns/horario_iso/rate/channels, sem contrato B1 → INCOMPATÍVEL com o I5 aabe73b (lê 1 slot no byte 0, nome jetson_audio_stream_raw). inf_i5 segue com o p5-sim; recado SIS-2/VER-4.
- 07:40 (02/12) — I6: o leitor.py (o que a inf_a2 roda) publica só ods.i6.code_read; o flood de ods.i6.image_analysis (1,2 milhão) NÃO é da placa: vem de um 'Analisador de imagem' rodando fora (a VER-2 limitou na develop ffc2043, 28/11, que está 6 commits atrás da main) → corrigir a pendência no journal/CLAUDE.
- 08:00 (02/12) — CONFERÊNCIA FECHADA: nenhuma build ativa precisa ser atualizada. inf_a4 (I1 develop 3b2a9cc, I2 5f4957c, I3 0a7f944) = pontas; inf/inf_a4 I3 e I9 249ac83 = pontas; inf_a2 I6 main 89143c9 = ponta (develop ffc2043 só mexe no "Analisador de imagem", que não rodamos, e está 6 atrás); inf_a8 I7 9e24056: main 7cd86d2 e development 1f58890 só docs; inf_a1 I8 051851f = ponta, A1 main 5e0f07e (+3) já visto equivalente; inf_i5 I5 aabe73b = ponta; a8_min A8 main c2fe14c = ponta (develop +2 = só log de teste); P2 fddf028 inalterado. Apps: A2 +3 (API de acessos e testes; QR igual; web-app emite com b"a"*32 → chave do A2 da nuvem = a de teste, pergunta resolvida na prática); A3 main 056e710 (30/11, com Dockerfile; consome i2.tracks, i9.ppe_compliance, s1/s2/s3; não manda ods.i1.command); A4 +8 (START/HEARTBEAT INV1, front); A5 +8 (front/HTTPS); A6 +3 (interface); A7 igual. Novidades: P5 com ring buffer (incompatível com o I5); flood de image_analysis não é da placa.

### 2026-12-02 08:20 — pedido: atualizar SIS-2 e VER-4 no situacao_componentes.md + estado atual da Jetson e A's contemplados
- Placa (./inf.sh status, p3-main): i9 Up ~1 h; I1/I2 (inf_a4), I6 (inf_a2), I7 (inf_a8), I8 (inf_a1) running, 0 reinícios; I5 (inf_i5) ausente (parada de propósito); memória 2925 MB; disco 8,5 GB livres (86%); Kafka da nuvem.
- 08:50 (02/12) — situacao_componentes.md reescrito: cabeçalho 02/12; §0 estado da placa (status do usuário) + §0.1 testes mais recentes (inf_a1 01/12, inf_i5 02/12); I5/I6/P4/P5/P7/A2/A3/A7 atualizados; §3 o que falta; §5 nova SIS-2 e VER-4; §6 nova A's atendidos (A8, A4, A2, A1 sim; A5/A3 com o P3; A7/A6 não). a8_min a conferir (inf.sh status não lista).
- 09:00 (02/12) — Pedido: sequência para testar tudo na placa. Passada: no p3-main (tmux), fetch/checkout, conferências (disco, Kafka, containers), depois testar de inf_a4, inf_a8, inf_a2, inf_a1, inf (I1 VER3 → I9 + I3 + contínuos), a8_min (sobe se faltar), resumo; opcionais: I1 VER6 (A3) e inf_i5 (sobe, testa, para); fstrim/df no fim. ~30–40 min.
- 09:50 (02/12) — RESULTADO da sequência na placa (p3-main, Kafka da nuvem): a8_min 10/0/0 (correção do Expo OK), inf_a1 3/0/0, inf_a2 5/0/0, inf_a8 5/0/0, inf 8/0/2 (I4 fora, I5 parado), inf_a4 9/1 (item a identificar). Disco 8,5 GB. Próximo: ver qual item do inf_a4 falhou e trazer os relatórios para validacao/*/evidencias.
- 10:05 (02/12) — inf_a4 9/1: T-I1S FALHOU ('sem Sessão INV1 encerrada em 5 min'), mas o log do I1 mostra 'Sessão 'INV1' encerrada (max_frames_reached) | quadros publicados: 150' às 03:34:21Z (teste começou 03:34:00Z); T-I1 150 detecções, T-I2 150, contratos OK → falso negativo do teste. O padrão do grep bate com a linha; suspeita: docker logs --since (janela/relógio/leitura do log). Pedido ao usuário: i1.log salvo, --since manual, --timestamps, date -u. Também visto: I1 VER3 (inf testar) e VER6 (opcional do A3) com 150 quadros cada; rdkafka com 'Consumer group session timed out after 45 s' (oscilação da rede com o Kafka da nuvem).
- 10:30 (02/12) — Evidências da sequência salvas (validacao/{a8_min,inf_a1,inf_a2,inf_a4,inf_a8,inf}/evidencias/aceite-*-20261202-*.txt). inf_a4.sh: logs_desde (docker logs --timestamps + filtro awk pelo t0) no lugar de --since (esperar_sessao, i1.log, T-P4); testado com docker falso; causa do --since não confirmada (funcionou na inf_i5). situacao_componentes §0/§0.1/§6 e journal atualizados.
- 10:45 (02/12) — inf_a4 rodado de novo (01:02): 9/1, T-I1S de novo (evidência salva; não se sabe se já com o logs_desde). Hipótese NFD descartada ("Sessão" é NFC no I1 develop e no teste). Nova hipótese: container_i1 = 'dc ps -aq i1 | head -1' pode pegar outro container do serviço i1 (parado/run) em vez do ods-inf_a4-i1-1. Pedido: git log -1 do p3-main, conteúdo do i1.log salvo, lista de containers do projeto. Também pedidos os comandos do A3 (VER6): contar antes/depois de ./inf.sh i1 VER6 150.
- 11:00 (02/12) — A3 CONFIRMADO (VER6, 04:15Z): i1.detections +150, i2.tracks +150, i9.ppe_compliance +300. T-I1S: só 1 container i1 (hipótese do container errado descartada); 'docker logs --tail 200 … | grep VER6' veio VAZIO logo depois da sessão → saída do I1 com buffer (Python sem -u/PYTHONUNBUFFERED): as linhas só aparecem quando o buffer enche → teste não vê 'encerrada' em 5 min. Conferindo o compose.
- 11:10 (02/12) — A3 registrado (situacao §6, journal); evidência inf_a4 01:02 salva; commit. Compose da inf_a4 já tem python3 -u + PYTHONUNBUFFERED: pedir docker inspect do container (criado a partir do /opt/ods/p3?), logs --timestamps e o i1.log certo.
- 11:30 (02/12) — Diagnóstico T-I1S: container ods-inf_a4-i1-1 criado 27/11 de /opt/ods/p3/builds/inf_a4, cmd python3 -u + PYTHONUNBUFFERED=1, json-file; horário do Docker = horário do Python (sem atraso: buffer descartado). 'Sessão INV1 encerrada' às 04:02:20Z (teste começou 04:02:03Z). O i1.log salvo pelo teste tem 0 LINHAS → dentro do script a leitura do log volta vazia (com --since e com logs_desde). Procurando redefinição de docker/awk/grep no script/lib.
- 11:40 (02/12) — Nada redefine docker/awk/grep. Pista: docker logs --tail 12/40 funcionam; --tail 200, --since e --tail 5000 voltam vazios → hipótese: log json-file do container i1 (criado 27/11) com trecho corrompido (queda de energia 30/11 / disco cheio); o docker logs aborta com erro ao chegar nele, e o 2>&1 + filtro do teste engole o erro. Pedido: confirmar (erro do docker logs, código de saída, bytes nulos no LogPath). Correções propostas: logs_desde avisar erro do docker logs; truncar o log só desse container (com ok do usuário).
- 11:55 (02/12) — Log não está corrompido: docker logs código 0, sem erro do daemon (as linhas eram stderr do I1, rede no boot de 01/12). ls falhou por glob sem permissão. Causa da leitura vazia dentro do script ainda desconhecida; pedido bloco que replica o script (ID, docker logs --timestamps --tail 5000, awk, mawk/LANG). Decisão: T-I1S também passa pelo Kafka (detecções do sid == INF_I1_QUADROS ⇒ max_frames_reached).
- 12:10 (02/12) — inf_a4.sh: esperar_fim_i1 (log OU delta de ods.i1.detections ≥ quadros) e T-I1S PASSOU pela linha do log ou por n_i1 ≥ INF_I1_QUADROS (nota quando o log vem vazio). Avaliação testada (3 casos). Commit. Causa da leitura vazia ainda aberta (bloco de replicação pedido ao usuário).
- 12:30 (02/12) — inf_a4 10/0/0 (01:33, com 5a74946): T-I1S pelo Kafka; i1.log do script ainda 0 linhas → T-I1M só confere reinícios (OOM vem do log). Evidência salva; situacao §0/§0.1 e journal atualizados. Aberto: causa da leitura vazia (bloco de diagnóstico).
- 12:40 (02/12) — Pergunta: quais A's o P3 atende? Resposta (base: testes de 02/12 na placa, §6 do situacao): sem o P3 intervir A8, A4, A2, A1 (sintético); com o P3 disparando o I1: A5 (sem calibração das câmeras) e A3; não: A7 (inf_i5 parada, FP16), A6 (I4 fora). Ressalva: o P3 prova a entrega no Kafka da nuvem com contrato válido, não o funcionamento das aplicações da nuvem (exceto o A8 da placa, a8_min).

### 2026-12-02 13:00 — pedido: verificar se o I4 fez as alterações necessárias
- Referência: situacao_componentes (I4): 29ddb21 (01/12) não pronto: (a) pyarrow sem teto/mediapipe sem versão; (b) ao_vivo_local sem arquivo; (c) s6 no repo i4; (d) abrir_fonte inexistente (ImportError); (e) sem calibrações; (f) requirements/Dockerfile/compose do modo antigo.
- 13:40 (02/12) — I4 main 34d436c (02/12 04:30; commits 966ea3a "memória compartilhada, calibração e testes", f7729cc "dockerfile i4 real e de teste", 3f85848 "calibração do lucas + vocabulário"). Repo s6 continua vazio. Por pendência: (a) requirements-i4.txt NÃO mudou (pyarrow>=15 sem teto, mediapipe>=0.10.14 sem versão fixa); (b) RESOLVIDO de outro jeito: pipeline/live/p4_smh_reader.py lê o P4 por memória compartilhada (P4R1; /tmp/p4_imx519_shm, imx477, file; RG10/BGR8) e o ao_vivo.py usa; dev com P4 simulado (web_shm_publish.py, webcam do Windows por HTTP); (c) s6 segue dentro do i4 (compose novo sobe o s6); (d) NÃO resolvido: ao_vivo_calibrado.py e calibrar_libre_se.py importam abrir_fonte de ao_vivo_local, que não a define → modo calibrado não parte; (e) PARCIAL: calibração de 1 pessoa (lucas, 76 palavras × 5 = 380 amostras); (f) PARCIAL: compose com perfil jetson (ao_vivo com o modelo geral model_versao_final.pt, --source imx519, ipc host, /tmp do host montado), dev (p4sim) e s6; dockerfile.python = python:3.11-slim + torch CPU (sem GPU/P2). Defeito novo: ao_vivo.py confere o socket de --p4-source (padrão imx519) e abre o de --source → só --source file falha ("socket /tmp/p4_imx519_shm ainda não existe"). teste.mp4 removido do repo. pyflakes: só limpezas. Conclusão: I4 ainda NÃO pronto para o A6 (modo calibrado quebrado; modelo geral fraco ao vivo, segundo a equipe; sem vídeo de teste; câmera real do P4 não funcionou em 27/11).
- 14:00 (02/12) — Pergunta: build do I4 que fixe o pyarrow antes de instalar? Resposta: sim, sem editar o código da equipe: dockerfile_inline do P3 igual ao dockerfile.python deles + arquivo de restrições do pip (-c, pyarrow==17.0.0; mediapipe a fixar pela versão resolvida). Não dá por build-arg/env no Dockerfile deles (só declara ARG REQS). Oferecido montar.
- 14:10 (02/12) — Conferido: no I4 34d436c o pyarrow só é usado por read_parquet/to_parquet (dataset, treino, léxico, publica_amostra); o caminho ao vivo importa só pandas no topo → sem a fixação falham os testes/rotinas de parquet, não o ao vivo. requirements-s6.txt também tem pyarrow>=15 sem teto.

### 2026-12-02 14:20 — pedido: build do I4 (fixando o pyarrow) com o vídeo /home/sys2/SIS-2/videos/INV2.mp4
- Plano: builds/inf_i4 (I4 main 34d436c), imagem do P3 = dockerfile.python da INV-2 + restrições do pip (pyarrow==17.0.0); P4 simulado do P3 tocando o INV2.mp4 (pasta da SIS-2 montada só leitura) no protocolo P4R1 por shmsink; i4 ao vivo lendo pelo --socket; testes da equipe na imagem (repos) e aceite pelo Kafka.
- 14:50 (02/12) — Desenho inf_i4: imagem ods-i4-p3:<ref> (dockerfile.python da INV-2 + restrições pip RESTRICOES=pyarrow==17.0.0 por build-arg); p4-sim do P3 (ShmBgrPublisher/criar_cabecalho_p4r1 da equipe, socket /run/ods/p4_file_shm em volume, ipc shareable; toca I4_VIDEO da pasta da SIS-2, só leitura, quando pedido); i4 = ao_vivo (modelo geral, --publish, --expr-rules padrao, --socket, --save-frames-dir vazio), ipc service:p4-sim; testes: repos (pytest + versões) e testar (T-I4C, T-P4S, T-I4V, T-I4, T-C1 com ods_bus.envelope.validate_message). I4_REF 34d436c699df80f71f7da245c893bd7d5c52230b.
- 15:20 (02/12) — Escritos builds/inf_i4/{inf_i4.env, docker-compose.yml, inf_i4.sh, limpar.sh, preparar-codigo.sh, inf_i4.local.env.exemplo, p4_video_sim.py, contrato/validar_i4.py}; bash -n OK. Próximo: YAML/interpolação, pyflakes, teste do p4_video_sim com publicador falso e vídeo real gerado, teste do validar_i4 com mensagem montada pelo ods_bus da equipe; ods.sh; guia; docs.
- 15:50 (02/12) — Validação local inf_i4: YAML/interpolação OK; pyflakes OK; p4_video_sim (ponte falsa, 2 vídeos mp4 gerados: 2 sessões, 20+10 quadros, resize 80x60→64x48, socket velho apagado, fila esvaziada) OK; validar_i4 com mensagens do build_message da INV-2: CONTRATO 3/4, SESSAO 2. ods.sh: inf_i4 em apps/NUVEM/app_da_nuvem (A6), fora da inf. Guia, CLAUDE.md §5, situacao (I4), builds/README, journal. Próximo: commit; usuário faz push e roda na placa (./inf_i4.sh, fstrim, repos, testar).

### 2026-12-02 — pergunta: como parar o I9 (vai para a nuvem; manter imagem)
- Resposta: `docker stop ods-inf-i9-1` (restart unless-stopped: continua parado após reboot). Volta se rodar ./inf.sh subir ou ./ods.sh trocar inf; para tirar de vez, comentar i9 no compose e no ETAPAS do inf.sh (oferecido, não feito).

### 2026-12-02 — I1 da inf_a4 na branch feat/cpu-gpu-prefetch (pedido do usuário)
- Branches do I1 (clone no scratchpad): feat/cpu-gpu-prefetch 768881c (02/12) = develop 140ac9d + 1 commit; develop andou 3b2a9cc → 140ac9d (demo local, ensure_kafka_topics na partida, UNKNOWN_TOPIC_OR_PART silenciado, fallback de fixtures do app-plates).
- 768881c: PrefetchedFrameIterator (thread de CPU: decode + preprocess + prepare_input/letterbox; fila I1_PREFETCH_BUFFER=2; --no-prefetch), letterbox cv2.copyMakeBorder+blobFromImage, decode YOLO sem transposição, realtime_sync opcional (padrão off; campo no comando), tempos por etapa no "Sessão … encerrada", logs em stdout UTC ("…Z"), PYTHONUNBUFFERED no Dockerfile.jetson. Artefatos iguais (engines valem).
- Testes do P3 que leem o log: "Aguardando comandos" e "Sessão 'X' encerrada (r) | quadros publicados: N" continuam iguais (aceite_i1.py, inf_a4.sh, i1.sh).
- Notebook: I1/tests 52/53 (numpy 2/cv2 5.1 e numpy 1.26/cv2 4.11), test_05 = ultralytics; test_orchestrator 13/13.
- Feito: I1_REF=768881ca4ead89dc08da9f00c0985573b139733d em builds/inf_a4/inf_a4.env e builds/i1/i1.env; I1_PREFETCH_BUFFER no compose dos dois; YAML e bash -n OK (sem docker compose aqui). Docs: CLAUDE.md, journal, situacao_componentes.
- Possível efeito colateral bom (não confirmado): logs em stdout sem buffer podem explicar/resolver o "i1.log vazio" do inf_a4 testar.

### 2026-12-02 — pedido: análise I4 + S6 + A6 na Jetson e prontidão de todos os componentes da placa
- Lido: i4 fb0c0fc (s6_synthesis/bus_service.py, ods_bus, pipeline/bus_publisher.py, CONTRATO_I4.md, requirements-s6), a6 f9bd2d8 (Dockerfile, kafka_integration.py, lexicon_a6.json, servidor_a6.py, avatar/servico_avatar.py, sugestao_correcao_pipeline.py), 6c (contratos S6/I4).
- S6: envelope RPL e campos da resposta OK; faltam léxico (20/100), INTENSIDADE, LEXICON, trajectory_ref compartilhado, repo s6.
- I4: sem alternatives, sem lexicon_capture, calibração só Lucas (~23/100 glosas do A6); inf_i4 em 34d436c (fb0c0fc corrige o modo calibrado).
- A6: sem build; --no-mock; Blender; Qwen3 na internet com chave exposta (não repetir o valor).
- Commits de hoje: I5 d53eaba/650b2d9/3ecb7fa/d65a3e9; P5 de5658b/e8fc780/ba277fd (jetson_audio_ring_shm, 8 slots de 8 KB, 44,1 kHz; o I5 lê o mesmo formato: compatíveis); I8 d2651f0/4a2a416; I9 de91de9/5d07835/57353aa; P4 84ed940/44902cb; A7 247e568; A1 e A5 vários. Sem mudança: i2, i3, i6, i7, p2, a6, a8, b5.
- Nada alterado nas builds; refixações (inf_i5, inf_a1, inf, inf_i4) ficam para o usuário decidir.

### 2026-12-02 19:40 — pedido: reanálise do I5 e do P5
- Commits: I5 aabe73b → 3ecb7fa (d53eaba Ester 02/12: anel do P5, reconexão por inode, PYTHONPATH/P2_BACKEND no Dockerfile.jetson, ffmpeg para Opus, guarda de repetição FP16; 650b2d9: Silero VAD em ONNX puro, sem librosa obrigatório, mock P5 no contrato B1; 3ecb7fa: fix consumer; d65a3e9: wake word). P5 1b0d524 → ba277fd (metadados ods.p5.audio_chunk, UTC; README com contrato SHM). A7 cdaf316 → 247e568 (tópico do S5 = ods.s5.event_metrics, 6c).
- Notebook (scratchpad re/): pytest I5 3ecb7fa = 36/37 com o silero_vad.onnx (como na imagem); falha test_acceptance_criteria_one_minute... (5 s de fala → 2 lotes). Sem o ONNX: 35/37 (+ clique). pyflakes: só f-strings sem placeholder.
- Simulação P5 real → I5: produtor_shm_ring.py SEM alteração, com pyaudio falso (audio4.ogg a 44,1 kHz, ritmo real) + ShmAudioConsumer do 3ecb7fa: modo ring, 669 blocos em ordem, 0 saltos, 16 kHz, captured_at UTC. Fim do P5 → I5 detecta remoção do segmento.
- DEFEITO (I5, Python 3.10): SharedMemory(create=False) registra no resource_tracker; quando o processo do I5 sai, o tracker faz unlink do segmento do P5. Reproduzido: I5 sai com o P5 rodando → /dev/shm/jetson_audio_ring_shm some; P5 segue gravando num segmento sem nome; I5 reiniciado fica em "Aguardando P5" para sempre. Vale também para o p5_sim da inf_i5 (reproduzido: o segmento jetson_audio_stream_raw some). Correção para a VER-4: resource_tracker.unregister(shm._name, "shared_memory") depois de abrir (ou track=False no 3.13). Contorno possível do P3: p5_sim recriar o segmento se o nome sumir (o I5 novo reconecta por inode).
- Reamostragem por bloco (I5 com o P5 real, 44,1 kHz, 1024 amostras): resample_poly bloco a bloco → 372 amostras por bloco (ideal 371,5; deriva de tempo 0,13%) e bordas distorcidas (SNR local 17,9 dB; erro 2,2× nas bordas = ruído de emenda a ~43 Hz). Efeito na transcrição NÃO medido (Whisper FP32 de 02/12 não está mais no notebook).
- inf_i5 com o I5 novo: CLI do pipeline igual, whisper_setup.py igual (engines valem), P5_SHM_NAME/SIZE explícitos → modo single: I5 3ecb7fa lê o p5_sim (299 blocos/6 s, 1 salto). PYTHONPATH/P2_BACKEND do compose ficam redundantes (inofensivos). Guarda de repetição no whisper_demo.generate (caminho TRT): corta n-grama repetido 4× e limita tokens a 15/s+16 — esconde o sintoma FP16, não corrige a precisão; só a placa confirma.
- Para usar o P5 real: I5_IPC=host, P5_SHM_NAME=jetson_audio_ring_shm, P5_SHM_SIZE=65544, sem p5-sim; o P5 roda nativo (pyaudio + microfone USB, SIS-2). Não feito.
- Nada alterado nas builds. Próximo: decidir com o usuário refixar I5_REF=3ecb7fa na inf_i5 (imagem nova na placa) e o contorno do p5_sim.

### 2026-12-03 09:30 — inf_a4 testar trazido pelo usuário: ainda com o I1 3b2a9cc
- Resultado (placa 09:22, nuvem): PASSOU 10/0/0; Commits: I1 3b2a9cc. A troca para 768881c (02/12) está só no notebook, sem commit/push: a placa não a recebeu.
- T-I1S passou pelo Kafka; a linha do log de novo veio com 0 linhas (I1 antigo, log em stderr).
- Evidência copiada: validacao/inf_a4/evidencias/aceite-inf_a4-20261203-092214.txt (referência do I1 antigo). journal: pedido + resultado.
- Próximo: commit + push da troca do I1 (pedir ao usuário), depois na placa ./inf_a4.sh e ./inf_a4.sh testar.

### 2026-12-03 — subida da inf_a4 com o I1 768881c falhou na placa
- p3-main em bbbb550 OK; disco 7,5 GB. preparar-codigo: git fetch em /opt/ods/src/i1 → "insufficient permission for adding an object to repository database .git/objects" → parou (nada construído, I1 antigo de pé).
- 1ª tentativa (antes do fetch): "orquestrador não ficou pronto em 1 minuto": o container lido não tinha "Aguardando comandos" (log rodado). docker logs ods-inf_a4-i1-1 mostra só 28–30/11; o container lido pelo script tem 02–03/12 → existem 2 containers do serviço i1; container_i1 = "dc ps -aq i1 | head -1" pega qualquer um. Provável causa do "i1.log 0 linhas" do T-I1S.
- Feito: container_i1 (inf_a4.sh, i1.sh) = rodando primeiro, depois -a; rodando_ha(); esperar_i1_pronto/pos_subida aceitam I1 de pé há >120 s sem a linha de partida. container_de (a8_min, inf, inf_a1, inf_a8, inf_i4, inf_i5) idem. bash -n OK em builds/*/*.sh; date -d com StartedAt de nanossegundos OK. Sem commit.
- Pedido ao usuário: find /opt/ods/src/i1/.git ! -user ods; chown; listar containers do projeto ods-inf_a4.

### 2026-12-03 — 2ª subida: clone do I1 quebrado na placa
- p3-main 1e21a9b. preparar-codigo: "error: Could not read 8011444…" e mesmo assim "i1 -> 768881c"; build: "unable to read tree cb74c9d…", "open Dockerfile.jetson: no such file". Fetch anterior (permissão) deixou o commit sem árvores; cat-file -e passou, fetch pulado.
- Feito: comum/preparar-codigo.sh: checkout + fsck --connectivity-only + status limpo, senão para com "mv $dir $dir.quebrado-<data>"; mensagem do status sujo antes do checkout cita arquivos faltando. Simulação (scratchpad/sim): bom 0; árvore removida (objetos soltos) 1 com orientação; arquivo apagado 1.
- Nenhum compose monta SRC_DIR/i1 (só contexto de build) → mover o clone é seguro.
- Próximo: usuário move o clone e roda ./inf_a4.sh && ./inf_a4.sh testar; depois apagar i1.quebrado-*.
- Simulação do clone bom com a conferência nova: i1 -> 768881c, código 0.

### 2026-12-03 tarde — inf_a4 com I1 768881c: imagem ok, kafka-topicos e testar
- Build da imagem ods-i1-gpu:768881c OK (clone refeito), disco 7 GB. up: i2 Running, i1 Recreated, kafka-topicos exit 1 (14:21–14:22 "Connection to node -1 (34.66.235.91:9093) could not be established", Timed out createTopics) → i1 ficou Created. Só um container do i1 agora.
- Usuário: docker start ods-inf_a4-i1-1; nuvem voltou (api-versions ok); I1 "Aguardando comandos" no broker da nuvem.
- ./inf_a4.sh testar saiu calado depois de checar_i1_permanente: c1=$(container_i1) com "{ dc ps -q; dc ps -aq; } | head -1" → SIGPIPE 141 + pipefail + set -e (reproduzido). Corrigido com awk 'NR == 1' em container_i1 (inf_a4, i1) e container_de (a8_min, inf, inf_a1, inf_a8, inf_i4, inf_i5). Teste com docker falso: devolve o rodando, saída 0. bash -n OK. Sem commit.
- Sugestão pendente: kafka-topicos com novas tentativas e só aviso, para não deixar o i1 em Created.

### 2026-12-03 — inf_a4 testar com o I1 768881c: 10/0/0
- Relatório 12:01 (placa, nuvem): PASSOU 10/0/0; Commits I1 768881c; T-I1S leu a linha do log (correção do container OK): 150 quadros, 10.19 s (14.7 fps), decode 12.3, pre 7.6, infer 18.8, pub 1.9 ms. Memória 4026 → 3558 MB.
- Leitura: 10,2 s incluem a carga da engine/contexto CUDA da 1ª sessão do container novo (o 3b2a9cc antigo, já aquecido, fez 150 quadros INV1 em ~5,7 s de Carregando→encerrada). Teto com prefetch ~45–50 q/s (CPU ~20 ms em paralelo com GPU ~19 ms). Medir com sessões longas.
- Evidência: validacao/inf_a4/evidencias/aceite-inf_a4-20261203-120016.txt. Docs: CLAUDE.md, situacao_componentes, journal.

### 2026-12-03 16:30 — pedido: A4/A6 inteiro só na Jetson (I4, S6, A6, S4 "prontos")
- Pedido: analisar i4, s6, "a4" e s4 no GitHub; ver se dá para subir a cadeia inteira só na Jetson. I4/S6 são da cadeia do A6 (o A4 não consome I4 nem S6): analisado o A6, com uma linha sobre o A4; perguntar ao usuário qual era.
- Máquina: notebook (argenti). Nada alterado nas builds. Clones em scratchpad (rep2/; o i4 lido pela API, clone lento).
- Commits: I4 main d003f95 (03/12; 68548fe tirou o s6_synthesis do repo; fb0c0fc criou camera_local.abrir_fonte), S6 main 6cac9d6 (03/12; repo novo com código, Dockerfile, compose, léxico 20 parquet), A6 main f9bd2d8 (01/12; Qwen3 na nuvem), S4 master 298e3de (13/11; só build/deploy desde be0cad9), A4 c280dea (26/11, sem mudança), P4 44902cb (02/12, docs).
- S6 testado no notebook (venv py3.10, numpy 2.2.6, pyarrow 25): léxico 20 sinais em 1,4 s; comando ALUNO BANCO HOJE + INTERROGATIVA_SN → reply conforme (HOJE em unknown_signs; 257 quadros; trajectory_ref s6://trajectories/...); versão errada → UNKNOWN_LEXICON_VERSION. pyflakes só 1 variável sem uso.
- Kafka da nuvem (leitura): tópicos ods.i4.* e ods.s6.* existem; grupo S6-synthesis EMPTY; nenhum grupo do A6 ativo.
- Achados: (1) A6 publica o comando ao S6 mas a tela usa a resposta do MOCK interno (servidor_a6.py translate_pt_to_libras → mock_service.handle_s6_synthesis_command); a reply real só vai ao log. (2) A6 group id fixo A6-libras-correcao (sem env). (3) Chave da API Qwen3 pública no repo a6 (.env, qwen3-frases-deploy/api_key.txt, padrão no código). (4) I4 perfil jetson: --expr-model models/expression_model_v1.pt relativo a /app, modelos só em /models → falha na partida; --source imx519 = câmera real do P4 nativo (SIS-2), não confirmada. (5) requirements do I4 ainda pyarrow>=15 + numpy<2 (contorno da inf_i4 vale). (6) modo calibrado só webcam/stream local (cv2), recusa arquivo, só vale para o Lucas. (7) testes s6 no i4 importam pacote s6 inexistente. (8) builds/a6 antiga constrói o S6 de i4/s6_synthesis, que saiu do repo. (9) A6 não consome I5, S4, P5: S4 é só cadeia do plano.
- Próximo: usuário decide (A6 ou A4; broker placa ou nuvem; vídeo INV2 pelo p4-sim ou câmera IMX519); depois escrever a build (a6_min ou refazer builds/a6 a partir da inf_i4).

### 2026-12-03 17:00 — decisões do usuário: tirar a8_min, refazer a6
- Usuário: eliminar a build a8_min, inclusive as imagens; atualizar a build a6 reaproveitando o que já existe (inf_i4: I4 + P4 simulado); Kafka DA PLACA (172.18.4.56:9093); vídeo INV2.mp4. (Confirma que era o A6.)
- Plano: 1) a8_min: limpar.sh --imagens na placa ANTES de tirar a pasta do Git; tirar referências (ods.sh, CLAUDE.md, situacao, journal); 2) builds/a6 nova: A6 f9bd2d8 + S6 6cac9d6 (repo próprio) + I4 d003f95 com a imagem/p4-sim da inf_i4.

### 2026-12-03 17:30 — a8_min removida, a6 refeita (sem commit)
- Feito: git rm builds/a8_min (validacao/a8_min fica, com nota no guia); ods.sh (a8_min fora; base_de a6=inf_i4; inf_i4 fora de NUVEM; convivem a6/inf_i4 com NUVEM+inf); inf_i4: I4 d003f95, Kafka da placa (KAFKA_CONTAINER=kafka), sem COPY s6_synthesis/, local.env.exemplo = nuvem; builds/a6 nova (a6.env, compose s6+a6+kafka-topicos, a6.sh com subir_base/tocar/traduzir/testar/status, limpar.sh, secrets exemplo QWEN3_*, contrato/validar_s6.py; aceite/ antigo removido); validacao/a6 (README, GUIA-BUILD-A6.md, fluxo /data/trajectories, relatório antigo marcado); docs (builds/README, CLAUDE.md §5/§8, situacao, journal, guia inf_i4).
- Validação (notebook): A6↔S6 e I4→A6 com código real (validadores das duas pontas); servidor real do A6 (GET / 200, POST /api/translate com MID/glosas/ref do mock); achado: kafka_connected=true com broker inalcançável → teste usa membros do grupo; testar com docker/curl falsos: bom 11/0/1 (T-A6M AVISO); compose YAML+interpolação ok. docker compose config real NÃO (download do binário negado pela permissão); shellcheck ausente.
- Placa: a8_min/limpar.sh --imagens ANTES do git checkout; rm -rf builds/a8_min depois (secrets e resultados fora do Git).
- Commit c88a732 (03/12): só esta tarefa (A6, inf_i4, a8_min, docs). Ficaram fora, sem commit: alterações antigas do builds/a2 e validacao/a2, trechos da inf_a4/I1 768881c no CLAUDE/journal/situacao/PROGRESSO, a evidência aceite-inf_a4-20261203-120016.txt e o s6.git/. Sem push.

### 2026-12-03 17:40 — I8 main 02f41dc (sprint 4, modelo real): análise e decisões para a inf_a1
- Pedido: VER-1 avisou que o I8 tem modelo treinado e o serviço i8-serve; analisar e, se preciso, atualizar a inf_a1 (registrar só as informações úteis, não a mensagem).
- I8 main 02f41dc (03/12 12:03): Dockerfile.servico (debian bookworm, torch CPU, GStreamer shmsrc, ResNet18 baixado no build, USER 1000, CMD python -m scripts.serve); lê ods.i1.detections (classe peca, I8_SOURCE_ID opcional), quadros do SHM do P4 (/tmp/p4_file_shm, P4R1 BGR8) OU de arquivo (I8_VIDEO: N-ésimo quadro lido, como o I1); publica um evento por detecção; KAFKA_TOPIC escolhe contrato (piece_analysis → 1.0 B1; defeito_classificado → 2.0); produtor cria o tópico (KAFKA_AUTO_CREATE_TOPIC=1); grupo VER-1-I8-Servico, latest; falha de entrega derruba (restart). Artefatos models/*sprint4-001* (iguais aos de reports/sprint4-001/artefatos; o README ainda mostra os csv-001). I8_ARTIFACT_VERSION obrigatório sem valor sugerido para sprint4 (P3 usa composition-sprint4-001; confirmar com VER-1).
- Modelo: caixa_papelao, treinado com 20 fotos + VER1.mp4 DO REPOSITÓRIO DO I8 (dataset/real/VER1/VER1.mp4, 1280x720, 24 fps, 10 s, 7 caixas, sha256 94300ff7…), DIFERENTE do assets/VER1.mp4 do P3 (4K, d588c1f7…). Rótulos pendentes de revisão; política provisória; latência no notebook 33,8 ms média/37,4 p95 (falta a da placa).
- Conferido no notebook: evento 1.0 e 2.0 montados pelo builder do I8 passam no validate_piece_analysis do A1 main 276cd43 (4 resultados × 2 versões); A1 main consome os dois tópicos (KAFKA_TOPICS padrão) → piece_analysis não exige mudança de código de grupo nenhum. I1 768881c: session_id UUID v4 e source_id aceitos no START; quadros do arquivo numerados pelo índice absoluto (com grab) = o I8.
- Decisões do usuário (03/12): tópico ods.i8.piece_analysis (só se não exigir mudança de código de grupo: não exige); quadros pelo vídeo do I8 (VER1-i8.mp4 em VIDEO_DIR, I1 pedido com ele); REMOVER o publicador de exemplos sintéticos.
- Próximo: reescrever inf_a1 (env, compose, inf_a1.sh com teste de latência), ajustar inf.sh (T-I8) e testar-inf-repos (R-I8), guia, CLAUDE.md, journal, situacao_componentes.

### 2026-12-03 18:30 — inf_a1 refeita para o I8 real (só notebook)
- Feito: inf_a1.env (I8 02f41dc, A1 276cd43, tópico ods.i8.piece_analysis, modelos sprint4-001, I8_ARTIFACT_VERSION composition-sprint4-001, I8_SOURCE_ID VER1-esteira, I8_VIDEO_ARQ VER1-i8.mp4, INF_I1_QUADROS 240, espera 300 s, I8_BENCH_REPETICOES 30; sem I8_INTERVALO_S); compose (i8 = Dockerfile.servico, ods-i8-servico:<ref>, modo arquivo, VIDEO_DIR ro sem criar, taxonomia ro; sem ipc host); inf_a1.sh (copiar_video por git show do commit fixado; pedir_i1 com source/source_id/session_id UUID; testar: T-I8C, T-I1, T-I8, T-C1, T-I8R, T-I8L latência I1→I8 pelo CreateTime do broker + published_at−captured_at + vazão, T-I8B benchmark scripts.benchmark na imagem; subcomandos latencia e video); contrato/analisar_i8.py (novo; validar_a1.py removido); limpar.sh, local.env.exemplo, guardar-no-notebook.sh (imagem nova); inf/inf.sh (T-I8 pede a sessão pela inf_a1 e conta piece_analysis; NUVEM_SERVICOS); inf/docker-compose.yml (comentários); validacao/inf/testar-inf-repos.sh (R-I8 = pytest de tests/ na imagem, pip no /tmp); guia, CLAUDE.md, journal, situacao_componentes.
- Validado (notebook): bash -n (inf_a1.sh, limpar, guardar, subir, inf.sh, testar-inf-repos); YAML + interpolação do compose; pyflakes do analisar_i8.py; analisar_i8.py contra mensagens simuladas (160/160 no validador do A1, outra sessão e classe ball filtradas); testes do I8 sem torch 37 passed/1 skipped. Não feito: docker compose config, shellcheck (ausentes), build e execução na placa.
- Mantido: builds/a1 (ods-i8-publisher:051851f + comum/i8/publicar_exemplos.py) sem mudança.
- Próximo: placa (ver Estado atual).

### 2026-12-03 18:30 — a6 na placa: 8/2/2; cauda de quadros pretos no P4 simulado
- Resultado (usuário, placa, Kafka da placa): PASSOU 8, FALHOU 2 (T-I4, T-A6I), AVISO 2 (T-A6M, T-QW). A6↔S6 real ok. I4: 0 ods.i4.sign; P4-sim tocou 104 quadros.
- Causa: SignSegmenter (i4 d003f95) só fecha sinal ao receber quadro (end_ms 5000, lost_ms 1500, max 6000); vídeo de 3,5 s acaba e o sinal fica aberto. Reproduzido no notebook com o segmenter real: sem cauda 0 sinais; cauda 3 s de pose ausente → sinal 433–3433 ms.
- Feito: p4_video_sim.py P4SIM_CAUDA_S (padrão 3; quadros pretos, mesma sessão, frame_id contínuo); compose P4SIM_CAUDA_S=${I4_CAUDA_S:-3}; inf_i4.env I4_CAUDA_S=3. Testado com ponte falsa: 104+90, 1 sessão; cauda 0 = antigo. Evidência transcrita: validacao/a6/evidencias/aceite-a6-20261203-1806-terminal.txt. Docs: guias a6/inf_i4, CLAUDE, situacao, journal.
- Atenção: journal.md ganhou uma linha de outra sessão (VER-1/I8 i8-serve) que não é desta tarefa: não entra no commit.
- Próximo (placa): atualizar p3-main; ../inf_i4/inf_i4.sh parar && ./a6.sh (recria o p4-sim com a cauda); ./a6.sh testar. Se T-I4 ainda falhar: grep -E "SESSÃO|INÍCIO|FIM" no resultados/aceite-a6-*/i4.log.

### 2026-12-03 19:00 — a6 testar: falso "I4 ainda não lê o P4 simulado"
- Placa: com 1c5f2c5 (cauda), `./a6.sh testar` parou na conferência apesar de o I4 estar pronto (o subir da inf_i4 viu "Aguardando frames").
- Causa: `docker logs | grep -q` com pipefail → SIGPIPE (141) quando o log cresce (reproduzido localmente: 141 × 0).
- Feito: a6.sh e inf_i4.sh com `grep … >/dev/null`. Commit 60e6d82, push feito (main = origin/main).
- Mesmo padrão latente em i1.sh:135, inf_a4.sh:186, inf_i5.sh:110/346 (não alterados; dentro de `until`, só atrasam até o limite).
- Próximo: placa atualizar o clone e `./a6.sh testar` (sem precisar recriar nada).

### 2026-12-03 19:30 — grep -q nos outros scripts; ./a6.sh repos
- Feito: `| grep -q` → `grep … >/dev/null` no i1.sh (3), inf_a4.sh (5), inf_i5.sh (3).
- Levantado: s6 6cac9d6 e a6 f9bd2d8 sem testes unitários; testes do S6 no repo i4 (tests/test_s6_*); a6 tem testar_com_s6.py (integração, sai sempre 0).
- Feito: `./a6.sh repos [s6|a6|i4]` (R-S6 test_s6_* do i4 contra o s6 montado como pacote na imagem ods-s6; R-A6 testar_com_s6.py na ods-a6; R-I4 = inf_i4.sh repos).
- inf_i4 repos: tirado o `--network none` (pip precisa de rede) e `--ignore-glob tests/test_s6_*` (erro de coleta interrompia tudo).
- Resultado (notebook): R-S6 10 passed / 1 failed (isinstance: s6.schema × schema); simulação com docker falso: PASSOU/FALHOU/uso.
- Próximo: commit; na placa `./a6.sh testar` e `./a6.sh repos`.

### 2026-12-03 19:50 — 2º a6 testar: cauda ok, T-A6I falhou (Qwen3 antes do log)
- Placa (d3e0457): 9/1/2. P4-sim 104+91 quadros; I4 publicou 1 ods.i4.sign (T-I4 PASSOU). T-A6I FALHOU: nenhum "I4 -> A6".
- Causa provável (código A6): evaluate_incoming_i4_sign chama a Qwen3 (QWEN3_TIMEOUT 60 s, retries em 429/503) ANTES do log "I4 -> A6", no laço do consumidor; teste esperava só 30 s. T-QW sem frase.
- Feito: a6.sh espera "I4 -> A6" até A6_TESTE_A6I_S (180, novo no a6.env); falha explica se não houve linha [QWEN3]. Simulado: atraso → PASSOU 11/0/1; sem registro → FALHOU com motivo.
- Evidência: validacao/a6/evidencias/aceite-a6-20261203-1829-terminal.txt. Guia e CLAUDE.md atualizados.
- Próximo: commit (pedir), placa `./a6.sh testar; ./a6.sh repos` e `docker logs --since 30m ods-a6-a6-1 2>&1 | grep -E "I4 -> A6|QWEN3"`.

### 2026-12-03 20:10 — 3º a6 testar: 11/0/1; repos na placa
- Placa (e4379c4): testar PASSOU 11/0/1 (cadeia inteira; AVISO tela S6 simulado). I4 1 sinal DESCONHECIDO 0,18; Qwen3 "O desconhecido.".
- repos: R-S6 10/1 (esperado), R-I4 66 passed (pyarrow 17.0.0, numpy 1.26.4), R-A6 tempo esgotado (script APL-2: latest + poll 1 s).
- Feito: R-A6 confere no Kafka (offsets antes/depois, ler_novas da reply, correlation_id do script): AVISO se o S6 respondeu e o script perdeu; FALHOU se não. Simulado nos dois casos.
- Evidências copiadas para validacao/a6/evidencias/. CLAUDE.md (título a6, 3ª execução, APL-2), guia e journal atualizados.
- Próximo: commit/push quando pedido; na placa `./a6.sh repos a6`.

### 2026-12-03 20:30 — repos a6 de novo na placa (versão sem a conferência pelo Kafka)
- R-A6 de novo "Tempo esgotado" (2 de 2): o script da APL-2 perde a resposta de forma reproduzível. Evidência: validacao/a6/evidencias/repos-a6-20261203-192523.txt.
- Próximo: commit/push da conferência pelo Kafka (aguarda o usuário).

### 2026-12-03 20:40 — R-A6 com a conferência pelo Kafka (placa, bb3b5a5)
- R-A6 AVISO: o S6 respondeu ao correlation_id do script; o script da APL-2 perdeu a resposta. Evidência: validacao/a6/evidencias/repos-a6-20261203-193307.txt.
- Cadeia do A6 fechada na placa. Pendente: recados à APL-2 e à INV-2.

### 2026-12-03 21:10 — R-I5 no a6.sh repos; manual da build a6
- Feito: `./a6.sh repos i5` (suite_i5: imagem ods-i5-gpu:<I5_REF da inf_i5>, --entrypoint "", pytest no /tmp, versões e librosa/torch presentes ou não).
- Notebook (aabe73b, venv com o requirements do I5): 30 passed, 4 failed (2 librosa, 2 VAD sem torch). Simulado com docker falso: igual; argumento inválido recusado.
- Feito: builds/a6/MANUAL.md (operação: subir, tradutor, tocar/laço, sinais, testar, repos, problemas, limites, remover). Guia, README, CLAUDE.md e journal atualizados.
- Próximo: commit quando pedido; na placa `./a6.sh repos i5`.

### 2026-12-03 21:30 — R-I5 na placa; resumo por grupo
- Placa (e7bc9b3): R-I5 28 passed, 2 failed (librosa, test_kafka_consumer propagação captured_at), 4 errors (test_vad_acceptance setUpClass: soundfile não abre .ogg Opus na imagem Jetson).
- Notebook com librosa: test_kafka_consumer 12/12.
- Usuário: falhas de confiabilidade do modelo não importam; importam os testes que tocam o P3 (comunicação, serviços faltantes).
- Feito: builds/a6/contrato/resumir_i5.py (grupos comunicação × áudio/modelo; causas librosa/Opus; VEREDITO); a6.sh usa -rA --tb=line, guarda a saída completa em resultados/repos-a6-*/i5.txt. Simulado: notebook PASSOU, formato da placa AVISO, falha real de comunicação FALHOU.
- Evidência: validacao/a6/evidencias/repos-a6-20261203-201220.txt. MANUAL, guia, CLAUDE.md, journal.
- Próximo: commit quando pedido; na placa `./a6.sh repos i5` (esperado R-I5 AVISO).

### 2026-12-03 21:45 — I5 fora do a6.sh repos (decisão do usuário)
- Usuário perguntou se o A6 consome o I5: não (f9bd2d8 só usa tópicos do I4 e do S6; I5 só na 6c). Pediu para tirar.
- Feito: R-I5 removido do a6.sh (suite_i5, ref_de, opção i5), do MANUAL, do guia e do README; resumir_i5.py (não commitado) apagado. a6.sh igual ao bb3b5a5 + 1 comentário. `./a6.sh repos i5` recusado (simulado).
- Evidência da execução única mantida: validacao/a6/evidencias/repos-a6-20261203-201220.txt.
- Próximo: commit quando pedido.

### 2026-12-03 22:30 — pedido: I1 no commit mais novo da feat/cpu-gpu-prefetch
- Feito: git ls-remote → 0aa2c55 (03/12 21:54, girafinos) = 768881c + 49c3258 (app-industry 1.1.0 + modo benchmark no demo_kafka_bus.py) + 0aa2c55 (realtime_sync espera quando adiantado; docs). develop 140ac9d segue 3 atrás (0 à frente). Dockerfile.jetson e requisitos iguais. Orquestrador: VER1 → app-industry 1.1.0.
- ONNX 1.1.0: sha256 822cfc0d… confere com o metadata; opset 12, entrada [1,3,640,640], saída [1,5,8400], como o 1.0.0. Metadata: FP32, avaliação "Esteira_Industria.mp4" 240/240 quadros.
- Suíte do I1 (venv-i1 no scratchpad, numpy 1.26.4, OpenCV 4.11, p2 0.2.0a1): 54 passed, 1 failed (test_05, ultralytics, como antes).
- Arquivos: builds/i1/i1.env e builds/inf_a4/inf_a4.env (I1_REF 0aa2c55…, I1_PACOTES app-industry/1.1.0), comentário do prefetch nos dois compose, GUIA-BUILD-I1.md, GUIA-BUILD-INF-A4.md, CLAUDE.md, journal.md, situacao_componentes.md. bash -n ok. Scripts do P3 tratam I1_PACOTES de forma genérica (subir compila a engine que falta).
- Próximo: placa (ver Estado atual). Engine app-industry-1.0.0 e imagem ods-i1-gpu:768881c podem sair depois de validar.

### 2026-12-03 23:10 — recado de grupo: I1 da inf_a4 não vê o socket do P4 (0 quadros)
- Pedido: I1_P4_DIR=/tmp no compose, recriar o container, conferir permissão do socket /tmp/p4_file_shm.
- Análise: I1 lê o P4 por shmsrc do GStreamer (I1/detector/ingestion.py): socket /tmp/p4_file_shm + segmento em /dev/shm (ipc: host já existia). inf_a4 montava /var/lib/ods/p4-shm em /tmp; o /tmp da placa só pelo contorno do ./inf_a4.sh p4 (local.env). I1 não grava em /tmp no código. Imagem sem USER e compose sem user: → root, permissão do socket não barra.
- Teste no notebook (sem acesso ao docker): unshare -rm + bind ro → connect() num socket AF_UNIX funciona, escrita dá EROFS.
- Feito: inf_a4.env I1_P4_DIR=/tmp (era /var/lib/ods/p4-shm); compose: bind longo read_only + create_host_path false; inf_a4.sh: checar_socket_p4 [--so-placa] (antes do up só o socket; no pos_subida e no status também a montagem e docker exec test -S); p4_ligar_tmp e recriar_i1 removidos; p4 sem o contorno (erro se o I1 não vê /tmp); --desfazer só limpa as linhas antigas do local.env. Guia inf_a4, CLAUDE.md, journal, situacao atualizados. builds/i1 (parado) não mudou.
- Validação: bash -n, YAML (pyyaml do venv-i1), função com docker falso: 3 cenários (bom; container antigo → AVISO; env antigo sem socket). Sem shellcheck nem docker compose config aqui.

### 2026-12-03 23:30 — commit I1/inf_a4
- Commit 00308a4 (local, sem push): I1 0aa2c55 + I1_P4_DIR=/tmp ro na inf_a4 + evidência aceite-inf_a4-20261203-120016. Só os trechos de I1/inf_a4 de CLAUDE.md, journal.md e situacao_componentes.md; inf_a1, a2, inf e temp/ continuam sem commit.

### 2026-12-03 23:50 — análise: outros I's com o mesmo defeito do socket do P4 (I1_P4_DIR)
- Pedido: ver se outros I's que leem memória compartilhada têm o mesmo problema da inf_a4 (socket do P4 nativo em /tmp da placa invisível no container).
- Código conferido nos commits fixados (clones no scratchpad): I7 9e24056 (scripts/fonte_p4.py, /tmp/p4_file_shm, --p4), I8 02f41dc (serve.py --shm-socket, I8_P4_SHM=/tmp/p4_file_shm), I6 89143c9 (leitor.py: "video" = /tmp/VER2), I4 d003f95 (p4_smh_reader.py, /tmp/p4_*_shm; --socket), I9 249ac83 e main 7d283c1 (sem shmsrc), I2/I3 (não leem quadros).
- Resultado:
  - builds/i1 (I1 permanente): MESMO DEFEITO, idêntico: I1_P4_DIR=/var/lib/ods/p4-shm montado em /tmp (rw). Nenhuma build cria socket nessa pasta (a3/a4/a5/a8 usam volume nomeado p4-shm interno) → "source": "video" dá 0 quadros. Não corrigido (aguarda usuário).
  - inf_a8 (I7), inf_a1 (I8), inf_a2 (I6): latente. Rodam de vídeo/arquivo (I7 --video, I8 I8_VIDEO, I6 I6_TEST_MODE→direto), sem ipc host nem /tmp. Ao passar para o P4 nativo, precisam de ipc: host + /tmp da placa ro (create_host_path false), como a inf_a4. I6 ainda tem defeito próprio: socket "video" = /tmp/VER2 (recado VER-2 já existe).
  - inf_i4 / a6 (I4): não afetado: P4 simulado no mesmo compose, socket /run/ods/p4_file_shm, ipc service:p4-sim, coerente.
  - inf_i5 (I5): não afetado: P5 (segmento POSIX em /dev/shm, sem socket); I5_IPC=host basta para P5 nativo (ressalva: resource_tracker do I5 apagaria o segmento da SIS-2).
  - a3/a4/a5/a8 (apps antigas): coerentes por dentro (P4 próprio + volume p4-shm); não veem P4 nativo, por desenho.
- Próximo: se o usuário pedir, aplicar no builds/i1 a mesma correção da inf_a4.

### 2026-12-04 — placa: subida da inf_a4 com o I1 0aa2c55 parou no disco
- Imagem ods-i1-gpu:0aa2c55 construída; o subir parou em "só 3 GB livres (mínimo 4)": i1 NÃO recriado (segue o 768881c, Up 11 h, /tmp = /var/lib/ods/p4-shm rw, como o status avisou), engine app-industry-1.1.0 não compilada; testar recusou (falta a engine). builder prune 0 B, fstrim 544 MiB; 2,6 GB livres (96%).
- Medida do prefetch (768881c, sessões longas pedidas por alguém em 04/12 00:22–01:06Z): VER3 600 quadros 78,3 fps; 1536 quadros 80,1 e 81,0 fps; VER6 3325 quadros 83,7 fps; decode 7,2 / pre 4,6 / infer 9,2 / pub 1,2 ms. Antes (3b2a9cc, 14/11): ~25 fps. Uma sessão VER3 00:12Z deu error com 0 quadros em 0,07 s (causa não vista).
- kafka-topicos da inf_a4: Exited (1) há 11 h (queda do Kafka da nuvem de 03/12); o i1 está de pé.
- Próximo: o usuário listar imagens/containers (docker images + ps -a) para escolher o que remover; candidatas: ods-i1-gpu:3b2a9cc (só a5/a8, paradas), sobras da a8_min se o limpar não rodou, engine app-industry-1.0.0; a 768881c só sai depois de recriar o i1.

### 2026-12-04 — imagens da placa (lista do usuário) e plano de limpeza
- Sem container: ods-i1-gpu:3b2a9cc (só a5/a8 .env), ods-i2:5283d60 (a3/a4/a5/a8), ods-i3:ac28d374 (a4/a8), ods-i6:86ae5d7 (a2), ods-i5-gpu:aabe73b (inf_i5 parada), ods-i9:249ac83 (container exited; I9 na nuvem). Builds de app da placa estão paradas (apps na nuvem): reconstruíveis.
- Em uso: i1 768881c (inf_a4), i2 5f4957c, i4-p3, a6, s6, i7-gpu, i8-publisher 051851f, i6 89143c9, kafka. Não tocar: l4t-*, ods/base-gpu, apache/kafka e python:3.11 (origem não conferida), postgres/a1-db (outro grupo), mysql:8.4 (a8-mysql com banco).
- Engines aparecem com 4,0K no du: pastas 0700 root (p2-build), não vazias.
- Proposto: passo A rmi 3b2a9cc + i2 5283d60 + i3 ac28d374 + i6 86ae5d7; se ≥4 GB, ./inf_a4.sh; depois rmi 768881c + fstrim. Passo B (se faltar, com o ok do usuário): ods-i5-gpu:aabe73b.

### 2026-12-04 — inf_a4 com o I1 0aa2c55 na placa: PASSOU 10/0/0
- Passo A da limpeza feito (3b2a9cc, i2 5283d60, i3 ac28d374, i6 86ae5d7) → ./inf_a4.sh (engine app-industry-1.1.0 compilada, i1 recriado) → testar 10/0/0 (aceite-inf_a4-20261203-224515.txt, copiado para validacao/inf_a4/evidencias). 1ª sessão: 150 quadros em 5,79 s com carga, decode 8,6 / pre 9,0 / infer 19,1 / pub 1,0 ms.
- Depois: rmi 768881c, rm engine app-industry-1.0.0, fstrim 2 GiB → 6,2 GB livres (90%).
- Não visto: saída do status com a montagem /tmp ro.

### 2026-12-04 — commits das mudanças pendentes
- c4ed9be inf_a1 (I8 real) + inf (T-I8) + testar-inf-repos (R-I8) + docs (inclui a análise "Outros I's" de outra sessão); f1c641d a2 (17/11, main 19ead4e). Sem push. Fora: temp/, s6.git/.
- Procedimento dado: inf_a1 na placa (inf_a4 de pé; df; ./inf_a1.sh; prune; testar; latencia; rmi ods-i8-publisher:051851f depois; fstrim). a2: não rodar agora (A2 na nuvem; I6 vem da inf_a2).

### 2026-12-04 — inf_a1: build do I8 falhou na placa (pip do bookworm)
- Erro: RUN pip install --index-url .../whl/cpu torch torchvision → typing_extensions 4.16.0 "inconsistent Name" → sdist → flit_core ausente no índice. pip do venv bookworm = 23.0.1.
- Reproduzido (venv pip 23.0.1, pip download do índice cpu): mesmo erro. pip 26.3: wheel baixa; dry-run aarch64/cp311 resolve torch 2.15.0+cpu, torchvision 0.29.2+cpu, numpy 2.4.6, pillow 13 (o RUN seguinte rebaixa para <12, como na receita).
- Contorno: compose i8 com dockerfile_inline = Dockerfile.servico do 02f41dc + RUN pip install "pip==26.3" ($$PATH escapado). Comparação linha a linha: só essa linha a mais. Docs: CLAUDE.md (inf_a1 e pendência VER-1), guia inf_a1, journal.
- Próximo: commit; na placa ./inf_a1.sh e testar.

### 2026-12-04 — inf_a1 na placa: PASSOU 7/0/0; pergunta sobre a8_min
- aceite-inf_a1-20261203-233536.txt copiado para validacao/inf_a1/evidencias. I1 VER1 467 peca/240 quadros 69 fps; I8 467 eventos, 0 descartados, 467/467 válidos A1; C 224 / NC 225 / U 18; latência p50 65 s, p95 123 s, máx 129 s; 3,5 eventos/s; benchmark 116 ms/peça. Para a VER-1: devolver a latência (fila por CPU; I8_FRAME_STRIDE=2 alivia).
- rmi ods-i8-publisher, fstrim 1,3 GiB → 4,1 GB livres.
- a8_min: removida do repo em 03/12 (c88a732) e as imagens da placa (não aparecem no docker images). Recriar: restaurar de c88a732^, imagens node:22-alpine backend + frontend Expo (npm ci) ~1 GB + cache durante o build; mysql:8.4 já existe. Com 4,1 GB não cabe na regra dos 4 GB.

### 2026-12-04 — liberar disco sem tirar imagem que será usada
- docker rm ods-inf-i9-1 feito. Imagens somam ~10–12 GB de conteúdo; o resto dos 53 GB está fora das imagens (SO, /var/lib/containerd, volumes, clones, caches, /home/sys2).
- Pedido ao usuário: du por pasta (-x), volumes (docker system df -v), journal, swap, snaps. Já sabido: /opt/ods/src/i1.quebrado-20261203 (do P3) pode sair.
- Diagnóstico (04/12): / 52G = /usr 15G, /var 27G (containerd 20G, ods 1,9G, volumes 742M, log 277M, journal 160M; ~4G não explicados), /opt 4,5G (clones+p3 ~1,9G; ~2,6G não explicados), /home 5,6G (sys2 4,4G intocável, ods 1,2G). Volumes: só os MySQL pesam (a8_min 206M, a8 206M, a8_mysql_data 206M de outro container). Snaps com revisões disabled (core24, gnome-46-2404, snapd). zram, sem swapfile.
- Seguros já: volumes ods-inf_i7-saidas/ods-inf_i7-cache/ods-inf_i5-cache (a inf não os declara mais), journal vacuum. Pedido 2º diagnóstico: /opt e /var em 2 níveis, /home/ods, /var/lib/snapd.
- 2º diagnóstico (04/12): /var/lib/flatpak 2,1G; /var/lib/snapd 1,6G (cache = hardlinks dos .snap; revisões disabled core24_2125 65M, gnome-46-2404_154 580M, snapd_28255 40M ≈ 685M; nenhum snap de aplicativo na lista); /opt/nvidia 2,4G (nsight-compute 919M, nsight-systems 818M, nsight-graphics 492M, vpi3); /opt/ota_package 343M; /var/crash 53M; /var/lib/apt 344M; ~/.vscode-server 626M. docker system df: imagens reclaimable 12G (todas as sem container; o usuário quer manter), volumes 447M.
- Proposto: A seguro (volumes inf antigos, journal, crash, apt clean, snaps disabled, flatpak --unused, VS Code antigo, fstrim) ~1–1,5G; B com a SIS-1 (nsight 2,2G, runtimes snap sem app, ota_package); C decisão (MySQL a8_min e a8, 412M).
- Limpeza A feita (04/12): snaps disabled removidos, crash/apt limpos, fstrim 1,2 GiB → 4,9 GB livres. Volumes ods-inf_i7-*/i5-cache "no such volume" (irrelevante, ~10 MB). Journal fica em /run (RAM): não conta no disco. Flatpak: nada sem uso (Firefox e Snapshot usam os runtimes). Usuário: JetPack e snaps de runtime NÃO saem (memória salva); removeu ~/yolo11n-pkg.
- a8_min: com 4,9 GB termina ~3,9 GB. Restam: VS Code antigo (listar) e volumes MySQL de teste (412 MB).

### 2026-12-04 — A's atendidos, situacao_componentes e guias rápidos
- A4, A8, A2, A6 (placa) atendidos; A1/A5/A3 só com sessão do I1 pedida; A7 não. I9 fora da placa (nuvem).
- situacao_componentes.md: §0 novo (04/12), §0.0 histórico 02/12, §0.1 com 03/12, linhas I4/I8/I9/A1/A6, §6 refeito, nota da pasta SIS-2 com VER3/VER6.
- GUIA-RAPIDO.md em builds/inf_a4, inf_a1, inf_a8, inf_a2, inf_i4, a6 (valores conferidos nos .env/.sh). Sem commit.

### 2026-12-04 — A6 bc08735 na build a6
- Pedido: pegar o último commit do a6 e pôr nas builds da placa. Só a `a6` usa o repo a6.
- a6 main = bc087357b8f5 (03/12 18:47, daniilago, "update"; 1 commit sobre o f9bd2d8). Dockerfile e CLI iguais. kafka_integration: Qwen3 só ao fechar a frase (thread, async_qwen=True no servidor; flusher de inatividade 3,5 s); assina ods.session.started (novo; ninguém da cadeia publica). servidor_a6: vídeo da tela A6_VIDEO_PATH (padrão no repo, avatar/saida/traj_f9b74625d5.mp4, entra no COPY avatar/). Tela ainda usa mock_service.handle_s6_synthesis_command; kafka_connected igual. Logs usados pelo testar ("I4 -> A6", "[QWEN3]", "mensagem descartada") continuam.
- Arquivos: builds/a6/a6.env (A6_REF), docker-compose.yml (comentários + ods.session.started no kafka-topicos), a6.sh (comentário), validacao/a6/GUIA-BUILD-A6.md, journal.md, situacao_componentes.md.
- Validado: YAML (python), bash -n. Sem docker compose local (falta o plugin).
- Próximo (placa, /opt/ods/p3-main): git fetch && git checkout --detach origin/main (depois do commit), df -h /, ./a6.sh (constrói ods-a6:bc08735), ./a6.sh testar, docker rmi ods-a6:f9bd2d8…, builder prune -af, fstrim.

### 2026-12-04 — P4 real como opção (inf_i4/a6) e vídeo da tela do A6
- Pedido: preparar o teste com o P4 real, manter o simulado; copiar o INV2.mp4 para dentro do container do A6 e o A6 ler o caminho passado.
- Análise: P4 3be61c2 (clone no scratchpad) × p4_video_sim.py: mesmo transporte/cabeçalho para o I4; real = laço numa sessão, session.started + p4.frame no Kafka (modo kafka do p4_demo.sh), /tmp/p4_file_shm + trava. I4 d003f95 ao_vivo: abre o socket uma vez e NÃO reconecta (read() devolve None para sempre) → o p4 iniciar reinicia o i4. A6 bc08735: A6_VIDEO_PATH (absoluto aceito), sincronia por ods.session.started (occurred_at serve), .dockerignore tira avatar/saida/*.mp4.
- Arquivos: inf_i4/docker-compose.yml (ipc ${I4_IPC}, I4_SOCKET, I4_ESPERA_SOCKET_S, bind I4_P4_DIR→/p4host ro; tópicos session.started e p4.frame), inf_i4.env (I4_FONTE, P4_DIR, P4_USUARIO, I4_P4_DIR, P4_SOURCE_ID, I4_TESTE_P4_S), inf_i4.sh (fonte, p4 iniciar|parar|status|pid|sessao, testar_p4, status, tocar recusa com p4); a6/docker-compose.yml (one-shot a6-videos, volume a6-videos, A6_VIDEO_PATH), a6.env (A6_VIDEOS_DIR, A6_VIDEOS, A6_VIDEO_PATH, A6_TESTE_P4_S), a6.sh (video, p4, fonte_da_base, testar com P4 real, T-A6V/T-A6P, T-QW com "Frase completa", status), limpar.sh (texto); guias inf_i4/a6 e GUIA-RAPIDO.
- Validado (notebook): bash -n; shellcheck (sem avisos novos; SC2024 do sudo -b desligado de propósito); YAML; laço de espera do socket em sh (prazo e sem prazo); cópia do a6-videos em sh (copia, pula igual, falha sem arquivo); p4_pid/p4_sessao com evento do src/events.py do P4; video_estado com respostas do formato do A6. Sem docker compose config (sem plugin aqui).
- Não validado: sudo -b + nohup na placa (use_pty do Ubuntu?), connect no socket do sys2 com /tmp ro e ipc host no i4, permissão do segmento shm do P4 (root no container), fechamento dos sinais em laço (T-I4V).
- Próximo (placa): commit/push (usuário); p3-main atualizado; ./a6.sh subir (one-shot copia o INV2); ./a6.sh testar (simulado: T-A6V PASSOU, T-A6P AVISO); depois I4_FONTE=p4 no inf_i4.local.env, ./inf_i4.sh subir, ./inf_i4.sh testar, ./a6.sh testar.

### 2026-12-04 — A6 534db9c: trajetórias do S6 e nomes dos containers
- Pedido: pegar o último commit do a6; o .env deles tem A6_CONTAINER/S6_CONTAINER para "docker cp container_a:/origem ./temp; docker cp ./temp container_b:/destino"; fazer as substituições.
- a6 main 534db9c (04/12 09:10, "update"): servidor_a6 chama buscar_trajetoria (avatar/servico_avatar.py) a cada S6 reply, numa thread: 1) S6_TRAJECTORY_DIR e pastas locais; 2) S6_TRAJECTORY_BASE_URL; 3) docker cp S6_CONTAINER(.split(":")[0] e inteiro):<pastas>/<nome> → /app/avatar/entry; senão GERA MOCK no alvo (silencioso). Depois tenta o Blender (.venv/envs, fora da imagem). .env deles: A6_CONTAINER=ods-a6:<bc08735>, S6_CONTAINER=ods-s6:<6cac9d6> (nomes de IMAGEM); A6_CONTAINER não é usado no código.
- S6 6cac9d6 (sem commit novo): grava <hex12>.json em --trajectory-dir, ref s6://trajectories/<nome>.
- Decisão do P3: não montar docker.sock no A6 (web app exposto na 8086 teria controle da placa; e a imagem não tem cliente docker). Volume s6-trajetorias também no a6 (ro, /data/trajectories) + S6_TRAJECTORY_DIR → passo 1 acha o real. container_name ods-a6/ods-s6 (A6_CONTAINER/S6_CONTAINER no a6.env; ods-s6 = o que o código tenta primeiro com o valor deles). ./a6.sh trajetoria [REF] = os dois docker cp pela placa. T-A6T (cópia do A6 == do S6; DIFERENTE = mock).
- Validado (notebook): bash -n, shellcheck sem avisos novos, YAML; nome_trajetoria e trajetoria_no_a6 com arquivos de teste (IGUAL/DIFERENTE/FALTA/SEM_S6, recusa ../ e oculto).
- Próximo (placa): commit/push; ./a6.sh subir (recria a6 e s6 com os nomes novos; imagem ods-a6:534db9c); ./a6.sh testar (T-A6T PASSOU esperado); remover ods-a6:bc08735; prune; fstrim.

### 2026-12-04 — Trajetória "não lida adequadamente" (análise)
- Usuário: o arquivo da trajetória não está sendo lido adequadamente (sem saída da placa).
- Código A6 534db9c: translate_pt_to_libras publica o comando ao S6 real e, na mesma chamada, gera a resposta pelo mock (MockS6AndI4Service, trajectory_dir = avatar/entry), lê os frames do traj_*.json do mock e devolve à tela. A reply real chega depois (Kafka) → _handle_s6_reply_trajectory → buscar_trajetoria copia <hex12>.json para avatar/entry (testado aqui com a função real do A6: copia) → só o Blender (ausente) leria. A tela nunca lê o arquivo real. Sem contorno sem editar o código.
- Registrado: journal, CLAUDE.md (pendência APL-2). Pedido ao usuário: saída da placa para confirmar (ls do entry, log do A6).


### 2026-12-04 — a6 testar na placa (09:35): containers antigos
- Saída do usuário: T-A6T FALHOU (entry/fca5de0d33d4.json não existe no ods-a6), T-A6V FALHOU (vídeo '-', HTTP 000), "No such container: ods-a6/ods-s6". O resto passou (S6 real respondeu, 257 quadros; I4 → A6; Qwen3).
- Causa: o p3-main foi atualizado, mas o ./a6.sh subir não rodou: seguem os containers antigos (nomes padrão ods-a6-*-1, sem /videos nem o volume do S6, imagem anterior). O teste acha por rótulo; docker exec/cp pelo nome falham. O cabeçalho "A6 534db9c" vem do a6.env.
- Feito: a6.sh containers_desatualizados/exigir_containers_atuais (nome fixo + imagem do commit) no testar, no trajetoria e aviso no status. bash -n, shellcheck, teste com docker falso.
- Próximo: na placa, ./a6.sh subir e ./a6.sh testar. A análise anterior (tela lê o S6 simulado) continua valendo: T-A6M AVISO.

### 2026-12-04 13:18 — trajetória do S6 no A6: confirmado na placa
- p3-main estava na branch main local em 9f409db (01/12; alguém trocou depois do subir): voltou para detached origin/main a5aab55. Arquivos sem rastreio na placa (de outros): builds/inf_a1/diagnostico*.txt, builds/resultado.txt, evidencias/ — deixados.
- Containers ods-a6 (534db9c) e ods-s6 (6cac9d6) de pé; o A6 vê /data/trajectories (S6_TRAJECTORY_DIR).
- ./a6.sh traduzir: S6 real a0ff578721ed.json; log do A6 "Trajetoria copiada de /data/trajectories/a0ff578721ed.json"; ./a6.sh trajetoria: IGUAL. A cópia funciona. A tela usou traj_673b404049.json (S6 simulado): defeito da APL-2 (T-A6M).

### 2026-12-04 — inf_a2: I6 passa a ler a câmera do P4 (I6_SOURCE_MODE=camera)
- Pedido do usuário: na build do I6 em uso (inf_a2), fonte = CAMERA; A2 (builds/a2) fica intocado.
- I6 89143c9 (ainda HEAD da main): I6_SOURCE_MODE camera → shmsrc em /tmp/p4_<I6_P4_CAMERA>_shm (padrão imx519), P4R1; source_id = o do cabeçalho do P4 (imx519), exige igual ao nome do socket; espera o socket e reconecta. Precisa ipc host + /tmp (só leitura, regra sys2). Sem rebuild de imagem.
- Plano: compose (ipc host, /tmp:ro, I6_SOURCE_MODE/I6_P4_CAMERA), env (camera; direto = vídeo de QR antigo, por local.env), inf_a2.sh (QR/vídeo só no modo direto; teste filtra pelo source_id da câmera; T-P4S socket).
- Feito: compose (ipc host, /tmp:ro sem criar, I6_SOURCE_MODE/I6_P4_CAMERA), inf_a2.env (camera, imx519), local.env.exemplo (direto), inf_a2.sh (modo_direto/fonte_id/sockets_p4/checar_sockets_p4; QR só no direto; T-P4S; T-I6Q AVISO com câmera), GUIA §4a, GUIA-RAPIDO, journal.
- Validado: bash -n; YAML + interpolação (python); funções de fonte nos 5 modos. Sem shellcheck/docker compose no notebook.
- Atenção: source_id imx519 ≠ cam0 do catracas.json do A2 (A2 intocado, pedido do usuário) → A2 da nuvem não abre catraca com a câmera.
- Próximo (placa, usuário): commit/push; no p3-main `git fetch && git checkout --detach origin/main`; `./inf_a2.sh` (recria só o i6); `./inf_a2.sh status` (socket); `./inf_a2.sh testar` mostrando um QR à câmera.
- 2026-12-04: commit 5ca7100 (inf_a2 câmera) com push para a main; temp/PROGRESSO.md fora do commit (temp/ no .gitignore).
- 2026-12-04: I6_SOURCE_MODE=CAMERA (maiúsculo, pedido do usuário; inf_a2.sh normaliza com ${,,}); commit bd007b8 com push.

### 2026-12-04 — pergunta: como subir os containers depois de a Jetson desligar
- Feito: só resposta (Docker desabilitado no boot em 30/11; kafka da turma restart: no; unless-stopped voltam sozinhos se o Docker subir; recomendado ./<build>.sh por build em uso a partir do p3-main). Nada alterado nas builds. journal.md atualizado.
- 2026-12-04 10:56 (placa): p3-main atualizado para bd007b8; clone /opt/ods/src/i6 tinha DetectorQR/.env.example apagado (restaurado com checkout); ./inf_a2.sh recriou o i6 (fonte camera, socket /tmp/p4_imx519_shm presente). Falta: log do i6 e ./inf_a2.sh testar com QR na câmera.
- 2026-12-04 10:57 (placa): i6 Up, I6_SOURCE_MODE=camera, conectou em /tmp/p4_imx519_shm e RECEBE quadros (estado source_id=imx519 criado). Aviso: P4 sem timestamp RAW normalizado → captured_at = recebimento no I6 (SIS-2: normalização TSC da câmera). Linha '[P3] leitor.py no ritmo do vídeo' é inócua no modo camera. Próximo: ./inf_a2.sh testar com QR na câmera.

### 2026-12-04 — S6 d06db83 (trajetória pelo Kafka)
- Pedido: "Atualize a build de s6. S6 recebeu uma atualização. Logo a6 também receberá." A6 remoto segue 534db9c.
- S6 24c1690 + d06db83: TrajectoryPublisher publica ods.s6.synthesis.trajectory (build_message EV-SERVICO, captured_at = published_at do comando, session_id = do comando ou message_id, payload trajectory_id/fps/frame_count/coordinates/frames[frame_index]); reply com trajectory_id; ensure_topics na partida; produtor gzip, message.max.bytes 5 MB; sem --trajectory-dir.
- Tamanho: trajetória de 257 quadros = 1,03 MB JSON, 299 KB gzip → tópico com max.message.bytes=5242880 (kafka-topicos: create --config + kafka-configs --alter, idempotente).
- A6 534db9c: _handle_s6_reply_trajectory só com trajectory_ref → nada acontece; não assina o tópico; log "Trajetória: None"; histórico em /app/mensagens_recebidas_kafka/historico_kafka.jsonl (raw_kafka_envelope).
- Arquivos: a6.env, docker-compose.yml (sem volume s6-trajetorias/S6_TRAJECTORY_DIR), contrato/validar_s6.py (linha TRAJETORIA), a6.sh (TOPICOS_RE, ultimas_trajetorias, trajetoria [ID] pelo Kafka, no_historico_a6, T-S6J, T-A6R pelo histórico, T-A6T AVISO), limpar.sh, GUIA-RAPIDO, GUIA-BUILD-A6, CLAUDE.md, situacao_componentes, journal.
- Validado (notebook): bash -n, shellcheck sem avisos novos, YAML; validar_s6.py com mensagens do build_message/TrajectoryPublisher reais do S6 (ok, frame_count errado, sem evento, sem resposta); extração do ./a6.sh trajetoria (última, ID inexistente rc 3).
- Próximo (placa): commit/push; ./a6.sh subir (reconstrói ods-s6:d06db83, recria s6 e a6 sem o volume); ./a6.sh testar (13/0/3 esperado); docker volume rm ods-a6_s6-trajetorias; remover ods-s6:6cac9d6; prune; fstrim.

- 2026-12-04: I6_SOURCE_MODE de volta a 'camera' minúsculo (pedido do usuário); commit 28deeb4 com push.
- 2026-12-04: inf_a2 → I6 main bf7bb9a (RG10 >>8, I6_SHOW_VIDEO=false no compose); Dockerfile igual, imagem nova a construir na placa (disco 4 GB: conferir). develop ffc2043 só Analisador.

### 2026-12-04 — inf_a2: imagem do I6 em base + commit (pedido do usuário)
- Análise: --system-site-packages é NECESSÁRIO (gi do python3-gi no modo camera). pip só baixa wheels (arm64 cp311 para todos, ~65 MB); lentidão = apt do plugins-bad no SD + builder prune -af apagando o cache a cada commit. Requirements sem versão: hoje pegaria opencv 5.1 e numpy 2.4.
- Plano: i6-base (perfil base, dockerfile_inline = Dockerfile da VER-2 sem o COPY, pip com restrições I6_PIP_RESTRICOES), imagem ods-i6-base:<I6_BASE_VERSAO>; i6 = FROM base + COPY leitor.py; inf_a2.sh avisa se o Dockerfile da VER-2 mudou (hash do blob); guardar-no-notebook leva a base.
- Feito: compose (i6-base perfil base + i6 FROM base), env (I6_BASE_VERSAO bookworm-1, I6_PIP_RESTRICOES entre aspas: o bash faz source do .env, I6_DOCKERFILE_BLOB 3b2c16c), inf_a2.sh (ETAPAS i6-base i6, checar_dockerfile_i6 no pos_subida), guardar leva a base, limpar doc, guia §4b, CLAUDE.md, journal. Validado: bash -n, source do env, YAML+interpolação. Sem commit (usuário não pediu). Próximo: pip freeze da ods-i6:89143c9 para fixar versões; na placa ./inf_a2.sh (1ª vez constrói a base; se ods-i6:bf7bb9a já existir, docker rmi para refazer sobre a base).
- 2026-12-04: I6 → main 442b3cd (só QR/CODE128/EAN13; Dockerfile blob igual 3b2c16c); commit+push junto com a base.

### 2026-12-04 — porta 8080 pelo endereço público da Jetson
- Feito: teste TCP do notebook (wlan 172.18.185.232, sai para a internet como 200.17.66.254, mesma rede do lab).
- Resultado: 172.18.4.56:8080 -> Connection refused (nada escuta); 22/8086/9093/9094 abertas no IP do lab. 200.17.66.56: timeout em todas (22, 8080, 8086, 9093, 9094) -> provável falta de hairpin NAT; precisa de teste de fora (celular em dados móveis).
- Próximo: usuário dizer qual serviço deveria estar na 8080; teste externo.

### 2026-12-05 — pedido: subir na Jetson o que o A7 (nuvem) precisa; limpar as outras imagens, manter engines
- Pedido do usuário: só a cadeia do A7 de pé na placa; remover as imagens das demais builds; NÃO apagar os modelos compilados (/var/lib/ods/engines). O A7 em si fica na nuvem (correção do usuário).
- Placa (docker ps colado): de pé inf_a2 i6, inf_a1 i8, inf_a4 i1+i2, inf_i4 i4 (reiniciando) + p4-sim, inf_a8 i7; container kafka da placa Exited (143) há 23 h (não é nosso: não religar); a1-db-1 e a8-mysql parados.
- Repos (ls-remote 05/12): A7 main e88e4c8 (02/12), I5 main 266c658 (04/12), P5 main ba277fd (02/12).
- A7 e88e4c8 consome SÓ ods.i5.transcript (KAFKA_BOOTSTRAP_SERVERS, padrão nuvem). Métricas agora locais (sales_store, data/vendas_metricas.json): não consome S5 (modulo_s5 só compatibilidade). Ollama (llama3.2 1B) está no compose do A7 → vai com o A7 na nuvem. Nenhum uso de S3/S4/I6.
- Logo, na Jetson: I5 (GPU, P2 trt como biblioteca, engines whisper-small-*-1.0.0) + fonte de áudio P5. = build inf_i5, a atualizar.
- I5 aabe73b→266c658: Dockerfile.jetson já tem PYTHONPATH com dist-packages e P2_BACKEND=trt (contorno do P3 pode sair); SHM padrão jetson_audio_ring_shm, P5_SHM_MODE=auto tenta ring e cai para jetson_audio_stream_raw (o p5_sim do P3); resource_tracker corrigido; reamostragem stateful; Silero ONNX baixado no build. Nomes das engines iguais → as compiladas na placa valem.
- P5 ba277fd: produtor_shm_ring.py nativo (PyAudio, mic USB), ring 65544 B, sem serviço/Dockerfile.
- Decisão aberta ao usuário: fonte de áudio (P5 real com microfone USB × p5_sim do P3).
- Limpeza: ODS_PERMANENTES=(i1) protege ods-i1-gpu nos limpar de outras builds; remover exige i1/limpar.sh --imagens. Parar as inf_aX deixa A1/A2/A4/A8 da nuvem sem inferência.
- Próximo: resposta do usuário (P5); atualizar inf_i5 para I5 266c658; roteiro de limpeza na placa.

### 2026-12-05 — limpeza na placa + inf_i5 no I5 266c658 com P5 simulado igual ao real
- Usuário: comando para limpar inf_a1, inf_a2, inf_a4, inf_a8, inf_i4, inf e a6 (sem tocar no kafka da turma nem em l4t-*). Entregue: laço de ./limpar.sh --imagens (a6, inf_i4, inf, inf_a1, inf_a2, inf_a8, inf_a4) + builder prune + fstrim. PROTEGIDAS da lib cobre cp-kafka/l4t/base-gpu; ods-i1-gpu fica (ODS_PERMANENTES=i1). Saída da placa: pendente.
- Usuário: inf_i5 no I5 266c658 com P5 simulado, e o simulado tem de entregar EXATAMENTE como o P5 real (sem adaptações).
- p5_sim.py reescrito como o produtor_shm_ring.py (p5 ba277fd): jetson_audio_ring_shm 65544 B, <Q + 8x8192, <II+JSON+PCM, S16LE mono 44,1 kHz, CHUNK 1024, mesmos metadados, cria/recria e unlink ao sair; fila via ffmpeg (44,1 kHz); espera se outro P5 escreve no segmento.
- Compose: p5-sim e i5 em ipc: host; i5 sem sobrescrever ambiente (Dockerfile.jetson 266c658 já tem P2_BACKEND/PYTHONPATH/P5_SHM_*); depends_on sem restart. inf_i5.env: I5_REF 266c658…, P5_SIM_SOURCE_ID=p5-sim-p3 (saíram P5_SHM_NAME/SIZE/CHUNK_MS). inf_i5.sh: p5-sim parar|iniciar, segmento_p5/fonte_i5 no status, T-P5F. Guia §1–3, testes e pendências.
- Notebook (scratchpad/sim-p5): consumidor do I5 266c658 lendo o produtor real (PyAudio falso, tom 440 Hz) e o simulado: ambos 65544 B, ring, 0 saltos, 16 kHz, tam_audio 2048, mesmas chaves/tipos, ISO +00:00, RMS 0,088; tam_json difere 10 B (source_id). Convivência: sim esperou o real e assumiu depois. bash -n, pyflakes, YAML+interpolação ok. Sem docker compose/shellcheck no notebook.
- Próximo (placa): saída da limpeza; atualizar /opt/ods/p3-main (depois do commit/push, decisão do usuário); ./inf_i5.sh (constrói ods-i5-gpu:266c658; df antes/depois, prune, fstrim); ./inf_i5.sh testar; remover ods-i5-gpu:aabe73b.
