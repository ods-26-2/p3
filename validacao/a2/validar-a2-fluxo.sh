#!/usr/bin/env bash
# Fluxo do A2 pela API de registros (8001) e pelo web-app de crachás (8082). Só leitura e
# validação de entrada; a decisão de acesso é testada pelo Kafka (builds/a2/a2.sh testar).
APP=a2
# shellcheck source=../validacao-geral/fluxo-comum.sh
source "$(dirname "$(readlink -f "$0")")/../validacao-geral/fluxo-comum.sh"
API=${API:-http://127.0.0.1:8001}; CRACHA=${CRACHA:-http://127.0.0.1:8082}

# ---- API de registros (A2Local) ----
req "saúde da API de registros" 200 GET "$API/health"
req "registros de acesso" 200 GET "$API/acessos?limit=5"
req "filtro inválido recusado (direction)" 400 GET "$API/acessos?direction=zz-invalida"
req "registro inexistente devolve 404" 404 GET "$API/acessos/999999999"
req "página de visualização" 200 GET "$API/visualizar"

# ---- web-app de crachás (a2 main 19ead4e: frontend React compilado + FastAPI) ----
req "página do crachá (/app/)" 200 GET "$CRACHA/app/"
req "painel administrativo (/admin)" 200 GET "$CRACHA/admin"
req "lista de usuários exige login de admin" 401 GET "$CRACHA/api/admin/users"
req "API externa exige chave" 401 POST "$CRACHA/api/external/users" '{}'
req "evento de catraca sem chave recusado" 401 POST "$CRACHA/api/access-event" '{"cpf":"0","direction":"entry"}'
req "login de usuário inexistente recusado" 401 POST "$CRACHA/api/user/login" '{"cpf":1,"password":"x"}'

# Senha padrão do painel ainda ativa? Se entrar, sai em seguida (não deixa sessão aberta).
codigo=$(curl -s -m 10 -o "$TMP" -w '%{http_code}' -X POST "$CRACHA/api/admin/login" \
  -H "Content-Type: application/json" -d '{"username":"admin","password":"admin123"}')
if [[ "$codigo" == 200 ]]; then
  token=$(campo 'd["token"]')
  curl -s -m 10 -o /dev/null -X POST "$CRACHA/api/admin/logout" -H "Authorization: Bearer $token" || true
  aviso "painel ainda aceita admin/admin123: troque a senha em $CRACHA/admin"
else
  ok "senha padrão do painel já trocada (http $codigo)"
fi

aviso "o web-app usa a chave AES fixa do código (b\"a\"*32) e nada no A2 chama /access-event: painel de telemetria sem dados (pendências VER-2)"
fim
