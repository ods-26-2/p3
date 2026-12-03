#!/usr/bin/env bash
# a6.sh — build do A6 · Libras (APL-2) com a cadeia inteira NA PLACA: I4 (inf_i4) -> A6 <-> S6 (P3 / SIS-1).
#
#   ./a6.sh                  o mesmo que ./a6.sh subir
#   ./a6.sh subir            sobe a inf_i4 (I4 + P4 simulado) se ela não estiver de pé, confere a placa,
#                                  baixa o código, constrói o que falta e sobe o S6 e o A6
#   ./a6.sh subir --reconstruir   reconstrói as imagens do A6 e do S6 (a da inf_i4 não)
#   ./a6.sh tocar [VIDEO]    toca um vídeo no P4 simulado da inf_i4 (padrão: A6_TESTE_VIDEO); os sinais
#                                  do I4 aparecem no tradutor e no log do A6
#   ./a6.sh traduzir "TEXTO" pede ao A6 a tradução português -> Libras (o A6 manda o comando ao S6)
#   ./a6.sh testar           teste da cadeia (S6 real pelo Kafka, vídeo pelo I4 até o A6, contrato com o
#                                  validador da INV-2) → resultados/aceite-a6-*.txt
#   ./a6.sh repos [s6|a6|i4|i5]  testes das equipes: unitários do S6 (os test_s6_* do repositório i4,
#                                  contra o s6), integração do A6 com o S6 real (testar_com_s6.py da APL-2),
#                                  a suíte do I4 (../inf_i4/inf_i4.sh repos) e a do I5 (na imagem da inf_i5)
#                                  → resultados/repos-a6-*.txt
#   ./a6.sh log [a6|s6]      acompanha o log (Ctrl+C para sair)
#   ./a6.sh status           containers (A6, S6 e a base inf_i4), memória, disco e Kafka
#   ./a6.sh parar            derruba o A6 e o S6 (a inf_i4 fica: ../inf_i4/inf_i4.sh parar)
#
# Kafka: o da turma NA PLACA (KAFKA_BROKER), o mesmo da inf_i4 (a build confere e recusa subir se
# forem diferentes). Nunca para nem recria o container "kafka". Rodar do /opt/ods/p3-main, só com
# ./a6.sh (sem ./ods.sh trocar). Tradutor: http://JETSON_IP:A6_PORTA
# Para remover: ./limpar.sh (veja ./limpar.sh --help). Guia: validacao/a6/GUIA-BUILD-A6.md
# Variáveis opcionais: MIN_LIVRE_GB (padrão 4), ESPERA_S (padrão 300)
APP=a6
SEGREDOS=()
ETAPAS=("s6 a6")
ONESHOT=(kafka-topicos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

BASE=inf_i4
BASE_DIR="$ODS_DIR_BUILDS/$BASE"
TOPICOS_RE='^ods\.(s6\.synthesis\.(command|reply)|i4\.(sign|facial_marker))$'
URL_A6="http://127.0.0.1:${A6_PORTA:-8086}"

# O container do serviço que está RODANDO; se nenhum roda, o mais novo (mesma regra da inf_i4)
container_de() {   # container_de <projeto> <serviço>
  local f=(--filter label=com.docker.compose.project="$1" --filter label=com.docker.compose.service="$2")
  { docker ps -q "${f[@]}"; docker ps -aq "${f[@]}"; } | awk 'NR == 1'
}
rodando() { local c; c=$(container_de "$1" "$2"); [[ -n "$c" && "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]]; }

# ---------------------------------------------------------------- base (inf_i4)

# Broker da inf_i4 como o inf_i4.sh o vê (o .env e, se houver, o .local.env daquela pasta)
broker_da_base() {
  ( cd "$BASE_DIR" && set -a && source "./$BASE.env" \
      && { [[ ! -f "$BASE.local.env" ]] || source "./$BASE.local.env"; } && echo "$KAFKA_BROKER" )
}

checar_broker_base() {
  local b; b=$(broker_da_base) || erro "não consegui ler $BASE_DIR/$BASE.env"
  [[ "$b" == "$KAFKA_BROKER" ]] || erro "a $BASE publica em $b e o A6 lê $KAFKA_BROKER: os sinais do I4 não chegariam.
  Use o mesmo broker nas duas (o padrão das duas é o da placa; veja $BASE.local.env e $APP.local.env)."
}

base_de_pe() { rodando "ods-$BASE" i4 && rodando "ods-$BASE" p4-sim; }

subir_base() {
  checar_broker_base
  if base_de_pe; then ok "$BASE (I4 + P4 simulado) de pé"; return 0; fi
  etapa "Subindo a base $BASE (I4 ao vivo + P4 simulado tocando o vídeo)"
  "$BASE_DIR/$BASE.sh" subir || erro "a $BASE não subiu: o A6 ficaria sem o I4 (veja $BASE_DIR/$BASE.sh status)"
}

checar_entradas() {
  checar_broker_base
  base_de_pe || aviso "a $BASE não está de pé: o A6 sobe, mas sem sinais do I4 (./a6.sh subir a sobe antes)"
  return 0
}

# ---------------------------------------------------------------- subida

esperar_log() {   # esperar_log <serviço> <regex> <segundos>
  local c limite=$((SECONDS + $3))
  c=$(container_de "$PROJETO" "$1"); [[ -n "$c" ]] || return 1
  until docker logs "$c" 2>&1 | grep -E "$2" >/dev/null; do
    [[ "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]] || return 1
    (( SECONDS < limite )) || return 1
    sleep 3
  done
}

esperar_http() {   # esperar_http <url> <segundos>
  local limite=$((SECONDS + $2))
  until [[ "$(curl -s -o /dev/null -m 5 -w '%{http_code}' "$1" || true)" == 200 ]]; do
    (( SECONDS < limite )) || return 1
    sleep 3
  done
}

estado_a6() { curl -s -m 5 "$URL_A6/api/state" 2>/dev/null; }

# Sinais carregados no léxico do A6 (/api/state). O "kafka_connected" de lá NÃO prova a conexão: o A6 o põe
# em true ao criar o consumidor, mesmo com o broker fora (visto no notebook em 03/12/2026). A prova é o grupo
# A6-libras-correcao com membro no broker (membros_do_grupo).
lexico_do_a6() {
  estado_a6 | python3 -c 'import json,sys
try: print(int(json.load(sys.stdin).get("lexicon_count") or 0))
except Exception: print(0)' 2>/dev/null || echo 0
}

pos_subida() {
  etapa "A6 e S6"
  if esperar_log s6 'S6 ouvindo' 120; then ok "S6 ouvindo ods.s6.synthesis.command (léxico $S6_LEXICON_VERSION, grupo $S6_GROUP_ID)"
  else aviso "o S6 ainda não está ouvindo: ./a6.sh log s6"; fi
  if esperar_http "$URL_A6/" 120; then ok "tradutor do A6: http://$JETSON_IP:${A6_PORTA:-8086}"
  else aviso "o A6 ainda não respondeu em $URL_A6: ./a6.sh log a6"; fi
  local n=0 limite=$((SECONDS + 60))
  until (( n > 0 )); do
    n=$(membros_do_grupo A6-libras-correcao)
    (( n > 0 || SECONDS >= limite )) && break
    sleep 5
  done
  if (( n > 0 )); then ok "A6 consumindo no Kafka $KAFKA_BROKER (grupo A6-libras-correcao)"
  else aviso "o grupo A6-libras-correcao não tem consumidor em $KAFKA_BROKER: ./a6.sh log a6"; fi
  echo "  sinais do I4: ./a6.sh tocar · tradução: ./a6.sh traduzir \"texto\" · teste: ./a6.sh testar"
  echo "  Atenção: a tela do A6 mostra a trajetória do S6 simulado interno dele (defeito do A6, ver o compose)."
  return 0
}

# ---------------------------------------------------------------- uso

tocar() { "$BASE_DIR/$BASE.sh" tocar "${1:-$A6_TESTE_VIDEO}"; }

# POST /api/translate; grava a resposta do A6 em $2 (ou só mostra)
pedir_traducao() {   # pedir_traducao <texto> [arquivo]
  local corpo saida=${2:-$(mktemp)}
  corpo=$(python3 -c 'import json,sys; print(json.dumps({"text": sys.argv[1], "speed_factor": 1.0}))' "$1")
  curl -s -m 120 -H 'Content-Type: application/json' -d "$corpo" "$URL_A6/api/translate" > "$saida" || return 1
  python3 - "$saida" <<'EOF'
import json, sys
try:
    r = json.load(open(sys.argv[1]))
except Exception:
    print("RESPOSTA_INVALIDA"); sys.exit(0)
cmd = r.get("s6_command_envelope") or {}
p = cmd.get("payload") or {}
rp = r.get("s6_reply_payload") or {}
print("MID", cmd.get("message_id", "-"))
print("GLOSAS", " ".join(p.get("glosses") or []) or "-")
print("TELA", rp.get("status", "-"), rp.get("trajectory_ref") or "-")
EOF
}

traduzir() {
  [[ -n "${1:-}" ]] || erro "uso: ./a6.sh traduzir \"texto em português\""
  rodando "$PROJETO" a6 || erro "o A6 não está rodando (./a6.sh subir)"
  local r mid
  r=$(pedir_traducao "$1") || erro "o A6 não respondeu em $URL_A6/api/translate"
  echo "$r" | sed 's/^/  /'
  mid=$(awk '$1 == "MID" { print $2 }' <<<"$r")
  sleep 5
  echo "Resposta do S6 REAL (log do A6; a tela mostra a do simulado interno):"
  docker logs --since 1m "$(container_de "$PROJETO" a6)" 2>&1 | grep -A1 'S6 -> A6: REPLY' | grep 'Status:' | tail -1 \
    | sed 's/^/  /' || echo "  nenhuma ainda (./a6.sh log a6; comando $mid)"
}

# ---------------------------------------------------------------- Kafka

kafka() { docker run --rm -i "$KAFKA_IMG" "$@"; }

offsets_brutos() {
  kafka kafka-get-offsets --bootstrap-server "$KAFKA_BROKER" --topic "$TOPICOS_RE" 2>/dev/null \
    | awk -F: 'NF >= 3' | sort
}
somar() { awk -F: '{ s[$1] += $NF } END { for (t in s) print t, s[t] }' "$1" | sort; }

delta() {   # delta <tópico> <antes> <depois>
  local a d
  a=$(somar "$2" | awk -v t="$1" '$1 == t { print $2 }')
  d=$(somar "$3" | awk -v t="$1" '$1 == t { print $2 }')
  echo $(( ${d:-0} - ${a:-0} ))
}

ler_novas() {   # ler_novas <tópico> <antes> <depois> <arquivo> (no máximo 200 por partição)
  local topico=$1 antes=$2 depois=$3 arq=$4 part ini fim n
  : > "$arq"
  while IFS=: read -r _ part ini; do
    fim=$(awk -F: -v t="$topico" -v p="$part" '$1 == t && $2 == p { print $3 }' "$depois")
    n=$(( ${fim:-0} - ini ))
    (( n > 0 )) || continue
    (( n > 200 )) && n=200
    kafka kafka-console-consumer --bootstrap-server "$KAFKA_BROKER" --topic "$topico" \
      --partition "$part" --offset "$ini" --max-messages "$n" --timeout-ms 20000 >> "$arq" 2>/dev/null || true
  done < <(awk -F: -v t="$topico" '$1 == t' "$antes")
}

# Grupo com consumidor ativo no broker? (imprime o número de membros)
membros_do_grupo() {
  kafka kafka-consumer-groups --bootstrap-server "$KAFKA_BROKER" --describe --group "$1" --members 2>/dev/null \
    | awk 'NR > 1 && $1 == "'"$1"'" { n++ } END { print n + 0 }'
}

# ---------------------------------------------------------------- teste

declare -a RES=()
registrar() { RES+=("$1|$2|$3|$4"); }

testar() {
  etapa "Conferindo"
  aceite_conferir a6 s6
  checar_broker_base
  base_de_pe || erro "a $BASE (I4 + P4 simulado) não está de pé: ./a6.sh subir"
  local c6 cs ci cp
  c6=$(container_de "$PROJETO" a6); cs=$(container_de "$PROJETO" s6)
  ci=$(container_de "ods-$BASE" i4); cp=$(container_de "ods-$BASE" p4-sim)
  esperar_log s6 'S6 ouvindo' 60 || erro "o S6 não está ouvindo (./a6.sh log s6)"
  esperar_http "$URL_A6/" 60 || erro "o A6 não responde em $URL_A6"
  docker logs "$ci" 2>&1 | grep 'Aguardando frames' >/dev/null || erro "o I4 da $BASE ainda não lê o P4 simulado ($BASE_DIR/$BASE.sh log)"
  ok "A6, S6 e I4 prontos"

  local ts; ts=$(date +%Y%m%d-%H%M%S)
  local rel="resultados/aceite-a6-$ts.txt" pasta="resultados/aceite-a6-$ts"
  mkdir -p "$pasta"
  local r6a rsa t0 ram_antes
  r6a=$(docker inspect -f '{{.RestartCount}}' "$c6"); rsa=$(docker inspect -f '{{.RestartCount}}' "$cs")
  ram_antes=$(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo)
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  offsets_brutos > "$pasta/offsets-0.txt"
  [[ -s "$pasta/offsets-0.txt" ]] || erro "não consegui contar as mensagens em $KAFKA_BROKER"

  # ---- 1. português -> Libras: A6 -> S6 real -> A6
  etapa "Pedindo ao A6: \"$A6_TESTE_TEXTO\""
  local trad mid glosas tela_ref limite
  trad=$(pedir_traducao "$A6_TESTE_TEXTO" "$pasta/traducao.json") || trad="RESPOSTA_INVALIDA"
  mid=$(awk '$1 == "MID" { print $2 }' <<<"$trad"); glosas=$(sed -n 's/^GLOSAS //p' <<<"$trad")
  tela_ref=$(awk '$1 == "TELA" { print $3 }' <<<"$trad")
  echo "  comando ${mid:-?} · glosas: ${glosas:-?}"
  limite=$((SECONDS + A6_TESTE_S6_S))
  until docker logs --since "$t0" "$c6" 2>&1 | grep 'S6 -> A6: REPLY DE SÍNTESE' >/dev/null; do
    (( SECONDS < limite )) || break
    sleep 2
  done
  sleep 3
  offsets_brutos > "$pasta/offsets-1.txt"
  ler_novas ods.s6.synthesis.command "$pasta/offsets-0.txt" "$pasta/offsets-1.txt" "$pasta/s6.command.jsonl"
  ler_novas ods.s6.synthesis.reply "$pasta/offsets-0.txt" "$pasta/offsets-1.txt" "$pasta/s6.reply.jsonl"
  local saida_c
  saida_c=$(docker run --rm --network none --entrypoint python -e PYTHONPATH=/app \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$ODS_DIR_APP/$pasta:/p3/msgs:ro" \
    "ods-s6:$S6_REF" -u /p3/contrato/validar_s6.py /p3/msgs/s6.command.jsonl /p3/msgs/s6.reply.jsonl "${mid:--}" 2>&1) || true
  echo "$saida_c" > "$pasta/contrato-s6.txt"
  local ca cv cprod cerr ra rv rprod rstat rref rfr runk rerr
  read -r _ ca cv cprod cerr <<<"$(grep '^COMANDO ' <<<"$saida_c" || echo "COMANDO 0 0 - validador_não_rodou")"
  read -r _ ra rv rprod rstat rref rfr runk rerr <<<"$(grep '^RESPOSTA ' <<<"$saida_c" || echo "RESPOSTA 0 0 - - - - - validador_não_rodou")"

  # ---- 2. vídeo -> I4 -> A6
  etapa "Tocando $A6_TESTE_VIDEO no P4 simulado da $BASE"
  local t1 tocou=0
  t1=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  tocar "$A6_TESTE_VIDEO" || erro "não consegui pedir o vídeo ao P4 simulado"
  etapa "Esperando o vídeo terminar (no ritmo dele) e mais ${A6_TESTE_FOLGA_S}s"
  limite=$((SECONDS + 900))
  while (( SECONDS < limite )); do
    docker logs --since "$t1" "$cp" 2>&1 | grep "^\[P4-sim\] fim de $A6_TESTE_VIDEO" >/dev/null && { tocou=1; break; }
    sleep 5
  done
  sleep "$A6_TESTE_FOLGA_S"
  offsets_brutos > "$pasta/offsets-2.txt"
  local d_sinal d_marc no_a6 descart qwen_ok qwen_err qwen_t1
  d_sinal=$(delta ods.i4.sign "$pasta/offsets-1.txt" "$pasta/offsets-2.txt")
  d_marc=$(delta ods.i4.facial_marker "$pasta/offsets-1.txt" "$pasta/offsets-2.txt")
  # O A6 chama a API Qwen3 ANTES de registrar cada sinal do I4 (evaluate_incoming_i4_sign, dentro do
  # laço do consumidor; QWEN3_TIMEOUT 60 s por tentativa, mais novas tentativas em 429/503): espera
  # o "I4 -> A6" aparecer por até A6_TESTE_A6I_S.
  no_a6=0
  if (( d_sinal > 0 )); then
    limite=$((SECONDS + ${A6_TESTE_A6I_S:-180}))
    while :; do
      no_a6=$(docker logs --since "$t1" "$c6" 2>&1 | grep -c 'I4 -> A6: SINAL EM TEMPO REAL' || true)
      (( no_a6 >= d_sinal || SECONDS >= limite )) && break
      (( no_a6 > 0 )) || echo "  $d_sinal sinal(is) publicados pelo I4; o A6 ainda não os registrou (espera a API Qwen3?)…"
      sleep 10
    done
  fi
  docker logs --since "$t0" "$c6" > "$pasta/a6.log" 2>&1 || true
  docker logs --since "$t0" "$cs" > "$pasta/s6.log" 2>&1 || true
  docker logs --since "$t1" "$ci" > "$pasta/i4.log" 2>&1 || true
  docker logs --since "$t1" "$cp" > "$pasta/p4-sim.log" 2>&1 || true
  qwen_t1=$(docker logs --since "$t1" "$c6" 2>&1 | grep -c '^\[QWEN3\]' || true)
  descart=$(grep -c 'mensagem descartada' "$pasta/a6.log" || true)
  qwen_ok=$(grep -c '^\[QWEN3\] Frase em português' "$pasta/a6.log" || true)
  qwen_err=$(grep -m1 '^\[QWEN3\] Erro' "$pasta/a6.log" | cut -c1-140 || true)

  # ---- 3. estado no fim
  local e6 es r6d rsd ga gs ram_depois codigo_web lex
  e6=$(docker inspect -f '{{.State.Status}}' "$c6"); es=$(docker inspect -f '{{.State.Status}}' "$cs")
  r6d=$(docker inspect -f '{{.RestartCount}}' "$c6"); rsd=$(docker inspect -f '{{.RestartCount}}' "$cs")
  ga=$(membros_do_grupo A6-libras-correcao); gs=$(membros_do_grupo "$S6_GROUP_ID")
  codigo_web=$(curl -s -o /dev/null -m 5 -w '%{http_code}' "$URL_A6/" || true)
  lex=$(lexico_do_a6)
  ram_depois=$(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo)

  # ---- avaliação
  if [[ "$e6" == running && "$es" == running ]] && (( r6d == r6a && rsd == rsa )); then
    registrar T-A6C PASSOU "A6 e S6 contínuos, sem reinício" "running; RestartCount a6 $r6a, s6 $rsa"
  else registrar T-A6C FALHOU "A6 e S6 contínuos, sem reinício" "a6 $e6 ($r6a → $r6d), s6 $es ($rsa → $rsd)"; fi
  if [[ "$codigo_web" == 200 ]] && (( lex > 0 )); then registrar T-A6W PASSOU "tradutor no ar, léxico carregado" "HTTP 200 em :${A6_PORTA:-8086}; $lex sinais no léxico"
  else registrar T-A6W FALHOU "tradutor no ar, léxico carregado" "HTTP $codigo_web; $lex sinais no léxico"; fi
  if (( ga > 0 && gs > 0 )); then registrar T-GRP PASSOU "consumidores do A6 e do S6 no broker" "A6-libras-correcao $ga, $S6_GROUP_ID $gs membro(s)"
  else registrar T-GRP FALHOU "consumidores do A6 e do S6 no broker" "A6-libras-correcao $ga, $S6_GROUP_ID $gs membro(s)"; fi
  if (( ca == 1 && cv == 1 )); then registrar T-A6S PASSOU "A6 publicou o comando ao S6" "$mid · glosas $glosas · producer $cprod"
  elif (( ca == 1 )); then registrar T-A6S FALHOU "A6 publicou o comando ao S6" "comando fora do contrato da INV-2: $cerr"
  else registrar T-A6S FALHOU "A6 publicou o comando ao S6" "${mid:-sem resposta do A6} · $cerr"; fi
  if (( ra == 1 && rv == 1 )) && [[ "$rprod" == S6 && "$rstat" == OK ]]; then
    registrar T-S6 PASSOU "S6 real respondeu (correlation_id, contrato)" "$rref · $rfr quadros · desconhecidas: $runk"
  elif (( ra == 1 )); then registrar T-S6 FALHOU "S6 real respondeu (correlation_id, contrato)" "producer $rprod, status $rstat, válida $rv: $rerr"
  else registrar T-S6 FALHOU "S6 real respondeu (correlation_id, contrato)" "$rerr (./a6.sh log s6)"; fi
  if [[ -n "$rref" && "$rref" != - ]] && grep -qF "Trajetória: $rref" "$pasta/a6.log"; then
    registrar T-A6R PASSOU "A6 consumiu a resposta do S6 real" "log do A6: Trajetória: $rref"
  elif [[ -z "$rref" || "$rref" == - ]]; then registrar T-A6R FALHOU "A6 consumiu a resposta do S6 real" "sem resposta do S6 para conferir"
  else registrar T-A6R FALHOU "A6 consumiu a resposta do S6 real" "sem 'Trajetória: $rref' no log do A6"; fi
  if [[ -n "$rref" && "$rref" != - && "$tela_ref" == "$rref" ]]; then
    registrar T-A6M PASSOU "a tela mostra a trajetória do S6 real" "$tela_ref"
  else registrar T-A6M AVISO "a tela mostra a trajetória do S6 real" "a tela usou o S6 SIMULADO do A6 (${tela_ref:-?}); real: ${rref:-?} (defeito do A6)"; fi
  if (( tocou )); then registrar T-P4S PASSOU "P4 simulado tocou o vídeo" "$(grep -m1 '^\[P4-sim\] fim de ' "$pasta/p4-sim.log" | cut -c1-100)"
  else registrar T-P4S FALHOU "P4 simulado tocou o vídeo" "sem 'fim de $A6_TESTE_VIDEO' no log do p4-sim em 15 min"; fi
  if (( d_sinal > 0 )); then registrar T-I4 PASSOU "I4 publicou sinais do vídeo" "$d_sinal ods.i4.sign, $d_marc ods.i4.facial_marker"
  else registrar T-I4 FALHOU "I4 publicou sinais do vídeo" "nenhum ods.i4.sign novo ($BASE_DIR/$BASE.sh sinais)"; fi
  if (( no_a6 > 0 )); then registrar T-A6I PASSOU "A6 recebeu os sinais do I4" "$no_a6 sinal(is) no log do A6"
  elif (( d_sinal > 0 && qwen_t1 == 0 )); then
    registrar T-A6I FALHOU "A6 recebeu os sinais do I4" "nenhum 'I4 -> A6' em ${A6_TESTE_A6I_S:-180}s ($d_sinal publicados) e nenhuma linha [QWEN3]: o A6 ainda esperava a API Qwen3 (chamada antes do registro do sinal)"
  else registrar T-A6I FALHOU "A6 recebeu os sinais do I4" "nenhum 'I4 -> A6' no log do A6 ($d_sinal publicados; $qwen_t1 linha(s) [QWEN3])"; fi
  if (( descart == 0 )); then registrar T-A6D PASSOU "A6 não descartou mensagens" "0 'mensagem descartada'"
  else registrar T-A6D FALHOU "A6 não descartou mensagens" "$descart; 1ª: $(grep -m1 'mensagem descartada' "$pasta/a6.log" | cut -c1-120)"; fi
  if (( qwen_ok > 0 )); then registrar T-QW PASSOU "frase em português (API Qwen3)" "$qwen_ok frase(s)"
  elif [[ -n "$qwen_err" ]]; then registrar T-QW AVISO "frase em português (API Qwen3)" "$qwen_err"
  else registrar T-QW AVISO "frase em português (API Qwen3)" "nenhuma frase fechada no teste"; fi

  # ---- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build a6 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · A6 ${A6_REF:0:7}, S6 ${S6_REF:0:7}, I4 $(cd "$BASE_DIR" && sed -n 's/^I4_REF=\(.......\).*/\1/p' "$BASE.env") ($BASE) · texto \"$A6_TESTE_TEXTO\" · vídeo $A6_TESTE_VIDEO · desde $t0"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-46s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Sinais que o A6 recebeu do I4 (o texto depende do modelo geral do I4, que acerta pouco ao vivo):"
    grep -E "Glosa recebida|FIM DE FRASE|Sinais recebidos na ordem" "$pasta/a6.log" | head -20 | sed 's/^.*a6\.libras\.kafka: */  /'
    grep -A1 '^\[QWEN3\] Frase em português' "$pasta/a6.log" | grep -v '^\[QWEN3\]\|^--' | head -5 | sed 's/^/  frase: /'
    echo
    echo "Mensagens por tópico, todas as origens (antes → depois):"
    join -a1 -a2 -e 0 -o 0,1.2,2.2 <(somar "$pasta/offsets-0.txt") <(somar "$pasta/offsets-2.txt") \
      | awk '{ printf "  %-28s %8s → %8s\n", $1, $2, $3 }'
    echo
    echo "Resumo: PASSOU $pa, FALHOU $f, AVISO $a"
  } | tee "$rel"
  echo
  echo "Relatório: $ODS_DIR_APP/$rel (mensagens e logs em $pasta/)"
  (( f == 0 ))
}

# ---------------------------------------------------------------- suítes das equipes (./a6.sh repos)

# O que existe de teste nos repositórios da cadeia (conferido em 03/12/2026):
#   S6 (s6 6cac9d6): nenhum teste no repositório. Os testes unitários do S6 ficaram no repositório
#      do I4 (tests/test_s6_*.py, de quando o S6 morava lá) e importam o pacote "s6": aqui rodam
#      contra o clone do s6, montado como pacote, dentro da imagem do S6 (sem editar nada).
#   A6 (a6 f9bd2d8): sem testes unitários. O testar_com_s6.py da APL-2 é teste de INTEGRAÇÃO: manda
#      um comando ao S6 real pelo Kafka e espera a resposta; sai sempre com 0, então o resultado vem
#      da saída. Roda na imagem do A6 (o script não está nela: vai montado do clone).
#   I4 (i4, inf_i4): suíte tests/ da INV-2, pelo ../inf_i4/inf_i4.sh repos.
#   I5 (i5, inf_i5): fora da cadeia pelo código (o A6 não consome I5; a 6c o lista). A suíte tests/ da
#      VER-4 roda dentro da imagem ods-i5-gpu:<I5_REF> da build inf_i5 (os testes vão na imagem, no
#      mesmo commit), em CPU, sem GPU e sem Kafka. Pedido do usuário (03/12/2026).
# O pytest é instalado no /tmp do container a cada vez (precisa de internet na placa).

ref_da_base() { sed -n "s/^$1=//p" "$BASE_DIR/$BASE.env" | tail -1; }
ref_de() { sed -n "s/^$2=//p" "$ODS_DIR_BUILDS/$1/$1.env" | tail -1; }   # ref_de <build> <VAR>

conferir_clone() {   # conferir_clone <repo> <commit>: avisa se o clone não está no commit fixado
  local h; h=$(git --no-optional-locks -C "$SRC_DIR/$1" rev-parse HEAD 2>/dev/null || echo '?')
  [[ "$h" == "$2" ]] || echo "AVISO: o clone $SRC_DIR/$1 está em ${h:0:7}, não no commit fixado ${2:0:7}"
}

resumo_pytest() { grep -E '[0-9]+ (passed|failed|error|errors|skipped)|no tests ran|Interrupted' "$1" | tail -1; }

veredito_pytest() {   # veredito_pytest <saída> → PASSOU|FALHOU|BLOQUEADO
  local r; r=$(resumo_pytest "$1")
  if [[ -z "$r" ]]; then echo BLOQUEADO
  elif grep -E 'failed|error|Interrupted|no tests ran' <<<"$r" >/dev/null; then echo FALHOU
  else echo PASSOU; fi
}

suite_s6() {
  local img="ods-s6:$S6_REF" i4ref f args=()
  i4ref=$(ref_da_base I4_REF)
  docker image inspect "$img" >/dev/null 2>&1 || { echo "falta a imagem $img (./a6.sh subir)"; return 0; }
  [[ -d "$SRC_DIR/s6" && -d "$SRC_DIR/i4/tests" ]] || { echo "faltam os clones $SRC_DIR/s6 e/ou $SRC_DIR/i4 (./a6.sh subir)"; return 0; }
  conferir_clone s6 "$S6_REF"; conferir_clone i4 "$i4ref"
  for f in "$SRC_DIR"/i4/tests/test_s6_*.py; do
    [[ -f "$f" ]] && args+=(-v "$f:/r/tests/$(basename "$f"):ro")
  done
  (( ${#args[@]} )) || { echo "o i4 não tem tests/test_s6_*.py"; return 0; }
  echo "testes: $(cd "$SRC_DIR/i4/tests" && echo test_s6_*.py) (i4 ${i4ref:0:7}) · código: s6 ${S6_REF:0:7}"
  docker run --rm "${args[@]}" -v "$SRC_DIR/s6:/r/pkg/s6:ro" -w /r \
    -e PYTHONDONTWRITEBYTECODE=1 -e PYTHONPATH=/r/pkg:/r/pkg/s6:/tmp/pt \
    --entrypoint sh "$img" -c \
    'pip install -q --no-cache-dir --target /tmp/pt pytest >/dev/null 2>&1 || { echo "não instalei o pytest (sem rede?)"; exit 3; }
     python -c "import numpy, pandas, pyarrow; print(\"versões: numpy\", numpy.__version__, \"· pandas\", pandas.__version__, \"· pyarrow\", pyarrow.__version__)"
     exec python -m pytest -p no:cacheprovider -q -rfE tests' 2>&1 | tail -30
}

suite_a6() {   # suite_a6 <pasta>
  local img="ods-a6:$A6_REF" script="$SRC_DIR/a6/testar_com_s6.py" pasta=$1 saida cid
  docker image inspect "$img" >/dev/null 2>&1 || { echo "falta a imagem $img (./a6.sh subir)"; return 0; }
  [[ -f "$script" ]] || { echo "sem $script"; return 0; }
  rodando "$PROJETO" s6 || { echo "o S6 não está rodando (./a6.sh subir): o teste de integração precisa dele"; return 0; }
  conferir_clone a6 "$A6_REF"
  echo "testar_com_s6.py --frase \"$A6_TESTE_TEXTO\" --timeout $A6_TESTE_S6_S · broker $KAFKA_BROKER"
  offsets_brutos > "$pasta/a6-offsets-1.txt"
  saida=$(docker run --rm -v "$script:/app/testar_com_s6.py:ro" -w /app \
    -e PYTHONDONTWRITEBYTECODE=1 -e KAFKA_BOOTSTRAP_SERVERS="$KAFKA_BROKER" \
    "$img" python testar_com_s6.py --frase "$A6_TESTE_TEXTO" --timeout "$A6_TESTE_S6_S" 2>&1 || true)
  grep -vE '^%[0-9]\|' <<<"$saida" \
    | grep -E '^ ?\[|^ ->|correlation_id|"status"|trajectory_ref|unknown_signs|Erro|Error|Traceback|^[A-Za-z]+Error' || true
  # O script assina a resposta com "latest" e um poll de 1 s antes de mandar o comando: se a partição
  # ainda não estava atribuída, ele perde a resposta. Confere no Kafka se o S6 respondeu ao comando dele.
  cid=$(grep -oE 'correlation_id=[0-9a-f-]{36}' <<<"$saida" | head -n1 | cut -d= -f2 || true)
  [[ -n "$cid" ]] || return 0
  offsets_brutos > "$pasta/a6-offsets-2.txt"
  ler_novas ods.s6.synthesis.reply "$pasta/a6-offsets-1.txt" "$pasta/a6-offsets-2.txt" "$pasta/a6-respostas.jsonl"
  if grep -F "\"correlation_id\": \"$cid\"" "$pasta/a6-respostas.jsonl" >/dev/null \
     || grep -F "\"correlation_id\":\"$cid\"" "$pasta/a6-respostas.jsonl" >/dev/null; then
    echo "CONFERÊNCIA NO KAFKA: o S6 respondeu ao comando $cid (ods.s6.synthesis.reply)"
  else
    echo "CONFERÊNCIA NO KAFKA: nenhuma resposta do S6 ao comando $cid"
  fi
}

suite_i5() {
  local ref img
  ref=$(ref_de inf_i5 I5_REF); img="ods-i5-gpu:$ref"
  [[ -n "$ref" ]] || { echo "sem I5_REF em ../inf_i5/inf_i5.env"; return 0; }
  docker image inspect "$img" >/dev/null 2>&1 || { echo "falta a imagem $img (construída pela build inf_i5: ../inf_i5/inf_i5.sh subir)"; return 0; }
  echo "testes: tests/ do i5 ${ref:0:7}, dentro da imagem $img (CPU; sem GPU e sem Kafka)"
  # --entrypoint "": sem o aviso "== CUDA ==" da base l4t e sem o run.sh do I5
  docker run --rm --entrypoint "" -w /app -e PYTHONDONTWRITEBYTECODE=1 -e PYTHONPATH=/app:/tmp/pt "$img" sh -c \
    'pip3 install -q --no-cache-dir --target /tmp/pt pytest >/dev/null 2>&1 || { echo "não instalei o pytest (sem rede?)"; exit 3; }
     python3 -c "import numpy, scipy, onnxruntime; print(\"versões: numpy\", numpy.__version__, \"· scipy\", scipy.__version__, \"· onnxruntime\", onnxruntime.__version__)"
     for m in librosa torch; do python3 -c "import $m" 2>/dev/null && echo "$m: instalado" || echo "$m: ausente na imagem"; done
     exec python3 -m pytest -p no:cacheprovider -q -rfE tests' 2>&1 | tail -30
}

veredito_a6() {
  if grep -F 'SUCESSO TOTAL' "$1" >/dev/null; then echo PASSOU
  elif grep -F 'REPLY RECEBIDA' "$1" >/dev/null; then echo AVISO
  elif grep -F 'CONFERÊNCIA NO KAFKA: o S6 respondeu' "$1" >/dev/null; then echo AVISO_SCRIPT
  elif grep -F 'Tempo esgotado' "$1" >/dev/null; then echo FALHOU
  else echo BLOQUEADO; fi
}

repos() {
  local so=${1:-todos}
  case "$so" in todos|s6|a6|i4|i5) ;; *) erro "uso: ./a6.sh repos [s6|a6|i4|i5]" ;; esac
  mkdir -p resultados
  local ts pasta rel v_s6=- v_a6=- v_i4=- v_i5=-
  ts=$(date +%Y%m%d-%H%M%S); pasta="resultados/repos-a6-$ts"; rel="$pasta.txt"
  mkdir -p "$pasta"
  echo "Suítes da cadeia do A6 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)" | tee "$rel"

  if [[ "$so" == todos || "$so" == s6 ]]; then
    etapa "R-S6: testes unitários do S6 (tests/test_s6_* do repositório i4) na imagem ods-s6" | tee -a "$rel"
    suite_s6 | tee "$pasta/s6.txt" | tee -a "$rel" || true
    v_s6=$(veredito_pytest "$pasta/s6.txt")
  fi
  if [[ "$so" == todos || "$so" == a6 ]]; then
    etapa "R-A6: integração da APL-2 (testar_com_s6.py: A6 -> S6 real pelo Kafka) na imagem ods-a6" | tee -a "$rel"
    suite_a6 "$pasta" | tee "$pasta/a6.txt" | tee -a "$rel" || true
    v_a6=$(veredito_a6 "$pasta/a6.txt")
  fi
  if [[ "$so" == todos || "$so" == i4 ]]; then
    etapa "R-I4: suíte tests/ da INV-2 (../inf_i4/inf_i4.sh repos)" | tee -a "$rel"
    "$BASE_DIR/$BASE.sh" repos 2>&1 | tee "$pasta/i4.txt" | tee -a "$rel" || true
    v_i4=$(veredito_pytest "$pasta/i4.txt")
  fi
  if [[ "$so" == todos || "$so" == i5 ]]; then
    etapa "R-I5: suíte tests/ da VER-4 na imagem ods-i5-gpu da inf_i5 (fora da cadeia pelo código)" | tee -a "$rel"
    suite_i5 | tee "$pasta/i5.txt" | tee -a "$rel" || true
    v_i5=$(veredito_pytest "$pasta/i5.txt")
  fi

  {
    echo
    echo "Resumo"
    [[ "$v_s6" == - ]] || echo "  R-S6  $v_s6  $(resumo_pytest "$pasta/s6.txt")"
    [[ "$v_a6" == - ]] || echo "  R-A6  ${v_a6%_SCRIPT}  $(case $v_a6 in PASSOU) echo 'resposta do S6 recebida e avaliada pelo A6';; AVISO) echo 'resposta recebida, com sinais desconhecidos';; AVISO_SCRIPT) echo 'o S6 respondeu (conferido no Kafka), mas o script do A6 perdeu a resposta: ele assina o tópico com "latest" e um poll de 1 s antes de mandar o comando (defeito do script da APL-2)';; FALHOU) echo 'o S6 não respondeu ao comando do script (conferido no Kafka)';; *) echo 'não rodou (veja acima)';; esac)"
    [[ "$v_i4" == - ]] || echo "  R-I4  $v_i4  $(resumo_pytest "$pasta/i4.txt")"
    [[ "$v_i5" == - ]] || echo "  R-I5  $v_i5  $(resumo_pytest "$pasta/i5.txt")"
  } | tee -a "$rel"
  echo; echo "Relatório: $ODS_DIR_APP/$rel"
}

# ---------------------------------------------------------------- estado

status() {
  dc ps -a --format 'table {{.Service}}\t{{.State}}\t{{.Status}}'
  echo
  local c
  for c in "$PROJETO a6" "$PROJETO s6" "ods-$BASE i4" "ods-$BASE p4-sim"; do
    read -r p s <<<"$c"; c=$(container_de "$p" "$s")
    if [[ -n "$c" ]]; then echo "$s ($p): $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c")"
    else echo "$s ($p): ausente"; fi
  done
  echo "Consumidores no broker: A6-libras-correcao $(membros_do_grupo A6-libras-correcao), $S6_GROUP_ID $(membros_do_grupo "$S6_GROUP_ID") · tradutor http://$JETSON_IP:${A6_PORTA:-8086}"
  echo "Memória disponível: $(awk '/^MemAvailable/ {print int($2/1024)}' /proc/meminfo) MB"
  echo; df -h /; echo
  docker ps -a --filter name="^${KAFKA_CONTAINER:-kafka}\$" --format 'Kafka da turma na placa: {{.Status}}'
  echo "Kafka da build: $KAFKA_BROKER ($([[ -f a6.local.env ]] && echo 'do a6.local.env' || echo 'do a6.env')); $BASE: $(broker_da_base 2>/dev/null || echo '?')"
  local rel
  # shellcheck disable=SC2012
  rel=$(ls -t resultados/aceite-a6-*.txt 2>/dev/null | head -1 || true)
  [[ -n "$rel" ]] && { echo; echo "Último teste ($rel):"; grep '^Resumo' "$rel"; }
  return 0
}

case "${1:-subir}" in
  subir)    subir_base; ods_principal subir "${2:-}" ;;
  tocar)    shift; tocar "$@" ;;
  traduzir) shift; traduzir "$*" ;;
  repos)    shift; repos "${1:-todos}" ;;
  log)      shift; dc logs -f --tail 50 "${1:-a6}" ;;
  parar)    ods_principal parar; echo "A $BASE (I4 + P4 simulado) continua de pé: $BASE_DIR/$BASE.sh parar" ;;
  *)        ods_principal "$@" ;;
esac
