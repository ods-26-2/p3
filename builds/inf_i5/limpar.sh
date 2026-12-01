#!/usr/bin/env bash
# limpar.sh — remove da Jetson o que a build "inf_i5" (I5 contínuo + P5 simulado) criou (P3 / SIS-1).
#
#   ./limpar.sh                    containers e rede da build (volumes mantidos)
#   ./limpar.sh --imagens          também a imagem da build (ods-i5-gpu:<I5_REF>) e o cache de build
#   ./limpar.sh --dados            também o volume da fila do P5 simulado (pede para digitar "inf_i5")
#   ./limpar.sh --codigo           também os clones que só esta build usa em SRC_DIR
#   ./limpar.sh --tudo             as três opções acima
#   ./limpar.sh --imagens --manter <app>   mantém as imagens que <app> também usa
#
# NÃO toca nas engines do Whisper (ENGINES_DIR/whisper-small-*-1.0.0: recompilar leva muito tempo e
# memória; para apagar, à mão), no container "kafka" da turma, nas imagens do SIS-1, em outras builds
# nem na pasta resultados/.
APP=inf_i5
SEGREDOS=()

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"
limpar_build "$@"
