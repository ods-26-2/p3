#!/usr/bin/env bash
# limpar.sh — remove da Jetson o que a build do A6 (A6 + S6) criou (P3 / SIS-1).
#
#   ./limpar.sh                    containers e rede da build; volumes ficam
#   ./limpar.sh --imagens          também as imagens da build (ods-a6, ods-s6) e o cache de build
#   ./limpar.sh --dados            também os volumes (trajetórias do S6, cópias dos vídeos); pede que você digite "a6"
#   ./limpar.sh --codigo           também os clones em SRC_DIR que nenhuma outra build usa (a6, s6)
#   ./limpar.sh --tudo             as três opções acima
#
# A base inf_i4 (I4 + P4 simulado) é outra build e fica: ../inf_i4/limpar.sh
# Nunca toca no container "kafka" da turma, nas imagens do SIS-1, em outras builds
# nem na pasta resultados/ (evidência dos testes).
APP=a6
SEGREDOS=()

lembrete_backup() {
  echo "  As trajetórias do S6 são regeneráveis (o S6 as refaz a cada pedido); não há banco nesta build."
  echo "  O volume a6-videos só tem cópias dos vídeos da placa (o one-shot a6-videos as refaz na subida)."
}

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"
limpar_build "$@"
