#!/usr/bin/env bash
# inf_i5.sh — build "inf_i5": I5 (fala → texto, Whisper na GPU) contínuo, no Kafka da nuvem (P3 / SIS-1).
#
#   ./inf_i5.sh engines [--parar-gpu|--parar-ods] [--pouca-memoria] [--mista] [--swap[=GB]] [--forcar]
#                            UMA VEZ, antes de subir: compila as engines do Whisper (encoder e decoder,
#                                  FP16) em ENGINES_DIR, confere que carregam e transcreve um exemplo.
#                                  Pula o que já está pronto. Exige WHISPER_DISCO_MIN_GB livres e
#                                  WHISPER_RAM_MIN_MB de memória disponível. --parar-gpu: para os
#                                  containers ods-* com GPU (I1, I7, I9…) durante a compilação e os
#                                  religa no fim (as aplicações da nuvem ficam sem eles nesse tempo).
#                                  --parar-ods: idem com TODOS os containers ods-* (também I9, I6, I8, I2
#                                  e o a8_min), nunca o kafka da turma nem outros grupos.
#                                  --pouca-memoria: compila com o compilar_baixa_memoria.py do P3 (API do
#                                  P2; ONNX lido do arquivo, workspace WHISPER_WORKSPACE_MB, nível
#                                  WHISPER_NIVEL) em vez do p2-build, que não compilou o decoder na placa.
#                                  --mista: FP16 com a LayerNorm e o Softmax em FP32 (implica
#                                  --pouca-memoria; recompila a engine que não for mista; a atual fica
#                                  até a nova ficar pronta). A FP16 pura repetia o português (02/12).
#                                  --swap[=GB]: swap TEMPORÁRIO em disco só durante a compilação
#                                  (WHISPER_SWAP_ARQ, prioridade acima do zram; desligado e apagado no
#                                  fim, com fstrim, mesmo se falhar). Tamanho: o pedido, ou o maior que
#                                  deixa MIN_LIVRE_GB livres no pico (WHISPER_PICO_GB), até WHISPER_SWAP_GB.
#                                  --forcar: recompila as duas. Log em resultados/engines-*.log
#   ./inf_i5.sh              o mesmo que ./inf_i5.sh subir
#   ./inf_i5.sh subir        confere a placa e as engines, baixa o código, constrói o que falta e sobe
#                                  o p5-sim (P5 simulado: silêncio contínuo) e o i5
#   ./inf_i5.sh subir --reconstruir   reconstrói a imagem
#   ./inf_i5.sh falar [ARQUIVO]   toca um áudio (wav, ogg, flac) no P5 simulado, no ritmo real; sem
#                                  ARQUIVO, o I5_AUDIO dos exemplos da equipe (/app/data na imagem).
#                                  ARQUIVO pode ser um caminho na placa ou um nome de /app/data
#   ./inf_i5.sh testar       toca I5_TESTE_AUDIO e confere: containers sem reinício, áudio tocado,
#                                  lotes do VAD, transcrições no Kafka, Whisper na GPU (-fp16),
#                                  source_id e contrato (validador do próprio I5)
#                                  → resultados/aceite-inf_i5-*.txt
#   ./inf_i5.sh textos [N]   as últimas N transcrições do log do I5 (padrão 20)
#   ./inf_i5.sh contar       mensagens em ods.i5.transcript
#   ./inf_i5.sh log [i5|p5-sim]   acompanha o log (Ctrl+C para sair)
#   ./inf_i5.sh p5-sim parar|iniciar   para (ou volta) o P5 simulado, para usar o P5 real da SIS-2
#                                  (produtor_shm_ring.py, microfone USB, nativo): o I5 não muda nada,
#                                  porque o segmento e o formato são os mesmos (ver o p5_sim.py)
#   ./inf_i5.sh status       containers, engines, memória, disco e Kafka
#   ./inf_i5.sh parar        derruba a build (volumes mantidos)
#
# Kafka: o da nuvem (KAFKA_BROKER do .env; o da placa só por inf_i5.local.env). O container
# "kafka" da placa tem de continuar rodando: a build confere e avisa, e nunca o para.
# Faz parte da inf geral: o ../ods.sh trocar inf sobe esta build antes (se as engines faltarem, só avisa).
# Para remover a build da placa: ./limpar.sh (veja ./limpar.sh --help); as engines ficam.
# Guia: validacao/inf_i5/GUIA-BUILD-INF-I5.md
# Variáveis opcionais: MIN_LIVRE_GB (padrão 4), ESPERA_S (padrão 300)
APP=inf_i5
SEGREDOS=()
ETAPAS=("i5")
ONESHOT=(kafka-topicos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

TOPICOS_RE='^ods\.i5\.transcript$'
ENGINES=(whisper-small-encoder-1.0.0 whisper-small-decoder-1.0.0)
MAX_CONTRATO=${MAX_CONTRATO:-200}

# O container do serviço que está RODANDO; se nenhum roda, o mais novo. Pode haver mais de um container
# do mesmo serviço (um parado ficou para trás): "docker ps -aq | head -1" pegava às vezes o parado (03/12/2026).
container_de() {   # container_de <projeto> <serviço>
  local f=(--filter label=com.docker.compose.project="$1" --filter label=com.docker.compose.service="$2")
  # awk lê tudo: com "head -1" o 2º docker ps morria com SIGPIPE e, com pipefail, o script saía calado
  { docker ps -q "${f[@]}"; docker ps -aq "${f[@]}"; } | awk 'NR == 1'
}
container_i5()  { container_de "$PROJETO" i5; }
container_sim() { container_de "$PROJETO" p5-sim; }

# ---------------------------------------------------------------- conferências

checar_gpu() {
  docker info --format '{{json .Runtimes}}' 2>/dev/null | grep '"nvidia"' >/dev/null \
    || erro "o Docker desta placa não tem o runtime nvidia; o I5 (TensorRT) não sobe sem ele.
  Confira com: docker info | grep -i runtime"
  ok "Docker com runtime nvidia (GPU para o I5)"
}

precisao_engine() {   # precisao_engine <ref>: mista, fp16 (do P3) ou fp16-p2 (p2-build, sem registro)
  local j="$ENGINES_DIR/$1/p3-precisao.json"
  # Pasta só do root (o P2 cria 0700): não dá para saber daqui (sudo chmod -R a+rX <pasta>)
  if [[ -d "$ENGINES_DIR/$1" && ! -r "$ENGINES_DIR/$1" ]]; then echo "sem-acesso(0700)"
  elif [[ ! -f "$j" ]]; then echo fp16-p2
  elif grep -q '"precisao": "mista"' "$j"; then echo mista
  else echo fp16; fi
}

engines_mistas() {   # 0 se as duas engines são de precisão mista
  local e
  for e in "${ENGINES[@]}"; do [[ "$(precisao_engine "$e")" == mista ]] || return 1; done
}

engines_presentes() {   # 0 se as duas pastas existem (o conteúdo é conferido pelo ./inf_i5.sh engines)
  local e
  for e in "${ENGINES[@]}"; do [[ -d "$ENGINES_DIR/$e" ]] || return 1; done
}

checar_engines() {
  engines_presentes || erro "faltam as engines do Whisper em $ENGINES_DIR (${ENGINES[*]}).
  Compile uma vez com: ./inf_i5.sh engines   (ver o guia: disco e memória)"
  ok "engines do Whisper: $ENGINES_DIR/{${ENGINES[0]},${ENGINES[1]}}"
}

checar_kafka_local() {
  local c=${KAFKA_LOCAL_CONTAINER:-kafka} estado
  estado=$(docker ps -a --filter name="^${c}\$" --format '{{.Status}}' || true)
  if [[ -z "$estado" ]]; then aviso "o container '$c' (Kafka da turma na placa) não existe nesta placa"
  elif [[ "$estado" == Up* ]]; then ok "Kafka da turma na placa ('$c') rodando: $estado"
  else aviso "o Kafka da turma na placa ('$c') está PARADO ($estado). Ele tem de ficar de pé.
  Avise o grupo dono; para religar: docker start $c"; fi
}

livre_ram_mb() {
  local mb; mb=$(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo)
  echo "$mb"
  (( mb >= 1500 )) || aviso "só ${mb} MB de memória disponível: o TensorRT do I5 pode falhar (OUT_OF_MEMORY)" >&2
}

checar_entradas() {
  checar_kafka_local
  checar_gpu
  checar_engines
  livre_ram_mb >/dev/null
  return 0
}

# Segmento do P5 no /dev/shm da placa (o mesmo do P5 real e do simulado) e se está andando
SEG_P5=/dev/shm/jetson_audio_ring_shm
# O simulado cria o segmento como root (0600, como o P5 real faz com o dono dele): sem permissão de
# leitura aqui, lê de dentro do p5-sim (ipc: host, o mesmo /dev/shm)
frame_p5() {
  local cs
  if [[ -r "$SEG_P5" ]]; then od -An -tu8 -N8 "$SEG_P5" 2>/dev/null | tr -d ' '; return 0; fi
  cs=$(container_sim)
  [[ -n "$cs" ]] && docker exec "$cs" od -An -tu8 -N8 "$SEG_P5" 2>/dev/null | tr -d ' '
  return 0
}
segmento_p5() {
  [[ -e "$SEG_P5" ]] || { echo "ausente (nenhum P5 escrevendo)"; return 0; }
  local a b; a=$(frame_p5); sleep 0.3; b=$(frame_p5)
  echo "$(stat -c '%s bytes, dono %U' "$SEG_P5"), frame ${b:-?} $( [[ -n "$a" && "$a" != "$b" ]] && echo '(andando)' || echo '(PARADO)')"
}
# Que segmento e modo o I5 abriu (linha "Escutando Shared Memory" mais recente do log)
fonte_i5() { docker logs "$1" 2>&1 | grep 'Escutando Shared Memory' | tail -1 | sed 's/^.*Escutando Shared Memory //' || true; }

p5_sim() {   # p5_sim parar|iniciar
  case "${1:-}" in
    parar)
      dc stop p5-sim
      ok "P5 simulado parado (o segmento foi apagado ao sair). Agora rode o P5 real da SIS-2:"
      echo "  python3 produtor_shm_ring.py   (repositório p5, com o microfone USB; ele cria $SEG_P5)"
      echo "  o I5 reconecta sozinho ao segmento novo; confira com ./inf_i5.sh status"
      echo "  para voltar ao simulado: pare o P5 real (Ctrl+C) e ./inf_i5.sh p5-sim iniciar" ;;
    iniciar)
      dc up -d --no-deps p5-sim
      ok "P5 simulado de pé (se o P5 real ainda escrever no segmento, ele espera: ./inf_i5.sh log p5-sim)" ;;
    *) erro "use: ./inf_i5.sh p5-sim parar|iniciar" ;;
  esac
}

# Espera o I5 carregar as engines e abrir a memória compartilhada
esperar_i5() {   # esperar_i5 <segundos>
  local c limite=$((SECONDS + $1))
  c=$(container_i5)
  [[ -n "$c" ]] || return 1
  until docker logs "$c" 2>&1 | grep 'Escutando Shared Memory' >/dev/null; do
    [[ "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] || return 1
    (( SECONDS < limite )) || return 1
    sleep 5
  done
}

pos_subida() {
  etapa "I5 contínuo"
  echo "  modo $I5_MODO, origem $I5_ORIGEM · P5 simulado: silêncio até ./inf_i5.sh falar"
  echo "  → ods.i5.transcript em $KAFKA_BROKER"
  echo "  esperando o I5 carregar o Whisper na GPU (até ${I5_TESTE_PRONTO_S}s)…"
  if esperar_i5 "$I5_TESTE_PRONTO_S"; then ok "I5 escutando o P5 simulado"
  else aviso "o I5 ainda não abriu a memória compartilhada: ./inf_i5.sh log"; fi
  echo "  fale: ./inf_i5.sh falar · textos: ./inf_i5.sh textos · teste: ./inf_i5.sh testar"
  return 0
}

# ---------------------------------------------------------------- engines

# Containers ods-* rodando, menos os desta build: containers_ods gpu = só os com GPU (runtime nvidia);
# containers_ods todos = qualquer um. Nunca entram o "kafka" da turma nem projetos de outros grupos
# (só projetos compose ods-*).
containers_ods() {   # containers_ods gpu|todos
  local c proj
  for c in $(docker ps -q --filter label=com.docker.compose.project); do
    proj=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' "$c")
    [[ "$proj" == ods-* && "$proj" != "$PROJETO" ]] || continue
    [[ "$1" == todos || "$(docker inspect -f '{{.HostConfig.Runtime}}' "$c")" == nvidia ]] && echo "$c"
  done
  return 0
}

# Quem ocupa a memória agora (containers e processos), para o usuário decidir o que parar
mostrar_memoria() {
  echo "  memória (free -m):"; free -m | sed 's/^/    /'
  echo "  containers:"
  docker stats --no-stream --format '    {{.Name}}: {{.MemUsage}}' 2>/dev/null | sort -t: -k2 -h -r | head -12
  echo "  processos que mais ocupam (RSS, MB):"
  ps -eo rss=,comm= --sort=-rss | head -8 | awk '{ printf "    %6d  %s\n", $1/1024, $2 }'
}

nome_de() { docker inspect -f '{{.Name}}' "$1" | sed 's|^/||'; }

# Containers parados pelo "engines --parar-gpu|--parar-ods" (global: o trap de saída os religa)
PARADAS=()
religar_gpu() {
  local c
  for c in "${PARADAS[@]}"; do echo "  religando $(nome_de "$c")"; docker start "$c" >/dev/null || true; done
  PARADAS=()
}

# ---- swap temporário (engines --swap; 05/12/2026) ----
# O decoder misto não compilou nem com 5,7 GB disponíveis (05/12): com swap em disco, o kernel tira da
# memória as páginas paradas (do próprio compilador, do kafka da turma, de outros processos) e sobra mais
# para a GPU. Prioridade 100, acima do zram da Jetson. Só durante a compilação: desligado e apagado no
# fim (trap), com fstrim (lição do cartão lento de 02/12). Nunca toca o zram nem outro swap.
SWAP_ATIVO=nao
swap_ligar() {   # swap_ligar <GB>
  local gb=$1 arq=$WHISPER_SWAP_ARQ
  if [[ -e "$arq" ]]; then
    aviso "sobrou um swap temporário de outra execução ($arq): desligando e apagando antes"
    sudo swapoff "$arq" 2>/dev/null || true
    sudo rm -f "$arq"
  fi
  echo "  criando $arq (${gb} GB; pede sudo)"
  sudo fallocate -l "${gb}G" "$arq" && sudo chmod 600 "$arq" && sudo mkswap "$arq" >/dev/null \
    && sudo swapon -p 100 "$arq" || { sudo rm -f "$arq"; erro "não consegui ligar o swap temporário em $arq"; }
  SWAP_ATIVO=sim
  swapon --show | sed 's/^/    /'
}
swap_desligar() {
  [[ "$SWAP_ATIVO" == sim ]] || return 0
  SWAP_ATIVO=nao
  echo "  desligando o swap temporário (traz de volta o que estiver nele; pode levar um minuto)"
  sudo swapoff "$WHISPER_SWAP_ARQ" || aviso "swapoff falhou: sudo swapoff $WHISPER_SWAP_ARQ && sudo rm -f $WHISPER_SWAP_ARQ"
  sudo rm -f "$WHISPER_SWAP_ARQ"
  echo "  fstrim (cartão SD)"; sudo fstrim -v / || aviso "fstrim não rodou: sudo fstrim -v /"
}
# Na saída (normal, erro ou Ctrl+C): religa os ods-* parados, desliga o swap, apaga o temporário da lib
fim_engines() {
  religar_gpu
  swap_desligar
  [[ -f "$APP.secrets.env" ]] || rm -f "$ODS_SEGREDOS_ARQ"
}

engines() {
  local parar="" forcar=nao compilador=p2 precisao=fp16 swap="" o
  for o in "$@"; do
    case "$o" in
      --swap)      swap=auto ;;
      --swap=*)    swap=${o#--swap=}; [[ "$swap" =~ ^[0-9]+$ && "$swap" -ge 1 ]] || erro "--swap=GB: número inteiro de GB (ex.: --swap=2)" ;;
      --parar-gpu) parar=gpu ;;
      --parar-ods) parar=todos ;;
      --pouca-memoria) compilador=p3 ;;
      --mista)     precisao=mista; compilador=p3 ;;
      --forcar)    forcar=sim ;;
      *) erro "opção desconhecida para engines: $o (use --parar-gpu, --parar-ods, --pouca-memoria, --mista, --swap[=GB] ou --forcar)" ;;
    esac
  done
  # Vai compilar? (pastas faltando, --forcar, ou --mista com alguma engine que não é mista)
  local compila=nao
  if ! engines_presentes || [[ "$forcar" == sim ]]; then compila=sim
  elif [[ "$precisao" == mista ]] && ! engines_mistas; then compila=sim; fi

  etapa "Conferindo a placa para compilar o Whisper"
  checar_gpu
  checar_disco
  if [[ "$compila" == nao ]]; then
    ok "as pastas das engines já existem$([[ $precisao == mista ]] && echo ' (precisão mista)'): só confiro se carregam (sem compilar)"
  elif [[ "$precisao" == mista ]] && engines_presentes; then
    ok "precisão mista: recompilo o que não é misto ($(for e in "${ENGINES[@]}"; do printf '%s=%s ' "${e#whisper-small-}" "$(precisao_engine "$e")"; done)); as atuais ficam até as novas ficarem prontas"
  fi

  etapa "Código e imagem (commit fixado no $APP.env)"
  ./preparar-codigo.sh
  carregar_perfis
  construir 0

  # Disco conferido DEPOIS da imagem (a construção do I5 ocupa ~1–2 GB): é daqui que a compilação parte
  local livre precisa baixados=nao; livre=$(livre_gb)
  # ONNX já baixados (de uma compilação que falhou): o pico é só o da engine nova (WHISPER_PICO_GB)
  [[ -f "$WHISPER_MODELOS_DIR/whisper-small-decoder-logits.onnx" && -f "$WHISPER_MODELOS_DIR/whisper-small-encoder.onnx" ]] && baixados=sim
  if [[ "$baixados" == sim ]]; then precisa=$(( MIN_LIVRE_GB + WHISPER_PICO_GB )); else precisa=$WHISPER_DISCO_MIN_GB; fi
  if [[ "$compila" == sim ]]; then
    if [[ -n "$swap" ]]; then
      local cabe=$(( livre - precisa ))
      (( cabe > WHISPER_SWAP_GB )) && cabe=$WHISPER_SWAP_GB
      [[ "$swap" == auto ]] && swap=$cabe
      (( swap >= 1 && swap <= livre - precisa )) || erro "sem disco para o swap: ${livre} GB livres; a compilação pede ${precisa} GB$([[ $baixados == sim ]] && echo " (${MIN_LIVRE_GB} de margem + ${WHISPER_PICO_GB} de pico; ONNX já baixados)"), e o swap de ${swap} GB viria em cima.
  Libere $(( swap + precisa - livre )) GB (docker system df; imagens sem uso; docker builder prune -af) ou peça menos: --swap=N"
      ok "disco: ${livre} GB livres = ${precisa} GB da compilação + ${swap} GB de swap temporário (máximo agora: $(( livre - precisa )) GB)"
    else
      (( livre >= precisa )) || erro "só ${livre} GB livres; a compilação pede ${precisa} GB
  (os ${MIN_LIVRE_GB} GB de margem do P3 + ONNX, cópias e engines). Veja: docker system df
  Imagens que não estão em uso: docker images (não apague as do SIS-1 nem as de outras builds sem combinar)"
      ok "disco para compilar: ${livre} GB livres (mínimo ${precisa} GB$([[ $baixados == sim ]] && echo '; ONNX já baixados'))"
    fi
    # A partir daqui, a saída (erro, Ctrl+C ou fim) religa o que for parado e desliga o swap
    trap fim_engines EXIT
  elif [[ -n "$swap" ]]; then
    ok "nada a compilar: --swap ignorado"; swap=""
  fi

  # O i5 desta build segura as engines na GPU (~1,2 GB) e as pastas montadas: parado durante a compilação
  # e recriado no fim (com as engines novas, ou com as antigas se a compilação falhar: o P2 só troca a
  # pasta quando a nova fica pronta)
  local i5_estava=nao c5
  c5=$(container_i5)
  if [[ "$compila" == sim && -n "$c5" && "$(docker inspect -f '{{.State.Running}}' "$c5")" == true ]]; then
    etapa "Parando o i5 desta build durante a compilação (recriado no fim)"
    dc stop i5 >/dev/null && i5_estava=sim
  fi

  local c ram alvo=()
  ram=$(livre_ram_mb 2>/dev/null)
  mapfile -t alvo < <(containers_ods "${parar:-gpu}")
  if (( ram < WHISPER_RAM_MIN_MB )) && [[ "$compila" == sim ]]; then
    if [[ -n "$parar" ]]; then
      etapa "Parando $([[ $parar == gpu ]] && echo 'os containers ods-* com GPU' || echo 'todos os containers ods-*') durante a compilação (religados no fim)"
      # Religados mesmo se a compilação falhar ou for interrompida (trap fim_engines, acima)
      for c in "${alvo[@]}"; do
        echo "  parando $(nome_de "$c")"; docker stop "$c" >/dev/null && PARADAS+=("$c")
      done
      echo "  memória antes: ${ram} MB; esperando 10 s para a memória (inclusive a da GPU) ser devolvida"
      sleep 10
      echo "  esvaziando o cache de páginas (pede sudo; se recusar, segue sem)"
      sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null || aviso "drop_caches não aplicado"
      ram=$(livre_ram_mb 2>/dev/null)
      echo "  memória depois: ${ram} MB"
    fi
    if (( ram < WHISPER_RAM_MIN_MB )); then
      mostrar_memoria
      if [[ "$i5_estava" == sim ]]; then dc start i5 >/dev/null || true; fi
      erro "só ${ram} MB de memória disponível; a compilação pede ${WHISPER_RAM_MIN_MB} MB
  (em 05/11/2026 o decoder falhou por memória na placa). Opções:
    ./inf_i5.sh engines --parar-gpu   para só os ods-* com GPU (I1, I7) durante a compilação
    ./inf_i5.sh engines --parar-ods   para todos os ods-* (I's, a8_min) durante a compilação
  Os parados são religados no fim. O kafka da turma e outros grupos nunca são parados."
    fi
  fi
  ok "memória disponível: ${ram} MB"
  if [[ -n "$swap" ]]; then
    etapa "Swap temporário de ${swap} GB só durante a compilação (desligado e apagado no fim)"
    swap_ligar "$swap"
  fi
  # Sempre que for compilar (05/12/2026): a memória da GPU (NvMap) não toma a do cache de arquivos. O
  # decoder misto falhou 3 vezes com ~5,5 GB "disponíveis" e só ~2 GB livres (3,8 GB de cache); o FP16
  # compilou em 02/12 logo depois de um drop_caches (antes ele só rodava com menos de WHISPER_RAM_MIN_MB).
  if [[ "$compila" == sim ]]; then
    etapa "Esvaziando o cache de arquivos antes de compilar (pede sudo)"
    sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null || aviso "drop_caches não aplicado"
    free -m | sed 's/^/    /'
  fi

  mkdir -p resultados
  local log; log="resultados/engines-$(date +%Y%m%d-%H%M%S).log"
  { echo "[P3] $(date '+%F %T') opções: $*"; free -m; swapon --show; } > "$log" 2>&1
  etapa "Compilando/conferindo as engines (o decoder leva vários minutos) → $log"
  echo "  se a sessão cair: rode de novo ./inf_i5.sh engines (pula a engine que já ficou pronta)"
  local cod=0
  echo "  compilador: $([[ $compilador == p3 ]] && echo "P3 de pouca memória (workspace ${WHISPER_WORKSPACE_MB:-256} MB, nível ${WHISPER_NIVEL:-1})" || echo 'p2-build do P2'); precisão $precisao$([[ $precisao == mista ]] && echo " (restrição ${WHISPER_RESTRICAO:-obey})")"
  WHISPER_FORCAR=$forcar WHISPER_COMPILADOR=$compilador WHISPER_PRECISAO=$precisao dc --profile engines run --rm -T whisper-engines < /dev/null 2>&1 | tee -a "$log" || cod=$?
  religar_gpu
  swap_desligar
  if [[ "$i5_estava" == sim ]]; then
    echo "  recriando o i5 (lê as engines da pasta de novo)"
    dc up -d --no-deps --force-recreate i5 >/dev/null || aviso "não consegui recriar o i5: ./inf_i5.sh"
  fi
  echo; df -h / | tail -1
  grep -q '^\[P3\] PRONTO\|já estão prontas' "$log" \
    || erro "as engines não ficaram prontas (código $cod). Veja $log
  Falta de memória aparece como 'CUDA error 2', 'out of memory' ou 'NvMap'."
  ok "engines do Whisper prontas em $ENGINES_DIR (log: $log): $(for e in "${ENGINES[@]}"; do printf '%s=%s ' "${e#whisper-small-}" "$(precisao_engine "$e")"; done)"
  if [[ "$compila" == sim ]]; then
    echo "  confira o texto: $([[ $i5_estava == nao ]] && echo './inf_i5.sh (sobe o i5) e ')./inf_i5.sh testar (T-I5Q)"
  fi
  return 0
}

# ---------------------------------------------------------------- áudio

falar() {   # falar [ARQUIVO]
  local arq=${1:-$I5_AUDIO} c nome
  c=$(container_sim)
  [[ -n "$c" && "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] \
    || erro "o p5-sim desta build não está rodando (./inf_i5.sh subir)"
  nome="$(date +%Y%m%d-%H%M%S)-$(basename "$arq")"
  if [[ -f "$arq" ]]; then
    # Copia com nome oculto e renomeia: o simulador não pega um arquivo pela metade
    docker cp "$arq" "$c:/fila/.$nome" >/dev/null
  else
    docker exec "$c" test -f "/app/data/$arq" \
      || erro "não achei $arq na placa nem em /app/data da imagem (há: $(docker exec "$c" ls /app/data | tr '\n' ' '))"
    docker exec "$c" cp "/app/data/$arq" "/fila/.$nome"
  fi
  docker exec "$c" mv "/fila/.$nome" "/fila/$nome"
  ok "na fila do P5 simulado: $nome (toca no ritmo real; transcrição em ods.i5.transcript)"
  echo "  acompanhe: ./inf_i5.sh log · textos: ./inf_i5.sh textos"
}

textos() {   # textos [N]: últimas transcrições que o I5 escreveu no log
  local n=${1:-20} c; c=$(container_i5)
  [[ -n "$c" ]] || erro "o I5 desta build não está nesta placa (./inf_i5.sh subir)"
  docker logs --tail 5000 "$c" 2>&1 | grep -E '=> "|KWS \(CPU\)' | tail -"$n"
}

# ---------------------------------------------------------------- Kafka

kafka() { docker run --rm -i "$KAFKA_IMG" "$@"; }

offsets_brutos() {
  kafka kafka-get-offsets --bootstrap-server "$KAFKA_BROKER" --topic "$TOPICOS_RE" 2>/dev/null \
    | awk -F: 'NF >= 3' | sort
}
somar() { awk -F: '{ s[$1] += $NF } END { for (t in s) print t, s[t] }' "$1" | sort; }

contar() {
  checar_kafka
  local tmp; tmp=$(mktemp); offsets_brutos > "$tmp"
  printf '%-30s %s\n' TÓPICO MENSAGENS
  somar "$tmp" | awk '{ printf "%-30s %s\n", $1, $2 }'
  rm -f "$tmp"
}

# ---------------------------------------------------------------- teste

declare -a RES=()
registrar() { RES+=("$1|$2|$3|$4"); }

delta() {   # delta <tópico>
  local a d
  a=$(somar "$ANTES" | awk -v t="$1" '$1 == t { print $2 }')
  d=$(somar "$DEPOIS" | awk -v t="$1" '$1 == t { print $2 }')
  echo $(( ${d:-0} - ${a:-0} ))
}

ler_novas() {   # ler_novas <tópico> <arquivo>
  local topico=$1 arq=$2 part ini fim n
  : > "$arq"
  while IFS=: read -r _ part ini; do
    fim=$(awk -F: -v t="$topico" -v p="$part" '$1 == t && $2 == p { print $3 }' "$DEPOIS")
    n=$(( ${fim:-0} - ini ))
    (( n > 0 )) || continue
    (( n > MAX_CONTRATO )) && n=$MAX_CONTRATO
    kafka kafka-console-consumer --bootstrap-server "$KAFKA_BROKER" --topic "$topico" \
      --partition "$part" --offset "$ini" --max-messages "$n" --timeout-ms 20000 >> "$arq" 2>/dev/null || true
  done < <(awk -F: -v t="$topico" '$1 == t' "$ANTES")
}

contrato_i5() {   # contrato_i5 <arquivo>: saída do validar_i5.py na imagem do I5
  local saida
  saida=$(docker run --rm --network none --entrypoint python3 \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$(readlink -f "$1"):/p3/msgs.jsonl:ro" \
    "ods-i5-gpu:$I5_REF" -u /p3/contrato/validar_i5.py /p3/msgs.jsonl "$I5_ORIGEM" "${I5_TESTE_PALAVRAS:-}" 2>&1) || true
  grep -E '^(CONTRATO|VERSOES|ORIGEM|TEXTOS|QUALIDADE) ' <<<"$saida" \
    || echo "CONTRATO 0 0 a validação não rodou na imagem do I5: $(tail -1 <<<"$saida" | cut -c1-160)"
}

testar() {
  etapa "Conferindo"
  aceite_conferir i5 p5-sim
  checar_kafka_local
  local c5 cs; c5=$(container_i5); cs=$(container_sim)
  esperar_i5 "$I5_TESTE_PRONTO_S" || erro "o I5 não abriu a memória compartilhada em ${I5_TESTE_PRONTO_S}s (./inf_i5.sh log)"
  ok "I5 escutando o P5 simulado"
  local ts; ts=$(date +%Y%m%d-%H%M%S)
  local rel="resultados/aceite-inf_i5-$ts.txt" pasta="resultados/aceite-inf_i5-$ts"
  mkdir -p "$pasta"
  ANTES="$pasta/offsets-antes.txt"; DEPOIS="$pasta/offsets-depois.txt"
  local ram_antes r5_antes rs_antes t0
  ram_antes=$(livre_ram_mb)
  r5_antes=$(docker inspect -f '{{.RestartCount}}' "$c5")
  rs_antes=$(docker inspect -f '{{.RestartCount}}' "$cs")
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  offsets_brutos > "$ANTES"
  [[ -s "$ANTES" ]] || erro "não consegui contar as mensagens em $KAFKA_BROKER"

  etapa "Tocando $I5_TESTE_AUDIO no P5 simulado"
  falar "$I5_TESTE_AUDIO"

  etapa "Esperando transcrições (até ${I5_TESTE_ESPERA_S}s)"
  local limite=$((SECONDS + I5_TESTE_ESPERA_S)) n=0 tocou=0
  while (( SECONDS < limite )); do
    offsets_brutos > "$DEPOIS"
    n=$(delta ods.i5.transcript)
    docker logs --since "$t0" "$cs" 2>&1 | grep '^\[P5-sim\] fim de ' >/dev/null && tocou=1
    # Depois do fim do áudio, mais um pouco para o VAD fechar o último lote e o Whisper responder
    if (( tocou && n > 0 )); then sleep 15; offsets_brutos > "$DEPOIS"; n=$(delta ods.i5.transcript); break; fi
    sleep 10
  done
  local ram_depois r5_depois rs_depois estado5 estados oom
  ram_depois=$(livre_ram_mb)
  r5_depois=$(docker inspect -f '{{.RestartCount}}' "$c5")
  rs_depois=$(docker inspect -f '{{.RestartCount}}' "$cs")
  estado5=$(docker inspect -f '{{.State.Status}}' "$c5")
  estados=$(docker inspect -f '{{.State.Status}}' "$cs")
  docker logs "$c5" > "$pasta/i5.log" 2>&1 || true
  docker logs --since "$t0" "$cs" > "$pasta/p5-sim.log" 2>&1 || true
  # Só o que aconteceu durante o teste (a partida do I5 pode ter tido erros de memória antes de carregar)
  oom=$(docker logs --since "$t0" "$c5" 2>&1 | grep -ciE 'OUT_OF_MEMORY|NvMap.*error|out of memory|CUDA error 2' || true)

  etapa "Lendo as transcrições novas e conferindo o contrato"
  ler_novas ods.i5.transcript "$pasta/i5.transcript.jsonl"
  local c v t e versoes com_origem com_texto texto
  c=$(contrato_i5 "$pasta/i5.transcript.jsonl")
  read -r _ v t e <<<"$(grep '^CONTRATO' <<<"$c")"
  versoes=$(sed -n 's/^VERSOES //p' <<<"$c")
  read -r _ com_origem _ <<<"$(grep '^ORIGEM' <<<"$c" || echo "ORIGEM 0 0")"
  read -r _ com_texto _ texto <<<"$(grep '^TEXTOS' <<<"$c" || echo "TEXTOS 0 0")"
  local q_ok q_pedidas q_faltam q_trio q_seq
  read -r _ q_ok q_pedidas q_faltam q_trio q_seq <<<"$(grep '^QUALIDADE' <<<"$c" || echo "QUALIDADE 0 0 - 0 0")"
  local lotes kws_ok kws_desc
  lotes=$(docker logs --since "$t0" "$c5" 2>&1 | grep -c '=> "' || true)
  kws_ok=$(docker logs --since "$t0" "$c5" 2>&1 | grep -c 'APROVADO' || true)
  kws_desc=$(docker logs --since "$t0" "$c5" 2>&1 | grep -c 'DESCARTADO' || true)

  # --- avaliação
  if [[ "$estado5" == running && "$estados" == running ]] && (( r5_depois == r5_antes && rs_depois == rs_antes && oom == 0 )); then
    registrar T-I5C PASSOU "I5 e P5 simulado contínuos, sem reinício" "running; RestartCount i5 $r5_antes, p5-sim $rs_antes"
  else
    registrar T-I5C FALHOU "I5 e P5 simulado contínuos, sem reinício" "i5 $estado5 ($r5_antes → $r5_depois), p5-sim $estados ($rs_antes → $rs_depois); memória: $oom"
  fi
  local fonte; fonte=$(fonte_i5 "$c5")
  if [[ "$fonte" == *"/dev/shm/jetson_audio_ring_shm"* && "$fonte" == *"modo=ring"* ]]; then
    registrar T-P5F PASSOU "I5 lê o anel do P5 (o mesmo do P5 real)" "$(cut -c1-90 <<<"$fonte")"
  else
    registrar T-P5F FALHOU "I5 lê o anel do P5 (o mesmo do P5 real)" "esperado /dev/shm/jetson_audio_ring_shm modo=ring; log: ${fonte:-nenhuma linha 'Escutando Shared Memory'}"
  fi
  if (( tocou )); then registrar T-P5S PASSOU "P5 simulado tocou o áudio" "$(grep -m1 '^\[P5-sim\] fim de ' "$pasta/p5-sim.log" | cut -c1-90)"
  else registrar T-P5S FALHOU "P5 simulado tocou o áudio" "sem 'fim de' no log do p5-sim em ${I5_TESTE_ESPERA_S}s"; fi
  if (( lotes > 0 )); then registrar T-I5V PASSOU "VAD separou fala e o Whisper respondeu" "$lotes lote(s) transcrito(s) no log$( [[ "$I5_MODO" == wake-word ]] && echo "; KWS: $kws_ok aprovado(s), $kws_desc descartado(s)")"
  elif [[ "$I5_MODO" == wake-word ]] && (( kws_desc > 0 )); then registrar T-I5V AVISO "VAD separou fala e o Whisper respondeu" "$kws_desc lote(s) descartado(s) pelo KWS: o áudio começa com \"lexie\"?"
  else registrar T-I5V FALHOU "VAD separou fala e o Whisper respondeu" "nenhum lote transcrito no log (./inf_i5.sh log)"; fi
  if (( n > 0 && ${com_texto:-0} > 0 )); then registrar T-I5 PASSOU "transcrições em ods.i5.transcript" "$n novas; 1ª: \"$texto\""
  elif (( n > 0 )); then registrar T-I5 FALHOU "transcrições em ods.i5.transcript" "$n novas, todas sem texto"
  elif [[ "$I5_MODO" == wake-word ]] && (( kws_desc > 0 )); then registrar T-I5 AVISO "transcrições em ods.i5.transcript" "nenhuma; modo wake-word e lotes descartados pelo KWS"
  else registrar T-I5 FALHOU "transcrições em ods.i5.transcript" "nenhuma em ${I5_TESTE_ESPERA_S}s"; fi
  # T-I5Q: qualidade do texto (05/12/2026). A FP16 pura repetia; o I5 266c658 corta a repetição no fim,
  # então a falta das palavras esperadas do áudio do teste (I5_TESTE_PALAVRAS) é o sinal principal.
  local q_min=${I5_TESTE_PALAVRAS_MIN:-3} q_det
  q_det="palavras $q_ok/$q_pedidas (mín. $q_min; faltam: $q_faltam); trio repetido ${q_trio}x; mesma palavra ${q_seq}x seguidas"
  if (( ${com_texto:-0} == 0 )); then registrar T-I5Q AVISO "texto sem repetição e com as palavras esperadas" "sem texto para conferir"
  elif (( q_trio >= 4 || q_seq >= 5 )); then registrar T-I5Q FALHOU "texto sem repetição e com as palavras esperadas" "repetição: $q_det"
  elif (( q_pedidas == 0 )); then registrar T-I5Q AVISO "texto sem repetição e com as palavras esperadas" "sem repetição; I5_TESTE_PALAVRAS vazio (não confere o conteúdo)"
  elif (( q_ok >= q_min )); then registrar T-I5Q PASSOU "texto sem repetição e com as palavras esperadas" "$q_det"
  else registrar T-I5Q FALHOU "texto sem repetição e com as palavras esperadas" "$q_det"; fi
  if [[ -n "$versoes" && "$versoes" != - && "$versoes" != *,* && "$versoes" == *-fp16 ]]; then
    registrar T-I5G PASSOU "Whisper na GPU (TensorRT)" "artifact_version $versoes"
  elif [[ -z "$versoes" || "$versoes" == - ]]; then registrar T-I5G FALHOU "Whisper na GPU (TensorRT)" "sem mensagens para conferir o artifact_version"
  else registrar T-I5G FALHOU "Whisper na GPU (TensorRT)" "artifact_version '$versoes' (esperado …-fp16; -fp32 = ONNX Runtime na CPU)"; fi
  if (( ${t:-0} == 0 )); then registrar T-I5O AVISO "source_id = I5_ORIGEM ($I5_ORIGEM)" "sem mensagens para conferir"
  elif (( com_origem == t )); then registrar T-I5O PASSOU "source_id = I5_ORIGEM ($I5_ORIGEM)" "$com_origem de $t"
  else registrar T-I5O FALHOU "source_id = I5_ORIGEM ($I5_ORIGEM)" "$com_origem de $t"; fi
  if (( ${t:-0} == 0 )); then registrar T-C1 FALHOU "contrato ods.i5.transcript (validador do I5)" "nenhuma mensagem para conferir ($e)"
  elif (( v == t )); then registrar T-C1 PASSOU "contrato ods.i5.transcript (validador do I5)" "$v de $t válidas"
  else registrar T-C1 FALHOU "contrato ods.i5.transcript (validador do I5)" "$v de $t válidas; 1º erro: $e"; fi

  # --- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build inf_i5 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · I5 ${I5_REF:0:7}, modo $I5_MODO, origem $I5_ORIGEM · áudio $I5_TESTE_AUDIO · desde $t0"
    echo "Engines: $(for e in "${ENGINES[@]}"; do printf '%s=%s ' "${e#whisper-small-}" "$(precisao_engine "$e")"; done)"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-44s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Texto publicado (todas as mensagens novas, até 400 caracteres):"
    python3 -c 'import json, sys
t = []
for l in open(sys.argv[1], encoding="utf-8"):
    try: t.append(str((json.loads(l).get("payload") or {}).get("transcribed_text", "")).strip())
    except ValueError: pass
print("  " + (" ".join(x for x in t if x)[:400] or "(nenhum)"))' "$pasta/i5.transcript.jsonl" 2>/dev/null \
      || echo "  (veja $pasta/i5.transcript.jsonl)"
    echo
    echo "Transcrições no log do I5 desde o início do teste:"
    docker logs --since "$t0" "$c5" 2>&1 | grep -E '=> "|KWS \(CPU\)|Traceback|Error' | tail -12 | sed 's/^/  /'
    echo
    echo "Mensagens em ods.i5.transcript, todas as origens: $(somar "$ANTES" | awk '{print $2}') → $(somar "$DEPOIS" | awk '{print $2}')"
    echo
    echo "Resumo: PASSOU $pa, FALHOU $f, AVISO $a"
  } | tee "$rel"
  echo
  echo "Relatório: $ODS_DIR_APP/$rel (mensagens e logs em $pasta/)"
  (( f == 0 ))
}

# ---------------------------------------------------------------- estado

status() {
  dc ps -a --format 'table {{.Service}}\t{{.State}}\t{{.Status}}'
  echo
  local c5 cs e; c5=$(container_i5); cs=$(container_sim)
  [[ -n "$c5" ]] && echo "I5: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c5") · modo $I5_MODO · origem $I5_ORIGEM"
  [[ -n "$cs" ]] && echo "P5 simulado: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$cs") · $(docker logs --tail 200 "$cs" 2>&1 | grep -E '^\[P5-sim\] (tocando|fim)' | tail -1 || echo 'nada tocado ainda')"
  echo "Segmento do P5 ($SEG_P5): $(segmento_p5)"
  [[ -n "$c5" ]] && echo "I5 lendo: $(fonte_i5 "$c5" || true)"
  if [[ -n "$c5" ]]; then
    echo "Últimas transcrições:"
    docker logs --tail 5000 "$c5" 2>&1 | grep -E '=> "' | tail -5 | sed 's/^/  /' || echo "  nenhuma"
    docker stats --no-stream --format '  {{.Name}}: {{.MemUsage}} · CPU {{.CPUPerc}}' "$c5" 2>/dev/null
  fi
  for e in "${ENGINES[@]}"; do
    if [[ -d "$ENGINES_DIR/$e" ]]; then echo "Engine $e: $(du -sh "$ENGINES_DIR/$e" 2>/dev/null | cut -f1 || echo '?'), precisão $(precisao_engine "$e")"
    else echo "Engine $e: AUSENTE (./inf_i5.sh engines)"; fi
  done
  echo "Memória disponível: $(livre_ram_mb 2>/dev/null) MB"
  echo
  df -h /
  echo
  docker ps -a --filter name="^${KAFKA_LOCAL_CONTAINER:-kafka}\$" --format 'Kafka da turma na placa: {{.Status}}'
  echo "Kafka da build: $KAFKA_BROKER ($([[ -f inf_i5.local.env ]] && echo 'do inf_i5.local.env' || echo 'do inf_i5.env'))"
  local rel
  # shellcheck disable=SC2012
  rel=$(ls -t resultados/aceite-inf_i5-*.txt 2>/dev/null | head -1 || true)
  [[ -n "$rel" ]] && { echo; echo "Último teste ($rel):"; grep '^Resumo' "$rel"; }
  return 0
}

case "${1:-subir}" in
  engines) shift; engines "$@" ;;
  falar)   shift; falar "$@" ;;
  textos)  shift; textos "$@" ;;
  contar)  contar ;;
  log)     shift; dc logs -f --tail 50 "${1:-i5}" ;;
  p5-sim)  shift; p5_sim "$@" ;;
  *)       ods_principal "$@" ;;
esac
