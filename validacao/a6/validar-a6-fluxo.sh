#!/usr/bin/env bash
# Fluxo do A6 pela API do tradutor: estado, léxico, tradução português -> Libras (que publica
# o comando ao S6 da própria build). Não grava dados permanentes. (03/12/2026: S6 do repositório s6,
# trajetórias em /data/trajectories; a tela do A6 usa o S6 simulado dele, o S6 real só aparece no log.)
APP=a6
# shellcheck source=../validacao-geral/fluxo-comum.sh
source "$(dirname "$(readlink -f "$0")")/../validacao-geral/fluxo-comum.sh"
API=${API:-http://127.0.0.1:8086}

req "página do tradutor" 200 GET "$API/"
req "estado do tradutor" 200 GET "$API/api/state" && {
  # "kafka_connected" fica true mesmo sem broker (o A6 só cria o consumidor): não prova a conexão
  confere "ligado ao Kafka (segundo o A6)" 'd["kafka_connected"] is True'
  confere "léxico carregado" 'd["lexicon_count"] > 0'
}
req "tradução português -> Libras" 200 POST "$API/api/translate" '{"text":"aluno conhecer banheiro","speed_factor":1.0}'
req "rota inexistente devolve 404" 404 POST "$API/api/zz-inexistente" '{}'
traj=$(docker exec ods-a6-s6-1 sh -c 'ls /data/trajectories | wc -l' 2>/dev/null)
[[ "${traj:-0}" -gt 0 ]] && ok "S6 gravou $traj trajetória(s) no volume dele" || aviso "nenhuma trajetória do S6 ainda"
fim
