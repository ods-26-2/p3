#!/usr/bin/env bash
# builds/comum/preparar-codigo.sh <arquivo .env>
#
# Clona (ou atualiza) cada repositório citado no .env e o posiciona no commit fixado.
# Toda variável <REPO>_REF=<commit completo> vira o clone SRC_DIR/<repo> de
# https://github.com/ods-26-2/<repo> (ex.: S4_REF -> s4, B4_REF -> b4).
# O commit pode estar em qualquer branch (S4 usa master; A2, A3, I6 e S2 têm o código
# mais novo fora da main): o "fetch" traz todas as branches.
#
# Recusa ref que não seja um commit completo (40 caracteres): nada de main ou latest.
set -euo pipefail

ENV_ARQ=${1:?uso: preparar-codigo.sh <arquivo .env>}
[[ -f "$ENV_ARQ" ]] || { echo "não encontrado: $ENV_ARQ" >&2; exit 1; }
set -a
# shellcheck source=/dev/null
source "$ENV_ARQ"
# Ajustes só desta placa (<app>.local.env, fora do Git), como na lib: valem no lugar do .env.
LOCAL_ARQ="${ENV_ARQ%.env}.local.env"
# shellcheck source=/dev/null
[[ -f "$LOCAL_ARQ" ]] && source "$LOCAL_ARQ"
set +a
: "${SRC_DIR:?defina SRC_DIR em $ENV_ARQ}"

mkdir -p "$SRC_DIR"
while IFS='=' read -r var ref; do
  repo=$(echo "${var%_REF}" | tr 'A-Z' 'a-z')
  [[ "$ref" =~ ^[0-9a-f]{40}$ ]] || { echo "$var não é um commit completo: '$ref'" >&2; exit 1; }
  dir="$SRC_DIR/$repo"
  if [[ ! -d "$dir/.git" ]]; then
    git clone --quiet "https://github.com/ods-26-2/$repo" "$dir"
  fi
  if ! git -C "$dir" cat-file -e "$ref^{commit}" 2>/dev/null; then
    git -C "$dir" fetch --quiet origin
  fi
  if [[ -n "$(git -C "$dir" status --porcelain --untracked-files=no)" ]]; then
    echo "$dir tem alterações locais ou arquivos faltando; não mexo. Confira com: git -C $dir status" >&2
    echo "Se só aparecem arquivos apagados (\" D\"), o clone está quebrado (fetch interrompido): clone de novo com" >&2
    echo "  mv $dir $dir.quebrado-$(date +%Y%m%d) && $0 $ENV_ARQ" >&2
    exit 1
  fi
  # Já no commit (HEAD = ref) e sem arquivo faltando ou alterado (status limpo, conferido acima): nada a
  # fazer. Pula o checkout e o fsck, que percorre todos os objetos do commit (no i4, ~1.000 arquivos de
  # calibração; segundos a cada subida no cartão SD). O fsck continua a cada commit novo. (08/12/2026)
  # diff-index lê a árvore do commit (falha se os objetos faltarem, o caso de 03/12) e diff-files acusa
  # arquivo apagado na árvore de trabalho; qualquer falha cai no caminho completo abaixo.
  if [[ "$(git -C "$dir" rev-parse -q --verify HEAD 2>/dev/null)" == "$ref" ]] \
     && git -C "$dir" diff-index --quiet HEAD -- 2>/dev/null \
     && git -C "$dir" diff-files --quiet 2>/dev/null; then
    echo "$repo -> $(git -C "$dir" log -1 --format='%h %cs %s') (já no commit)"
    continue
  fi
  # Clone quebrado (03/12/2026: um fetch interrompido por permissão deixou o commit sem as árvores; o
  # checkout não falhou, e o build não achou o Dockerfile): confere os objetos e a árvore de trabalho.
  if ! git -C "$dir" checkout --quiet --detach "$ref" \
     || ! git -C "$dir" fsck --connectivity-only --no-dangling "$ref" >/dev/null 2>&1 \
     || [[ -n "$(git -C "$dir" status --porcelain --untracked-files=no)" ]]; then
    echo "$dir está incompleto no commit $ref (objetos faltando ou arquivos ausentes)." >&2
    echo "Clone de novo: mv $dir $dir.quebrado-$(date +%Y%m%d) && $0 $ENV_ARQ" >&2
    echo "(nenhum container monta o clone; depois de conferir, apague a pasta .quebrado-*)" >&2
    exit 1
  fi
  echo "$repo -> $(git -C "$dir" log -1 --format='%h %cs %s')"
done < <(grep -E '^[A-Z0-9]+_REF=' "$ENV_ARQ")
