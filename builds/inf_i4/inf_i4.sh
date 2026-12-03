#!/usr/bin/env bash
# inf_i4.sh — build "inf_i4": I4 (Libras ao vivo) lendo um vídeo pelo P4 simulado, Kafka da placa, base da builds/a6 (P3 / SIS-1).
#
#   ./inf_i4.sh              o mesmo que ./inf_i4.sh subir
#   ./inf_i4.sh subir        confere a placa e o vídeo, baixa o código, constrói a imagem (pyarrow fixado
#                                  pelas restrições do pip) e sobe o p4-sim e o i4
#   ./inf_i4.sh subir --reconstruir   reconstrói a imagem
#   ./inf_i4.sh tocar [VIDEO]   toca um vídeo no P4 simulado, no ritmo dele (padrão: I4_VIDEO). VIDEO é um
#                                  nome da pasta I4_VIDEO_DIR (só leitura) ou um caminho na placa (copiado)
#   ./inf_i4.sh repos        suíte tests/ da INV-2 (pytest) dentro da imagem, com as versões de numpy,
#                                  pyarrow e mediapipe → resultados/repos-inf_i4-*.txt (prova a fixação)
#   ./inf_i4.sh testar       toca I4_TESTE_VIDEO e confere: containers sem reinício, vídeo tocado, sinais
#                                  fechados no log, ods.i4.sign da sessão do teste e contrato (validador
#                                  da própria INV-2) → resultados/aceite-inf_i4-*.txt
#   ./inf_i4.sh sinais [N]   os últimos N sinais fechados no log do I4 (padrão 20)
#   ./inf_i4.sh contar       mensagens em ods.i4.sign, facial_marker e keypoints
#   ./inf_i4.sh log [i4|p4-sim]   acompanha o log (Ctrl+C para sair)
#   ./inf_i4.sh status       containers, versões, memória, disco e Kafka
#   ./inf_i4.sh parar        derruba a build (volumes mantidos)
#
# Kafka: o da PLACA (KAFKA_BROKER do .env, o mesmo da builds/a6; o da nuvem só por inf_i4.local.env). O container "kafka" da
# placa tem de continuar rodando: a build confere e avisa, e nunca o para. A pasta de vídeos da SIS-2 é
# montada só para leitura. Rodar do /opt/ods/p3-main, só com ./inf_i4.sh (sem ./ods.sh trocar).
# Depois da primeira construção (imagem grande), rode "sudo fstrim -v /" (lição do CLAUDE.md §6).
# Para remover: ./limpar.sh (veja ./limpar.sh --help). Guia: validacao/inf_i4/GUIA-BUILD-INF-I4.md
# Variáveis opcionais: MIN_LIVRE_GB (padrão 4), ESPERA_S (padrão 300)
APP=inf_i4
SEGREDOS=()
ETAPAS=("i4")
ONESHOT=(kafka-topicos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

TOPICOS_RE='^ods\.i4\.(sign|facial_marker|keypoints)$'
MAX_CONTRATO=${MAX_CONTRATO:-200}
IMG="ods-i4-p3:$I4_REF"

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
  [[ -f "$SRC_DIR/i4/models/$I4_MODELO" || ! -d "$SRC_DIR/i4" ]] \
    || aviso "o clone do I4 ainda não tem models/$I4_MODELO (o preparar-codigo.sh vai pô-lo no ${I4_REF:0:7})"
  livre_ram_mb >/dev/null
  return 0
}

# O I4 está pronto quando já leu o socket e carregou o MediaPipe: "Aguardando frames" aparece antes da
# carga; espera também alguns segundos de folga
esperar_i4() {   # esperar_i4 <segundos>
  local c limite=$((SECONDS + $1))
  c=$(container_i4)
  [[ -n "$c" ]] || return 1
  until docker logs "$c" 2>&1 | grep 'Aguardando frames' >/dev/null; do
    [[ "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] || return 1
    (( SECONDS < limite )) || return 1
    sleep 5
  done
  sleep 20
}

pos_subida() {
  etapa "I4 ao vivo"
  echo "  modelo $I4_MODELO, expressões $I4_EXPR_REGRAS, confiança mínima $I4_MIN_CONFIANCA"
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

sinais() {   # sinais [N]
  local n=${1:-20} c; c=$(container_i4)
  [[ -n "$c" ]] || erro "o I4 desta build não está nesta placa (./inf_i4.sh subir)"
  docker logs --tail 5000 "$c" 2>&1 | grep -E '^\[FIM sinal|expressão:|\[SESSÃO\]' | tail -"$n"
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
    docker run --rm -e PYTHONDONTWRITEBYTECODE=1 \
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

testar() {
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
  local fechados; fechados=$(grep -c '^\[FIM sinal' "$pasta/i4.log" || true)

  # --- avaliação
  if [[ "$e4" == running && "$es" == running ]] && (( r4_depois == r4_antes && rs_depois == rs_antes )); then
    registrar T-I4C PASSOU "I4 e P4 simulado contínuos, sem reinício" "running; RestartCount i4 $r4_antes, p4-sim $rs_antes"
  else registrar T-I4C FALHOU "I4 e P4 simulado contínuos, sem reinício" "i4 $e4 ($r4_antes → $r4_depois), p4-sim $es ($rs_antes → $rs_depois)"; fi
  if (( tocou )); then registrar T-P4S PASSOU "P4 simulado tocou o vídeo" "$(grep -m1 '^\[P4-sim\] fim de ' "$pasta/p4-sim.log" | cut -c1-100)"
  else registrar T-P4S FALHOU "P4 simulado tocou o vídeo" "sem 'fim de' no log do p4-sim em 15 min"; fi
  if (( fechados > 0 )); then registrar T-I4V PASSOU "I4 recebeu o vídeo e fechou sinais" "$fechados sinal(is) fechado(s) no log"
  else registrar T-I4V FALHOU "I4 recebeu o vídeo e fechou sinais" "nenhum '[FIM sinal' no log do I4 (./inf_i4.sh log)"; fi
  if (( ${da_sessao:-0} > 0 )); then registrar T-I4 PASSOU "ods.i4.sign da sessão do teste" "$da_sessao: $(cut -c1-120 <<<"$lista")"
  elif (( fechados > 0 )); then registrar T-I4 FALHOU "ods.i4.sign da sessão do teste" "$fechados sinais fechados no log, nenhum no Kafka com a sessão ${sessao:-?}"
  else registrar T-I4 FALHOU "ods.i4.sign da sessão do teste" "nenhum"; fi
  if (( ${t:-0} == 0 )); then registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "nenhuma mensagem para conferir ($e)"
  elif (( v == t )); then registrar T-C1 PASSOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas (EV-SINAL); artifact_version $versoes"
  else registrar T-C1 FALHOU "contrato ods.i4.sign (validador da INV-2)" "$v de $t válidas; 1º erro: $e"; fi
  if (( ${tf:-0} == 0 )); then registrar T-C2 AVISO "contrato ods.i4.facial_marker" "nenhum marcador novo (o NEUTRO não é publicado)"
  elif (( vf == tf )); then registrar T-C2 PASSOU "contrato ods.i4.facial_marker" "$vf de $tf válidas ($sf da sessão do teste)"
  else registrar T-C2 FALHOU "contrato ods.i4.facial_marker" "$vf de $tf válidas; 1º erro: $ef"; fi

  # --- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build inf_i4 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · I4 ${I4_REF:0:7}, modelo $I4_MODELO, restrições do pip: $I4_RESTRICOES_PIP · vídeo $video · sessão ${sessao:-?} · desde $t0"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-44s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Sinais fechados no log do I4 (o texto depende do modelo; a equipe diz que o geral acerta pouco ao vivo):"
    grep -E '^\[FIM sinal|expressão:' "$pasta/i4.log" | head -20 | sed 's/^/  /'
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
  [[ -n "$c4" ]] && echo "I4: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c4") · modelo $I4_MODELO"
  [[ -n "$cs" ]] && echo "P4 simulado: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$cs") · $(docker logs --tail 200 "$cs" 2>&1 | grep -E '^\[P4-sim\] (tocando|fim)' | tail -1 || echo 'nada tocado ainda')"
  if [[ -n "$c4" ]]; then
    echo "Últimos sinais:"; docker logs --tail 3000 "$c4" 2>&1 | grep -E '^\[FIM sinal' | tail -5 | sed 's/^/  /' || echo "  nenhum"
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
  repos)   repos ;;
  sinais)  shift; sinais "$@" ;;
  contar)  contar ;;
  log)     shift; dc logs -f --tail 50 "${1:-i4}" ;;
  *)       ods_principal "$@" ;;
esac
