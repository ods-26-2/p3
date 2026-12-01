#!/usr/bin/env bash
# limpar.sh — remove da Jetson o que a build "a8_min" (A8: MySQL, backend, frontend) criou (P3 / SIS-1).
#
#   ./limpar.sh                    containers e rede da build (volumes mantidos: o banco fica)
#   ./limpar.sh --imagens          também as imagens da build (ods-a8-backend/frontend:<A8_REF>) e o cache de build
#   ./limpar.sh --dados            também o volume do banco do A8 (pede para digitar "a8_min")
#   ./limpar.sh --codigo           também os clones que só esta build usa em SRC_DIR (o a8 a builds/a8 também usa)
#   ./limpar.sh --tudo             as três opções acima
#   ./limpar.sh --imagens --manter <app>   mantém as imagens que <app> também usa
#
# NÃO toca na inf_a8 (o I7), no container "kafka" da turma, nas imagens do SIS-1, em outras builds
# nem na pasta resultados/.
APP=a8_min
SEGREDOS=(A8_DB_PASSWORD A8_JWT_SECRET)

lembrete_backup() {
  echo "  Backup do banco antes de apagar:"
  echo "    docker compose --env-file a8_min.env --env-file a8_min.secrets.env exec -T a8-mysql \\"
  echo "      sh -c 'mysqldump -uroot -p\"\$MYSQL_ROOT_PASSWORD\" a8' > a8_min-backup-\$(date +%F).sql"
}

# shellcheck source=../comum/lib.sh
source "$(dirname "$(readlink -f "$0")")/../comum/lib.sh"
limpar_build "$@"
