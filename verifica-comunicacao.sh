#!/usr/bin/env bash
# verifica-comunicacao.sh  (v2)
# 1) Confere se os conteineres dos I's estao de pe.
# 2) Confere se o codigo de cada I (commit da imagem) bate com o git mais atual do repositorio.
# 3) Mostra quem esta conectado ao Kafka da nuvem, o que cada um le e se esta em dia (lag).
# 4) Mede o trafego e, opcionalmente, faz uma sessao de teste no I1.
#
# Uso: ./verifica-comunicacao.sh [opcoes]
#   -t N            janela de medicao de trafego (padrao 70 s; o I8 publica a cada 60 s)
#   --sessao        envia START de teste (VER3 e INV1) ao I1 e confere I1/I2/I9
#   -y              nao pede confirmacao no --sessao
#   --so-codigo     so confere conteineres e codigo x git (nao usa o Kafka)
#   --sem-fetch     nao faz 'git fetch' (usa o que ja esta baixado)
#   --sem-arquivo   nao grava a saida em /opt/ods/p3/evidencias
#
# Branch de cada repositorio (a regra do relatorio: a branch com o codigo mais apto).
# Para mudar: BRANCH_I1=main ./verifica-comunicacao.sh

set -u
B="${KAFKA_BOOTSTRAP:-34.66.235.91:9093}"
KC="${KAFKA_CONTAINER:-kafka}"
JANELA="${JANELA:-70}"
LAGMAX="${LAGMAX:-100}"
JETSON_IP="${JETSON_IP:-}"
GRUPO_I1="${GRUPO_I1:-ods-i1-inf-a4}"
SRC="${SRC:-/opt/ods/src}"
EVID="${EVID:-/opt/ods/p3/evidencias}"
SESSAO=0; SIM=0; ARQUIVO=1; SOCODIGO=0; FETCH=1

while [ $# -gt 0 ]; do
  case "$1" in
    -t) JANELA="${2:-}"; shift ;;
    --sessao) SESSAO=1 ;;
    -y) SIM=1 ;;
    --so-codigo) SOCODIGO=1 ;;
    --sem-fetch) FETCH=0 ;;
    --sem-arquivo) ARQUIVO=0 ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    *) echo "opcao desconhecida: $1"; exit 2 ;;
  esac
  shift
done
case "$JANELA" in ''|*[!0-9]*) echo "-t precisa de um numero"; exit 2 ;; esac

# cores so no terminal (o arquivo de evidencia sai sem cores)
if [ -t 1 ]; then
  VERDE=$'\e[32m'; VERM=$'\e[31m'; AMAR=$'\e[33m'; CINZA=$'\e[90m'; NEG=$'\e[1m'; FIM=$'\e[0m'
else VERDE=""; VERM=""; AMAR=""; CINZA=""; NEG=""; FIM=""; fi

OUT=""
if [ "$ARQUIVO" = 1 ] && [ -d "$EVID" ]; then
  OUT="$EVID/comunicacao-$(date +%F_%H%M).txt"
  exec > >(tee >(sed -u 's/\x1b\[[0-9;]*m//g' > "$OUT")) 2>&1
fi

ERRLOG=$(mktemp); O1=$(mktemp); O2=$(mktemp)
trap 'rm -f "$ERRLOG" "$O1" "$O2"' EXIT

nok=0; nerro=0; naviso=0
LISTA_ERROS=(); LISTA_AVISOS=()
ok()    { nok=$((nok+1));       echo "${VERDE}[ CERTO    ]${FIM} $*"; }
falha() { nerro=$((nerro+1));   echo "${VERM}[ ERRO     ]${FIM} $1"; [ -n "${2:-}" ] && echo "             ${NEG}-> o que fazer:${FIM} $2"
          LISTA_ERROS+=("$1${2:+  ->  $2}"); }
aviso() { naviso=$((naviso+1)); echo "${AMAR}[ ATENCAO  ]${FIM} $1"; [ -n "${2:-}" ] && echo "             ${NEG}-> o que fazer:${FIM} $2"
          LISTA_AVISOS+=("$1${2:+  ->  $2}"); }
info()  { echo "${CINZA}[ info     ]${FIM} $*"; }

kx()   { docker exec "$KC" "$@" 2>>"$ERRLOG"; }
send() { printf '%s\n' "$1" | docker exec -i "$KC" kafka-console-producer --bootstrap-server "$B" --topic ods.i1.command 2>>"$ERRLOG"; }
off()  { kx kafka-get-offsets --bootstrap-server "$B" | grep -E '^ods\.' | sort; }
soma() { echo "$1" | awk -F: -v t="$2" '$1==t{s+=$3} END{print s+0}'; }

echo "${NEG}=== Verificacao ODS | $(date '+%d/%m/%Y %H:%M:%S') | broker $B ===${FIM}"
echo "Legenda: CERTO = confirmado | ERRO = problema real, com a acao sugerida | ATENCAO = confira | info = so informacao"
echo

# ---------- 0. Kafka alcancavel ----------
if [ "$SOCODIGO" = 0 ]; then
  echo "${NEG}## 0. Kafka da nuvem${FIM}"
  if timeout 5 bash -c "exec 3<>/dev/tcp/${B%:*}/${B#*:}" 2>/dev/null; then
    ok "broker $B alcancavel desde esta maquina"
  else
    falha "broker $B NAO alcancavel" "veja a rede da Jetson e avise a TRA-1 (Kafka fora do ar?)"
  fi
  if ! docker inspect -f '{{.State.Running}}' "$KC" 2>/dev/null | grep -q true; then
    falha "container '$KC' (usado para rodar as ferramentas do Kafka) nao esta rodando" "docker start $KC; sem ele nao da para conferir o Kafka"
    SOCODIGO=1
    info "seguindo so com as conferencias que nao usam o Kafka"
  fi
  echo
fi

if [ "$SOCODIGO" = 0 ]; then
  off > "$O1"; T0=$SECONDS
  [ -s "$O1" ] || falha "nao consegui ler os offsets dos topicos ods.*" "veja os erros no fim da saida"
fi

# ---------- 1. Containers ----------
echo "${NEG}## 1. Conteineres: de pe, sem reinicio, sem falta de memoria${FIM}"
while read -r c; do
  [ -z "$c" ] && continue
  info_c=$(docker inspect -f '{{.State.Status}}|{{.RestartCount}}|{{.State.OOMKilled}}|{{.State.ExitCode}}|{{.State.StartedAt}}' "$c" 2>/dev/null)
  IFS='|' read -r st rc oom ec ini <<<"$info_c"
  h="?"
  if t=$(date -d "$ini" +%s 2>/dev/null); then h=$(( ($(date +%s) - t) / 3600 )); fi
  case "$st" in
    running)
      if [ "$oom" = "true" ]; then falha "$c: foi morto por falta de memoria (OOM)" "veja o orcamento de memoria/GPU (free -m, docker stats) e o que mais roda na placa"
      elif [ "${rc:-0}" -gt 0 ]; then aviso "$c: esta rodando, mas reiniciou $rc vez(es)" "docker logs --tail 100 $c  (procure o motivo da queda)"
      else ok "$c: rodando ha ${h}h, sem reinicios"; fi ;;
    exited)
      if [ "${ec:-0}" = "0" ]; then info "$c: terminou normalmente (codigo 0), e o esperado para os *-kafka-topicos"
      else falha "$c: parou com erro, codigo $ec" "docker logs --tail 100 $c"; fi ;;
    *) falha "$c: estado '$st'" "docker logs --tail 100 $c" ;;
  esac
done < <(docker ps -a --format '{{.Names}}' | sort)
echo

# ---------- 2. Codigo: imagem x git ----------
echo "${NEG}## 2. Codigo de cada I: o commit da imagem em uso bate com o git mais atual?${FIM}"
declare -A IMG_REPO=( [ods-i1-gpu]=i1 [ods-i2]=i2 [ods-i3]=i3 [ods-i4]=i4 [ods-i4-server]=i4 [ods-i5]=i5
                      [ods-i6]=i6 [ods-i7-gpu]=i7 [ods-i8-publisher]=i8 [ods-i9]=i9 )
declare -A BR=( [i1]="${BRANCH_I1:-develop}" [i2]="${BRANCH_I2:-main}" [i3]="${BRANCH_I3:-main}" [i4]="${BRANCH_I4:-main}"
                [i5]="${BRANCH_I5:-main}" [i6]="${BRANCH_I6:-main}" [i7]="${BRANCH_I7:-development}"
                [i8]="${BRANCH_I8:-main}" [i9]="${BRANCH_I9:-main}" )
declare -A FETCHED=(); declare -A VISTO=()
achou_i=0
while read -r c; do
  [ -z "$c" ] && continue
  imagem=$(docker inspect -f '{{.Config.Image}}' "$c" 2>/dev/null)
  nome="${imagem%%:*}"; tag="${imagem##*:}"
  repo="${IMG_REPO[$nome]:-}"
  [ -z "$repo" ] && continue
  achou_i=1
  I=$(echo "$repo" | tr a-z A-Z)
  dir="$SRC/$repo"; branch="${BR[$repo]}"
  if ! [[ "$tag" =~ ^[0-9a-f]{40}$ ]]; then
    aviso "$I ($c): a imagem '$imagem' nao traz o commit na etiqueta; nao da para comparar" "construa a imagem com o hash do commit na etiqueta (como as demais)"
    continue
  fi
  if [ ! -d "$dir/.git" ]; then
    aviso "$I ($c): nao ha clone em $dir para comparar" "git clone https://github.com/ods-26-2/$repo.git $dir"
    continue
  fi
  if [ "$FETCH" = 1 ] && [ -z "${FETCHED[$repo]:-}" ]; then
    timeout 60 git -C "$dir" fetch -q origin 2>>"$ERRLOG" || aviso "$I: nao consegui atualizar o git de $repo (rede?); comparando com o que ja estava baixado"
    FETCHED[$repo]=1
  fi
  tip=$(git -C "$dir" rev-parse -q --verify "origin/$branch" 2>/dev/null)
  if [ -z "$tip" ]; then
    falha "$I: a branch origin/$branch nao existe no repositorio" "confira a branch certa (BRANCH_$I=...) ou rode 'git -C $dir branch -r'"
    continue
  fi
  ctag="${tag:0:7}"; ctip="${tip:0:7}"
  if [ "$tag" = "$tip" ]; then
    ok "$I: ATUAL | imagem $ctag = origin/$branch $ctip"
  elif ! git -C "$dir" cat-file -e "${tag}^{commit}" 2>/dev/null; then
    aviso "$I: a imagem e do commit $ctag, que nao existe no clone ($repo); origin/$branch esta em $ctip" "git -C $dir fetch --all; se continuar sem existir, o commit foi apagado do git"
  elif git -C "$dir" merge-base --is-ancestor "$tag" "$tip" 2>/dev/null; then
    n=$(git -C "$dir" rev-list --count "$tag..$tip")
    dt=$(git -C "$dir" log -1 --format=%cd --date=format:'%d/%m %H:%M' "$tip")
    ult=$(git -C "$dir" log -1 --format=%s "$tip" | cut -c1-70)
    falha "$I: DESATUALIZADO | imagem $ctag esta $n commit(s) atras de origin/$branch $ctip (mais novo: $dt, \"$ult\")" \
          "git -C $dir pull; reconstruir e subir de novo (./ods.sh trocar inf); depois ./inf.sh testar"
  elif git -C "$dir" merge-base --is-ancestor "$tip" "$tag" 2>/dev/null; then
    aviso "$I: a imagem ($ctag) esta A FRENTE de origin/$branch ($ctip): o codigo em uso nao esta publicado nessa branch" "confirme se e proposital; senao, a branch usada deveria ser outra (BRANCH_$I=...)"
  else
    falha "$I: DIVERGIU | imagem $ctag e origin/$branch $ctip seguem historicos diferentes" "confirme a branch certa; provavelmente a imagem veio de outra branch"
  fi
  # o container ainda usa a imagem que a etiqueta aponta hoje?
  idc=$(docker inspect -f '{{.Image}}' "$c" 2>/dev/null)
  idi=$(docker image inspect -f '{{.Id}}' "$imagem" 2>/dev/null)
  if [ -n "$idc" ] && [ -n "$idi" ] && [ "$idc" != "$idi" ]; then
    aviso "$I ($c): o container usa uma imagem antiga; a etiqueta '$imagem' hoje aponta para outra" "recrie o container: docker compose up -d --force-recreate (na build desse I)"
  fi
  # o clone local (de onde o proximo build sai) esta na ponta?
  head=$(git -C "$dir" rev-parse HEAD 2>/dev/null)
  if [ -n "$head" ] && [ "$head" != "$tip" ]; then
    if [ "$head" = "$tag" ]; then
      info "$I: o clone local ($dir) esta no commit da imagem ($ctag); um novo build NAO pegaria o $ctip sem 'git pull'"
    else
      info "$I: o clone local ($dir) esta em ${head:0:7}, diferente de origin/$branch ($ctip)"
    fi
  fi
done < <(docker ps --format '{{.Names}}' | sort)
[ "$achou_i" = 0 ] && info "nenhum container de I (ods-i1-gpu, ods-i2, ...) esta rodando agora"
info "I3, I4 e I5 nao aparecem se nao estiverem rodando (I3 e sob demanda; I4 e I5 estao fora da build)"
info "limite: a etiqueta diz de qual commit a imagem foi construida; nao prova que ninguem mexeu em arquivos dentro do container"
echo

if [ "$SOCODIGO" = 0 ]; then
  # ---------- 3. Grupos de consumo ----------
  echo "${NEG}## 3. Quem esta conectado ao Kafka e se esta em dia${FIM}"
  echo "LAG = mensagens que ja estao no topico e o consumidor ainda nao leu."
  echo "  lag 0 = em dia | lag pequeno e estavel = normal | lag crescendo = consumidor lento ou travado"
  GRUPOS=$(kx kafka-consumer-groups --bootstrap-server "$B" --describe --all-groups)
  if [ -z "$JETSON_IP" ]; then
    JETSON_IP=$(echo "$GRUPOS" | awk -v g="$GRUPO_I1" 'NF==9 && $1==g && $8!="-" {h=$8; sub(/^\//,"",h); print h; exit}')
  fi
  if [ -z "$JETSON_IP" ]; then
    aviso "nao identifiquei o IP da Jetson (o grupo $GRUPO_I1 do I1 nao esta conectado); a coluna ORIGEM mostra tudo como nuvem" \
          "veja se o I1 esta de pe; ou rode com JETSON_IP=200.17.66.56 ./verifica-comunicacao.sh"
  else
    info "IP da Jetson visto pelo broker: $JETSON_IP (descoberto pelo grupo $GRUPO_I1)"
  fi
  printf '%-12s %-26s %-36s %-22s %s\n' "STATUS" "GRUPO" "TOPICO" "ORIGEM" "SITUACAO"
  RES=$(echo "$GRUPOS" | awk -v jet="$JETSON_IP" -v lagmax="$LAGMAX" '
  NF==9 && $1!="GROUP" && $1 !~ /^(grupo-teste-|leitor)/ {
    host=$8; sub(/^\//,"",host)
    if ($7=="-") { tag="ATENCAO"; msg="ninguem conectado agora (grupo parado ou antigo)"; orig="-" }
    else {
      orig = (jet!="" && host==jet) ? "Jetson" : "nuvem " host
      if ($6=="-") { tag="CERTO"; msg="conectado (sem offset gravado: lag nao medido)" }
      else if ($6+0 > lagmax+0) { tag="ATENCAO"; msg="ATRASADO, lag " $6 " (limite " lagmax ")" }
      else { tag="CERTO"; msg="em dia, lag " $6 }
    }
    printf "%-12s %-26s %-36s %-22s %s\n", "[ " tag " ]", $1, $2, orig, msg
  }' | sort -k4,5)
  echo "$RES"
  n_at=$(grep -c 'ATENCAO' <<<"$RES"); [ "$n_at" -gt 0 ] && naviso=$((naviso+n_at)) && LISTA_AVISOS+=("$n_at grupo(s) de consumo parados ou atrasados (veja a secao 3)")
  n_ok=$(grep -c 'CERTO' <<<"$RES"); nok=$((nok+n_ok))
  echo "(grupos 'grupo-teste-*' e 'leitor-*' omitidos; grupo parado costuma ser sobra de teste antigo)"
  echo
  echo "${NEG}## 4. Mapa: cada topico e quem esta lendo agora${FIM}"
  echo "$GRUPOS" | awk -v jet="$JETSON_IP" '
    NF==9 && $1!="GROUP" && $7!="-" && $1 !~ /^(grupo-teste-|leitor)/ {
      host=$8; sub(/^\//,"",host); o=(jet!="" && host==jet)?"Jetson":"nuvem"; print $2, $1 "(" o ")" }' \
    | sort -u | awk '{ if ($1!=p) { if (NR>1) printf "\n"; printf "%-36s <- %s", $1, $2; p=$1 } else printf ", %s", $2 } END { printf "\n" }'
  n_i9=$(echo "$GRUPOS" | awk 'NF==9 && $2=="ods.i1.detections" && $7!="-" && tolower($1) ~ /i9/ {print $1}' | sort -u | wc -l)
  if [ "$n_i9" -gt 1 ]; then
    aviso "$n_i9 grupos de I9 lendo ods.i1.detections ao mesmo tempo: pode haver um I9 duplicado" "veja a origem de cada um na secao 3; o que nao for da Jetson e de outra equipe (pergunte a VER-3)"
  fi
  echo

  # ---------- 5. Trafego ----------
  echo "${NEG}## 5. Trafego: os topicos estao recebendo mensagens? (janela de ${JANELA}s)${FIM}"
  echo "O Kafka nao diz quem publica; inferimos pelo container de pe e pelo crescimento do topico."
  resta=$(( JANELA - (SECONDS - T0) ))
  [ "$resta" -gt 0 ] && { echo "medindo por mais ${resta}s..."; sleep "$resta"; }
  off > "$O2"
  declare -A DONO=( [ods.i1.command]="nuvem" [ods.i1.detections]="I1" [ods.i2.tracks]="I2" [ods.i3.calibration]="I3"
    [ods.i6.code_read]="I6" [ods.i6.image_analysis]="I6" [ods.i7.plate_read]="I7"
    [ods.industria.defeito_classificado]="I8" [ods.i9.ppe_compliance]="I9" )
  declare -A CONT=( [ods.i6.image_analysis]="i6" [ods.i6.code_read]="i6" [ods.i7.plate_read]="i7" [ods.industria.defeito_classificado]="i8" )
  while read -r t a d dl; do
    [ -z "$t" ] && continue
    dono="${DONO[$t]:-?}"; c="${CONT[$t]:-}"
    linha=$(printf '%-36s dono %-6s +%s mensagens' "$t" "$dono" "$dl")
    if [ -n "$c" ] && docker ps --format '{{.Names}}' | grep -q -- "-$c-"; then
      if [ "$dl" -gt 0 ]; then ok "$linha  (container $c publicando)"
      elif [ "$t" = "ods.i6.code_read" ]; then info "$linha  (o I6 so publica quando le um QR; image_analysis mostra o fluxo)"
      else falha "$linha  (container $c esta de pe mas NAO publicou)" "docker logs --tail 50 \$(docker ps --format '{{.Names}}' | grep -- -$c-)"; fi
    else
      if [ "$dl" -gt 0 ]; then info "$linha"
      else info "$linha  (normal sem sessao ou fora da build)"; fi
    fi
  done < <(awk -F: 'NR==FNR{a[$1":"$2]=$3; next} $1 ~ /^ods\.(i[0-9]|industria)/ {k=$1":"$2; print $1, a[k]+0, $3, $3-(a[k]+0)}' "$O1" "$O2")
  echo

  # ---------- 6. Teste de sessao ----------
  if [ "$SESSAO" = 1 ]; then
    echo "${NEG}## 6. Teste de sessao no I1 (I1 -> I2 e I1 -> I9)${FIM}"
    I1C=$(docker ps --format '{{.Names}}' | grep -- '-i1-' | head -1)
    if [ -z "$I1C" ]; then
      falha "container do I1 nao esta rodando" "suba a build inf_a4 (./ods.sh trocar inf)"
    else
      if [ "$SIM" != 1 ]; then
        read -r -p "Isto publica START no Kafka COMPARTILHADO e ocupa a GPU por ~1 min. Ninguem mais esta usando o I1? [s/N] " r
        case "$r" in s|S) ;; *) echo "cancelado"; SESSAO=0 ;; esac
      fi
    fi
    if [ "$SESSAO" = 1 ] && [ -n "$I1C" ]; then
      TS=$(date +%Y%m%d-%H%M%S)
      testar() {
        local sq="$1" extra="$2" antes depois d1 d2 log
        antes=$(off)
        send "{\"action\": \"START\", \"squad\": \"$sq\", \"source_id\": \"inf-teste-$TS-$sq\", \"max_frames\": 150}"
        sleep 25
        depois=$(off)
        log=$(docker logs --since 40s "$I1C" 2>&1 | grep -E "'$sq'" | grep -E "encerrada|Erro")
        [ -n "$log" ] && echo "$log" | sed 's/^/             log do I1: /'
        d1=$(( $(soma "$depois" ods.i1.detections) - $(soma "$antes" ods.i1.detections) ))
        d2=$(( $(soma "$depois" "$extra") - $(soma "$antes" "$extra") ))
        if echo "$log" | grep -q "(error)"; then
          falha "$sq: a sessao do I1 terminou com ERRO (veja 'Erro ao executar' acima)" "se for 'Nenhum video encontrado', o arquivo do video dessa equipe nao esta em /home/sys2/SIS-2/videos"
        elif [ "$d1" -gt 0 ]; then
          ok "$sq: o I1 publicou +$d1 em ods.i1.detections"
          if [ "$d2" -gt 0 ]; then ok "$sq: $extra +$d2 (o consumidor do I1 respondeu)"
          else falha "$sq: $extra +0 (o consumidor do I1 nao publicou)" "docker logs --tail 50 do container desse consumidor"; fi
        else
          falha "$sq: ods.i1.detections +0 (o I1 nao publicou)" "docker logs --tail 80 $I1C"
        fi
      }
      testar VER3 ods.i9.ppe_compliance
      testar INV1 ods.i2.tracks
    fi
    echo
  fi
fi

# ---------- Resumo ----------
if [ -s "$ERRLOG" ]; then
  echo "${NEG}## Mensagens das ferramentas (primeiras linhas)${FIM}"
  grep -v -i "KIP-848\|rebalance protocol\|deprecated" "$ERRLOG" | sort | uniq -c | sort -rn | head -8
  echo
fi
echo "${NEG}================ RESUMO ================${FIM}"
echo "${VERDE}CERTO: $nok${FIM}   ${VERM}ERRO: $nerro${FIM}   ${AMAR}ATENCAO: $naviso${FIM}"
if [ "$nerro" -gt 0 ]; then
  echo; echo "${VERM}ERROS a resolver:${FIM}"
  for m in "${LISTA_ERROS[@]}"; do echo "  - $m"; done
fi
if [ "$naviso" -gt 0 ]; then
  echo; echo "${AMAR}Pontos de atencao:${FIM}"
  for m in "${LISTA_AVISOS[@]}"; do echo "  - $m"; done
fi
[ "$nerro" -eq 0 ] && [ "$naviso" -eq 0 ] && echo "Tudo certo."
[ -n "$OUT" ] && echo && echo "Saida gravada em: $OUT"
sleep 0.3
[ "$nerro" -eq 0 ]
