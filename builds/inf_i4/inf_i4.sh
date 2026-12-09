#!/usr/bin/env bash
# inf_i4.sh — build "inf_i4": I4 (Libras ao vivo) lendo um vídeo pelo P4 simulado, Kafka da placa, base da builds/a6 (P3 / SIS-1).
#
#   ./inf_i4.sh              o mesmo que ./inf_i4.sh subir
#   ./inf_i4.sh subir        confere a placa e o vídeo, baixa o código, constrói o que falta (a base
#                                  ods-i4-base, com o pyarrow fixado, só na 1ª vez; depois só o código do
#                                  commit, em segundos) e sobe o p4-sim e o i4 (I4_MODO calibrado|geral)
#   ./inf_i4.sh subir --reconstruir   reconstrói a base e a imagem do commit
#   ./inf_i4.sh p4 iniciar [VIDEO]   com I4_FONTE=p4: liga o P4 REAL da SIS-2 (p4_demo.sh kafka, sudo -u
#                                  P4_USUARIO) com o vídeo EM LAÇO, numa sessão só, e reinicia o i4 para
#                                  ele ler o socket novo (o I4 não reconecta sozinho)
#   ./inf_i4.sh p4 parar | status    para o P4 real desta build / mostra P4, socket e fonte do i4
#   ./inf_i4.sh tocar [VIDEO]   toca um vídeo no P4 simulado, no ritmo dele (padrão: I4_VIDEO). VIDEO é um
#                                  nome da pasta I4_VIDEO_DIR (só leitura) ou um caminho na placa (copiado)
#   ./inf_i4.sh repos        suíte tests/ da INV-2 (pytest) dentro da imagem, com as versões de numpy,
#                                  pyarrow e mediapipe → resultados/repos-inf_i4-*.txt (prova a fixação)
#   ./inf_i4.sh testar       toca I4_TESTE_VIDEO e confere: containers sem reinício, vídeo tocado, sinais
#                                  fechados no log, ods.i4.sign da sessão do teste e contrato (validador
#                                  da própria INV-2) → resultados/aceite-inf_i4-*.txt. Com I4_FONTE=p4:
#                                  liga o P4 real por I4_TESTE_P4_S s e confere sessão, sinais e contrato
#   ./inf_i4.sh sinais [N]   os últimos N sinais fechados no log do I4 (padrão 20)
#   ./inf_i4.sh contar       mensagens em ods.i4.sign, facial_marker e keypoints
#   ./inf_i4.sh log [i4|p4-sim]   acompanha o log (Ctrl+C para sair)
#   ./inf_i4.sh status       containers, versões, memória, disco e Kafka
#   ./inf_i4.sh parar        derruba a build (volumes mantidos)
#
# Kafka: só o da PLACA (KAFKA_BROKER do .env, o mesmo da builds/a6; nunca o da nuvem). O container "kafka" da
# placa tem de continuar rodando: a build confere e avisa, e nunca o para. A pasta de vídeos da SIS-2 é
# montada só para leitura. Rodar do /opt/ods/p3-main, só com ./inf_i4.sh (sem ./ods.sh trocar).
# Depois da primeira construção (imagem grande), rode "sudo fstrim -v /" (lição do CLAUDE.md §6).
# Para remover: ./limpar.sh (veja ./limpar.sh --help). Guia: validacao/inf_i4/GUIA-BUILD-INF-I4.md
# Variáveis opcionais: MIN_LIVRE_GB (padrão 4), ESPERA_S (padrão 300)
APP=inf_i4
SEGREDOS=()
# Base (apt + torch + pip, uma vez) e o código do commit sobre ela (08/12/2026)
ETAPAS=("i4-base" "i4")
ONESHOT=(kafka-topicos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

# ---------------------------------------------------------------- Kafka: só o da PLACA (09/12/2026)
# A cadeia do A6 roda inteira no Kafka da turma NA PLACA (decisão do usuário): nunca o da nuvem, nem por
# inf_i4.local.env. Recusa qualquer comando com outro broker (o host tem de ser o JETSON_IP).
[[ "${KAFKA_BROKER%%:*}" == "${JETSON_IP:?defina JETSON_IP no inf_i4.env}" ]] \
  || erro "KAFKA_BROKER=$KAFKA_BROKER não é o Kafka da placa ($JETSON_IP:9093). A cadeia do A6 usa só o da placa:
  confira o inf_i4.env e o inf_i4.local.env (tire o KAFKA_BROKER de lá)."

TOPICOS_RE='^ods\.(i4\.(sign|facial_marker|keypoints)|session\.started|p4\.frame)$'
MAX_CONTRATO=${MAX_CONTRATO:-200}
IMG="ods-i4-p3:$I4_REF"

# ---------------------------------------------------------------- fonte dos quadros (sim | p4)
# Valores que o compose interpola no i4 (o ambiente do shell vence o --env-file): ver o cabeçalho do compose.
case "${I4_FONTE:-sim}" in
  sim) export I4_FONTE=sim I4_IPC=service:p4-sim I4_SOCKET=/run/ods/p4_file_shm I4_ESPERA_SOCKET_S=120 ;;
  p4)  export I4_FONTE=p4 I4_IPC=host I4_SOCKET=/p4host/p4_file_shm I4_ESPERA_SOCKET_S=0 ;;
  *)   erro "I4_FONTE deve ser sim ou p4 (está '$I4_FONTE'; veja o inf_i4.env e o inf_i4.local.env)" ;;
esac
eh_p4() { [[ "$I4_FONTE" == p4 ]]; }

# ---------------------------------------------------------------- modo do I4 (calibrado | geral), 08/12/2026
case "${I4_MODO:-calibrado}" in
  calibrado|geral) I4_MODO=${I4_MODO:-calibrado} ;;
  *) erro "I4_MODO deve ser calibrado ou geral (está '$I4_MODO'; veja o inf_i4.env e o inf_i4.local.env)" ;;
esac
eh_calibrado() { [[ "$I4_MODO" == calibrado ]]; }
modo_desc() {
  if eh_calibrado; then echo "modo calibrado (DTW), usuários $I4_USUARIOS, expressões ${I4_CAL_EXPR:-modelo}"
  else echo "modo geral, modelo $I4_MODELO, expressões $I4_EXPR_REGRAS, confiança mínima $I4_MIN_CONFIANCA"; fi
}
# Linhas do log do I4 nos dois modos. Geral (ao_vivo): "[FIM sinal …", "[SESSÃO] Nova sessão P4". Calibrado
# (ao_vivo_calibrado_shm): ">> sinal de N quadros (… ms) -> …", depois "   RECONHECIDO: X" (vai ao Kafka) ou
# "   NAO RECONHECIDO" (não vai), e "[SESSAO] Nova sessao P4" (sem acento).
FIM_RE='^\[FIM sinal|^>> sinal de'
SESSAO_RE='^\[SESS(ÃO|AO)\] Nova sess(ão|ao) P4'
SINAIS_RE='^\[FIM sinal|expressão:|^\[SESS(ÃO|AO)\]|^>> sinal de|^ +(NAO )?RECONHECIDO'

# O container do serviço que está RODANDO; se nenhum roda, o mais novo. Pode haver mais de um container
# do mesmo serviço (um parado ficou para trás): "docker ps -aq | head -1" pegava às vezes o parado (03/12/2026).
container_de() {   # container_de <projeto> <serviço>
  local f=(--filter label=com.docker.compose.project="$1" --filter label=com.docker.compose.service="$2")
  # awk lê tudo: com "head -1" o 2º docker ps morria com SIGPIPE e, com pipefail, o script saía calado
  { docker ps -q "${f[@]}"; docker ps -aq "${f[@]}"; } | awk 'NR == 1'
}
container_i4()  { container_de "$PROJETO" i4; }
container_sim() { container_de "$PROJETO" p4-sim; }

# ---------------------------------------------------------------- conferências

checar_kafka_local() {
  local c=${KAFKA_LOCAL_CONTAINER:-kafka} estado
  estado=$(docker ps -a --filter name="^${c}\$" --format '{{.Status}}' || true)
  if [[ -z "$estado" ]]; then aviso "o container '$c' (Kafka da turma na placa) não existe nesta placa"
  elif [[ "$estado" == Up* ]]; then ok "Kafka da turma na placa ('$c') rodando: $estado"
  else aviso "o Kafka da turma na placa ('$c') está PARADO ($estado). Ele tem de ficar de pé.
  Avise o grupo dono; para religar: docker start $c"; fi
}

# A pasta é da SIS-2 (o usuário ods pode não conseguir listar): lista pelo Docker, só leitura, na imagem
# do Kafka que já está na placa, sem criar a pasta se ela faltar
listar_videos() {
  docker run --rm --network none --mount "type=bind,source=$I4_VIDEO_DIR,target=/v,readonly" \
    --entrypoint ls "$KAFKA_IMG" -1 /v 2>/dev/null
}

checar_video() {
  local lista
  lista=$(listar_videos) || true
  [[ -n "$lista" ]] || erro "pasta $I4_VIDEO_DIR vazia, ausente ou ilegível (a build não a cria)"
  grep -qx "$I4_VIDEO" <<<"$lista" \
    || erro "falta $I4_VIDEO em $I4_VIDEO_DIR (há: $(tr '\n' ' ' <<<"$lista"))"
  ok "vídeo do I4: $I4_VIDEO_DIR/$I4_VIDEO (só leitura)"
}

livre_ram_mb() {
  local mb; mb=$(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo)
  echo "$mb"
  (( mb >= 1500 )) || aviso "só ${mb} MB de memória disponível: o I4 (torch + MediaPipe em CPU) pode ficar lento" >&2
}

checar_entradas() {
  checar_kafka_local
  checar_video
  # Só avisa: o clone pode estar noutro commit (o preparar-codigo.sh roda depois desta conferência)
  eh_calibrado || [[ -f "$SRC_DIR/i4/models/$I4_MODELO" || ! -d "$SRC_DIR/i4" ]] \
    || aviso "o clone do I4 ainda não tem models/$I4_MODELO (o preparar-codigo.sh vai pô-lo no ${I4_REF:0:7})"
  livre_ram_mb >/dev/null
  return 0
}

# A base ods-i4-base copia o requirements e o dockerfile.python da INV-2 de um commit: avisa se o I4_REF os
# mudou (a base ficaria velha). Roda depois do preparar-codigo.sh (o clone já tem o commit).
antes_de_construir() {
  local arq var blob esperado mudou=0
  for arq in requirements-i4.txt:I4_REQS_BLOB dockerfile.python:I4_DOCKERFILE_BLOB; do
    var=${arq#*:}; arq=${arq%%:*}; esperado=${!var:-}
    blob=$(git --no-optional-locks -C "$SRC_DIR/i4" rev-parse "$I4_REF:$arq" 2>/dev/null) || continue
    [[ "$blob" == "$esperado" ]] || { mudou=1; aviso "o $arq da INV-2 mudou no ${I4_REF:0:7} (blob ${blob:0:7}; a base ods-i4-base:$I4_BASE_VERSAO copia ${esperado:0:7})"; }
  done
  if (( mudou )); then
    aviso "copie a mudança no i4-base do docker-compose.yml, suba I4_BASE_VERSAO e acerte os blobs no inf_i4.env"
  elif docker image inspect "ods-i4-base:$I4_BASE_VERSAO" >/dev/null 2>&1; then
    ok "base ods-i4-base:$I4_BASE_VERSAO pronta (requirements e Dockerfile da INV-2 iguais): só o código do ${I4_REF:0:7} é construído"
  else
    aviso "falta a base ods-i4-base:$I4_BASE_VERSAO: construída agora, uma vez (torch + requirements; demora)"
  fi
  return 0
}

# O I4 está pronto quando já leu o socket e carregou o MediaPipe: "Aguardando frames" aparece antes da
# carga; espera também alguns segundos de folga
esperar_i4() {   # esperar_i4 <segundos> [desde]: "desde" (hora UTC) ignora o log de antes de um reinício
  local c limite=$((SECONDS + $1))
  c=$(container_i4)
  [[ -n "$c" ]] || return 1
  until docker logs ${2:+--since "$2"} "$c" 2>&1 | grep 'Aguardando frames' >/dev/null; do
    [[ "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] || return 1
    (( SECONDS < limite )) || return 1
    sleep 5
  done
  sleep 20
}

pos_subida() {
  etapa "I4 ao vivo"
  echo "  $(modo_desc)"
  if eh_p4; then
    echo "  fonte: P4 REAL da SIS-2 (I4_FONTE=p4), socket $I4_P4_DIR/p4_file_shm da placa"
    echo "  → ods.i4.sign / ods.i4.facial_marker em $KAFKA_BROKER"
    if p4_pid >/dev/null && esperar_i4 "$I4_TESTE_PRONTO_S"; then ok "I4 lendo o P4 real ($(p4_resumo))"
    elif p4_pid >/dev/null; then aviso "o P4 real está rodando, mas o I4 ainda não lê o socket: ./inf_i4.sh log"
    else aviso "o I4 espera o socket do P4 real: ./inf_i4.sh p4 iniciar [VIDEO] (toca em laço até ./inf_i4.sh p4 parar)"; fi
    echo "  teste: ./inf_i4.sh testar (liga o P4 real por I4_TESTE_P4_S s) · suíte: ./inf_i4.sh repos"
    echo "  depois da 1ª construção: sudo fstrim -v /"
    return 0
  fi
  echo "  P4 simulado: $([[ "$I4_LACO" == sim ]] && echo "$I4_VIDEO em laço" || echo "parado até ./inf_i4.sh tocar")"
  echo "  → ods.i4.sign / ods.i4.facial_marker em $KAFKA_BROKER"
  if esperar_i4 "$I4_TESTE_PRONTO_S"; then ok "I4 lendo o P4 simulado"
  else aviso "o I4 ainda não está lendo o socket: ./inf_i4.sh log"; fi
  echo "  toque: ./inf_i4.sh tocar · sinais: ./inf_i4.sh sinais · teste: ./inf_i4.sh testar · suíte: ./inf_i4.sh repos"
  echo "  depois da 1ª construção: sudo fstrim -v /"
  return 0
}

# ---------------------------------------------------------------- vídeo

tocar() {   # tocar [VIDEO]: imprime o caminho tocado
  local v=${1:-$I4_VIDEO} c nome destino
  eh_p4 && erro "com I4_FONTE=p4 o I4 lê o P4 real, que toca em laço: ./inf_i4.sh p4 iniciar [VIDEO] (e p4 parar)"
  c=$(container_sim)
  [[ -n "$c" && "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] \
    || erro "o p4-sim desta build não está rodando (./inf_i4.sh subir)"
  nome="$(date +%Y%m%d-%H%M%S)-$$"
  if [[ -f "$v" ]]; then
    # Arquivo da placa fora da pasta da SIS-2: copia para a fila (nome oculto, depois renomeia)
    destino="/fila/$nome-$(basename "$v")"
    docker cp "$v" "$c:/fila/.copia" >/dev/null && docker exec "$c" mv /fila/.copia "$destino"
  else
    docker exec "$c" test -f "/videos/$v" \
      || erro "não achei $v em $I4_VIDEO_DIR nem na placa (há: $(listar_videos | tr '\n' ' '))"
    destino="/videos/$v"
  fi
  docker exec "$c" sh -c "printf '%s\n' '$destino' > /fila/.$nome && mv /fila/.$nome /fila/$nome.pedido"
  ok "pedido ao P4 simulado: $destino (toca no ritmo do vídeo; sinais em ods.i4.sign)" >&2
  echo "$destino"
}

# ---------------------------------------------------------------- P4 real (I4_FONTE=p4)
#
# O P4 roda nativo na placa (pasta, venv e usuário da SIS-2), com sudo -u $P4_USUARIO, como no
# ./inf_a4.sh p4. Modo "kafka" do p4_demo.sh da SIS-2: o vídeo toca EM LAÇO numa sessão só (o P4 volta ao
# início sem trocar de sessão), com o socket fixo /tmp/p4_file_shm e um ods.session.started no início.
# Diferenças para o simulado: sem pausa nem quadros pretos entre as voltas, e o I4 não reconecta se o P4
# cair (por isso o "p4 iniciar" reinicia o i4 depois que o socket aparece).
#
# NADA do P4 nem das pastas do sys2 é alterado (regra do usuário, 26/11/2026): só leitura como sys2
# (test, git log, git --no-optional-locks status) e os scripts do próprio P4 com PYTHONDONTWRITEBYTECODE=1.
# O que o P4 grava fica no /tmp da placa (o socket e a trava). Socket velho de OUTRA execução não é
# apagado (só avisa); o desta build, se sobrar depois de parar, sai como no ./inf_a4.sh p4.
# O log fica em estado/p4-real.log (fora do Git); a 1ª linha dá o PID ("P3_PID n").
P4_SOCKET_HOST="${I4_P4_DIR:-/tmp}/p4_file_shm"
P4_LOCK=/tmp/p4_demo_file.lock
P4_LOG="$ODS_DIR_APP/estado/p4-real.log"

como_p4() { sudo -u "${P4_USUARIO:?defina P4_USUARIO}" "$@"; }

# Processo vivo? (é do sys2: "kill -0" daria EPERM e pareceria morto)
vivo() { [[ -r "/proc/$1/stat" ]] && [[ "$(awk '{ print $3 }' "/proc/$1/stat" 2>/dev/null)" != Z ]]; }

# PID do P4 real que ESTA build subiu, se ainda roda (confere que é o P4: python -m src.main)
p4_pid() {
  local p
  p=$(sed -n 's/^P3_PID \([0-9][0-9]*\)$/\1/p' "$P4_LOG" 2>/dev/null | tail -1)
  [[ -n "$p" ]] && vivo "$p" && tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep 'src\.main' >/dev/null && echo "$p"
}

# session_id do ods.session.started que o P4 imprime no log (uma linha JSON por sessão)
p4_sessao() {
  python3 -c 'import json, sys
s = ""
for l in sys.stdin:
    l = l.strip()
    if l.startswith("{") and "ods.session.started" in l:
        try: s = json.loads(l)["session_id"]
        except (ValueError, KeyError): pass
print(s)' < "$P4_LOG" 2>/dev/null
}

p4_resumo() {
  local p; p=$(p4_pid) || { echo "parado"; return 0; }
  echo "PID $p, $(sed -n 's/^P3_VIDEO //p' "$P4_LOG" | tail -1), sessão $(p4_sessao)"
}

i4_ve_p4_real() {
  local c; c=$(container_i4)
  [[ -n "$c" ]] && [[ "$(docker inspect -f '{{.HostConfig.IpcMode}}' "$c")" == host ]]
}

p4_iniciar() {   # p4_iniciar [VIDEO]: nome em I4_VIDEO_DIR ou caminho na placa (lido como P4_USUARIO)
  eh_p4 || erro "I4_FONTE=$I4_FONTE: o I4 lê o P4 simulado. Para o P4 real: I4_FONTE=p4 no inf_i4.local.env e ./inf_i4.sh subir"
  local v=${1:-$I4_VIDEO} video p c4 t0 limite
  if [[ "$v" == /* ]]; then video=$v; else video="$I4_VIDEO_DIR/$v"; fi
  p=$(p4_pid) && erro "o P4 real desta build já está rodando ($(p4_resumo)): ./inf_i4.sh p4 parar antes"
  c4=$(container_i4)
  [[ -n "$c4" ]] || erro "o i4 desta build não existe: ./inf_i4.sh subir"
  i4_ve_p4_real || erro "o i4 ainda está com a fonte do simulado (IPC $(docker inspect -f '{{.HostConfig.IpcMode}}' "$c4")): ./inf_i4.sh subir recria o i4"

  echo "  o P4 roda como '$P4_USUARIO' (sudo -u): pode pedir a sua senha"
  sudo -v || erro "preciso do sudo para rodar o P4 como $P4_USUARIO"
  como_p4 test -x "$P4_DIR/venv/bin/python" -a -x "$P4_DIR/scripts/p4_demo.sh" \
    || erro "não achei o P4 pronto em $P4_DIR (venv/bin/python e scripts/p4_demo.sh), lido como $P4_USUARIO"
  como_p4 test -f "$video" || erro "o $P4_USUARIO não acha o vídeo $video"
  local versao_p4 mudancas_p4
  versao_p4=$(como_p4 git -C "$P4_DIR" log -1 --format='%h %cs %s' 2>/dev/null || echo '?')
  mudancas_p4=$(como_p4 git --no-optional-locks -C "$P4_DIR" status --short 2>/dev/null | wc -l)
  ok "P4 em $P4_DIR: $versao_p4 ($mudancas_p4 arquivo(s) com mudança local)"
  como_p4 flock -n "$P4_LOCK" true \
    || erro "já há um P4 de arquivo rodando nesta placa (trava $P4_LOCK ocupada): da SIS-2 ou do ./inf_a4.sh p4? Combine antes."
  [[ ! -e "$P4_SOCKET_HOST" ]] || erro "existe $P4_SOCKET_HOST sem P4 rodando (sobra de outra execução; o P4 recusa subir com ele).
  Não é desta build: peça à SIS-2 para conferir e apagar ($(stat -c '%U, %y' "$P4_SOCKET_HOST" 2>/dev/null))."

  mkdir -p "$(dirname "$P4_LOG")"
  # sudo -b: autentica aqui e roda o P4 em segundo plano, fora deste script (continua depois que ele sai).
  # nohup: o P4 ignora o SIGHUP se o terminal fechar. O "exec" mantém o PID: bash -> p4_demo.sh -> python.
  # PYTHONUNBUFFERED: a linha do ods.session.started chega ao log na hora.
  local fonte_id=""
  [[ -n "${P4_SOURCE_ID:-}" ]] && fonte_id="P4_FILE_SOURCE_ID='$P4_SOURCE_ID'"
  {
    echo "P3_VIDEO $video"
    echo "P3_INICIO $(date -u +%Y-%m-%dT%H:%M:%SZ) · Kafka $KAFKA_BROKER · P4 $versao_p4"
  } > "$P4_LOG"
  # shellcheck disable=SC2024  # o log é aberto por este script (de propósito): o P4 só herda o descritor
  sudo -b -u "$P4_USUARIO" nohup bash -c "echo \"P3_PID \$\$\"; cd '$P4_DIR' && exec env PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 P4_VIDEO_PATH='$video' P4_KAFKA_BOOTSTRAP_SERVERS='$KAFKA_BROKER' $fonte_id ./scripts/p4_demo.sh kafka" \
    >> "$P4_LOG" 2>&1 < /dev/null || erro "o sudo não iniciou o P4 (veja $P4_LOG)"
  limite=$((SECONDS + 30))
  until [[ -S "$P4_SOCKET_HOST" ]] && p4_pid >/dev/null; do
    if (( SECONDS >= limite )); then
      erro "o P4 não criou $P4_SOCKET_HOST em 30 s; fim do log ($P4_LOG):
$(tail -5 "$P4_LOG")"
    fi
    sleep 1
  done
  limite=$((SECONDS + 15))
  until [[ -n "$(p4_sessao)" ]] || (( SECONDS >= limite )); do sleep 1; done
  ok "P4 real tocando em laço: $(p4_resumo)"

  # O ao_vivo do I4 não reconecta: reinicia o i4 para ele abrir o socket novo
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  docker restart "$c4" >/dev/null
  if esperar_i4 "$I4_TESTE_PRONTO_S" "$t0"; then ok "I4 lendo o P4 real (reiniciado às $t0)"
  else aviso "o I4 ainda não lê o socket do P4 real: ./inf_i4.sh log"; fi
  echo "  sinais: ./inf_i4.sh sinais · parar o P4: ./inf_i4.sh p4 parar (o P4 publica um ods.p4.frame por quadro)"
}

p4_parar() {
  local p
  p=$(p4_pid) || { ok "o P4 real desta build não está rodando"; return 0; }
  sudo kill -INT "$p" 2>/dev/null || true
  for _ in {1..10}; do vivo "$p" || break; sleep 1; done
  if vivo "$p"; then sudo kill -TERM "$p" 2>/dev/null || true; sleep 2; fi
  if vivo "$p"; then sudo kill -KILL "$p" 2>/dev/null || true; sleep 1; fi
  # O socket desta execução, se sobrou (o P4 recusaria a próxima subida). Nunca o de outra execução.
  if [[ -e "$P4_SOCKET_HOST" ]] && ! como_p4 flock -n "$P4_LOCK" true; then
    aviso "a trava $P4_LOCK continua ocupada: há outro P4 de arquivo; o socket fica"
  elif [[ -e "$P4_SOCKET_HOST" ]]; then
    como_p4 rm -f "$P4_SOCKET_HOST" 2>/dev/null || aviso "não consegui apagar $P4_SOCKET_HOST (avise a SIS-2)"
  fi
  echo "P3_FIM $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$P4_LOG"
  ok "P4 real parado (PID $p). O I4 fica sem quadros até o próximo ./inf_i4.sh p4 iniciar (ele não reconecta sozinho)"
}

p4_status() {
  echo "Fonte do I4: $I4_FONTE$(eh_p4 || echo ' (P4 simulado; o P4 real só com I4_FONTE=p4)')"
  echo "P4 real desta build: $(p4_resumo)"
  [[ -f "$P4_LOG" ]] && echo "  log: $P4_LOG ($(sed -n 's/^P3_INICIO //p' "$P4_LOG" | tail -1))"
  if [[ -S "$P4_SOCKET_HOST" ]]; then echo "Socket: $P4_SOCKET_HOST ($(stat -c '%U, %y' "$P4_SOCKET_HOST" 2>/dev/null | cut -c1-30))"
  else echo "Socket: $P4_SOCKET_HOST ausente"; fi
  local c4; c4=$(container_i4)
  if [[ -n "$c4" ]]; then
    echo "i4: IPC $(docker inspect -f '{{.HostConfig.IpcMode}}' "$c4") · $(docker logs --tail 300 "$c4" 2>&1 | grep -E '^\[P3\] (I4 ao vivo|esperando)|^Aguardando frames|^\[SESS(ÃO|AO)\]' | tail -1)"
  fi
  [[ -f "$P4_LOG" ]] && { echo "Fim do log do P4:"; grep -v '^{' "$P4_LOG" | tail -5 | sed 's/^/  /'; }
  return 0
}

p4_cmd() {
  case "${1:-status}" in
    iniciar) shift; p4_iniciar "$@" ;;
    parar)   p4_parar ;;
    status)  p4_status ;;
    # Para outros scripts (../a6/a6.sh): PID do P4 real desta build (código 1 se parado) e a sessão dele
    pid)     p4_pid ;;
    sessao)  p4_sessao ;;
    *)       erro "uso: ./inf_i4.sh p4 [iniciar [VIDEO]|parar|status]" ;;
  esac
}

sinais() {   # sinais [N]
  local n=${1:-20} c; c=$(container_i4)
  [[ -n "$c" ]] || erro "o I4 desta build não está nesta placa (./inf_i4.sh subir)"
  docker logs --tail 5000 "$c" 2>&1 | grep -E "$SINAIS_RE" | tail -"$n"
}

# ---------------------------------------------------------------- suíte da INV-2 na imagem

repos() {
  docker image inspect "$IMG" >/dev/null 2>&1 || erro "falta a imagem $IMG (./inf_i4.sh subir)"
  [[ -d "$SRC_DIR/i4/tests" ]] || erro "sem $SRC_DIR/i4/tests (./preparar-codigo.sh)"
  mkdir -p resultados
  local rel; rel="resultados/repos-inf_i4-$(date +%Y%m%d-%H%M%S).txt"
  etapa "tests/ da INV-2 (pytest) na $IMG → $rel"
  {
    echo "Suíte do I4 na imagem $IMG — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Restrições do pip na construção: $I4_RESTRICOES_PIP"
    # Os tests/test_s6_*.py importam o pacote "s6", que não existe no repositório i4 (o S6 foi para o
    # repositório s6): na coleta, o erro de importação interromperia a suíte inteira. Rodam contra o
    # s6 no ../a6/a6.sh repos s6.
    echo "Fora daqui: tests/test_s6_*.py (testes do S6; rodam no ../a6/a6.sh repos s6)"
    docker run --rm --network none --entrypoint python "$IMG" -c \
      'import numpy, pyarrow, pandas, mediapipe, torch; print("versões: numpy", numpy.__version__, "· pyarrow", pyarrow.__version__, "· pandas", pandas.__version__, "· mediapipe", mediapipe.__version__, "· torch", torch.__version__)' 2>&1 | tail -1
    # Com rede: o pytest é instalado a cada vez (não está na imagem)
    docker run --rm -e PYTHONDONTWRITEBYTECODE=1 -e ODS_KAFKA_BOOTSTRAP="$KAFKA_BROKER" \
      -v "$SRC_DIR/i4/tests:/app/tests:ro" -v "$SRC_DIR/i4/models:/app/models:ro" -w /app \
      --entrypoint sh "$IMG" -c \
      'pip install -q --no-cache-dir pytest >/dev/null 2>&1 || { echo "não instalei o pytest (sem rede?)"; exit 3; }
       exec python -m pytest -p no:cacheprovider -q -rfE --ignore-glob="tests/test_s6_*" tests' 2>&1 | tail -25 || true
  } | tee "$rel"
  echo; echo "Relatório: $ODS_DIR_APP/$rel"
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

contrato_i4() {   # contrato_i4 <arquivo> <schema> <sessão>
  local saida
  saida=$(docker run --rm --network none --entrypoint python \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$(readlink -f "$1"):/p3/msgs.jsonl:ro" \
    "$IMG" -u /p3/contrato/validar_i4.py /p3/msgs.jsonl "$2" "$3" 2>&1) || true
  grep -E '^(CONTRATO|SESSAO|VERSOES|SINAIS) ' <<<"$saida" \
    || echo "CONTRATO 0 0 a validação não rodou na imagem do I4: $(tail -1 <<<"$saida" | cut -c1-160)"
}

# Teste com o P4 REAL (I4_FONTE=p4): liga o P4 da SIS-2 com I4_TESTE_VIDEO em laço por I4_TESTE_P4_S s,
# numa sessão nova (se o P4 desta build já rodava, é reiniciado e volta a rodar no fim; senão, para no fim).
# A pergunta principal: com o vídeo emendando no começo, sem pausa nem quadros pretos, o I4 fecha sinais?
testar_p4() {
  etapa "Conferindo (fonte: P4 REAL da SIS-2)"
  aceite_conferir i4
  checar_kafka_local
  i4_ve_p4_real || erro "o i4 ainda está com a fonte do simulado: ./inf_i4.sh subir recria o i4 com I4_FONTE=p4"
  local estava=0
  if p4_pid >/dev/null; then estava=1; aviso "o P4 real desta build já rodava ($(p4_resumo)): reinicio numa sessão nova"; p4_parar; fi
  local ts; ts=$(date +%Y%m%d-%H%M%S)
  local rel="resultados/aceite-inf_i4-$ts.txt" pasta="resultados/aceite-inf_i4-$ts"
  mkdir -p "$pasta"
  ANTES="$pasta/offsets-antes.txt"; DEPOIS="$pasta/offsets-depois.txt"
  offsets_brutos > "$ANTES"
  [[ -s "$ANTES" ]] || erro "não consegui contar as mensagens em $KAFKA_BROKER"
  local ram_antes t0; ram_antes=$(livre_ram_mb); t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)

  etapa "P4 real: $I4_TESTE_VIDEO em laço (o i4 é reiniciado para ler o socket novo)"
  p4_iniciar "$I4_TESTE_VIDEO"
  local c4 r4_antes sessao video pid
  c4=$(container_i4); r4_antes=$(docker inspect -f '{{.RestartCount}}' "$c4")
  sessao=$(p4_sessao); pid=$(p4_pid || true)
  video=$(sed -n 's/^P3_VIDEO //p' "$P4_LOG" | tail -1)
  local t1; t1=$(date -u +%Y-%m-%dT%H:%M:%SZ)

  etapa "Deixando o vídeo em laço por ${I4_TESTE_P4_S}s e mais ${I4_TESTE_FOLGA_S}s de folga"
  sleep "$I4_TESTE_P4_S"
  local vivo_fim=0; p4_pid >/dev/null && vivo_fim=1
  sleep "$I4_TESTE_FOLGA_S"
  offsets_brutos > "$DEPOIS"
  local ram_depois r4_depois e4
  ram_depois=$(livre_ram_mb)
  r4_depois=$(docker inspect -f '{{.RestartCount}}' "$c4"); e4=$(docker inspect -f '{{.State.Status}}' "$c4")
  docker logs --since "$t0" "$c4" > "$pasta/i4.log" 2>&1 || true
  cp "$P4_LOG" "$pasta/p4-real.log" 2>/dev/null || true
  if (( estava )); then ok "o P4 real fica rodando, como estava antes do teste"; else p4_parar; fi

  etapa "Lendo as mensagens novas e conferindo o contrato"
  ler_novas ods.i4.sign "$pasta/i4.sign.jsonl"
  ler_novas ods.i4.facial_marker "$pasta/i4.facial_marker.jsonl"
  ler_novas ods.session.started "$pasta/session.started.jsonl"
  local c v t e da_sessao versoes lista cf vf tf ef sf
  c=$(contrato_i4 "$pasta/i4.sign.jsonl" ods.i4.sign "${sessao:--}")
  read -r _ v t e <<<"$(grep '^CONTRATO' <<<"$c")"
  read -r _ da_sessao _ <<<"$(grep '^SESSAO' <<<"$c" || echo "SESSAO 0 0")"
  versoes=$(sed -n 's/^VERSOES //p' <<<"$c"); lista=$(sed -n 's/^SINAIS //p' <<<"$c")
  cf=$(contrato_i4 "$pasta/i4.facial_marker.jsonl" ods.i4.facial_marker "${sessao:--}")
  read -r _ vf tf ef <<<"$(grep '^CONTRATO' <<<"$cf")"
  read -r _ sf _ <<<"$(grep '^SESSAO' <<<"$cf" || echo "SESSAO 0 0")"
  local fechados sessoes_i4 inicio_kafka quadros
  # Só os sinais da janela do laço (depois do reinício do i4)
  fechados=$(grep -cE "$FIM_RE" "$pasta/i4.log" || true)
  sessoes_i4=$(grep -cE "$SESSAO_RE" "$pasta/i4.log" || true)
  inicio_kafka=0
  [[ -n "$sessao" ]] && inicio_kafka=$(grep -F "$sessao" "$pasta/session.started.jsonl" | grep -c '"producer": *"P4"' || true)
  quadros=$(delta ods.p4.frame)

  # --- avaliação
  if [[ "$e4" == running ]] && (( r4_depois == r4_antes )); then
    registrar T-I4C PASSOU "I4 contínuo depois do reinício, sem queda" "running; RestartCount $r4_antes"
  else registrar T-I4C FALHOU "I4 contínuo depois do reinício, sem queda" "i4 $e4 ($r4_antes → $r4_depois)"; fi
  if [[ -n "$sessao" ]] && (( vivo_fim )); then
    registrar T-P4R PASSOU "P4 real tocou em laço a janela inteira" "PID $pid, sessão $sessao, $video"
  else registrar T-P4R FALHOU "P4 real tocou em laço a janela inteira" "sessão '${sessao:-?}', vivo no fim: $vivo_fim (veja $pasta/p4-real.log)"; fi
  if (( inicio_kafka > 0 )); then registrar T-P4K PASSOU "ods.session.started do P4 no Kafka" "sessão $sessao; ods.p4.frame +$quadros"
  else registrar T-P4K FALHOU "ods.session.started do P4 no Kafka" "nenhum com a sessão ${sessao:-?} em $KAFKA_BROKER; ods.p4.frame +$quadros"; fi
  if (( fechados > 0 )); then
    registrar T-I4V PASSOU "I4 fechou sinais com o vídeo em laço" "$fechados sinal(is) em ${I4_TESTE_P4_S}s de laço; $sessoes_i4 sessão(ões) P4 vista(s) pelo I4"
  else registrar T-I4V FALHOU "I4 fechou sinais com o vídeo em laço" "nenhum sinal fechado no log em ${I4_TESTE_P4_S}s (sem pausa entre as voltas o sinal pode não fechar; com o simulado fecha pela cauda de pretos)"; fi
  if (( ${da_sessao:-0} > 0 )); then registrar T-I4 PASSOU "ods.i4.sign da sessão do P4 real" "$da_sessao: $(cut -c1-120 <<<"$lista")"
  elif eh_calibrado && (( fechados > 0 && ${t:-0} == 0 )); then
    registrar T-I4 AVISO "ods.i4.sign da sessão do P4 real" "$fechados sinal(is) fechado(s), nenhum RECONHECIDO pelo DTW (modo calibrado: só o reconhecido vai ao Kafka; a pessoa do vídeo está entre $I4_USUARIOS?)"
  elif (( fechados > 0 )); then registrar T-I4 FALHOU "ods.i4.sign da sessão do P4 real" "$fechados sinais fechados no log, nenhum no Kafka com a sessão ${sessao:-?}"
  else registrar T-I4 FALHOU "ods.i4.sign da sessão do P4 real" "nenhum"; fi
  if (( ${t:-0} == 0 )) && eh_calibrado && (( fechados > 0 )); then
    registrar T-C1 AVISO "contrato ods.i4.sign (validador da INV-2)" "nenhuma mensagem para conferir (nenhum sinal reconhecido)"
  elif (( ${t:-0} == 0 )); then registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "nenhuma mensagem para conferir ($e)"
  elif (( v == t )); then registrar T-C1 PASSOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas (EV-SINAL); artifact_version $versoes"
  else registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas; 1º erro: $e"; fi
  if (( ${tf:-0} == 0 )) && eh_calibrado && [[ "${I4_CAL_EXPR:-modelo}" == nao ]]; then registrar T-C2 AVISO "contrato ods.i4.facial_marker" "modo calibrado sem expressões (I4_CAL_EXPR=nao)"
  elif (( ${tf:-0} == 0 )); then registrar T-C2 AVISO "contrato ods.i4.facial_marker" "nenhum marcador novo (o NEUTRO não é publicado)"
  elif (( vf == tf )); then registrar T-C2 PASSOU "contrato ods.i4.facial_marker" "$vf de $tf válidas ($sf da sessão do teste)"
  else registrar T-C2 FALHOU "contrato ods.i4.facial_marker" "$vf de $tf válidas; 1º erro: $ef"; fi

  # --- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build inf_i4, FONTE P4 REAL — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · I4 ${I4_REF:0:7}, $(modo_desc) · P4 $P4_DIR ($(sed -n 's/^P3_INICIO .* · P4 //p' "$pasta/p4-real.log" | tail -1)) · vídeo $video em laço por ${I4_TESTE_P4_S}s · sessão ${sessao:-?} · desde $t1"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-44s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Sinais fechados no log do I4 (o texto depende do modo: o geral acerta pouco ao vivo; o calibrado só reconhece $I4_USUARIOS):"
    grep -E "$SINAIS_RE" "$pasta/i4.log" | grep -vE "$SESSAO_RE" | head -20 | sed 's/^/  /'
    echo
    echo "Mensagens por tópico, todas as origens (antes → depois):"
    join -a1 -a2 -e 0 -o 0,1.2,2.2 <(somar "$ANTES") <(somar "$DEPOIS") | awk '{ printf "  %-28s %8s → %8s\n", $1, $2, $3 }'
    echo
    echo "Resumo: PASSOU $pa, FALHOU $f, AVISO $a"
  } | tee "$rel"
  echo
  echo "Relatório: $ODS_DIR_APP/$rel (mensagens e logs em $pasta/)"
  (( f == 0 ))
}

testar() {
  if eh_p4; then testar_p4; return; fi
  etapa "Conferindo"
  aceite_conferir i4 p4-sim
  checar_kafka_local
  local c4 cs; c4=$(container_i4); cs=$(container_sim)
  esperar_i4 "$I4_TESTE_PRONTO_S" || erro "o I4 não ficou pronto em ${I4_TESTE_PRONTO_S}s (./inf_i4.sh log)"
  ok "I4 lendo o P4 simulado"
  local ts; ts=$(date +%Y%m%d-%H%M%S)
  local rel="resultados/aceite-inf_i4-$ts.txt" pasta="resultados/aceite-inf_i4-$ts"
  mkdir -p "$pasta"
  ANTES="$pasta/offsets-antes.txt"; DEPOIS="$pasta/offsets-depois.txt"
  local ram_antes r4_antes rs_antes t0
  ram_antes=$(livre_ram_mb)
  r4_antes=$(docker inspect -f '{{.RestartCount}}' "$c4")
  rs_antes=$(docker inspect -f '{{.RestartCount}}' "$cs")
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  offsets_brutos > "$ANTES"
  [[ -s "$ANTES" ]] || erro "não consegui contar as mensagens em $KAFKA_BROKER"

  etapa "Tocando $I4_TESTE_VIDEO no P4 simulado"
  local video; video=$(tocar "$I4_TESTE_VIDEO")

  etapa "Esperando o vídeo terminar (no ritmo dele) e mais ${I4_TESTE_FOLGA_S}s para o I4 fechar o último sinal"
  local limite=$((SECONDS + 900)) tocou=0 sessao=""
  while (( SECONDS < limite )); do
    sessao=$(docker logs --since "$t0" "$cs" 2>&1 | sed -n "s|^\[P4-sim\] tocando $(basename "$video") (sessão \([0-9a-f-]*\).*|\1|p" | tail -1)
    docker logs --since "$t0" "$cs" 2>&1 | grep "^\[P4-sim\] fim de $(basename "$video")" >/dev/null && { tocou=1; break; }
    sleep 5
  done
  sleep "$I4_TESTE_FOLGA_S"
  offsets_brutos > "$DEPOIS"
  local ram_depois r4_depois rs_depois e4 es
  ram_depois=$(livre_ram_mb)
  r4_depois=$(docker inspect -f '{{.RestartCount}}' "$c4"); rs_depois=$(docker inspect -f '{{.RestartCount}}' "$cs")
  e4=$(docker inspect -f '{{.State.Status}}' "$c4"); es=$(docker inspect -f '{{.State.Status}}' "$cs")
  docker logs --since "$t0" "$c4" > "$pasta/i4.log" 2>&1 || true
  docker logs --since "$t0" "$cs" > "$pasta/p4-sim.log" 2>&1 || true

  etapa "Lendo os sinais novos e conferindo o contrato"
  ler_novas ods.i4.sign "$pasta/i4.sign.jsonl"
  ler_novas ods.i4.facial_marker "$pasta/i4.facial_marker.jsonl"
  local c v t e da_sessao versoes lista cf vf tf ef sf
  c=$(contrato_i4 "$pasta/i4.sign.jsonl" ods.i4.sign "${sessao:--}")
  read -r _ v t e <<<"$(grep '^CONTRATO' <<<"$c")"
  read -r _ da_sessao _ <<<"$(grep '^SESSAO' <<<"$c" || echo "SESSAO 0 0")"
  versoes=$(sed -n 's/^VERSOES //p' <<<"$c"); lista=$(sed -n 's/^SINAIS //p' <<<"$c")
  cf=$(contrato_i4 "$pasta/i4.facial_marker.jsonl" ods.i4.facial_marker "${sessao:--}")
  read -r _ vf tf ef <<<"$(grep '^CONTRATO' <<<"$cf")"
  read -r _ sf _ <<<"$(grep '^SESSAO' <<<"$cf" || echo "SESSAO 0 0")"
  local fechados; fechados=$(grep -cE "$FIM_RE" "$pasta/i4.log" || true)

  # --- avaliação
  if [[ "$e4" == running && "$es" == running ]] && (( r4_depois == r4_antes && rs_depois == rs_antes )); then
    registrar T-I4C PASSOU "I4 e P4 simulado contínuos, sem reinício" "running; RestartCount i4 $r4_antes, p4-sim $rs_antes"
  else registrar T-I4C FALHOU "I4 e P4 simulado contínuos, sem reinício" "i4 $e4 ($r4_antes → $r4_depois), p4-sim $es ($rs_antes → $rs_depois)"; fi
  if (( tocou )); then registrar T-P4S PASSOU "P4 simulado tocou o vídeo" "$(grep -m1 '^\[P4-sim\] fim de ' "$pasta/p4-sim.log" | cut -c1-100)"
  else registrar T-P4S FALHOU "P4 simulado tocou o vídeo" "sem 'fim de' no log do p4-sim em 15 min"; fi
  if (( fechados > 0 )); then registrar T-I4V PASSOU "I4 recebeu o vídeo e fechou sinais" "$fechados sinal(is) fechado(s) no log"
  else registrar T-I4V FALHOU "I4 recebeu o vídeo e fechou sinais" "nenhum sinal fechado no log do I4 (./inf_i4.sh log)"; fi
  if (( ${da_sessao:-0} > 0 )); then registrar T-I4 PASSOU "ods.i4.sign da sessão do teste" "$da_sessao: $(cut -c1-120 <<<"$lista")"
  elif eh_calibrado && (( fechados > 0 && ${t:-0} == 0 )); then
    registrar T-I4 AVISO "ods.i4.sign da sessão do teste" "$fechados sinal(is) fechado(s), nenhum RECONHECIDO pelo DTW (modo calibrado: só o reconhecido vai ao Kafka; a pessoa do vídeo está entre $I4_USUARIOS?)"
  elif (( fechados > 0 )); then registrar T-I4 FALHOU "ods.i4.sign da sessão do teste" "$fechados sinais fechados no log, nenhum no Kafka com a sessão ${sessao:-?}"
  else registrar T-I4 FALHOU "ods.i4.sign da sessão do teste" "nenhum"; fi
  if (( ${t:-0} == 0 )) && eh_calibrado && (( fechados > 0 )); then
    registrar T-C1 AVISO "contrato ods.i4.sign (validador da INV-2)" "nenhuma mensagem para conferir (nenhum sinal reconhecido)"
  elif (( ${t:-0} == 0 )); then registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "nenhuma mensagem para conferir ($e)"
  elif (( v == t )); then registrar T-C1 PASSOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas (EV-SINAL); artifact_version $versoes"
  else registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas; 1º erro: $e"; fi
  if (( ${tf:-0} == 0 )) && eh_calibrado && [[ "${I4_CAL_EXPR:-modelo}" == nao ]]; then registrar T-C2 AVISO "contrato ods.i4.facial_marker" "modo calibrado sem expressões (I4_CAL_EXPR=nao)"
  elif (( ${tf:-0} == 0 )); then registrar T-C2 AVISO "contrato ods.i4.facial_marker" "nenhum marcador novo (o NEUTRO não é publicado)"
  elif (( vf == tf )); then registrar T-C2 PASSOU "contrato ods.i4.facial_marker" "$vf de $tf válidas ($sf da sessão do teste)"
  else registrar T-C2 FALHOU "contrato ods.i4.facial_marker" "$vf de $tf válidas; 1º erro: $ef"; fi

  # --- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build inf_i4 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · I4 ${I4_REF:0:7}, $(modo_desc), restrições do pip: $I4_RESTRICOES_PIP · vídeo $video · sessão ${sessao:-?} · desde $t0"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-44s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Sinais fechados no log do I4 (o texto depende do modo: o geral acerta pouco ao vivo; o calibrado só reconhece $I4_USUARIOS):"
    grep -E "$SINAIS_RE" "$pasta/i4.log" | grep -vE "$SESSAO_RE" | head -20 | sed 's/^/  /'
    echo
    echo "Mensagens por tópico, todas as origens (antes → depois):"
    join -a1 -a2 -e 0 -o 0,1.2,2.2 <(somar "$ANTES") <(somar "$DEPOIS") | awk '{ printf "  %-28s %8s → %8s\n", $1, $2, $3 }'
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
  local c4 cs; c4=$(container_i4); cs=$(container_sim)
  [[ -n "$c4" ]] && echo "I4: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c4") · $(modo_desc)"
  echo "Fonte do I4: $I4_FONTE$(eh_p4 && echo " · P4 real: $(p4_resumo) (./inf_i4.sh p4 status)")"
  [[ -n "$cs" ]] && echo "P4 simulado: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$cs") · $(docker logs --tail 200 "$cs" 2>&1 | grep -E '^\[P4-sim\] (tocando|fim)' | tail -1 || echo 'nada tocado ainda')"
  if [[ -n "$c4" ]]; then
    echo "Últimos sinais:"; docker logs --tail 3000 "$c4" 2>&1 | grep -E "$FIM_RE|^ +(NAO )?RECONHECIDO" | tail -5 | sed 's/^/  /' || echo "  nenhum"
    docker stats --no-stream --format '  {{.Name}}: {{.MemUsage}} · CPU {{.CPUPerc}}' "$c4" "$cs" 2>/dev/null
  fi
  echo "Memória disponível: $(livre_ram_mb 2>/dev/null) MB"
  echo; df -h /; echo
  docker ps -a --filter name="^${KAFKA_LOCAL_CONTAINER:-kafka}\$" --format 'Kafka da turma na placa: {{.Status}}'
  echo "Kafka da build: $KAFKA_BROKER ($([[ -f inf_i4.local.env ]] && echo 'do inf_i4.local.env' || echo 'do inf_i4.env'))"
  local rel
  # shellcheck disable=SC2012
  rel=$(ls -t resultados/aceite-inf_i4-*.txt 2>/dev/null | head -1 || true)
  [[ -n "$rel" ]] && { echo; echo "Último teste ($rel):"; grep '^Resumo' "$rel"; }
  return 0
}

case "${1:-subir}" in
  tocar)   shift; tocar "$@" >/dev/null ;;
  p4)      shift; p4_cmd "$@" ;;
  repos)   repos ;;
  sinais)  shift; sinais "$@" ;;
  contar)  contar ;;
  log)     shift; dc logs -f --tail 50 "${1:-i4}" ;;
  *)       ods_principal "$@" ;;
esac
