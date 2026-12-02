#!/usr/bin/env bash
# limpar.sh — remove da Jetson o que a build "inf_i4" (I4 ao vivo + P4 simulado) criou (P3 / SIS-1).
#
#   ./limpar.sh                    containers e rede da build (volumes mantidos)
#   ./limpar.sh --imagens          também a imagem da build (ods-i4-p3:<I4_REF>) e o cache de build
#   ./limpar.sh --dados            também os volumes (socket e fila do P4 simulado; pede para digitar "inf_i4")
#   ./limpar.sh --codigo           também os clones que só esta build usa em SRC_DIR
#   ./limpar.sh --tudo             as três opções acima
#   ./limpar.sh --imagens --manter <app>   mantém as imagens que <app> também usa
#
# NÃO toca nos vídeos da SIS-2 (/home/sys2), no container "kafka" da turma, nas imagens do SIS-1, em
# outras builds nem na pasta resultados/. Depois de --imagens: sudo fstrim -v / (CLAUDE.md §6).
APP=inf_i4
SEGREDOS=()

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"
limpar_build "$@"
