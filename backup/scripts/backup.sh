#!/usr/bin/env bash
# Резервтік көшірме жасау: pg_dump -> gzip -> бүтіндік тексеру -> SHA-256 -> ротация
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

mkdir -p "$BACKUP_DIR"

# Бір мезгілде екі көшіру жүрмеуі үшін құлып
exec 9>"$BACKUP_DIR/.backup.lock"
if ! flock -n 9; then
    log WARN "Another backup is already running, skipping"
    exit 0
fi

TS="$(date +%Y%m%d_%H%M%S)"
BASE="${POSTGRES_DB}_${TS}.sql.gz"
FILE="$BACKUP_DIR/$BASE"
PART="$FILE.part"

fail() {
    trap - ERR
    log ERROR "$*"
    rm -f "$PART"
    write_status failed "" 0 "$*"
    exit 1
}
trap 'fail "unexpected error at line $LINENO"' ERR

START=$(date +%s)
log INFO "Backup started: db=$POSTGRES_DB host=$PGHOST"

pg_isready -q -t 5 || fail "database is not ready"

# --clean --if-exists: қалпына келтіргенде ескі объектілерді қауіпсіз ауыстырады
pg_dump --dbname="$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges \
    | gzip -9 > "$PART"

gzip -t "$PART" || fail "archive integrity check failed"
mv "$PART" "$FILE"
( cd "$BACKUP_DIR" && sha256sum "$BASE" > "$BASE.sha256" )

SIZE="$(stat -c %s "$FILE")"
[ "$SIZE" -gt 200 ] || fail "backup file is suspiciously small ($SIZE bytes)"

log INFO "Backup created: $BASE ($SIZE bytes, $(( $(date +%s) - START ))s)"

"$SCRIPT_DIR/rotate.sh"

write_status ok "$BASE" "$SIZE" "backup completed"
log INFO "Backup finished successfully"
