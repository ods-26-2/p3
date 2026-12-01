#!/usr/bin/env bash
# Clona (ou atualiza) o repositório da build a8_min (a8) e o posiciona no commit fixado em
# a8_min.env. O ./a8_min.sh já roda isto; rode à mão só para baixar o código antes.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
exec ../comum/preparar-codigo.sh ./a8_min.env
