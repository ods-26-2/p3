#!/usr/bin/env bash
# a6.sh — build do A6 · Libras (APL-2) com a cadeia inteira NA PLACA: I4 (inf_i4) -> A6 <-> S6 (P3 / SIS-1).
#
#   ./a6.sh                  o mesmo que ./a6.sh subir
#   ./a6.sh subir            sobe a inf_i4 (I4 + P4 simulado) se ela não estiver de pé, confere a placa,
#                                  baixa o código, constrói o que falta e sobe o S6 e o A6
#   ./a6.sh subir --reconstruir   reconstrói as imagens do A6 e do S6 (a da inf_i4 não)
#   ./a6.sh tocar [VIDEO]    toca um vídeo no P4 simulado da inf_i4 (padrão: A6_TESTE_VIDEO); os sinais
#                                  do I4 aparecem no tradutor e no log do A6
#   ./a6.sh p4 [iniciar [VIDEO]|parar|status]   com I4_FONTE=p4 na inf_i4: o P4 REAL da SIS-2 em laço
#                                  (= ../inf_i4/inf_i4.sh p4 …); a tela do A6 sincroniza pelo ods.session.started dele
#   ./a6.sh video [NOME|CAMINHO …]   sem argumento: os vídeos copiados para o A6 (volume a6-videos, /videos) e o
#                                  que a tela toca; com argumento: copia um vídeo da pasta A6_VIDEOS_DIR (nome) ou
#                                  de qualquer caminho da placa para /videos (A6_VIDEO_PATH escolhe o da tela)
#   ./a6.sh trajetoria [ID]  confere se o A6 gravou a trajetória que o S6 publicou em
#                                  ods.s6.synthesis.trajectory (/app/avatar/entry/traj_<ID>.json; o A6
#                                  9b6f0fa assina o tópico); se faltar, a copia do Kafka com docker cp; sem
#                                  ID, a última
#   ./a6.sh traduzir "TEXTO" pede ao A6 a tradução português -> Libras (o A6 manda o comando ao S6)
#   ./a6.sh testar           teste da cadeia (S6 real pelo Kafka, vídeo pelo I4 até o A6, contrato com o
#                                  validador da INV-2) → resultados/aceite-a6-*.txt
#   ./a6.sh repos [s6|a6|i4] testes das equipes da cadeia: unitários do S6 (os test_s6_* do repositório i4,
#                                  contra o s6), integração do A6 com o S6 real (testar_com_s6.py da APL-2) e
#                                  a suíte do I4 (../inf_i4/inf_i4.sh repos) → resultados/repos-a6-*.txt
#   ./a6.sh verificar [kafka|s6|a6|i4|todas] [--completo]   cada parte ISOLADA, com entradas do P3: Kafka;
#                                  S6 por comandos direto no Kafka (síntese, trajetória, erros, idempotência,
#                                  léxico × A6; --completo: cada glosa do S6); A6 por rota HTTP e sinais de
#                                  teste no Kafka (sessão p3-verif-*); I4 + P4 = inf_i4.sh testar
#                                  → resultados/verificar-a6-*.txt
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
ONESHOT=(kafka-topicos a6-videos)

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

# ---------------------------------------------------------------- Kafka: só o da PLACA (09/12/2026)
# A cadeia do A6 roda inteira no Kafka da turma NA PLACA (decisão do usuário): nunca o da nuvem, nem por
# a6.local.env. Recusa qualquer comando com outro broker (o host tem de ser o JETSON_IP).
[[ "${KAFKA_BROKER%%:*}" == "${JETSON_IP:?defina JETSON_IP no a6.env}" ]] \
  || erro "KAFKA_BROKER=$KAFKA_BROKER não é o Kafka da placa ($JETSON_IP:9093). A cadeia do A6 usa só o da placa:
  confira o a6.env e o a6.local.env (tire o KAFKA_BROKER de lá)."

BASE=inf_i4
BASE_DIR="$ODS_DIR_BUILDS/$BASE"
TOPICOS_RE='^ods\.(s6\.synthesis\.(command|reply|trajectory)|i4\.(sign|facial_marker))$'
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

# Fonte dos quadros do I4 na inf_i4 (I4_FONTE: sim = P4 simulado, p4 = P4 real da SIS-2), como o inf_i4.sh a vê
fonte_da_base() {
  ( cd "$BASE_DIR" && set -a && source "./$BASE.env" \
      && { [[ ! -f "$BASE.local.env" ]] || source "./$BASE.local.env"; } && echo "${I4_FONTE:-sim}" )
}
# Modo do I4 na inf_i4 (I4_MODO: calibrado = DTW com as pessoas calibradas, só publica o reconhecido; geral)
modo_da_base() {
  ( cd "$BASE_DIR" && set -a && source "./$BASE.env" \
      && { [[ ! -f "$BASE.local.env" ]] || source "./$BASE.local.env"; } \
      && echo "${I4_MODO:-calibrado} ${I4_USUARIOS:-hugo,lucas,giulia}" )
}
p4_da_base() { "$BASE_DIR/$BASE.sh" p4 "$@"; }

subir_base() {
  checar_broker_base
  local img_i4 c
  img_i4="ods-i4-p3:$(ref_da_base I4_REF)"
  c=$(container_de "ods-$BASE" i4)
  if base_de_pe && [[ "$(docker inspect -f '{{.Config.Image}}' "$c" 2>/dev/null)" == "$img_i4" ]]; then
    ok "$BASE (I4 + P4 simulado) de pé"; return 0
  fi
  base_de_pe && etapa "A $BASE roda outro commit do I4 (esperado ${img_i4:0:17}…): atualizando a base"
  base_de_pe || etapa "Subindo a base $BASE (I4 ao vivo + P4 simulado tocando o vídeo)"
  "$BASE_DIR/$BASE.sh" subir || erro "a $BASE não subiu: o A6 ficaria sem o I4 (veja $BASE_DIR/$BASE.sh status)"
}

checar_entradas() {
  checar_broker_base
  base_de_pe || aviso "a $BASE não está de pé: o A6 sobe, mas sem sinais do I4 (./a6.sh subir a sobe antes)"
  return 0
}

# ---------------------------------------------------------------- subida

# Antes de construir (lib.sh, 08/12/2026): commit novo que não muda nada do que entra na imagem (Dockerfile,
# requirements e o que ele copia, conferido no dockerfile.python da INV-2 e no Dockerfile da APL-2) só
# ganha a tag nova na imagem que já existe, sem build. Ex.: o S6 1f71c26 só acrescentou calibragem/ (o 330d69b
# passou a copiá-la: imagem nova).
antes_de_construir() {
  reaproveitar_imagem ods-s6 "$SRC_DIR/s6" "$S6_REF" dockerfile.python requirements-s6.txt .dockerignore \
    ods_bus feature_extraction schema synthesis s6_pipeline.py bus_service.py lexicon_parquet calibragem
  reaproveitar_imagem ods-a6 "$SRC_DIR/a6" "$A6_REF" Dockerfile .dockerignore lexicon_a6.json \
    sugestao_correcao_pipeline.py kafka_integration.py mock_s6_e_i4.py servidor_a6.py avatar dataset_maos/keypoints
}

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

# trajectory_id da última trajetória do S6 que a tela do A6 mostra (A6 9b6f0fa, /api/state); "-" se nenhuma
trajetoria_da_tela() {
  estado_a6 | python3 -c 'import json,sys
try: t = json.load(sys.stdin).get("latest_s6_trajectory") or {}
except Exception: t = {}
print(t.get("trajectory_id") or "-")' 2>/dev/null || echo -
}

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
  local ve; ve=$(video_estado)
  if [[ "$ve" == VIDEO\ -* ]]; then aviso "a tela do A6 não acha o vídeo $A6_VIDEO_PATH: ./a6.sh video"
  else ok "tela do A6 com o vídeo $A6_VIDEO_PATH ($(awk '{ print $2 }' <<<"$ve"))"; fi
  if [[ "$(fonte_da_base 2>/dev/null)" == p4 ]]; then
    echo "  fonte do I4: P4 REAL (./a6.sh p4 iniciar|parar|status); a tela sincroniza pelo ods.session.started dele"
  fi
  echo "  sinais do I4: ./a6.sh tocar · tradução: ./a6.sh traduzir \"texto\" · teste: ./a6.sh testar"
  local modo; modo=$(modo_da_base 2>/dev/null || echo '? ?')
  echo "  I4 da $BASE: modo ${modo%% *}$([[ "${modo%% *}" == calibrado ]] && echo " (reconhece só ${modo#* }; o que o DTW rejeita não chega ao A6)")"
  return 0
}

# ---------------------------------------------------------------- uso

tocar() { "$BASE_DIR/$BASE.sh" tocar "${1:-$A6_TESTE_VIDEO}"; }

# GET /video/estado do A6 → "VIDEO <id ou -> SESSAO <session_id ou -> <início ou ->"
video_estado() {
  curl -s -m 5 "$URL_A6/video/estado" 2>/dev/null | python3 -c 'import json, sys
try: d = json.load(sys.stdin)
except Exception: print("VIDEO - SESSAO - -"); sys.exit()
s = d.get("sessao") or {}
print("VIDEO", d.get("video") or "-", "SESSAO", s.get("session_id") or "-", s.get("published_at") or s.get("started_at") or "-")' 2>/dev/null \
    || echo "VIDEO - SESSAO - -"
}

VOL_VIDEOS="${PROJETO}_a6-videos"

# Trajetórias: desde o S6 d06db83 (04/12/2026) o S6 publica cada uma como evento em
# ods.s6.synthesis.trajectory (payload: trajectory_id, fps, frame_count, coordinates, frames) e a resposta
# traz o trajectory_id. O A6 9b6f0fa assina o tópico e grava cada uma em <pasta>/traj_<trajectory_id>.json:
TRAJ_A6=/app/avatar/entry
TOPICO_TRAJ=ods.s6.synthesis.trajectory
# Arquivo em que o A6 registra cada mensagem que recebe do Kafka (kafka_integration.py, save_dir padrão)
HIST_A6=/app/mensagens_recebidas_kafka/historico_kafka.jsonl
# A6 184228b: o Blender (generate_video.py, sem --keep-json) gera /app/avatar/saida/traj_<id>.glb e MOVE o
# JSON para <pasta>/_processados/: a conferência aceita as duas pastas
GLB_A6=/app/avatar/saida
traj_a6() {   # traj_a6 <trajectory_id>: caminho do JSON da trajetória no A6 (entry/ ou entry/_processados/)
  local p
  for p in "$TRAJ_A6/traj_$1.json" "$TRAJ_A6/_processados/traj_$1.json"; do
    docker exec "$A6_CONTAINER" test -f "$p" 2>/dev/null && { echo "$p"; return 0; }
  done
  return 1
}

# Os containers de pé são os desta versão da build? (nome fixo e imagem do commit do a6.env). Um
# "git checkout" novo sem "./a6.sh subir" deixa rodando os antigos (nomes ods-a6-a6-1/ods-a6-s6-1, outra
# imagem): o teste acharia os containers pelos rótulos, mas o "docker cp"/"docker exec" pelo nome falharia.
# Imprime um problema por linha; nada = tudo certo.
containers_desatualizados() {
  local svc nome img c real_nome real_img
  for svc in a6 s6; do
    if [[ $svc == a6 ]]; then nome=$A6_CONTAINER; img="ods-a6:$A6_REF"; else nome=$S6_CONTAINER; img="ods-s6:$S6_REF"; fi
    c=$(container_de "$PROJETO" "$svc")
    [[ -n "$c" ]] || { echo "$svc: nenhum container"; continue; }
    real_nome=$(docker inspect -f '{{.Name}}' "$c"); real_nome=${real_nome#/}
    real_img=$(docker inspect -f '{{.Config.Image}}' "$c")
    [[ "$real_nome" == "$nome" ]] || echo "$svc: o container se chama $real_nome (esperado $nome)"
    [[ "$real_img" == "$img" ]] || echo "$svc: roda a imagem ${real_img:0:20}… (esperada ${img:0:20}…)"
  done
}

exigir_containers_atuais() {
  local p; p=$(containers_desatualizados)
  [[ -z "$p" ]] || erro "os containers de pé não são os desta versão da build:
$(sed 's/^/  /' <<<"$p")
  Rode ./a6.sh subir (constrói o que falta e recria o A6 e o S6 com os nomes ${A6_CONTAINER}/${S6_CONTAINER})."
}

# As últimas N mensagens do tópico das trajetórias (uma por linha) em <arquivo>. Tópico de 1 partição
# (o kafka-topicos o cria assim).
ultimas_trajetorias() {   # ultimas_trajetorias <arquivo> [N]
  local arq=$1 n=${2:-20} fim ini
  : > "$arq"
  fim=$(kafka kafka-get-offsets --bootstrap-server "$KAFKA_BROKER" --topic "$TOPICO_TRAJ" 2>/dev/null \
    | awk -F: '$2 == 0 { print $3 }')
  [[ "${fim:-0}" =~ ^[0-9]+$ ]] && (( fim > 0 )) || return 0
  ini=$(( fim > n ? fim - n : 0 ))
  kafka kafka-console-consumer --bootstrap-server "$KAFKA_BROKER" --topic "$TOPICO_TRAJ" --partition 0 \
    --offset "$ini" --max-messages "$(( fim - ini ))" --timeout-ms 20000 >> "$arq" 2>/dev/null || true
}

# Confere se o A6 gravou a trajetória do Kafka (traj_<id>.json); se faltar, copia o payload do evento para lá
# (docker cp, pelo nome fixo do container). Desde o A6 9b6f0fa é só conferência.
trajetoria() {   # trajetoria [TRAJECTORY_ID]
  local tmp info rc=0 tid nq fps ses pub
  rodando "$PROJETO" a6 || erro "o A6 precisa estar de pé: ./a6.sh subir"
  exigir_containers_atuais
  tmp=$(mktemp -d)
  ultimas_trajetorias "$tmp/eventos.jsonl" 50
  info=$(python3 - "$tmp/eventos.jsonl" "${1:-}" "$tmp" <<'EOF'
import json, re, sys
arq, quer, pasta = sys.argv[1:4]
ev = None
for linha in open(arq, encoding="utf-8"):
    linha = linha.strip()
    if not linha.startswith("{"):
        continue
    try:
        m = json.loads(linha)
    except json.JSONDecodeError:
        continue
    p = m.get("payload") or {}
    if p.get("trajectory_id") and (not quer or p["trajectory_id"] == quer):
        ev = m
if ev is None:
    sys.exit(3)
p = ev["payload"]
tid = str(p["trajectory_id"])
if not re.fullmatch(r"[A-Za-z0-9._-]+", tid) or tid.startswith("."):
    sys.exit(4)
with open(f"{pasta}/{tid}.json", "w", encoding="utf-8") as f:
    json.dump(p, f, ensure_ascii=False)
print(tid, p.get("frame_count", "-"), p.get("fps", "-"), ev.get("session_id") or "-", ev.get("published_at") or "-")
EOF
  ) || rc=$?
  if (( rc != 0 )); then
    rm -rf -- "$tmp"
    case $rc in
      3) if [[ -n "${1:-}" ]]; then erro "a trajetória $1 não está entre as 50 últimas de $TOPICO_TRAJ"
         else erro "nenhuma trajetória em $TOPICO_TRAJ (./a6.sh traduzir \"texto\")"; fi ;;
      4) erro "trajectory_id com caracteres inesperados no Kafka" ;;
      *) erro "não consegui ler as trajetórias de $TOPICO_TRAJ" ;;
    esac
  fi
  read -r tid nq fps ses pub <<<"$info"
  local ja
  if ja=$(traj_a6 "$tid"); then
    rm -rf -- "$tmp"
    ok "trajetória $tid ($nq quadros, $fps fps, sessão $ses, publicada $pub): o A6 já a gravou em $ja"
    docker exec "$A6_CONTAINER" test -f "$GLB_A6/traj_$tid.glb" 2>/dev/null \
      && ok "avatar 3D gerado: $GLB_A6/traj_$tid.glb" || aviso "sem $GLB_A6/traj_$tid.glb (o Blender ainda gera, ou falhou: ./a6.sh log a6)"
    return 0
  fi
  if ! docker cp "$tmp/$tid.json" "$A6_CONTAINER:$TRAJ_A6/traj_$tid.json"; then
    rm -rf -- "$tmp"; erro "não consegui copiar para $A6_CONTAINER:$TRAJ_A6/traj_$tid.json"
  fi
  rm -rf -- "$tmp"
  aviso "o A6 não tinha a trajetória $tid (ele assina $TOPICO_TRAJ desde o 9b6f0fa: ./a6.sh log a6)"
  ok "trajetória $tid ($nq quadros, $fps fps, sessão $ses, publicada $pub): Kafka → $A6_CONTAINER:$TRAJ_A6/traj_$tid.json"
}

# Quantas vezes <texto> aparece no histórico do que o A6 recebeu pelo Kafka (0 se não houver o arquivo)
no_historico_a6() {   # no_historico_a6 <texto>
  local n
  n=$(docker exec "$A6_CONTAINER" grep -c -F -- "$1" "$HIST_A6" 2>/dev/null) || true
  [[ "$n" =~ ^[0-9]+$ ]] && echo "$n" || echo 0
}

# Sem argumento: o que há no volume e o que a tela toca. Com argumentos: copia cada vídeo para o volume. Um
# nome sem "/" vem da pasta A6_VIDEOS_DIR (da SIS-2: lida pelo Docker, só leitura); um caminho, da placa.
video() {
  docker volume inspect "$VOL_VIDEOS" >/dev/null 2>&1 || erro "o volume $VOL_VIDEOS ainda não existe: ./a6.sh subir"
  if (( $# == 0 )); then
    echo "Vídeos copiados para o A6 (volume $VOL_VIDEOS, /videos no container):"
    docker run --rm --network none -v "$VOL_VIDEOS:/videos:ro" --entrypoint ls "$KAFKA_IMG" -l /videos | sed 's/^/  /'
    echo "A tela toca A6_VIDEO_PATH=$A6_VIDEO_PATH · /video/estado: $(video_estado)"
    return 0
  fi
  local a origem nome
  for a in "$@"; do
    if [[ "$a" == */* ]]; then origem=$a; [[ "$origem" == /* ]] || origem="$PWD/$origem"
    else origem="$A6_VIDEOS_DIR/$a"; fi
    nome=$(basename "$origem")
    docker run --rm --network none --user 0 --entrypoint sh \
      --mount "type=bind,source=$origem,target=/origem/$nome,readonly" -v "$VOL_VIDEOS:/videos" \
      "$KAFKA_IMG" -c "cp -p '/origem/$nome' '/videos/.$nome.tmp' && mv '/videos/.$nome.tmp' '/videos/$nome'" \
      || erro "não consegui copiar $origem (o arquivo existe e o Docker consegue lê-lo?)"
    ok "copiado para o A6: /videos/$nome"
  done
  echo "  a tela toca A6_VIDEO_PATH ($A6_VIDEO_PATH). Para outro: A6_VIDEO_PATH=/videos/<nome> no a6.local.env e ./a6.sh subir"
}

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
# A6 9b6f0fa (--no-mock): trajectory_ref "kafka://ods.s6.synthesis.trajectory/<id>" quando a trajetória real
# chegou em até 18 s; "ENVIADO_AO_BARRAMENTO" (texto livre no ref) quando não
ref = str(rp.get("trajectory_id") or rp.get("trajectory_ref") or "-")
if ref.startswith("kafka://"):
    ref = ref.rsplit("/", 1)[-1]
print("TELA", rp.get("status", "-"), ref if ref and " " not in ref else "-")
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
  echo "Resposta do S6 REAL (log do S6):"
  docker logs --since 1m "$(container_de "$PROJETO" s6)" 2>&1 | grep -F "msg_id=$mid" | tail -1 \
    | sed 's/^/  /' | grep . || echo "  nenhuma ainda (./a6.sh log s6; comando $mid)"
  echo "  A trajetória vai pelo Kafka ($TOPICO_TRAJ) e o A6 a grava; para conferir: ./a6.sh trajetoria"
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
  exigir_containers_atuais
  checar_broker_base
  base_de_pe || erro "a $BASE (I4 + P4 simulado) não está de pé: ./a6.sh subir"
  local c6 cs ci cp
  c6=$(container_de "$PROJETO" a6); cs=$(container_de "$PROJETO" s6)
  ci=$(container_de "ods-$BASE" i4); cp=$(container_de "ods-$BASE" p4-sim)
  esperar_log s6 'S6 ouvindo' 60 || erro "o S6 não está ouvindo (./a6.sh log s6)"
  esperar_http "$URL_A6/" 60 || erro "o A6 não responde em $URL_A6"
  local fonte; fonte=$(fonte_da_base) || fonte=sim
  local modo usuarios; read -r modo usuarios <<<"$(modo_da_base 2>/dev/null || echo 'geral -')"
  # Com o P4 real, o I4 só lê depois do "p4 iniciar" (o teste o faz na parte 2)
  if [[ "$fonte" != p4 ]]; then
    docker logs "$ci" 2>&1 | grep 'Aguardando frames' >/dev/null || erro "o I4 da $BASE ainda não lê o P4 simulado ($BASE_DIR/$BASE.sh log)"
  fi
  ok "A6, S6 e I4 prontos (fonte do I4: $fonte, modo $modo)"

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
  ler_novas "$TOPICO_TRAJ" "$pasta/offsets-0.txt" "$pasta/offsets-1.txt" "$pasta/s6.trajectory.jsonl"
  local saida_c
  saida_c=$(docker run --rm --network none --entrypoint python -e PYTHONPATH=/app \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$ODS_DIR_APP/$pasta:/p3/msgs:ro" \
    "ods-s6:$S6_REF" -u /p3/contrato/validar_s6.py /p3/msgs/s6.command.jsonl /p3/msgs/s6.reply.jsonl "${mid:--}" \
    /p3/msgs/s6.trajectory.jsonl 2>&1) || true
  echo "$saida_c" > "$pasta/contrato-s6.txt"
  local ca cv cprod cerr ra rv rprod rstat rref rfr runk rerr
  read -r _ ca cv cprod cerr <<<"$(grep '^COMANDO ' <<<"$saida_c" || echo "COMANDO 0 0 - validador_não_rodou")"
  read -r _ ra rv rprod rstat rref rfr runk rerr <<<"$(grep '^RESPOSTA ' <<<"$saida_c" || echo "RESPOSTA 0 0 - - - - - validador_não_rodou")"
  local ta tv tprod tn tses terr
  read -r _ ta tv tprod _ tn tses terr <<<"$(grep '^TRAJETORIA ' <<<"$saida_c" || echo "TRAJETORIA 0 0 - - - - validador_não_rodou")"
  # O A6 registrou a resposta? (histórico do que ele recebe pelo Kafka; o log dele só mostra
  # "Trajetória: None", porque procura o trajectory_ref, que o S6 d06db83 não manda mais)
  local h_rpl=0 h_traj=0 arq_traj=0 tela_estado=- traj_arq=
  [[ -n "$mid" && "$mid" != - ]] && h_rpl=$(no_historico_a6 "\"correlation_id\": \"$mid\"")
  if [[ -n "$rref" && "$rref" != - ]]; then
    h_traj=$(no_historico_a6 "\"trajectory_id\": \"$rref\"")
    # A6 9b6f0fa: grava a trajetória do Kafka em $TRAJ_A6/traj_<id>.json (até 20 s depois da resposta)
    limite=$((SECONDS + 20))
    until traj_arq=$(traj_a6 "$rref"); do
      (( SECONDS < limite )) || break
      sleep 2
    done
    [[ -n "$traj_arq" ]] && arq_traj=1
    tela_estado=$(trajetoria_da_tela)
  fi

  # ---- 2. vídeo -> I4 -> A6
  local t1 tocou=0 p4_estava=0 sessao_p4="" p4_desc=""
  if [[ "$fonte" == p4 ]]; then
    # P4 REAL: o vídeo em laço numa sessão nova (reinicia o P4 desta build, se rodava; o i4 é reiniciado)
    p4_da_base pid >/dev/null 2>&1 && { p4_estava=1; p4_da_base parar; }
    etapa "P4 real da $BASE: $A6_TESTE_VIDEO em laço por ${A6_TESTE_P4_S}s (e mais ${A6_TESTE_FOLGA_S}s)"
    t1=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    p4_da_base iniciar "$A6_TESTE_VIDEO" || erro "não consegui ligar o P4 real ($BASE_DIR/$BASE.sh p4 status)"
    sessao_p4=$(p4_da_base sessao 2>/dev/null || true)
    sleep "$A6_TESTE_P4_S"
    p4_da_base pid >/dev/null 2>&1 && [[ -n "$sessao_p4" ]] && tocou=1
    p4_desc="P4 real, sessão ${sessao_p4:-?}, ${A6_TESTE_P4_S}s de laço"
    sleep "$A6_TESTE_FOLGA_S"
  else
    etapa "Tocando $A6_TESTE_VIDEO no P4 simulado da $BASE"
    t1=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    tocar "$A6_TESTE_VIDEO" || erro "não consegui pedir o vídeo ao P4 simulado"
    etapa "Esperando o vídeo terminar (no ritmo dele) e mais ${A6_TESTE_FOLGA_S}s"
    limite=$((SECONDS + 900))
    while (( SECONDS < limite )); do
      docker logs --since "$t1" "$cp" 2>&1 | grep "^\[P4-sim\] fim de $A6_TESTE_VIDEO" >/dev/null && { tocou=1; break; }
      sleep 5
    done
    sleep "$A6_TESTE_FOLGA_S"
  fi
  offsets_brutos > "$pasta/offsets-2.txt"
  local d_sinal d_marc no_a6 descart qwen_ok qwen_err qwen_t1
  d_sinal=$(delta ods.i4.sign "$pasta/offsets-1.txt" "$pasta/offsets-2.txt")
  d_marc=$(delta ods.i4.facial_marker "$pasta/offsets-1.txt" "$pasta/offsets-2.txt")
  # Até o f9bd2d8 o A6 chamava a API Qwen3 ANTES de registrar cada sinal do I4 (dentro do laço do
  # consumidor); no bc08735 a chamada vai numa thread ao fechar a frase. Espera o "I4 -> A6" por até
  # A6_TESTE_A6I_S.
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
  if [[ "$fonte" == p4 ]]; then
    cp "$BASE_DIR/estado/p4-real.log" "$pasta/p4-real.log" 2>/dev/null || true
  else docker logs --since "$t1" "$cp" > "$pasta/p4-sim.log" 2>&1 || true; fi
  qwen_t1=$(docker logs --since "$t1" "$c6" 2>&1 | grep -c '^\[QWEN3\]' || true)
  descart=$(grep -c 'mensagem descartada' "$pasta/a6.log" || true)
  qwen_ok=$(grep -cE '^\[QWEN3\] Frase (completa )?em português' "$pasta/a6.log" || true)
  qwen_err=$(grep -m1 '^\[QWEN3\] Erro' "$pasta/a6.log" | cut -c1-140 || true)
  # Tela do A6: vídeo servido e sessão vista (o ods.session.started do P4 real; o simulado não publica)
  local ve ve_video ve_sessao ve_codigo
  ve=$(video_estado); ve_video=$(awk '{ print $2 }' <<<"$ve"); ve_sessao=$(awk '{ print $4 }' <<<"$ve")
  ve_codigo=$(curl -s -o /dev/null -m 10 -r 0-1023 -w '%{http_code}' "$URL_A6/video/arquivo" || true)
  if [[ "$fonte" == p4 && "$p4_estava" == 0 ]]; then p4_da_base parar || true
  elif [[ "$fonte" == p4 ]]; then ok "o P4 real fica rodando, como estava antes do teste"; fi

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
  if (( ta == 1 && tv == 1 )) && [[ "$tprod" == S6 ]]; then
    registrar T-S6J PASSOU "S6 publicou a trajetória ($TOPICO_TRAJ, EV-SERVICO)" "$rref · $tn quadros · sessão $tses"
  elif (( ta == 1 )); then registrar T-S6J FALHOU "S6 publicou a trajetória ($TOPICO_TRAJ, EV-SERVICO)" "producer $tprod, válida $tv: $terr"
  else registrar T-S6J FALHOU "S6 publicou a trajetória ($TOPICO_TRAJ, EV-SERVICO)" "$terr"; fi
  if (( h_rpl > 0 )); then
    registrar T-A6R PASSOU "A6 consumiu a resposta do S6 real" "correlation_id $mid no histórico do A6 ($HIST_A6)"
  elif [[ -z "$rref" || "$rref" == - ]]; then registrar T-A6R FALHOU "A6 consumiu a resposta do S6 real" "sem resposta do S6 para conferir"
  elif grep 'S6 -> A6: REPLY DE SÍNTESE' "$pasta/a6.log" >/dev/null; then
    registrar T-A6R PASSOU "A6 consumiu a resposta do S6 real" "'S6 -> A6: REPLY DE SÍNTESE' no log do A6 (histórico não lido)"
  else registrar T-A6R FALHOU "A6 consumiu a resposta do S6 real" "nem no histórico nem no log do A6"; fi
  # A trajetória chega ao A6? (o 9b6f0fa assina $TOPICO_TRAJ e a grava em $TRAJ_A6/traj_<id>.json)
  if (( arq_traj )); then
    registrar T-A6T PASSOU "A6 recebeu a trajetória do S6 real" "$traj_arq no A6$( (( h_traj > 0 )) && echo ' e no histórico')"
  elif [[ -z "$rref" || "$rref" == - ]]; then registrar T-A6T FALHOU "A6 recebeu a trajetória do S6 real" "sem resposta do S6 para conferir"
  elif (( h_traj > 0 )); then registrar T-A6T FALHOU "A6 recebeu a trajetória do S6 real" "trajectory_id $rref no histórico, mas sem $TRAJ_A6/traj_$rref.json (./a6.sh log a6)"
  else registrar T-A6T FALHOU "A6 recebeu a trajetória do S6 real" "nem arquivo nem histórico com $rref em 20 s (./a6.sh log a6; ./a6.sh trajetoria $rref)"; fi
  # Avatar 3D (A6 184228b): o Blender da imagem gera $GLB_A6/traj_<id>.glb numa thread (até 120 s)
  if (( arq_traj )); then
    limite=$((SECONDS + ${A6_TESTE_GLB_S:-150}))
    until docker exec "$A6_CONTAINER" test -f "$GLB_A6/traj_$rref.glb" 2>/dev/null; do
      (( SECONDS < limite )) || break
      sleep 3
    done
    docker logs --since "$t0" "$A6_CONTAINER" > "$pasta/a6-glb.log" 2>&1 || true
    if docker exec "$A6_CONTAINER" test -f "$GLB_A6/traj_$rref.glb" 2>/dev/null; then
      registrar T-A6G PASSOU "avatar 3D (.glb) gerado pelo Blender" "$GLB_A6/traj_$rref.glb ($(docker exec "$A6_CONTAINER" stat -c %s "$GLB_A6/traj_$rref.glb" 2>/dev/null || echo '?') bytes)$(grep -o 'gerado com sucesso em [0-9.]*s' "$pasta/a6-glb.log" | tail -1 | sed 's/^/; /')"
    elif grep -E 'Blender não encontrado|generate_video.py falhou|Falha ao gerar GLB' "$pasta/a6-glb.log" >/dev/null; then
      registrar T-A6G FALHOU "avatar 3D (.glb) gerado pelo Blender" "$(grep -E 'Blender não encontrado|generate_video.py falhou|Falha ao gerar GLB' "$pasta/a6-glb.log" | tail -1 | cut -c1-200)"
    else registrar T-A6G AVISO "avatar 3D (.glb) gerado pelo Blender" "sem $GLB_A6/traj_$rref.glb em ${A6_TESTE_GLB_S:-150}s e sem erro no log (./a6.sh log a6)"; fi
  else registrar T-A6G FALHOU "avatar 3D (.glb) gerado pelo Blender" "sem a trajetória no A6 (T-A6T)"; fi
  # A tela: o /api/translate devolve a trajetória real (até 18 s) ou ela aparece depois no /api/state. No A6
  # 184228b a tela só troca depois que o Blender gera o .glb (até 120 s): relê o estado depois do T-A6G
  if [[ -n "$rref" && "$rref" != - && "$tela_ref" != "$rref" && "$tela_estado" != "$rref" ]]; then
    tela_estado=$(trajetoria_da_tela)
  fi
  if [[ -n "$rref" && "$rref" != - && "$tela_ref" == "$rref" ]]; then
    registrar T-A6M PASSOU "a tela mostra a trajetória do S6 real" "/api/translate devolveu $tela_ref"
  elif [[ -n "$rref" && "$rref" != - && "$tela_estado" == "$rref" ]]; then
    registrar T-A6M PASSOU "a tela mostra a trajetória do S6 real" "$rref no /api/state (o /api/translate respondeu antes dela, ou o Blender demorou: ${tela_ref:-?})"
  elif [[ "$tela_ref" == traj_* || "$tela_ref" == sim-* ]]; then
    registrar T-A6M FALHOU "a tela mostra a trajetória do S6 real" "a tela usou o S6 SIMULADO do A6 (${tela_ref}); real: ${rref:-?} (rodando sem --no-mock?)"
  else registrar T-A6M FALHOU "a tela mostra a trajetória do S6 real" "/api/translate ${tela_ref:-?}, /api/state ${tela_estado:-?}; real: ${rref:-?}"; fi
  if [[ "$fonte" == p4 ]]; then
    if (( tocou )); then registrar T-P4S PASSOU "P4 real tocou o vídeo em laço" "$p4_desc"
    else registrar T-P4S FALHOU "P4 real tocou o vídeo em laço" "sessão '${sessao_p4:-?}', P4 parado antes do fim da janela ($pasta/p4-real.log)"; fi
  elif (( tocou )); then registrar T-P4S PASSOU "P4 simulado tocou o vídeo" "$(grep -m1 '^\[P4-sim\] fim de ' "$pasta/p4-sim.log" | cut -c1-100)"
  else registrar T-P4S FALHOU "P4 simulado tocou o vídeo" "sem 'fim de $A6_TESTE_VIDEO' no log do p4-sim em 15 min"; fi
  # Modo calibrado do I4: sinal fechado e rejeitado pelo DTW não vai ao Kafka (pessoa não calibrada no vídeo?)
  local fech_i4 nao_rec
  fech_i4=$(grep -cE '^\[FIM sinal|^>> sinal de' "$pasta/i4.log" || true)
  nao_rec=$(grep -cE '^ +NAO RECONHECIDO' "$pasta/i4.log" || true)
  if (( d_sinal > 0 )); then registrar T-I4 PASSOU "I4 publicou sinais do vídeo" "$d_sinal ods.i4.sign, $d_marc ods.i4.facial_marker (modo $modo)"
  elif [[ "$modo" == calibrado ]] && (( fech_i4 > 0 )); then
    registrar T-I4 AVISO "I4 publicou sinais do vídeo" "modo calibrado: $fech_i4 sinal(is) fechado(s), $nao_rec NÃO RECONHECIDO(s) pelo DTW, nenhum publicado (a pessoa do vídeo está entre $usuarios?)"
  else registrar T-I4 FALHOU "I4 publicou sinais do vídeo" "nenhum ods.i4.sign novo ($BASE_DIR/$BASE.sh sinais)"; fi
  if (( no_a6 > 0 )); then registrar T-A6I PASSOU "A6 recebeu os sinais do I4" "$no_a6 sinal(is) no log do A6"
  elif (( d_sinal == 0 )) && [[ "$modo" == calibrado ]] && (( fech_i4 > 0 )); then
    registrar T-A6I AVISO "A6 recebeu os sinais do I4" "nada a receber: o I4 não reconheceu sinal no vídeo (T-I4)"
  elif (( d_sinal > 0 && qwen_t1 == 0 )); then
    registrar T-A6I FALHOU "A6 recebeu os sinais do I4" "nenhum 'I4 -> A6' em ${A6_TESTE_A6I_S:-180}s ($d_sinal publicados) e nenhuma linha [QWEN3] (./a6.sh log a6)"
  else registrar T-A6I FALHOU "A6 recebeu os sinais do I4" "nenhum 'I4 -> A6' no log do A6 ($d_sinal publicados; $qwen_t1 linha(s) [QWEN3])"; fi
  if (( descart == 0 )); then registrar T-A6D PASSOU "A6 não descartou mensagens" "0 'mensagem descartada'"
  else registrar T-A6D FALHOU "A6 não descartou mensagens" "$descart; 1ª: $(grep -m1 'mensagem descartada' "$pasta/a6.log" | cut -c1-120)"; fi
  if [[ "$ve_video" != - && "$ve_codigo" =~ ^20[06]$ ]]; then
    registrar T-A6V PASSOU "tela do A6 serve o vídeo (A6_VIDEO_PATH)" "$ve_video em $A6_VIDEO_PATH; /video/arquivo HTTP $ve_codigo"
  else registrar T-A6V FALHOU "tela do A6 serve o vídeo (A6_VIDEO_PATH)" "vídeo '${ve_video}', HTTP ${ve_codigo:-?}: confira ./a6.sh video"; fi
  if [[ "$fonte" == p4 && -n "$sessao_p4" && "$ve_sessao" == "$sessao_p4" ]]; then
    registrar T-A6P PASSOU "tela sincronizada pela sessão do P4" "ods.session.started $sessao_p4 no /video/estado"
  elif [[ "$fonte" == p4 ]]; then
    registrar T-A6P FALHOU "tela sincronizada pela sessão do P4" "/video/estado com a sessão '${ve_sessao}', P4 '${sessao_p4:-?}'"
  else registrar T-A6P AVISO "tela sincronizada pela sessão do P4" "P4 simulado: não publica ods.session.started (a tela toca em laço, sem sincronia; ver I4_FONTE=p4)"; fi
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
    echo "Kafka: $KAFKA_BROKER · A6 ${A6_REF:0:7}, S6 ${S6_REF:0:7}, I4 $(cd "$BASE_DIR" && sed -n 's/^I4_REF=\(.......\).*/\1/p' "$BASE.env") ($BASE, modo $modo) · texto \"$A6_TESTE_TEXTO\" · vídeo $A6_TESTE_VIDEO, fonte do I4 $fonte${p4_desc:+ ($p4_desc)} · tela $A6_VIDEO_PATH · desde $t0"
    echo "Memória disponível: $ram_antes MB → $ram_depois MB"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-6s %-7s %-46s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Sinais que o A6 recebeu do I4 (modo $modo do I4; o calibrado só reconhece $usuarios, o geral acerta pouco ao vivo):"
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
#   A6 (a6 bc08735): sem testes unitários. O testar_com_s6.py da APL-2 é teste de INTEGRAÇÃO: manda
#      um comando ao S6 real pelo Kafka e espera a resposta; sai sempre com 0, então o resultado vem
#      da saída. Roda na imagem do A6 (o script não está nela: vai montado do clone).
#   I4 (i4, inf_i4): suíte tests/ da INV-2, pelo ../inf_i4/inf_i4.sh repos.
#   I5: fora. O A6 não consome o I5 (só a 6c o lista); a suíte dele é da build inf_i5 (usuário, 03/12/2026).
# O pytest é instalado no /tmp do container a cada vez (precisa de internet na placa).

ref_da_base() { sed -n "s/^$1=//p" "$BASE_DIR/$BASE.env" | tail -1; }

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
    -e PYTHONDONTWRITEBYTECODE=1 -e PYTHONPATH=/r/pkg:/r/pkg/s6:/tmp/pt -e ODS_KAFKA_BOOTSTRAP="$KAFKA_BROKER" \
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
    -e PYTHONDONTWRITEBYTECODE=1 -e KAFKA_BOOTSTRAP_SERVERS="$KAFKA_BROKER" -e ODS_KAFKA_BOOTSTRAP="$KAFKA_BROKER" \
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

veredito_a6() {
  if grep -F 'SUCESSO TOTAL' "$1" >/dev/null; then echo PASSOU
  elif grep -F 'REPLY RECEBIDA' "$1" >/dev/null; then echo AVISO
  elif grep -F 'CONFERÊNCIA NO KAFKA: o S6 respondeu' "$1" >/dev/null; then echo AVISO_SCRIPT
  elif grep -F 'Tempo esgotado' "$1" >/dev/null; then echo FALHOU
  else echo BLOQUEADO; fi
}

repos() {
  local so=${1:-todos}
  case "$so" in todos|s6|a6|i4) ;; *) erro "uso: ./a6.sh repos [s6|a6|i4]" ;; esac
  mkdir -p resultados
  local ts pasta rel v_s6=- v_a6=- v_i4=-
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

  {
    echo
    echo "Resumo"
    [[ "$v_s6" == - ]] || echo "  R-S6  $v_s6  $(resumo_pytest "$pasta/s6.txt")"
    [[ "$v_a6" == - ]] || echo "  R-A6  ${v_a6%_SCRIPT}  $(case $v_a6 in PASSOU) echo 'resposta do S6 recebida e avaliada pelo A6';; AVISO) echo 'resposta recebida, com sinais desconhecidos';; AVISO_SCRIPT) echo 'o S6 respondeu (conferido no Kafka), mas o script do A6 perdeu a resposta: ele assina o tópico com "latest" e um poll de 1 s antes de mandar o comando (defeito do script da APL-2)';; FALHOU) echo 'o S6 não respondeu ao comando do script (conferido no Kafka)';; *) echo 'não rodou (veja acima)';; esac)"
    [[ "$v_i4" == - ]] || echo "  R-I4  $v_i4  $(resumo_pytest "$pasta/i4.txt")"
  } | tee -a "$rel"
  echo; echo "Relatório: $ODS_DIR_APP/$rel"
}

# ---------------------------------------------------------------- verificação por parte (./a6.sh verificar)
#
# Cada parte isolada, com entrada feita pelo P3, em vez da cadeia de ponta a ponta do "testar" (09/12/2026):
#   kafka  broker, container da turma, tópicos, limite do tópico das trajetórias, consumidores do A6 e do S6
#   s6     comandos direto ao S6 pelo Kafka (contrato/verificar_s6.py, na imagem do S6): síntese, trajetória,
#          glosa desconhecida, erros controlados, speed_factor, marcador, idempotência, outro alvo, léxico
#   a6     rotas HTTP e consumo pelo Kafka (contrato/verificar_a6.py): página, estado, vídeo, avatar,
#          pré-validação, comando ao S6, trajetória real na tela, sinal/marcador do I4, sugestão, fechamento
#          da frase, Qwen3, envelope inválido; mais o histórico e os arquivos dentro do container do A6
#   i4     I4 + P4 simulado da inf_i4 (= ../inf_i4/inf_i4.sh testar)
# Efeitos: o S6 sintetiza ~10 pedidos (o A6 recebe as trajetórias; a tela mostra a última); a frase de
# teste do A6 (sessão p3-verif-*) chama a API Qwen3 uma vez. Nada é feito no container "kafka".

verificar_kafka() {
  local st v lst cfg lim t falta=()
  st=$(docker ps -a --filter name="^${KAFKA_CONTAINER:-kafka}\$" --format '{{.Status}}' || true)
  if [[ "$st" == Up* ]]; then registrar V-K1 PASSOU "container ${KAFKA_CONTAINER:-kafka} da turma de pé" "$st"
  else registrar V-K1 FALHOU "container ${KAFKA_CONTAINER:-kafka} da turma de pé" "${st:-ausente} (não é da build: avisar o dono)"; fi
  v=$(kafka kafka-broker-api-versions --bootstrap-server "$KAFKA_BROKER" 2>/dev/null | grep -m1 'id:' || true)
  if [[ -n "$v" ]]; then registrar V-K2 PASSOU "broker responde em $KAFKA_BROKER" "$(cut -c1-80 <<<"$v")"
  else registrar V-K2 FALHOU "broker responde em $KAFKA_BROKER" "sem resposta (docker inspect kafka: KAFKA_ADVERTISED_LISTENERS)"; return 0; fi
  lst=$(kafka kafka-topics --bootstrap-server "$KAFKA_BROKER" --list 2>/dev/null || true)
  for t in ods.s6.synthesis.command ods.s6.synthesis.reply "$TOPICO_TRAJ" ods.i4.sign ods.i4.facial_marker \
           ods.session.started ods.i4.lexicon_capture.command ods.i4.lexicon_capture.reply; do
    grep -qxF "$t" <<<"$lst" || falta+=("$t")
  done
  if (( ${#falta[@]} == 0 )); then registrar V-K3 PASSOU "tópicos da cadeia existem" "8 tópicos (A6, S6, I4, sessão, captura)"
  else registrar V-K3 FALHOU "tópicos da cadeia existem" "faltam: ${falta[*]} (o kafka-topicos do ./a6.sh subir os cria)"; fi
  cfg=$(kafka kafka-configs --bootstrap-server "$KAFKA_BROKER" --describe --entity-type topics --entity-name "$TOPICO_TRAJ" 2>/dev/null || true)
  lim=$(grep -o 'max.message.bytes=[0-9]*' <<<"$cfg" | head -n1 | cut -d= -f2)
  if [[ "${lim:-0}" =~ ^[0-9]+$ ]] && (( ${lim:-0} >= 5242880 )); then
    registrar V-K4 PASSOU "limite do tópico das trajetórias" "$TOPICO_TRAJ max.message.bytes $lim"
  else registrar V-K4 FALHOU "limite do tópico das trajetórias" "max.message.bytes ${lim:-padrão do broker (~1 MB)}: frase longa não passa"; fi
  local ga gs
  ga=$(membros_do_grupo A6-libras-correcao); gs=$(membros_do_grupo "$S6_GROUP_ID")
  if (( ga > 0 && gs > 0 )); then registrar V-K5 PASSOU "consumidores do A6 e do S6 no broker" "A6-libras-correcao $ga, $S6_GROUP_ID $gs"
  else registrar V-K5 FALHOU "consumidores do A6 e do S6 no broker" "A6-libras-correcao $ga, $S6_GROUP_ID $gs (./a6.sh log a6|s6)"; fi
}

# Roda um verificador do contrato/ na imagem do S6 (rede da placa: alcança o broker e o A6 em 127.0.0.1)
verificador() {   # verificador <script.py> <pasta> [argumentos…]
  local script=$1 pasta=$2; shift 2
  docker run --rm --network host --user "$(id -u):$(id -g)" --entrypoint python -e PYTHONPATH=/app -e PYTHONDONTWRITEBYTECODE=1 -e ODS_KAFKA_BOOTSTRAP="$KAFKA_BROKER" \
    -v "$ODS_DIR_APP/contrato:/p3/contrato:ro" -v "$SRC_DIR/a6/lexicon_a6.json:/p3/lexicon_a6.json:ro" \
    -v "$ODS_DIR_APP/$pasta:/p3/saida" "ods-s6:$S6_REF" -u "/p3/contrato/$script" "$@"
}

# As linhas "V <id> <resultado> <o que>|<detalhe>" de um verificador → registrar
registrar_saida() {   # registrar_saida <arquivo>
  local id r resto
  while read -r _ id r resto; do
    registrar "$id" "$r" "${resto%%|*}" "${resto#*|}"
  done < <(grep '^V ' "$1")
}

# Conferências que só se fazem de dentro do container do A6: arquivo da trajetória e histórico do Kafka
a6_gravou_trajetoria() {   # a6_gravou_trajetoria <id> <trajectory_id>
  local limite=$((SECONDS + 20))
  local arq
  until arq=$(traj_a6 "$2"); do
    (( SECONDS < limite )) || { registrar "$1" FALHOU "A6 grava a trajetória do Kafka" "sem $TRAJ_A6/[_processados/]traj_$2.json em 20 s"; return 0; }
    sleep 2
  done
  local tam; tam=$(docker exec "$A6_CONTAINER" stat -c %s "$arq" 2>/dev/null || echo '?')
  registrar "$1" PASSOU "A6 grava a trajetória do Kafka" "$arq ($tam bytes)"
}

verificar_s6() {   # verificar_s6 <pasta> [--completo]
  rodando "$PROJETO" s6 || { registrar V-S6 FALHOU "S6 de pé" "o S6 não está rodando (./a6.sh subir)"; return 0; }
  local extra=() saida
  [[ "${2:-}" == --completo ]] && extra=(--completo)
  verificador verificar_s6.py "$1" --bootstrap "$KAFKA_BROKER" --lexico-a6 /p3/lexicon_a6.json \
    --lexico-s6 "${S6_LEXICON_DIR:-calibragem}" --versao "$S6_LEXICON_VERSION" --prazo "$A6_TESTE_S6_S" --saida /p3/saida/s6 "${extra[@]}" \
    > "$1/s6.txt" 2> "$1/s6.err" || true
  sed 's/^/  /' "$1/s6.err" | grep -v '^  $' | tail -5
  grep -q '^V ' "$1/s6.txt" || { registrar V-S6 FALHOU "verificador do S6 rodou" "$(tail -1 "$1/s6.err" | cut -c1-160)"; return 0; }
  registrar_saida "$1/s6.txt"
  saida=$(awk '$1 == "TRAJ" { print $2 }' "$1/s6.txt")
  if [[ -n "$saida" ]] && rodando "$PROJETO" a6; then a6_gravou_trajetoria V-S6A6 "$saida"; fi
  docker logs --since 10m "$S6_CONTAINER" > "$1/s6.log" 2>&1 || true
}

verificar_a6() {   # verificar_a6 <pasta>
  rodando "$PROJETO" a6 || { registrar V-A6 FALHOU "A6 de pé" "o A6 não está rodando (./a6.sh subir)"; return 0; }
  local t0 id v n falta=()
  t0=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  verificador verificar_a6.py "$1" --url "$URL_A6" --bootstrap "$KAFKA_BROKER" --versao "$S6_LEXICON_VERSION" \
    --saida /p3/saida/a6 > "$1/a6.txt" 2> "$1/a6.err" || true
  sed 's/^/  /' "$1/a6.err" | grep -v '^  $' | tail -5
  grep -q '^V ' "$1/a6.txt" || { registrar V-A6 FALHOU "verificador do A6 rodou" "$(tail -1 "$1/a6.err" | cut -c1-160)"; return 0; }
  registrar_saida "$1/a6.txt"
  # O que o A6 recebeu pelo Kafka fica no histórico dele (um registro por mensagem, com o envelope bruto)
  for id in SINAL1 SINAL2 MARCADOR; do
    v=$(awk -v k="$id" '$1 == "IDS" && $2 == k { print $3 }' "$1/a6.txt")
    [[ -n "$v" ]] || continue
    n=$(no_historico_a6 "\"message_id\": \"$v\"")
    (( n > 0 )) || falta+=("$id")
  done
  if (( ${#falta[@]} == 0 )); then registrar V-A6J PASSOU "histórico do que o A6 recebeu ($HIST_A6)" "os 2 sinais e o marcador de teste registrados"
  else registrar V-A6J FALHOU "histórico do que o A6 recebeu ($HIST_A6)" "faltam: ${falta[*]}"; fi
  v=$(awk '$1 == "IDS" && $2 == "TRAJ" { print $3 }' "$1/a6.txt")
  [[ -n "$v" ]] && a6_gravou_trajetoria V-A6T "$v"
  docker logs --since "$t0" "$A6_CONTAINER" > "$1/a6.log" 2>&1 || true
  if grep 'mensagem descartada' "$1/a6.log" >/dev/null; then
    registrar V-A6L PASSOU "descarte do envelope inválido no log do A6" "$(grep -m1 'mensagem descartada' "$1/a6.log" | sed 's/^.*mensagem/mensagem/' | cut -c1-100)"
  else registrar V-A6L FALHOU "descarte do envelope inválido no log do A6" "nenhum 'mensagem descartada' desde $t0"; fi
}

verificar_i4() {   # verificar_i4 <pasta>: a verificação da própria inf_i4 (I4 + P4 simulado ou real)
  local rc=0 resumo
  "$BASE_DIR/$BASE.sh" testar > "$1/i4.txt" 2>&1 || rc=$?
  resumo=$(grep '^Resumo' "$1/i4.txt" | tail -1)
  grep -E '^T-[A-Z0-9]+ ' "$1/i4.txt" | sed 's/^/  inf_i4: /' || true
  if [[ -z "$resumo" ]]; then registrar V-I4 FALHOU "I4 + P4 da $BASE ($BASE.sh testar)" "não rodou: $(grep -m1 '✘' "$1/i4.txt" | cut -c1-140)"
  elif (( rc == 0 )); then registrar V-I4 PASSOU "I4 + P4 da $BASE ($BASE.sh testar)" "$resumo"
  else registrar V-I4 FALHOU "I4 + P4 da $BASE ($BASE.sh testar)" "$resumo (detalhes em $1/i4.txt)"; fi
}

verificar() {   # verificar [kafka|s6|a6|i4|todas] [--completo]
  local so=todas completo="" arg
  for arg in "$@"; do
    case "$arg" in kafka|s6|a6|i4|todas) so=$arg ;; --completo) completo=--completo ;;
      *) erro "uso: ./a6.sh verificar [kafka|s6|a6|i4|todas] [--completo]" ;; esac
  done
  [[ "$so" == kafka || "$so" == i4 ]] || exigir_containers_atuais
  local ts pasta rel
  ts=$(date +%Y%m%d-%H%M%S); pasta="resultados/verificar-a6-$ts"; rel="$pasta.txt"
  mkdir -p "$pasta"
  RES=()
  if [[ "$so" == todas || "$so" == kafka ]]; then etapa "Kafka"; verificar_kafka; fi
  if [[ "$so" == todas || "$so" == s6 ]]; then etapa "S6 (comandos direto pelo Kafka)"; verificar_s6 "$pasta" "$completo"; fi
  if [[ "$so" == todas || "$so" == a6 ]]; then etapa "A6 (rotas HTTP e consumo pelo Kafka; a frase espera a Qwen3)"; verificar_a6 "$pasta"; fi
  if [[ "$so" == todas || "$so" == i4 ]]; then etapa "I4 + P4 ($BASE.sh testar; toca o vídeo inteiro)"; verificar_i4 "$pasta"; fi

  local pa=0 f=0 a=0 linha id r oque det
  for linha in "${RES[@]}"; do
    case "$(cut -d'|' -f2 <<<"$linha")" in PASSOU) pa=$((pa+1)) ;; FALHOU) f=$((f+1)) ;; *) a=$((a+1)) ;; esac
  done
  {
    echo "Verificação por parte da build a6 ($so) — $(date '+%Y-%m-%d %H:%M:%S') — $(uname -n)"
    echo "Kafka: $KAFKA_BROKER · A6 ${A6_REF:0:7}, S6 ${S6_REF:0:7}, I4 $(ref_da_base I4_REF | cut -c1-7) ($BASE, modo $(modo_da_base 2>/dev/null | cut -d' ' -f1))"
    echo
    for linha in "${RES[@]}"; do
      IFS='|' read -r id r oque det <<<"$linha"
      printf '%-7s %-7s %-48s %s\n' "$id" "$r" "$oque" "$det"
    done
    echo
    echo "Resumo: PASSOU $pa, FALHOU $f, AVISO $a"
  } | tee "$rel"
  echo
  echo "Relatório: $ODS_DIR_APP/$rel (saídas, mensagens e logs em $pasta/)"
  (( f == 0 ))
}

# ---------------------------------------------------------------- estado

status() {
  local desat; desat=$(containers_desatualizados 2>/dev/null || true)
  [[ -z "$desat" ]] || { aviso "containers de outra versão da build (rode ./a6.sh subir):"; sed 's/^/    /' <<<"$desat"; echo; }
  dc ps -a --format 'table {{.Service}}\t{{.State}}\t{{.Status}}'
  echo
  local c
  for c in "$PROJETO a6" "$PROJETO s6" "ods-$BASE i4" "ods-$BASE p4-sim"; do
    read -r p s <<<"$c"; c=$(container_de "$p" "$s")
    if [[ -n "$c" ]]; then echo "$s ($p): $(docker inspect -f '{{.State.Status}}, {{.RestartCount}} reinícios' "$c")"
    else echo "$s ($p): ausente"; fi
  done
  echo "Fonte do I4 ($BASE): $(fonte_da_base 2>/dev/null || echo '?')$([[ "$(fonte_da_base 2>/dev/null)" == p4 ]] && echo " · P4 real: PID $(p4_da_base pid 2>/dev/null || echo 'parado')")"
  echo "Tela do A6: $A6_VIDEO_PATH · $(video_estado)"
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
  trajetoria) shift; trajetoria "$@" ;;
  p4)       shift; p4_da_base "$@" ;;
  video)    shift; video "$@" ;;
  traduzir) shift; traduzir "$*" ;;
  repos)    shift; repos "${1:-todos}" ;;
  verificar) shift; verificar "$@" ;;
  log)      shift; dc logs -f --tail 50 "${1:-a6}" ;;
  parar)    ods_principal parar; echo "A $BASE (I4 + P4 simulado) continua de pé: $BASE_DIR/$BASE.sh parar" ;;
  *)        ods_principal "$@" ;;
esac
