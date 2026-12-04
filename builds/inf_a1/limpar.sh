#!/usr/bin/env bash
# limpar.sh — remove da Jetson o que a build "inf_a1" (I8 contínuo, modelo real, para o A1) criou (P3 / SIS-1).
#
#   ./limpar.sh                    containers e rede da build
#   ./limpar.sh --imagens          também a imagem da build (ods-i8-servico:<I8_REF>) e o cache de build.
#                                  A antiga ods-i8-publisher:051851f… (eventos de exemplo, até 03/12/2026) não é
#                                  mais desta build: sai com docker rmi, se a build a1 não for usá-la.
#                                  O vídeo VIDEO_DIR/VER1-i8.mp4 fica (rm à mão).
#   ./limpar.sh --dados            também os volumes da build (não há volume; pede para digitar "inf_a1")
#   ./limpar.sh --codigo           também os clones que só esta build usa em SRC_DIR
#   ./limpar.sh --tudo             as três opções acima
#   ./limpar.sh --imagens --manter <app>   mantém as imagens que <app> também usa
#
# NÃO toca no container "kafka" da turma, nas imagens do SIS-1, em outras builds nem na pasta resultados/.
APP=inf_a1
SEGREDOS=()

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"
limpar_build "$@"
