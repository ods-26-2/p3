#!/usr/bin/env bash
# inf_a1.sh — build "inf_a1": I8 contínuo (modelo real, i8-serve da VER-1) para o A1 da nuvem (P3 / SIS-1).
#
#   ./inf_a1.sh              o mesmo que ./inf_a1.sh subir
#   ./inf_a1.sh subir        confere a placa, baixa o código, constrói o que falta, sobe o i8 e copia o
#                                  vídeo do I8 para VIDEO_DIR/I8_VIDEO_ARQ
#   ./inf_a1.sh subir --reconstruir   reconstrói a imagem
#   ./inf_a1.sh testar       pede ao I1 da inf_a4 uma sessão VER1 com o vídeo do I8 e confere: I8 sem
#                                  reinício, detecções de peça, eventos do I8 na sessão, contrato pelo
#                                  validador do A1 (consumidor), resultados, LATÊNCIA na placa (I1 → I8 pelo
#                                  Kafka e benchmark do I8 na imagem) → resultados/aceite-inf_a1-*.txt
#   ./inf_a1.sh i1 [QUADROS] pede ao I1 da inf_a4 uma sessão VER1 com o vídeo do I8 (é o que faz o A1
#                                  receber eventos: sem sessão, o I8 fica esperando)
#   ./inf_a1.sh latencia     só o benchmark do I8 na imagem (CPU da placa, I8_BENCH_REPETICOES vezes)
#   ./inf_a1.sh video        copia de novo o vídeo do I8 (commit fixado) para VIDEO_DIR
#   ./inf_a1.sh contar       mensagens no tópico do A1, em ods.i1.detections e em ods.i1.command
#   ./inf_a1.sh log [i8]     acompanha o log do I8 (Ctrl+C para sair)
#   ./inf_a1.sh status       container, eventos publicados e descartados, disco e Kafka
#   ./inf_a1.sh parar        derruba a build
#
# Desde 03/12/2026: o I8 é o serviço real da VER-1 (modelo da sprint 4, caixas de papelão, CPU), em
# ods.i8.piece_analysis (contrato 1.0 da B1). Os eventos de exemplo sintéticos saíram.
# Kafka: o da nuvem (KAFKA_BROKER do .env; o da placa só por inf_a1.local.env). O container
# "kafka" da placa tem de continuar rodando: a build confere e avisa, e nunca o para.
# Convive com a inf_a2, a inf_a4 e a inf_a8 (aplicações da nuvem) no ./ods.sh trocar.
# Para remover a build da placa: ./limpar.sh (veja ./limpar.sh --help)
# Guardar a imagem no notebook e subir de lá (rodam NO NOTEBOOK): ./guardar-no-notebook.sh e
#   ./subir-do-notebook.sh [pasta]
# Guia: validacao/inf_a1/GUIA-BUILD-INF-A1.md
APP=inf_a1
SEGREDOS=()
ETAPAS=("i8")
ONESHOT=(kafka-topicos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

I1_COMMAND_TOPIC=${I1_COMMAND_TOPIC:-ods.i1.command}
I1_TOPICO=ods.i1.detections
TOPICOS_RE="^(${I8_TOPICO//./\\.}|${I1_TOPICO//./\\.}|${I1_COMMAND_TOPIC//./\\.})\$"
MAX_MSGS=${MAX_MSGS:-3000}
IMAGEM_I8="ods-i8-servico:$I8_REF"
VIDEO_NO_REPO=dataset/real/VER1/VER1.mp4
# Recorte de uma caixa do vídeo (caixa T4, do split de teste da VER-1) para o benchmark
BENCH_IMAGEM=${BENCH_IMAGEM:-/repo/dataset/real/video/T4_f150.jpg}

# O container do serviço que está RODANDO; se nenhum roda, o mais novo. Pode haver mais de um container
# do mesmo serviço (um parado ficou para trás): "docker ps -aq | head -1" pegava às vezes o parado (03/12/2026).
container_de() {   # container_de <projeto> <serviço>
  local f=(--filter label=com.docker.compose.project="$1" --filter label=com.docker.compose.service="$2")
  # awk lê tudo: com "head -1" o 2º docker ps morria com SIGPIPE e, com pipefail, o script saía calado
  { docker ps -q "${f[@]}"; docker ps -aq "${f[@]}"; } | awk 'NR == 1'
}
container_i8() { container_de "$PROJETO" i8; }
container_i1() { container_de ods-inf_a4 i1; }

# ---------------------------------------------------------------- conferências

checar_kafka_local() {
  local c=${KAFKA_LOCAL_CONTAINER:-kafka} estado
  estado=$(docker ps -a --filter name="^${c}\$" --format '{{.Status}}' || true)
  if [[ -z "$estado" ]]; then aviso "o container '$c' (Kafka da turma na placa) não existe nesta placa"
  elif [[ "$estado" == Up* ]]; then ok "Kafka da turma na placa ('$c') rodando: $estado"
  else aviso "o Kafka da turma na placa ('$c') está PARADO ($estado). Ele tem de ficar de pé.
  Avise o grupo dono; para religar: docker start $c"; fi
}

checar_entradas() {
  checar_kafka_local
  [[ -d "$VIDEO_DIR" ]] || erro "falta a pasta de vídeos $VIDEO_DIR (crie com: ../i1/i1.sh videos)"
  [[ -w "$VIDEO_DIR" ]] || erro "sem permissão de escrita em $VIDEO_DIR (o vídeo do I8 é copiado para lá). Uma vez só: sudo chown $(id -un) $VIDEO_DIR"
  # A taxonomia vem do clone do A1 (o preparar-codigo.sh, logo depois, clona na 1ª vez)
  local tax="$SRC_DIR/a1/shared/artifacts/defect-taxonomy/$I8_TAXONOMIA_VERSAO"
  if [[ -d "$SRC_DIR/a1" ]]; then entrada_pasta "$tax" "taxonomia do A1" "o I8 recusa subir sem ela"; fi
  return 0
}

# Vídeo do I8 NO COMMIT FIXADO (git show: vale mesmo se outra build moveu o clone SRC_DIR/i8) →
# VIDEO_DIR/I8_VIDEO_ARQ. O I8 abre o vídeo só na 1ª detecção: copiar depois do "up" basta.
copiar_video() {
  local alvo="$VIDEO_DIR/$I8_VIDEO_ARQ" tmp
  [[ -d "$SRC_DIR/i8" ]] || erro "sem o clone $SRC_DIR/i8 (./preparar-codigo.sh)"
  tmp=$(mktemp "$VIDEO_DIR/.i8-video.XXXXXX")
  git --no-optional-locks -C "$SRC_DIR/i8" show "$I8_REF:$VIDEO_NO_REPO" > "$tmp" \
    || { rm -f "$tmp"; erro "não achei $VIDEO_NO_REPO no I8 ${I8_REF:0:7}"; }
  if cmp -s "$tmp" "$alvo"; then
    rm -f "$tmp"; ok "vídeo do I8 em $alvo (igual ao do ${I8_REF:0:7})"
  else
    chmod 644 "$tmp" && mv -f "$tmp" "$alvo"; ok "vídeo do I8 copiado: $VIDEO_NO_REPO (${I8_REF:0:7}) → $alvo"
  fi
}

pos_subida() {
  etapa "I8 contínuo"
  copiar_video
  echo "  i8-serve (modelo ${I8_NORMAL_MODEL%.json}, CPU): ods.i1.detections (peca, source_id $I8_SOURCE_ID)"
  echo "    → $I8_TOPICO em $KAFKA_BROKER"
  echo "  O A1 só recebe eventos quando o I1 roda o vídeo do I8: ./inf_a1.sh i1 (ou ./inf_a1.sh testar)"
  echo "  acompanhe: ./inf_a1.sh log"
  [[ -n "$(container_i1)" ]] || aviso "a inf_a4 não está de pé: sem ela o ./inf_a1.sh i1 não tem quem atenda (../inf_a4/inf_a4.sh)"
  return 0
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
  printf '%-40s %s\n' TÓPICO MENSAGENS
  somar "$tmp" | awk '{ printf "%-40s %s\n", $1, $2 }'
  rm -f "$tmp"
}

# I1 da inf_a4 (sob demanda): VER1 com o vídeo do I8 e o source_id que o I8 filtra. Mesmo broker obrigatório.
# Deixa em SESSAO o session_id (UUID v4) mandado no START.
SESSAO=""
pedir_i1() {   # pedir_i1 [QUADROS]
  local quadros=${1:-$INF_I1_QUADROS} c broker_i1
  [[ "$quadros" =~ ^[0-9]+$ ]] || erro "QUADROS deve ser um número (recebi '$quadros')"
  c=$(container_i1)
  if [[ -z "$c" ]]; then
    aviso "o I1 da inf_a4 não está nesta placa: o pedido fica no tópico (o I1 lê só pedidos novos).
  Para subir: ../inf_a4/inf_a4.sh"
  else
    broker_i1=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$c" | sed -n 's/^ODS_KAFKA_BROKER=//p')
    [[ -z "$broker_i1" || "$broker_i1" == "$KAFKA_BROKER" ]] \
      || erro "o I1 da inf_a4 usa o Kafka $broker_i1 e esta build, $KAFKA_BROKER: o pedido não chegaria."
  fi
  [[ -f "$VIDEO_DIR/$I8_VIDEO_ARQ" ]] || copiar_video
  SESSAO=$(cat /proc/sys/kernel/random/uuid)
  local json="{\"action\": \"START\", \"squad\": \"$INF_I1_EQUIPE\", \"source\": \"/videos-p3/$I8_VIDEO_ARQ\", \"source_id\": \"$I8_SOURCE_ID\", \"session_id\": \"$SESSAO\", \"max_frames\": $quadros}"
  echo "$json" | kafka kafka-console-producer --bootstrap-server "$KAFKA_BROKER" --topic "$I1_COMMAND_TOPIC" 2>/dev/null \
    || erro "não consegui publicar em $I1_COMMAND_TOPIC ($KAFKA_BROKER)"
  ok "pedido ao I1 da inf_a4: $json"
  echo "  detecções em $I1_TOPICO e eventos do I8 em $I8_TOPICO (session_id $SESSAO)"
  echo "  acompanhe: ./inf_a1.sh log · docker logs -f --tail 20 ${c:-<container i1 da inf_a4>}"
}

# ---------------------------------------------------------------- latência (benchmark do I8)

# Benchmark da própria VER-1 (scripts/benchmark.py) na imagem do serviço: aquecimento + N repetições
# sobre um recorte de caixa; tempos por etapa. Imprime "BENCH <total p50> <total p95> <extração média> <n>".
benchmark() {   # benchmark <arquivo json de saída>
  local saida=$1 m=/repo/models
  docker run --rm --network none --entrypoint python -u 0:0 \
    -v "$SRC_DIR/a1/shared/artifacts/defect-taxonomy/$I8_TAXONOMIA_VERSAO:/taxonomia:ro" \
    "$IMAGEM_I8" -m scripts.benchmark --image "$BENCH_IMAGEM" --repeat "$I8_BENCH_REPETICOES" \
    --output /tmp/bench.json --normal-model "$m/$I8_NORMAL_MODEL" --classifier "$m/$I8_CLASSIFIER" \
    --policy "$m/$I8_POLICY" --taxonomy /taxonomia/content.json \
    --taxonomy-descriptor /taxonomia/descriptor.json --taxonomy-version "$I8_TAXONOMIA_VERSAO" \
    --device cpu > "$saida" 2>"$saida.err" || { echo "BENCH - - - 0 $(tail -1 "$saida.err" | cut -c1-160)"; return 0; }
  python3 - "$saida" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1]))
    t, e = d["timing"]["total"], d["timing"]["extraction"]
    print(f"BENCH {t['p50_ms']:.1f} {t['p95_ms']:.1f} {e['mean_ms']:.1f} {d['samples']}")
except Exception as exc:
    print(f"BENCH - - - 0 saída ilegível: {exc}")
PY
}

latencia() {
  docker image inspect "$IMAGEM_I8" >/dev/null 2>&1 || erro "a imagem $IMAGEM_I8 não existe (./inf_a1.sh subir)"
  mkdir -p resultados
  local arq; arq="resultados/benchmark-i8-$(date +%Y%m%d-%H%M%S).json"
  etapa "Benchmark do I8 na placa ($I8_BENCH_REPETICOES repetições, CPU, $BENCH_IMAGEM)"
  local p50 p95 ext n
  read -r _ p50 p95 ext n _ <<<"$(benchmark "$arq")"
  (( ${n:-0} > 0 )) || erro "o benchmark não rodou (veja $arq.err)"
  ok "por peça: total p50 ${p50} ms, p95 ${p95} ms (extração ResNet18 média ${ext} ms; $n repetições)"
  echo "  relatório completo: $ODS_DIR_APP/$arq"
}

# ---------------------------------------------------------------- teste

declare -a RES=()
registrar() { RES+=("$1|$2|$3|$4"); }

delta() {
  local a d
  a=$(somar "$ANTES" | awk -v t="$1" '$1 == t { print $2 }')
  d=$(somar "$DEPOIS" | awk -v t="$1" '$1 == t { print $2 }')
  echo $(( ${d:-0} - ${a:-0} ))
}

# Mensagens novas de um tópico, com o horário de gravação no broker ("CreateTime:<ms><TAB><json>")
ler_novas() {   # ler_novas <tópico> <arquivo>
  local topico=$1 arq=$2 part ini fim n
  : > "$arq"
  while IFS=: read -r _ part ini; do
    fim=$(awk -F: -v t="$topico" -v p="$part" '$1 == t && $2 == p { print $3 }' "$DEPOIS")
    n=$(( ${fim:-0} - ini ))
    (( n > 0 )) || continue
    (( n > MAX_MSGS )) && n=$MAX_MSGS
    kafka kafka-console-consumer --bootstrap-server "$KAFKA_BROKER" --topic "$topico" \
      --partition "$part" --offset "$ini" --max-messages "$n" --timeout-ms 30000 \
      --property print.timestamp=true >> "$arq" 2>/dev/null || true
  done < <(awk -F: -v t="$topico" '$1 == t' "$ANTES")
}

testar() {
  etapa "Conferindo"
  aceite_conferir i8
  checar_kafka_local
  docker image inspect "$IMAGEM_I8" >/dev/null 2>&1 || erro "a imagem $IMAGEM_I8 não existe (./inf_a1.sh subir)"
  local c8 c1; c8=$(container_i8); c1=$(container_i1)
  [[ -n "$c1" && "$(docker inspect -f '{{.State.Status}}' "$c1")" == running ]] \
    || erro "o I1 da inf_a4 não está rodando: o teste pede uma sessão a ele (../inf_a4/inf_a4.sh)"
  local ts; ts=$(date +%Y%m%d-%H%M%S)
  local rel="resultados/aceite-inf_a1-$ts.txt" pasta="resultados/aceite-inf_a1-$ts"
  mkdir -p "$pasta"
  ANTES="$pasta/offsets-antes.txt"; DEPOIS="$pasta/offsets-depois.txt"
  local restarts_antes t0
  restarts_antes=$(docker inspect -f '{{.RestartCount}}' "$c8")
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  copiar_video
  offsets_brutos > "$ANTES"
  [[ -s "$ANTES" ]] || erro "não consegui contar as mensagens em $KAFKA_BROKER"

  etapa "Pedindo ao I1 da inf_a4 uma sessão VER1 com o vídeo do I8"
  pedir_i1 "$INF_I1_QUADROS"

  # Espera: eventos do I8 chegando e depois 30 s sem evento novo (o I8 esvaziou a fila), ou o limite
  etapa "Esperando o I1 e o I8 (até ${I8_TESTE_ESPERA_S}s)"
  local limite=$((SECONDS + I8_TESTE_ESPERA_S)) n=0 n_ant=-1 parado=0 d1=0
  while (( SECONDS < limite )); do
    sleep 10
    offsets_brutos > "$DEPOIS"
    n=$(delta "$I8_TOPICO"); d1=$(delta "$I1_TOPICO")
    echo "  +$d1 em $I1_TOPICO · +$n em $I8_TOPICO"
    if (( n > 0 && n == n_ant )); then parado=$((parado + 1)); else parado=0; fi
    (( parado >= 3 )) && break
    n_ant=$n
  done
  offsets_brutos > "$DEPOIS"; n=$(delta "$I8_TOPICO")
  local restarts_depois estado
  restarts_depois=$(docker inspect -f '{{.RestartCount}}' "$c8")
  estado=$(docker inspect -f '{{.State.Status}}' "$c8")
  docker logs --since "$t0" "$c8" > "$pasta/i8.log" 2>&1 || true
  docker logs --since "$t0" "$c1" > "$pasta/i1.log" 2>&1 || true

  etapa "Lendo as mensagens da sessão $SESSAO"
  ler_novas "$I1_TOPICO" "$pasta/i1.txt"
  ler_novas "$I8_TOPICO" "$pasta/i8.txt"
  local analise
  analise=$(docker run --rm --network none --entrypoint python -u 0:0 \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$(readlink -f "$pasta"):/p3/teste:ro" -v "$SRC_DIR/a1:/a1:ro" \
    "$IMAGEM_I8" /p3/contrato/analisar_i8.py /p3/teste/i1.txt /p3/teste/i8.txt "$SESSAO" 2>&1) || true
  echo "$analise" > "$pasta/analise.txt"
  campo() { sed -n "s/^$1 //p" <<<"$analise" | head -1; }
  local m1 det quadros eventos resultados classes v t e contratos artefato casados k50 k95 kmax cn c50 c95 cmax vazao atraso
  read -r m1 det quadros _ _ <<<"$(campo I1)"
  read -r eventos resultados classes <<<"$(campo EVENTOS)"
  read -r v t e <<<"$(campo CONTRATO)"
  contratos=$(campo CONTRATOS); artefato=$(campo ARTEFATO)
  read -r casados k50 k95 kmax <<<"$(campo LAT_KAFKA)"
  read -r cn c50 c95 cmax <<<"$(campo LAT_CAPTURA)"
  read -r vazao atraso <<<"$(campo VAZAO)"
  local publicados descartados iniciado
  publicados=$(grep -c '"event": "evento_publicado"' "$pasta/i8.log" || true)
  descartados=$(grep -c '"event": "deteccao_descartada"' "$pasta/i8.log" || true)
  iniciado=$(docker logs "$c8" 2>&1 | grep '"event": "servico_iniciado"' | tail -1 || true)
  local fim_i1; fim_i1=$(grep "Sessão '$INF_I1_EQUIPE' encerrada" "$pasta/i1.log" | tail -1 | sed 's/.*encerrada/encerrada/' || true)

  etapa "Benchmark do I8 na placa ($I8_BENCH_REPETICOES repetições)"
  local b50 b95 bext bn
  read -r _ b50 b95 bext bn _ <<<"$(benchmark "$pasta/benchmark-i8.json")"

  # --- avaliação
  if [[ "$estado" == running ]] && (( restarts_depois == restarts_antes )) && [[ "$iniciado" == *"$I8_ARTIFACT_VERSION"* ]]; then
    registrar T-I8C PASSOU "I8 contínuo, sem reinício" "running; RestartCount $restarts_antes; servico_iniciado com $I8_ARTIFACT_VERSION"
  else registrar T-I8C FALHOU "I8 contínuo, sem reinício" "$estado; RestartCount $restarts_antes → $restarts_depois; servico_iniciado: ${iniciado:+sim}${iniciado:-não achei}"; fi
  if (( ${det:-0} > 0 )); then registrar T-I1 PASSOU "I1 VER1: peças no vídeo do I8" "${m1} mensagens, $det detecções de peca em $quadros quadros${fim_i1:+; $fim_i1}"
  elif (( ${m1:-0} > 0 )); then registrar T-I1 FALHOU "I1 VER1: peças no vídeo do I8" "$m1 mensagens da sessão, nenhuma detecção de peca (app-industry não acha as caixas?)"
  else registrar T-I1 FALHOU "I1 VER1: peças no vídeo do I8" "nenhuma mensagem da sessão (docker logs $c1)"; fi
  if (( ${eventos:-0} > 0 )); then registrar T-I8 PASSOU "I8 eventos da sessão ($I8_TOPICO)" "$eventos eventos ($det detecções; log: $publicados publicados, $descartados descartados)"
  else registrar T-I8 FALHOU "I8 eventos da sessão ($I8_TOPICO)" "nenhum ($descartados descartados no log; ./inf_a1.sh log)"; fi
  if (( ${t:-0} == 0 )); then registrar T-C1 FALHOU "contrato pelo validador do A1 (consumidor)" "nenhum evento para conferir"
  elif (( v == t )); then registrar T-C1 PASSOU "contrato pelo validador do A1 (consumidor)" "$v de $t válidos ($contratos; $artefato)"
  else registrar T-C1 FALHOU "contrato pelo validador do A1 (consumidor)" "$v de $t válidos; 1º erro: $e"; fi
  # Gabarito da VER-1 para o vídeo: 3 caixas íntegras e 4 com defeito (FURADO_AMASSADO)
  if [[ ",$resultados" =~ ,CONFORMING= && "$resultados" == *NON_CONFORMING=* ]]; then
    registrar T-I8R PASSOU "resultados (gabarito: 3 conformes, 4 defeito)" "$resultados; defeitos: $classes"
  else registrar T-I8R AVISO "resultados (gabarito: 3 conformes, 4 defeito)" "${resultados:--}; defeitos: ${classes:--}"; fi
  if (( ${casados:-0} > 0 )); then
    registrar T-I8L PASSOU "latência I1 → I8 (broker)" "p50 ${k50} ms, p95 ${k95} ms, máx ${kmax} ms ($casados eventos); captura→publicação p50 ${c50} ms, p95 ${c95} ms; ${vazao} eventos/s; I8 terminou ${atraso} ms depois do I1"
  else registrar T-I8L AVISO "latência I1 → I8 (broker)" "nenhum evento casado com detecção do I1"; fi
  if (( ${bn:-0} > 0 )); then registrar T-I8B PASSOU "benchmark do I8 por peça (CPU da placa)" "total p50 ${b50} ms, p95 ${b95} ms; extração média ${bext} ms ($bn repetições)"
  else registrar T-I8B AVISO "benchmark do I8 por peça (CPU da placa)" "não rodou ($pasta/benchmark-i8.json.err)"; fi

  # --- relatório
  local pa=0 f=0 a=0 linha
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Teste de aceitação da build inf_a1 — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · I8 ${I8_REF:0:7} ($I8_ARTIFACT_VERSION) · A1 ${A1_REF:0:7} · tópico $I8_TOPICO · desde $t0"
    echo "Sessão do I1: $SESSAO (VER1, /videos-p3/$I8_VIDEO_ARQ, source_id $I8_SOURCE_ID, $INF_I1_QUADROS quadros)"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det_ <<<"$linha"
      printf '%-6s %-7s %-46s %s\n' "$id" "$r" "$oque" "$det_"
    done
    if (( ${eventos:-0} == 0 )); then
      echo
      echo "Sem eventos da sessão. Últimas linhas do I8:"
      tail -12 "$pasta/i8.log" | sed 's/^/  /'
    fi
    echo
    echo "Mensagens por tópico, todas as origens (antes → depois):"
    join -a1 -a2 -e 0 -o 0,1.2,2.2 <(somar "$ANTES") <(somar "$DEPOIS") | awk '{ printf "  %-40s %8s → %8s\n", $1, $2, $3 }'
    echo
    echo "Resumo: PASSOU $pa, FALHOU $f, AVISO $a"
  } | tee "$rel"
  echo
  echo "Relatório: $ODS_DIR_APP/$rel (mensagens, logs, análise e benchmark em $pasta/)"
  (( f == 0 ))
}

# ---------------------------------------------------------------- estado

status() {
  dc ps -a --format 'table {{.Service}}\t{{.State}}\t{{.Status}}'
  echo
  local c8; c8=$(container_i8)
  if [[ -n "$c8" ]]; then
    echo "I8: $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c8") · $IMAGEM_I8"
    echo "Eventos publicados: $(docker logs "$c8" 2>&1 | grep -c '"event": "evento_publicado"' || true) · detecções descartadas: $(docker logs "$c8" 2>&1 | grep -c '"event": "deteccao_descartada"' || true)"
    echo "Últimas linhas do I8:"; docker logs --tail 5 "$c8" 2>&1 | cut -c1-200 | sed 's/^/  /'
  fi
  local c1; c1=$(container_i1)
  echo "I1 da inf_a4 (./inf_a1.sh i1): $([[ -n "$c1" ]] && docker inspect -f '{{.State.Status}}' "$c1" || echo 'ausente')"
  echo "Vídeo do I8: $([[ -f "$VIDEO_DIR/$I8_VIDEO_ARQ" ]] && echo "$VIDEO_DIR/$I8_VIDEO_ARQ" || echo "ausente (./inf_a1.sh video)")"
  echo
  df -h /
  echo
  docker ps -a --filter name="^${KAFKA_LOCAL_CONTAINER:-kafka}\$" --format 'Kafka da turma na placa: {{.Status}}'
  echo "Kafka da build: $KAFKA_BROKER ($([[ -f inf_a1.local.env ]] && echo 'do inf_a1.local.env' || echo 'do inf_a1.env'))"
  local rel
  # shellcheck disable=SC2012
  rel=$(ls -t resultados/aceite-inf_a1-*.txt 2>/dev/null | head -1 || true)
  [[ -n "$rel" ]] && { echo; echo "Último teste ($rel):"; grep '^Resumo' "$rel"; }
  return 0
}

case "${1:-subir}" in
  i1)       shift; checar_kafka; pedir_i1 "$@" ;;
  latencia) latencia ;;
  video)    copiar_video ;;
  contar)   contar ;;
  log)      shift; dc logs -f --tail 50 "${1:-i8}" ;;
  *)        ods_principal "$@" ;;
esac
