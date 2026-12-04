#!/usr/bin/env bash
# testar-inf-repos.sh — as suítes de teste dos repositórios das equipes, dentro das imagens da
# build "inf" (padrão) ou "inf_a4" (só I1, I2, I3) (P3 / SIS-1).
#
# Usa exatamente a imagem que cada serviço da builds/<build>/docker-compose.yml usa (lida do
# "docker compose config"), no commit fixado do <build>.env. Não altera imagem nem código das
# equipes: o que a imagem não leva (pasta de testes, dados de teste, pytest) entra por volume
# do clone em SRC_DIR, no mesmo commit, ou é instalado num container descartável.
# As suítes rodam com --network none (nada vai para o Kafka), exceto a do I4, que precisa da
# rede só para instalar o pytest.
#
# Itens:
#   (na inf, desde 27/11/2026, I1/I2, I6, I7 e I8 são lidos das builds inf_a4, inf_a2, inf_a8 e
#   inf_a1, sobre as quais ela roda)
#   R-I1  suíte do I1 no serviço i1: validacao/i1/testar-i1-servico.sh (GPU); na inf, o da build
#         da inf_a4 (desde 27/11/2026 a inf usa o I1 dela; antes, o da build dedicada builds/i1)
#   R-I2  I2/tests (unittest) do clone por volume na imagem ods-i2 (o .dockerignore do I2 tira os testes)
#   R-I3  I3/tests (unittest) e dados/ do clone por volume na imagem ods-i3 (idem)
#   R-I4  tests/ (pytest) do clone por volume na imagem ods-i4; pytest instalado na hora
#   R-I6  DetectorQR/test_i6.py (unittest, desde 25/11/2026) do clone por volume na imagem ods-i6
#   R-I7  o repositório não tem suíte (AVISO)
#   R-I8  tests/ do I8 (pytest instalado no /tmp do container) na imagem ods-i8-servico da inf_a1
#   R-I9  I9/tests (unittest) do clone por volume na imagem ods-i9
#   (I5 fora da build inf desde 24/11/2026)
#
#   ./testar-inf-repos.sh                 todos
#   ./testar-inf-repos.sh --sem-i1        sem o I1 (que usa a GPU e a build inf_a4)
#   ./testar-inf-repos.sh i2 i9           só os citados (i1 i2 i3 i6 i7 i8 i9; I4 e I5 fora)
#   ./testar-inf-repos.sh --build inf_a4 [i1 i2 i3]   imagens da build inf_a4
#                                         (= builds/inf_a4/inf_a4.sh repos)
# O que vem do clone tem de estar no commit do <build>.env (os clones de SRC_DIR são de todas as
# builds): fora dele, o item FALHA e pede builds/<build>/preparar-codigo.sh.
# Resultado: validacao/<build>/resultados/<build>-repos-<data>.txt (+ pasta com a saída de cada suíte).
# Código de saída: 0 se nenhum item falhou.
set -euo pipefail
[[ -n "${LC_ALL:-}" ]] && export LC_ALL=C.UTF-8

AQUI="$(dirname "$(readlink -f "$0")")"
P3="$(readlink -f "$AQUI/../..")"
NOME=inf
LIMITE_S=${LIMITE_S:-1800}

if [[ -t 1 ]]; then V=$'\e[32m'; A=$'\e[33m'; R=$'\e[31m'; NC=$'\e[0m'; else V=; A=; R=; NC=; fi
etapa() { echo; echo "== $*"; }
erro()  { echo "${R}✘ $*${NC}" >&2; exit 1; }

# I4 fora da build inf desde 27/11/2026 (o R-I4 segue abaixo, para quando voltar)
TODOS=(i1 i2 i3 i6 i7 i8 i9)
ALVOS=()
while (( $# )); do
  case "$1" in
    -h|--help) sed -n '2,33p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --build)   shift; NOME=${1:?--build precisa de inf ou inf_a4} ;;
    --sem-i1)  SEM_I1=1 ;;
    i1|i2|i3|i6|i7|i8|i9) ALVOS+=("$1") ;;
    i4) erro "o I4 está fora da build inf (27/11/2026)" ;;
    i5) erro "o I5 está fora das builds inf e inf_a4 (24/11/2026)" ;;
    *) erro "opção desconhecida: $1 (veja --help)" ;;
  esac
  shift
done
case "$NOME" in
  inf) ;;
  inf_a4)
    TODOS=(i1 i2 i3)
    for a in "${ALVOS[@]}"; do
      [[ " ${TODOS[*]} " == *" $a "* ]] || erro "a build inf_a4 só tem i1, i2 e i3 (pedido: $a)"
    done ;;
  *) erro "--build aceita inf ou inf_a4 (recebi '$NOME')" ;;
esac
BUILD="$P3/builds/$NOME"
(( ${#ALVOS[@]} )) || ALVOS=("${TODOS[@]}")
if [[ -n "${SEM_I1:-}" ]]; then
  mapfile -t ALVOS < <(printf '%s\n' "${ALVOS[@]}" | grep -vx i1)
fi
quer() { printf '%s\n' "${ALVOS[@]}" | grep -qx "$1"; }

command -v docker >/dev/null || erro "docker não encontrado"
command -v python3 >/dev/null || erro "python3 não encontrado"

DATA=$(date +%Y-%m-%d-%H%M%S)
SAIDA="$P3/validacao/$NOME/resultados/$NOME-repos-$DATA"
mkdir -p "$SAIDA"
REL="$SAIDA.txt"
declare -a ITENS=()
FALHAS=0
item() {
  local cor=$V
  case "$2" in FALHOU) cor=$R; FALHAS=$((FALHAS + 1)) ;; AVISO) cor=$A ;; esac
  ITENS+=("$(printf '%-5s %-6s — %s' "$1" "$2" "$3")"); echo "${cor}$1 $2${NC} — $3"
}
relatorio() {
  local cod=$?
  (( ${#ITENS[@]} )) || return "$cod"
  {
    echo "Suítes das equipes nas imagens da build $NOME — $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "Placa: $(uname -n) · $(tr -d '\0' </proc/device-tree/model 2>/dev/null || echo '?')"
    echo "Imagens (docker compose config de builds/$NOME):"
    sed 's/^/  /' "$SAIDA/imagens.txt" 2>/dev/null || true
    echo
    printf '%s\n' "${ITENS[@]}"
    echo
    echo "Resumo: $(printf '%s\n' "${ITENS[@]}" | grep -c ' PASSOU ') passou, $FALHAS falhou, $(printf '%s\n' "${ITENS[@]}" | grep -c ' AVISO ') aviso"
    echo "Saídas completas: $SAIDA/"
  } > "$REL"
  echo; cat "$REL"
  return "$cod"
}
trap relatorio EXIT

# ---- imagens da build --------------------------------------------------------------------
etapa "Imagens da build $NOME (docker compose config)"
cd "$BUILD"
ENVS=(--env-file "$NOME.env")
[[ -f "$NOME.local.env" ]] && ENVS+=(--env-file "$NOME.local.env")
set -a
# shellcheck source=/dev/null
source "./$NOME.env"
# shellcheck source=/dev/null
[[ -f "$NOME.local.env" ]] && source "./$NOME.local.env"
set +a
PERFIS=()
while read -r p; do [[ -n "$p" ]] && PERFIS+=(--profile "$p"); done < <(docker compose "${ENVS[@]}" config --profiles)
docker compose "${ENVS[@]}" "${PERFIS[@]}" config --format json > "$SAIDA/compose.json" \
  || erro "docker compose config falhou em $BUILD"
python3 - "$SAIDA/compose.json" > "$SAIDA/imagens.txt" <<'PY'
import json, sys
for nome, s in sorted(json.load(open(sys.argv[1]))["services"].items()):
    print(f"{nome} {s.get('image', '?')}")
PY
# A inf roda sobre as builds da nuvem (27/11/2026): I1/I2 da inf_a4, I8 da inf_a1, I6 da inf_a2 e
# I7 da inf_a8. Os serviços que faltam na inf vêm do compose delas, com os commits do .env delas.
if [[ "$NOME" == inf ]]; then
  for b in inf_a4 inf_a1 inf_a2 inf_a8; do
    [[ -f "$P3/builds/$b/$b.env" ]] || continue
    ENVS_B=(--env-file "$P3/builds/$b/$b.env")
    [[ -f "$P3/builds/$b/$b.local.env" ]] && ENVS_B+=(--env-file "$P3/builds/$b/$b.local.env")
    PERFIS_B=()
    while read -r p; do [[ -n "$p" ]] && PERFIS_B+=(--profile "$p"); done \
      < <(docker compose --project-directory "$P3/builds/$b" -f "$P3/builds/$b/docker-compose.yml" "${ENVS_B[@]}" config --profiles)
    docker compose --project-directory "$P3/builds/$b" -f "$P3/builds/$b/docker-compose.yml" "${ENVS_B[@]}" \
      "${PERFIS_B[@]}" config --format json > "$SAIDA/compose-$b.json" || erro "docker compose config falhou em builds/$b"
    python3 - "$SAIDA/compose-$b.json" "$SAIDA/imagens.txt" <<'PY2' >> "$SAIDA/imagens.txt"
import json, sys
ja = {l.split()[0] for l in open(sys.argv[2]) if l.strip()}
for nome, s in sorted(json.load(open(sys.argv[1]))["services"].items()):
    if nome not in ja:
        print(f"{nome} {s.get('image', '?')}")
PY2
    # Commits (<REPO>_REF) da build da nuvem para os repositórios que a inf não fixa
    while IFS='=' read -r var val; do
      [[ -z "${!var:-}" ]] && export "$var=$val"
    done < <(grep -E '^[A-Z0-9]+_REF=' "$P3/builds/$b/$b.env")
  done
fi
imagem() { awk -v s="$1" '$1 == s { print $2 }' "$SAIDA/imagens.txt"; }
sed 's/^/  /' "$SAIDA/imagens.txt"

# Confere a imagem; devolve 1 (e registra FALHOU) se ela não existe
tem_imagem() {   # tem_imagem <item> <imagem>
  if [[ -z "$2" ]]; then item "$1" FALHOU "serviço ausente do docker-compose.yml da $NOME"; return 1; fi
  docker image inspect "$2" >/dev/null 2>&1 && return 0
  item "$1" FALHOU "a imagem $2 não existe nesta placa (rode builds/$NOME/$NOME.sh subir)"; return 1
}

# O clone (de onde vêm testes e dados por volume) está no commit da imagem? Outra build pode ter
# movido o clone compartilhado de SRC_DIR para o commit dela.
clone_no_commit() {   # clone_no_commit <item> <repo>; devolve 1 (e registra FALHOU) se não estiver
  local var esperado atual
  var="${2^^}_REF"; esperado=${!var:-}
  atual=$(git -C "$SRC_DIR/$2" rev-parse HEAD 2>/dev/null || echo "sem clone")
  [[ -n "$esperado" && "$atual" == "$esperado" ]] && return 0
  item "$1" FALHOU "o clone $SRC_DIR/$2 está em ${atual:0:12}, não no ${esperado:0:12} do $NOME.env (rode builds/$NOME/preparar-codigo.sh)"
  return 1
}

# Resumo de uma saída de unittest ou de pytest: "total ok falhas erros pulados"
resumo() {
  python3 - "$1" <<'PY'
import re, sys
t = open(sys.argv[1], errors="ignore").read()
ran = re.search(r"^Ran (\d+) tests?", t, re.M)
if ran:   # unittest
    fim = re.search(r"^(OK|FAILED)(?: \((.*)\))?\s*$", t, re.M)
    c = dict(re.findall(r"(\w+)=(\d+)", (fim.group(2) or "") if fim else ""))
    n, f, e, p = int(ran.group(1)), int(c.get("failures", 0)), int(c.get("errors", 0)), int(c.get("skipped", 0))
    print(n, n - f - e - p, f, e, p); sys.exit()
# pytest: última linha de resumo, ex. "12 passed, 1 failed, 2 skipped in 3.4s"
linhas = [l for l in t.splitlines() if re.search(r"\b(passed|failed|error|errors|no tests ran)\b.* in [0-9.]+s", l)]
c = {k: int(v) for v, k in re.findall(r"(\d+) (passed|failed|errors?|skipped|xfailed|xpassed)", linhas[-1])} if linhas else {}
ok, f = c.get("passed", 0) + c.get("xfailed", 0) + c.get("xpassed", 0), c.get("failed", 0)
e, p = c.get("error", 0) + c.get("errors", 0), c.get("skipped", 0)
print(ok + f + e + p, ok, f, e, p)
PY
}

# Roda a suíte, guarda a saída e registra o item pelo resumo
rodar_suite() {   # rodar_suite <item> <descrição> <arquivo de saída> -- <docker run ...>
  local id=$1 desc=$2 arq=$3; shift 4
  echo "  docker run $*" | cut -c1-200
  local cod=0
  timeout "$LIMITE_S" docker run --rm -e PYTHONDONTWRITEBYTECODE=1 "$@" > "$arq" 2>&1 || cod=$?
  local n ok f e p
  read -r n ok f e p < <(resumo "$arq")
  echo "  código $cod · $n testes: $ok ok, $f falha(s), $e erro(s), $p pulado(s)"
  if (( cod == 124 )); then item "$id" FALHOU "$desc: passou de ${LIMITE_S} s (veja $arq)"
  elif (( n == 0 )); then item "$id" FALHOU "$desc: a suíte não rodou (código $cod; veja $arq)"
  elif (( f + e == 0 && cod == 0 )); then item "$id" PASSOU "$desc: $n testes, $ok ok, $p pulado(s)"
  else
    local quais
    quais=$(grep -E '^(ERROR|FAIL): |^(FAILED|ERROR) [^ (]+::' "$arq" | sed -E 's/^(ERROR|FAIL): ([^ ]+).*/\2/; s/^(FAILED|ERROR) ([^ ]+).*/\2/' | head -8 | tr '\n' ' ')
    item "$id" FALHOU "$desc: $ok de $n ok, $f falha(s), $e erro(s): ${quais:-veja o arquivo}(veja $arq)"
  fi
}

# ---- I1 ----------------------------------------------------------------------------------------
if quer i1; then
  # O I1 é o da inf_a4 nas duas builds (desde 27/11/2026 a inf usa o I1 e o I2 dela)
  build_i1=inf_a4
  etapa "R-I1 Suíte do I1 no serviço i1 da build $build_i1 (validacao/i1/testar-i1-servico.sh)"
  cod=0
  "$P3/validacao/i1/testar-i1-servico.sh" --build "$build_i1" > "$SAIDA/i1.txt" 2>&1 || cod=$?
  resumo_i1=$(grep '^Resumo' "$SAIDA/i1.txt" | tail -1 || true)
  rel_i1=$(grep -o '/[^ ]*/i1-servico-[0-9-]*' "$SAIDA/i1.txt" | tail -1 || true)
  if (( cod == 0 )); then item R-I1 PASSOU "testar-i1-servico.sh: ${resumo_i1#Resumo: } (${rel_i1:-$SAIDA/i1.txt}.txt)"
  else item R-I1 FALHOU "testar-i1-servico.sh terminou com código $cod: ${resumo_i1#Resumo: } (veja $SAIDA/i1.txt)"; fi
fi

# ---- I2: I2/tests do clone (o .dockerignore do I2 não deixa os testes entrarem na imagem) --------
if quer i2; then
  etapa "R-I2 I2/tests (unittest) na imagem do serviço i2"
  img=$(imagem i2)
  if tem_imagem R-I2 "$img" && clone_no_commit R-I2 i2; then
    rodar_suite R-I2 "I2/tests na $img" "$SAIDA/i2.txt" -- --network none \
      -v "$SRC_DIR/i2/I2/tests:/app/I2/tests:ro" \
      --entrypoint python "$img" -m unittest discover -s I2/tests -t I2 -v
  fi
fi

# ---- I3: I3/tests e dados/ do clone (o .dockerignore do I3 tira os dois da imagem) ----------------
if quer i3; then
  etapa "R-I3 I3/tests (unittest) na imagem do serviço i3"
  img=$(imagem i3)
  if tem_imagem R-I3 "$img" && clone_no_commit R-I3 i3; then
    rodar_suite R-I3 "I3/tests na $img" "$SAIDA/i3.txt" -- --network none \
      -v "$SRC_DIR/i3/I3/tests:/app/I3/tests:ro" -v "$SRC_DIR/i3/dados:/app/dados:ro" \
      --entrypoint python "$img" -m unittest discover -s I3/tests -t I3 -v
  fi
fi

# ---- I4: tests/ do clone; pytest não vem na imagem (instalado no container descartável) ----------
if quer i4; then
  etapa "R-I4 tests/ (pytest) na imagem do serviço i4"
  img=$(imagem i4)
  if tem_imagem R-I4 "$img" && clone_no_commit R-I4 i4; then
    if [[ -d "$SRC_DIR/i4/tests" ]]; then
      rodar_suite R-I4 "tests/ do I4 na $img (+ pytest)" "$SAIDA/i4.txt" -- \
        -v "$SRC_DIR/i4/tests:/app/tests:ro" -w /app \
        --entrypoint sh "$img" -c \
        'pip install -q --no-cache-dir pytest >/dev/null 2>&1 || { echo "não instalei o pytest"; exit 3; }
         exec python -m pytest -p no:cacheprovider -q -rfE tests'
    else
      item R-I4 FALHOU "sem $SRC_DIR/i4/tests (rode builds/inf/preparar-codigo.sh)"
    fi
  fi
fi

# ---- I6: DetectorQR/test_i6.py do clone (a imagem só leva o leitor.py) --------------------------
if quer i6; then
  etapa "R-I6 DetectorQR/test_i6.py (unittest) na imagem do serviço i6"
  img=$(imagem i6)
  if tem_imagem R-I6 "$img" && clone_no_commit R-I6 i6; then
    if [[ -f "$SRC_DIR/i6/DetectorQR/test_i6.py" ]]; then
      rodar_suite R-I6 "test_i6.py na $img" "$SAIDA/i6.txt" -- --network none \
        -v "$SRC_DIR/i6/DetectorQR/test_i6.py:/app/test_i6.py:ro" -w /app \
        --entrypoint python "$img" -m unittest -v test_i6
    else
      item R-I6 FALHOU "sem $SRC_DIR/i6/DetectorQR/test_i6.py (rode o preparar-codigo.sh da build do I6)"
    fi
  fi
fi

# ---- I7: sem suíte no repositório ------------------------------------------------------------------
quer i7 && item R-I7 AVISO "o repositório do I7 não tem suíte de testes (só scripts/consumidor_teste.py, manual)"

# ---- I8: tests/ do repositório, dentro da imagem do serviço (inf_a1, ods-i8-servico desde 03/12/2026) ----
# A imagem (Dockerfile.servico) copia o repositório inteiro, com os testes, mas não traz o pytest: ele é
# instalado só no /tmp do container descartável (precisa de internet; requirements-dev do I8: pytest 8).
if quer i8; then
  etapa "R-I8 I8 tests/ (pytest) na imagem do serviço i8"
  img=$(imagem i8)
  if tem_imagem R-I8 "$img"; then
    rodar_suite R-I8 "tests/ do I8 na $img" "$SAIDA/i8.txt" -- --entrypoint sh "$img" -c \
      'pip install -q --disable-pip-version-check --target /tmp/pt "pytest>=8,<9" && PYTHONPATH=/repo:/tmp/pt python -m pytest -q -p no:cacheprovider tests'
  fi
fi

# ---- I9: tests/ do clone (a imagem do P3 não copia os testes) --------------------------------------
if quer i9; then
  etapa "R-I9 I9/tests (unittest) na imagem do serviço i9"
  img=$(imagem i9)
  if tem_imagem R-I9 "$img" && clone_no_commit R-I9 i9; then
    if [[ -d "$SRC_DIR/i9/I9/tests" ]]; then
      rodar_suite R-I9 "I9/tests na $img" "$SAIDA/i9.txt" -- --network none \
        -v "$SRC_DIR/i9/I9/tests:/app/tests:ro" -w /app \
        --entrypoint python "$img" -m unittest discover -s tests -t . -v
    else
      item R-I9 FALHOU "sem $SRC_DIR/i9/I9/tests (rode builds/inf/preparar-codigo.sh)"
    fi
  fi
fi

(( FALHAS == 0 ))
