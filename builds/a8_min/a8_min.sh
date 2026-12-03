#!/usr/bin/env bash
# a8_min.sh — build "a8_min": só a aplicação A8 (MySQL, backend, frontend) na Jetson (P3 / SIS-1).
#
#   ./a8_min.sh              o mesmo que ./a8_min.sh subir
#   ./a8_min.sh subir        confere a placa, baixa o código (a8 main), constrói o que falta e sobe
#                                  (na primeira vez, sem banco, cria o a8_min.secrets.env com senhas aleatórias)
#   ./a8_min.sh subir --reconstruir   reconstrói as imagens
#   ./a8_min.sh testar       containers, API, interface, consumidor no Kafka (grupo próprio) e uma decisão
#                                  do backend sobre uma leitura nova do I7 da inf_a8 → resultados/aceite-a8_min-*.txt
#   ./a8_min.sh decisoes [N] as últimas N decisões do backend no log (padrão 20)
#   ./a8_min.sh log          acompanha o log do backend (Ctrl+C para sair)
#   ./a8_min.sh status       containers, disco e Kafka
#   ./a8_min.sh parar        derruba a build (o banco fica no volume)
#
# A entrada é ods.i7.plate_read, do I7 contínuo da build inf_a8 (não há I7 aqui). "../ods.sh trocar a8_min"
# sobe a inf_a8 antes; à mão: ../inf_a8/inf_a8.sh
# Kafka: o da nuvem, com grupo próprio (A8_KAFKA_GROUP_ID): o A8 da nuvem continua recebendo tudo.
# O container "kafka" da placa tem de continuar rodando: a build confere e avisa, e nunca o para.
# Para remover a build da placa: ./limpar.sh (veja ./limpar.sh --help)
# Guia: validacao/a8_min/GUIA-BUILD-A8-MIN.md
# Variáveis opcionais: MIN_LIVRE_GB (padrão 4), ESPERA_S (padrão 300),
#   ESPERA_WEB_S (padrão 120: espera pela API e pelo Expo no subir e no T-A3)
APP=a8_min
SEGREDOS=(A8_DB_PASSWORD A8_JWT_SECRET)
ETAPAS=("a8-backend" "a8-frontend")
ONESHOT=()

# Na primeira subida (sem a8_min.secrets.env e sem banco), gera senhas aleatórias. Precisa vir antes da
# lib, que decide na carga qual arquivo de segredos usar. Se o banco já existe, a senha dele é a antiga.
if [[ "${1:-subir}" == subir ]]; then
  _dir=$(dirname "$(readlink -f "$0")")
  if [[ ! -f "$_dir/a8_min.secrets.env" ]]; then
    if docker volume inspect ods-a8_min_a8-mysql >/dev/null 2>&1; then
      echo "falta o a8_min.secrets.env, mas o banco (volume ods-a8_min_a8-mysql) já existe com uma senha gravada.
  Recrie o a8_min.secrets.env com a MESMA A8_DB_PASSWORD de antes (ou apague o banco: ./limpar.sh --dados)." >&2
      exit 1
    fi
    ( umask 077
      printf 'A8_DB_PASSWORD=%s\nA8_JWT_SECRET=%s\n' \
        "$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
        "$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')" > "$_dir/a8_min.secrets.env" )
    echo "✔ a8_min.secrets.env criado com senhas aleatórias (guarde uma cópia: o banco depende dela)"
  fi
fi

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"

API="http://$JETSON_IP:3000"
WEB="http://$JETSON_IP:8081"

# O container do serviço que está RODANDO; se nenhum roda, o mais novo. Pode haver mais de um container
# do mesmo serviço (um parado ficou para trás): "docker ps -aq | head -1" pegava às vezes o parado (03/12/2026).
container_de() {   # container_de <projeto> <serviço>
  local f=(--filter label=com.docker.compose.project="$1" --filter label=com.docker.compose.service="$2")
  # awk lê tudo: com "head -1" o 2º docker ps morria com SIGPIPE e, com pipefail, o script saía calado
  { docker ps -q "${f[@]}"; docker ps -aq "${f[@]}"; } | awk 'NR == 1'
}
container_backend() { container_de "$PROJETO" a8-backend; }
container_i7() { container_de ods-inf_a8 i7; }

# ---------------------------------------------------------------- conferências

checar_kafka_local() {
  local c=${KAFKA_LOCAL_CONTAINER:-kafka} estado
  estado=$(docker ps -a --filter name="^${c}\$" --format '{{.Status}}' || true)
  if [[ -z "$estado" ]]; then aviso "o container '$c' (Kafka da turma na placa) não existe nesta placa"
  elif [[ "$estado" == Up* ]]; then ok "Kafka da turma na placa ('$c') rodando: $estado"
  else aviso "o Kafka da turma na placa ('$c') está PARADO ($estado). Ele tem de ficar de pé.
  Avise o grupo dono; para religar: docker start $c"; fi
}

checar_i7() {
  local c estado broker_i7
  c=$(container_i7)
  if [[ -z "$c" ]]; then
    aviso "o I7 da inf_a8 não está nesta placa: o A8 sobe, mas não recebe leituras. Suba com: ../inf_a8/inf_a8.sh"
    return 0
  fi
  estado=$(docker inspect -f '{{.State.Status}}' "$c")
  [[ "$estado" == running ]] || { aviso "o I7 da inf_a8 está '$estado': o A8 não recebe leituras (../inf_a8/inf_a8.sh)"; return 0; }
  broker_i7=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$c" | sed -n 's/^KAFKA_BROKER=//p' | head -1)
  if [[ -n "$broker_i7" && "$broker_i7" != "$KAFKA_BROKER" ]]; then
    aviso "o I7 da inf_a8 publica em $broker_i7 e o A8 consome de $KAFKA_BROKER: as leituras não chegam"
  else
    ok "I7 da inf_a8 rodando${broker_i7:+ (publica em $broker_i7)}"
  fi
}

checar_entradas() {
  checar_kafka_local
  checar_i7
  [[ "$A8_KAFKA_GROUP_ID" != A8-acesso ]] \
    || aviso "A8_KAFKA_GROUP_ID=A8-acesso é o grupo do A8 da nuvem: os dois backends vão dividir as leituras"
  return 0
}

# O backend leva alguns segundos para ligar ao banco e ao Kafka, e o Expo só monta a página web no
# primeiro pedido (~30 s na Jetson, 01/12/2026): pergunta de novo até ESPERA_WEB_S antes de desistir.
esperar_http() {   # esperar_http <url>  → imprime o último código HTTP (2xx/3xx = respondeu)
  local fim=$((SECONDS + ${ESPERA_WEB_S:-120})) codigo
  while :; do
    codigo=$(curl -s -o /dev/null -m 60 -w '%{http_code}' "$1" || true)
    [[ "$codigo" =~ ^(2|3) ]] && break
    (( SECONDS < fim )) || break
    sleep 5
  done
  echo "$codigo"
}

pos_subida() {
  etapa "A8"
  echo "  esperando a API e a interface (o Expo monta a página no primeiro acesso: ~30 s)"
  esperar_http "$API/api/health" >/dev/null; checar_http "$API/api/health" "API do A8"
  esperar_http "$WEB" >/dev/null; checar_http "$WEB" "interface do A8 (Expo)"
  echo "  API: $API · interface: $WEB"
  echo "  consome ods.i7.plate_read em $KAFKA_BROKER (grupo $A8_KAFKA_GROUP_ID)"
  echo "  o banco começa vazio: cadastre empresa, usuário e veículos pela interface para ver 'liberado'"
  echo "  decisões: ./a8_min.sh decisoes · teste: ./a8_min.sh testar"
  return 0
}

# ---------------------------------------------------------------- comandos extras

decisoes() {
  local n=${1:-20} c
  [[ "$n" =~ ^[0-9]+$ ]] || erro "N deve ser um número (recebi '$n')"
  c=$(container_backend); [[ -n "$c" ]] || erro "o backend não está nesta placa (./a8_min.sh subir)"
  docker logs "$c" 2>&1 | grep -E '\[KAFKA\] .* -> |\[CANCELA\]' | tail -n "$n"
}

# ---------------------------------------------------------------- teste

testar() {
  local ts rel passou=0 falhou=0 avisos=0 c inicio limite linha codigo
  ts=$(date +%Y%m%d-%H%M%S)
  mkdir -p resultados
  rel="resultados/aceite-$APP-$ts.txt"
  r() {   # r <PASSOU|FALHOU|AVISO> <id> <texto>
    case "$1" in PASSOU) passou=$((passou + 1)) ;; FALHOU) falhou=$((falhou + 1)) ;; *) avisos=$((avisos + 1)) ;; esac
    printf '%-6s %-6s %s\n' "$1" "$2" "$3" | tee -a "$rel"
  }
  {
    echo "Teste de aceitação — $APP ($(date '+%F %T'))"
    echo "A8 $A8_REF · broker $KAFKA_BROKER · grupo $A8_KAFKA_GROUP_ID"
    echo
  } | tee "$rel"

  checar_kafka

  # T-A1: containers de pé e sem reinício
  local svc estado reinicios
  for svc in a8-mysql a8-backend a8-frontend; do
    c=$(container_de "$PROJETO" "$svc")
    if [[ -z "$c" ]]; then r FALHOU T-A1 "$svc não existe (./a8_min.sh subir)"; continue; fi
    estado=$(docker inspect -f '{{.State.Status}}' "$c"); reinicios=$(docker inspect -f '{{.RestartCount}}' "$c")
    if [[ "$estado" == running && "$reinicios" == 0 ]]; then r PASSOU T-A1 "$svc rodando, 0 reinícios"
    elif [[ "$estado" == running ]]; then r AVISO T-A1 "$svc rodando, $reinicios reinícios"
    else r FALHOU T-A1 "$svc está '$estado'"; fi
  done

  # T-A2: API (o /api/health consulta o banco)
  codigo=$(curl -s -o /dev/null -m 5 -w '%{http_code}' "$API/api/health" || true)
  if [[ "$codigo" == 200 ]]; then r PASSOU T-A2 "API $API/api/health → 200"; else r FALHOU T-A2 "API $API/api/health → HTTP $codigo"; fi

  # T-A3: interface (servidor do Expo)
  codigo=$(esperar_http "$WEB")
  if [[ "$codigo" =~ ^(2|3) ]]; then r PASSOU T-A3 "interface $WEB → $codigo"; else r FALHOU T-A3 "interface $WEB → HTTP $codigo"; fi

  # T-A4: consumidor ativo no broker certo, com o grupo próprio
  c=$(container_backend)
  linha=$( [[ -n "$c" ]] && docker logs "$c" 2>&1 | grep 'consumidor ativo' | tail -1 || true)
  if [[ "$linha" == *"$KAFKA_BROKER"* && "$linha" == *"group.id $A8_KAFKA_GROUP_ID"* ]]; then
    r PASSOU T-A4 "consumidor ativo: ${linha#*consumidor ativo: }"
  else r FALHOU T-A4 "sem 'consumidor ativo' com $KAFKA_BROKER e group.id $A8_KAFKA_GROUP_ID no log do backend"; fi

  # T-A5: o grupo tem membro no Kafka (e não é o grupo do A8 da nuvem)
  local grupo
  grupo=$(docker run --rm "$KAFKA_IMG" kafka-consumer-groups --bootstrap-server "$KAFKA_BROKER" \
            --describe --group "$A8_KAFKA_GROUP_ID" --members 2>/dev/null | awk 'NR > 1 && NF' || true)
  if [[ -n "$grupo" ]]; then r PASSOU T-A5 "grupo $A8_KAFKA_GROUP_ID com $(wc -l <<<"$grupo") membro(s) no broker"
  else r FALHOU T-A5 "grupo $A8_KAFKA_GROUP_ID sem membros no broker"; fi
  [[ "$A8_KAFKA_GROUP_ID" != A8-acesso ]] \
    || r AVISO T-A5 "grupo A8-acesso = o do A8 da nuvem: os dois dividem as leituras"

  # T-A6: o I7 da inf_a8 de pé
  c=$(container_i7)
  if [[ -n "$c" && "$(docker inspect -f '{{.State.Status}}' "$c")" == running ]]; then r PASSOU T-A6 "I7 da inf_a8 rodando"
  else r FALHOU T-A6 "I7 da inf_a8 parado ou ausente (../inf_a8/inf_a8.sh): sem leituras, T-A7 não passa"; fi

  # T-A7: uma decisão nova do backend sobre leitura da câmera da inf_a8
  c=$(container_backend)
  if [[ -n "$c" ]]; then
    inicio=$(date -u +%Y-%m-%dT%H:%M:%SZ); limite=$((SECONDS + A8_TESTE_ESPERA_S)); linha=
    echo "  esperando uma leitura nova do I7 (até ${A8_TESTE_ESPERA_S}s)…"
    while (( SECONDS < limite )); do
      linha=$(docker logs --since "$inicio" "$c" 2>&1 | grep -E '\[KAFKA\] .* -> ' | head -1 || true)
      [[ -n "$linha" ]] && break
      sleep 10
    done
    if [[ -n "$linha" ]]; then r PASSOU T-A7 "decisão: ${linha#*\[KAFKA\] }"
    else r FALHOU T-A7 "nenhuma decisão em ${A8_TESTE_ESPERA_S}s (I7 parado, broker diferente ou leituras descartadas?)"; fi
    # T-A8: nenhuma mensagem descartada no período (contrato do I7 × validador do A8)
    linha=$(docker logs --since "$inicio" "$c" 2>&1 | grep 'mensagem descartada' | head -1 || true)
    if [[ -z "$linha" ]]; then r PASSOU T-A8 "nenhuma mensagem descartada pelo validador do A8"
    else r AVISO T-A8 "mensagens descartadas: ${linha#*\[KAFKA\] }"; fi
  else
    r FALHOU T-A7 "backend ausente"
  fi

  echo | tee -a "$rel"
  echo "Resumo: PASSOU $passou, FALHOU $falhou, AVISO $avisos" | tee -a "$rel"
  echo "Relatório: $ODS_DIR_APP/$rel"
  (( falhou == 0 ))
}

case "${1:-subir}" in
  decisoes) shift; decisoes "$@" ;;
  log)      c=$(container_backend); [[ -n "$c" ]] || erro "o backend não está nesta placa"; docker logs -f --tail 30 "$c" ;;
  *)        ods_principal "$@" ;;
esac
