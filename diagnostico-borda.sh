#!/usr/bin/env bash
# diagnostico-borda.sh — confere, com a placa real, as afirmações sobre os componentes S, a latência
# I↔S e o que fica na borda. Só leitura: não derruba container, não usa prune, não escreve fora de evidencias/.
#
#   ./diagnostico-borda.sh                 diagnóstico completo (~2 min, inclui medição de atraso por salto)
#   ./diagnostico-borda.sh --rapido        sem a medição de atraso (≈ 30 s)
#   JANELA=20 ./diagnostico-borda.sh       janela de escuta por tópico em segundos (padrão 12)
#
# Variáveis opcionais: KAFKA_NUVEM (34.66.235.91:9093), KAFKA_LOCAL (172.18.4.56:9093),
#                      BUILDS (/opt/ods/p3/builds), SRC (/opt/ods/src), JETSON_PUB (IP público da placa)
# Para a medição do atraso, rode antes um disparo do I1 (./inf.sh i1 ...) para haver tráfego nos tópicos.

KAFKA_NUVEM=${KAFKA_NUVEM:-34.66.235.91:9093}
KAFKA_LOCAL=${KAFKA_LOCAL:-172.18.4.56:9093}
BUILDS=${BUILDS:-/opt/ods/p3/builds}
SRC=${SRC:-/opt/ods/src}
KAFKA_IMG=${KAFKA_IMG:-confluentinc/cp-kafka:latest}
JANELA=${JANELA:-12}
RAPIDO=0; [[ "${1:-}" == --rapido ]] && RAPIDO=1
export LC_NUMERIC=C

SAIDA_DIR="$(dirname "$(readlink -f "$0")")/evidencias"; mkdir -p "$SAIDA_DIR" 2>/dev/null
SAIDA="$SAIDA_DIR/diagnostico-borda-$(date +%Y-%m-%d_%H%M).txt"
exec > >(tee "$SAIDA") 2>&1

V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; Z=$'\e[0m'
[[ -t 1 ]] || { V=; R=; A=; Z=; }
ok()    { printf '[ %sCERTO%s    ] %s\n' "$V" "$Z" "$*"; }
erro()  { printf '[ %sERRO%s     ] %s\n' "$R" "$Z" "$*"; }
aviso() { printf '[ %sATENCAO%s  ] %s\n' "$A" "$Z" "$*"; }
info()  { printf '[ info     ] %s\n' "$*"; }
sec()   { printf '\n## %s\n' "$*"; }

declare -a AFIRM=()   # "texto|STATUS|evidência"
afirmar() { AFIRM+=("$1|$2|$3"); }   # STATUS: CONFIRMADA | NAO CONFIRMADA | NAO MEDIDA

kafka() { timeout "${T:-60}" docker run --rm -i "$KAFKA_IMG" "$@" 2>/dev/null; }
offset_topico() {   # offset_topico <broker> <tópico> → soma das partições
  kafka kafka-get-offsets --bootstrap-server "$1" --topic "$2" | awk -F: 'NF>=3{s+=$NF} END{print s+0}'
}
broker_ok() { timeout 6 bash -c "exec 3<>/dev/tcp/${1%:*}/${1#*:}" 2>/dev/null; }

echo "=== Diagnóstico de borda e latência | $(date '+%d/%m/%Y %H:%M:%S') | $(uname -n) ==="
echo "Legenda: CERTO = confirmado | ERRO = problema real | ATENCAO = confira | info = informação"

# ------------------------------------------------------------------ 0. brokers
sec "0. Brokers acessíveis desta máquina"
NUVEM_UP=0; LOCAL_UP=0
if broker_ok "$KAFKA_NUVEM"; then ok "Kafka da nuvem $KAFKA_NUVEM responde"; NUVEM_UP=1; else erro "Kafka da nuvem $KAFKA_NUVEM não responde: as medições da nuvem ficam NAO MEDIDA"; fi
if broker_ok "$KAFKA_LOCAL"; then ok "Kafka da placa $KAFKA_LOCAL responde"; LOCAL_UP=1; else aviso "Kafka da placa $KAFKA_LOCAL não responde: sem comparação local × nuvem"; fi
BROKER=$KAFKA_NUVEM; (( NUVEM_UP )) || BROKER=$KAFKA_LOCAL

# ------------------------------------------------------------------ 1. S na Jetson
sec "1. Quais componentes S existem na Jetson"
S_RODANDO=$(docker ps --format '{{.Names}} {{.Image}}' | grep -E '(^|[-_ /])ods-s[1-6]|-s[1-6]-[0-9]|ods-s[1-6]:' || true)
S_IMAGENS=$(docker images --format '{{.Repository}}:{{.Tag}} {{.Size}}' | grep -E '^ods-s[1-6]:' || true)
S_CLONES=$(ls "$SRC" 2>/dev/null | grep -E '^s[1-6]$' | tr '\n' ' ')
if [[ -z "$S_RODANDO" ]]; then
  ok "nenhum S rodando na Jetson"
  afirmar "Nenhum S roda na Jetson" "CONFIRMADA" "docker ps sem containers s1..s6"
else
  aviso "S rodando na Jetson:"; echo "$S_RODANDO" | sed 's/^/             /'
  afirmar "Nenhum S roda na Jetson" "NAO CONFIRMADA" "$(echo "$S_RODANDO" | awk '{print $1}' | tr '\n' ' ')"
fi
[[ -n "$S_IMAGENS" ]] && info "imagens ods-s* já construídas: $(echo "$S_IMAGENS" | awk '{print $1" ("$2")"}' | tr '\n' ' ')" \
                      || info "nenhuma imagem ods-s* na placa (precisaria construir)"
info "clones de código em $SRC: ${S_CLONES:-nenhum}"

# ------------------------------------------------------------------ 2. onde os S rodam
sec "2. Onde os S estão rodando (pelos grupos de consumo no broker $BROKER)"
JETSON_PUB=${JETSON_PUB:-}
S_NUVEM=0; S_JETSON=0; S_VISTOS=""
if broker_ok "$BROKER"; then
  GRUPOS=$(T=60 kafka kafka-consumer-groups --bootstrap-server "$BROKER" --list | sort)
  if [[ -z "$JETSON_PUB" ]]; then   # o IP da placa é o dos grupos do I1 (rodam aqui)
    for g in $(echo "$GRUPOS" | grep -iE '^ods-i1' | head -3); do
      h=$(T=30 kafka kafka-consumer-groups --bootstrap-server "$BROKER" --describe --group "$g" --members --verbose \
          | awk 'NR>1 && $3 ~ /^\// {print $3; exit}' | tr -d /)
      [[ -n "$h" ]] && { JETSON_PUB=$h; break; }
    done
  fi
  info "IP da Jetson visto pelo broker: ${JETSON_PUB:-desconhecido (use JETSON_PUB=...)}"
  for g in $(echo "$GRUPOS" | grep -iE '^s[1-6]-' | head -20); do
    hosts=$(T=30 kafka kafka-consumer-groups --bootstrap-server "$BROKER" --describe --group "$g" --members --verbose \
            | awk 'NR>1 && $3 ~ /^\// {print $3}' | tr -d / | sort -u | tr '\n' ' ')
    if [[ -z "$hosts" ]]; then info "$g: ninguém conectado (grupo parado)"; continue; fi
    S_VISTOS+="$g "
    if [[ -n "$JETSON_PUB" && " $hosts " == *" $JETSON_PUB "* ]]; then S_JETSON=$((S_JETSON+1)); ok "$g: na Jetson ($hosts)"
    else S_NUVEM=$((S_NUVEM+1)); ok "$g: na nuvem ($hosts)"; fi
  done
  if   (( S_NUVEM > 0 && S_JETSON == 0 )); then afirmar "S1/S3/S4/S5 rodam na nuvem" "CONFIRMADA" "$S_NUVEM grupo(s) de S conectados de fora da Jetson, nenhum na Jetson"
  elif (( S_JETSON > 0 )); then afirmar "S1/S3/S4/S5 rodam na nuvem" "NAO CONFIRMADA" "$S_JETSON grupo(s) de S já estão na Jetson"
  else afirmar "S1/S3/S4/S5 rodam na nuvem" "NAO MEDIDA" "nenhum grupo de S conectado agora"; fi
else
  aviso "sem broker para listar grupos"; afirmar "S1/S3/S4/S5 rodam na nuvem" "NAO MEDIDA" "sem broker"
fi

# ------------------------------------------------------------------ 3. S2
sec "3. O S2 está respondendo?"
if broker_ok "$BROKER"; then
  S2_EV=$(offset_topico "$BROKER" ods.s2.event)
  S2_CMD=$(offset_topico "$BROKER" ods.s2.rules.command)
  S2_REP=$(offset_topico "$BROKER" ods.s2.rules.reply)
  info "ods.s2.event=$S2_EV | ods.s2.rules.command=$S2_CMD | ods.s2.rules.reply=$S2_REP"
  if (( S2_EV == 0 && S2_CMD > 0 && S2_REP == 0 )); then
    erro "S2 não roda: $S2_CMD pedido(s) de regras sem nenhuma resposta e zero eventos"
    afirmar "O S2 não roda em lugar nenhum" "CONFIRMADA" "event=0, rules.command=$S2_CMD, rules.reply=0"
  elif (( S2_REP > 0 || S2_EV > 0 )); then
    ok "S2 já publicou (event=$S2_EV, reply=$S2_REP)"
    afirmar "O S2 não roda em lugar nenhum" "NAO CONFIRMADA" "event=$S2_EV, reply=$S2_REP"
  else afirmar "O S2 não roda em lugar nenhum" "NAO MEDIDA" "sem pedidos nem respostas"; fi
else afirmar "O S2 não roda em lugar nenhum" "NAO MEDIDA" "sem broker"; fi

# ------------------------------------------------------------------ 4. RTT
sec "4. Latência de rede Jetson ↔ broker da nuvem"
RTT=""
if (( NUVEM_UP )); then
  RTT=$(ping -c 15 -q "${KAFKA_NUVEM%:*}" 2>/dev/null | awk -F'/' '/^rtt/ {print $5}')
  if [[ -n "$RTT" ]]; then
    ok "RTT médio ${RTT} ms (15 pings)"
    afirmar "RTT Jetson↔nuvem é ~157 ms" "$(awk -v r="$RTT" 'BEGIN{print (r>=140 && r<=175)?"CONFIRMADA":"NAO CONFIRMADA"}')" "medido agora: ${RTT} ms"
  else aviso "ping sem resposta (ICMP bloqueado?)"; afirmar "RTT Jetson↔nuvem é ~157 ms" "NAO MEDIDA" "ping sem resposta"; fi
else afirmar "RTT Jetson↔nuvem é ~157 ms" "NAO MEDIDA" "nuvem inacessível"; fi

# ------------------------------------------------------------------ 5. broker usado pelos containers daqui
sec "5. Qual broker cada container da Jetson usa"
N_NUVEM=0; N_LOCAL=0
for c in $(docker ps --format '{{.Names}}' | grep -E '^ods-'); do
  b=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}{{join .Args " "}}' "$c" 2>/dev/null \
      | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}:909[0-9]' | sort -u | head -1)
  if   [[ -z "$b" ]]; then info "$c: broker não aparece no env/args"
  elif [[ "$b" == "$KAFKA_NUVEM" ]]; then info "$c: nuvem ($b)"; N_NUVEM=$((N_NUVEM+1))
  elif [[ "$b" == "$KAFKA_LOCAL" ]]; then info "$c: placa ($b)"; N_LOCAL=$((N_LOCAL+1))
  else info "$c: $b"; fi
done
if (( N_NUVEM > 0 && N_LOCAL == 0 )); then
  aviso "todos os I's daqui falam pelo broker da nuvem: I1→I2→S1 atravessa a internet em cada salto"
  afirmar "Os I's da Jetson usam o broker da nuvem (cada salto paga o RTT)" "CONFIRMADA" "$N_NUVEM container(s) na nuvem, $N_LOCAL na placa"
  if [[ -n "$RTT" ]]; then
    EST=$(awk -v r="$RTT" 'BEGIN{printf "%.0f", r*1.5}')
    info "estimativa de rede só para I1→I2→S1: 3 travessias × RTT/2 ≈ ${EST} ms (conta, não medição)"
  fi
elif (( N_LOCAL > 0 && N_NUVEM > 0 )); then
  aviso "mistura: $N_LOCAL na placa, $N_NUVEM na nuvem"
  afirmar "Os I's da Jetson usam o broker da nuvem (cada salto paga o RTT)" "NAO CONFIRMADA" "mistura de brokers"
elif (( N_LOCAL > 0 )); then
  ok "containers usam o broker da placa"
  afirmar "Os I's da Jetson usam o broker da nuvem (cada salto paga o RTT)" "NAO CONFIRMADA" "usam o da placa"
else afirmar "Os I's da Jetson usam o broker da nuvem (cada salto paga o RTT)" "NAO MEDIDA" "broker não identificado nos containers"; fi

# ------------------------------------------------------------------ 6. atraso real por salto
sec "6. Atraso real por salto (escuta de ${JANELA}s por tópico)"
PYLAT=$(mktemp)
cat > "$PYLAT" <<'PY'
import sys, json, time, re
from datetime import datetime, timezone
def ts(v):
    if isinstance(v,(int,float)): return v/1000.0 if v>1e11 else float(v)
    if not isinstance(v,str): return None
    s=v.strip().replace('Z','+00:00')
    s=re.sub(r'(\.\d{6})\d+',r'\1',s)
    s=re.sub(r'\.(\d{1,5})(?=[+-]|$)',lambda m:'.'+m.group(1).ljust(6,'0'),s)
    try:
        d=datetime.fromisoformat(s)
        if d.tzinfo is None: d=d.replace(tzinfo=timezone.utc)
        return d.timestamp()
    except Exception: return None
def find(o,k):
    if isinstance(o,dict):
        if k in o: return o[k]
        for v in o.values():
            r=find(v,k)
            if r is not None: return r
    elif isinstance(o,list):
        for v in o:
            r=find(v,k)
            if r is not None: return r
prod=[];arr=[];n=0
for line in sys.stdin:
    now=time.time(); line=line.strip()
    if not line.startswith('{'): continue
    try: o=json.loads(line)
    except Exception: continue
    n+=1
    c=ts(find(o,'captured_at')); p=ts(find(o,'published_at'))
    if c and p: prod.append((p-c)*1000)
    if p: arr.append((now-p)*1000)
def pct(a,q):
    if not a: return None
    a=sorted(a); return a[min(len(a)-1,int(len(a)*q))]
def f(x): return 'NA' if x is None else '%.0f'%x
print(n,f(pct(prod,.5)),f(pct(prod,.95)),f(pct(arr,.5)),f(pct(arr,.95)))
PY
NTP=$(timedatectl show -p NTPSynchronized --value 2>/dev/null || echo desconhecido)
info "relógio sincronizado (NTP) nesta máquina: $NTP — o atraso de chegada só vale se o relógio de quem publicou também estiver certo"
if (( RAPIDO )); then
  info "modo --rapido: medição pulada"; afirmar "Atraso por salto medido" "NAO MEDIDA" "--rapido"
else
  MEDIU=0
  for par in "NUVEM|$KAFKA_NUVEM|$NUVEM_UP" "PLACA|$KAFKA_LOCAL|$LOCAL_UP"; do
    IFS='|' read -r nome br up <<<"$par"
    (( up )) || continue
    echo "-- broker da $nome ($br)"
    printf '   %-22s %6s %12s %12s %14s %14s\n' TÓPICO MSGS "prod p50/p95" "" "chegada p50" "chegada p95"
    for t in ods.i1.detections ods.i2.tracks ods.s1.position; do
      r=$(timeout $((JANELA+25)) docker run --rm "$KAFKA_IMG" kafka-console-consumer --bootstrap-server "$br" --topic "$t" \
            --timeout-ms $((JANELA*1000)) 2>/dev/null | python3 "$PYLAT" 2>/dev/null)
      read -r n pp5 pp95 ap5 ap95 <<<"$r"
      if [[ -z "$n" || "$n" == 0 ]]; then printf '   %-22s %6s  sem tráfego na janela\n' "$t" 0
      else printf '   %-22s %6s %10s ms %10s ms %12s ms %12s ms\n' "$t" "$n" "$pp5" "$pp95" "$ap5" "$ap95"; MEDIU=1
        [[ "$nome" == NUVEM ]] && LAT_NUVEM[$t]="$ap5"; [[ "$nome" == PLACA ]] && LAT_PLACA[$t]="$ap5"; fi
    done
  done
  if (( MEDIU )); then afirmar "Atraso por salto medido" "CONFIRMADA" "tabela acima (prod = published_at−captured_at; chegada = recebido−published_at)"
  else aviso "nenhum tópico teve tráfego: rode ./inf.sh i1 (ou o teste) e repita"; afirmar "Atraso por salto medido" "NAO MEDIDA" "sem tráfego na janela"; fi
fi
rm -f "$PYLAT"

# ------------------------------------------------------------------ 7. borda
sec "7. O que depende de hardware ou memória da Jetson (compose de $BUILDS)"
if ls "$BUILDS"/*/docker-compose.yml >/dev/null 2>&1; then
  for f in "$BUILDS"/*/docker-compose.yml; do
    app=$(basename "$(dirname "$f")")
    achados=$(grep -vE '^\s*#' "$f" | grep -oE 'ipc: *"?(shareable|service:[a-z0-9]+)|p4-shm|runtime: nvidia|/dev/[a-z0-9]+|A4_S4_MEDIA_URL|ODS_S4_SOURCE' | sort -u | tr '\n' ' ')
    [[ -n "$achados" ]] && printf '   %-8s %s\n' "$app" "$achados"
  done
  info "ipc/p4-shm = memória compartilhada com o P4 (não atravessa a rede); ODS_S4_SOURCE = S4 lendo vídeo de arquivo local; A4_S4_MEDIA_URL = front buscando clipe no S4 da Jetson"
  if grep -vE '^\s*#' "$BUILDS"/a4/docker-compose.yml 2>/dev/null | grep -q 'A4_S4_MEDIA_URL'; then
    afirmar "O A4 depende do S4 da Jetson (A4_S4_MEDIA_URL)" "CONFIRMADA" "definido em builds/a4/docker-compose.yml"
  else afirmar "O A4 depende do S4 da Jetson (A4_S4_MEDIA_URL)" "NAO CONFIRMADA" "variável ausente no compose"; fi
  if grep -lE 'ipc: *"?service:p4' "$BUILDS"/*/docker-compose.yml >/dev/null 2>&1; then
    afirmar "I1/I6/I7 leem o P4 por memória compartilhada (precisam do mesmo host)" "CONFIRMADA" "ipc: service:p4 em: $(grep -lE 'ipc: *"?service:p4' "$BUILDS"/*/docker-compose.yml | xargs -n1 dirname | xargs -n1 basename | tr '\n' ' ')"
  else afirmar "I1/I6/I7 leem o P4 por memória compartilhada (precisam do mesmo host)" "NAO CONFIRMADA" "sem ipc:service:p4"; fi
else aviso "compose não encontrados em $BUILDS"; fi
info "limite: só enxergo o que os compose do P3 fazem; componentes de borda dentro do código das aplicações precisam da confirmação de cada equipe"

# ------------------------------------------------------------------ 8. capacidade
sec "8. Cabe na placa trazer os S?"
MEM=$(awk '/^MemAvailable/{print int($1=$2/1024)}' /proc/meminfo)
DISCO_KB=$(df --output=avail / | tail -1); DISCO_GB=$(awk -v k="$DISCO_KB" 'BEGIN{printf "%.1f", k/1048576}')
info "memória disponível: ${MEM} MB | disco livre: ${DISCO_GB} GB"
FALTA=0.0
for s in s1 s3 s4 s5; do
  docker images --format '{{.Repository}}' | grep -qx "ods-$s" && continue
  case $s in s1) g=0.37;; s3) g=0.30;; s4) g=1.58;; s5) g=0.39;; esac; FALTA=$(awk -v a="$FALTA" -v b="$g" 'BEGIN{print a+b}')
done
APOS=$(awk -v d="$DISCO_GB" -v f="$FALTA" 'BEGIN{printf "%.1f", d-f}')
info "imagens S a construir somam ~${FALTA} GB (tamanhos de referência de 01/12; o S3 é estimativa) → sobrariam ~${APOS} GB"
if awk -v a="$APOS" 'BEGIN{exit !(a<4)}'; then
  erro "ficaria abaixo dos 4 GB que a build exige: libere espaço por nome (docker rmi/volume rm) antes"
  afirmar "Cabe construir S1/S3/S4/S5 na placa" "NAO CONFIRMADA" "sobrariam ${APOS} GB (< 4 GB)"
else ok "sobrariam ${APOS} GB"; afirmar "Cabe construir S1/S3/S4/S5 na placa" "CONFIRMADA" "sobrariam ${APOS} GB"; fi
(( MEM < 1500 )) && aviso "só ${MEM} MB de memória disponível: o TensorRT do I1 pode falhar (OUT_OF_MEMORY)"

# ------------------------------------------------------------------ resumo
printf '\n================ DIAGNÓSTICO ================\n'
printf '%-72s %s\n' AFIRMAÇÃO RESULTADO
for l in "${AFIRM[@]}"; do
  IFS='|' read -r t s e <<<"$l"
  case $s in CONFIRMADA) c=$V;; "NAO CONFIRMADA") c=$R;; *) c=$A;; esac
  printf '%-72s %s%s%s\n   ↳ %s\n' "$t" "$c" "$s" "$Z" "$e"
done

printf '\n---- O QUE FAZER ----\n'
if (( S_JETSON == 0 )) && (( N_NUVEM > 0 && N_LOCAL == 0 )); then
  echo "1. Antes de mover os S: aponte I's e S para o Kafka da PLACA ($KAFKA_LOCAL). Com o broker da nuvem, trazer os S para cá não tira o RTT de ${RTT:-~157} ms de cada salto."
fi
[[ -n "${S2_CMD:-}" ]] && (( S2_CMD > 0 && S2_REP == 0 )) && echo "2. S2 sem serviço: o A5 pede regras e não recebe. Cobrar a equipe do S2 (hoje lê/grava JSON, sem Kafka)."
echo "3. Confirmar com cada equipe de aplicação se há mais componentes na borda além de P4 (memória compartilhada), S4 (vídeo) e A4 (URL do S4)."
(( RAPIDO )) && echo "4. Rode sem --rapido, com tráfego ativo, para trocar a estimativa de rede pelo atraso medido."
echo
echo "Saída gravada em: $SAIDA"
