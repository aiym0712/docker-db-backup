#!/usr/bin/env bash
# Хост жағындағы скриптерге арналған ортақ функциялар
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

if [ ! -f .env ]; then
    echo "ERROR: .env not found. Run: cp .env.example .env" >&2
    exit 1
fi
set -a
# shellcheck disable=SC1091
source .env
set +a

dc()        { docker compose "$@"; }
db_psql()   { dc exec -T db psql -U "$POSTGRES_USER" -d "${DB_NAME:-$POSTGRES_DB}" -v ON_ERROR_STOP=1 "$@"; }
bk()        { dc exec -T backup "$@"; }

# Кестелер бойынша "саусақ ізі": атау, жол саны, MD5
fingerprint() { db_psql -At -F ' ' < "$ROOT_DIR/db/checks/fingerprint.sql"; }
