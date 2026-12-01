#!/usr/bin/env bash
# Clona (ou atualiza) o repositório da build inf_i5 (i5) e o posiciona no commit fixado em
# inf_i5.env. O ./inf_i5.sh já roda isto; rode à mão só para baixar o código antes.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
exec ../comum/preparar-codigo.sh ./inf_i5.env
