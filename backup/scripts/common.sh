#!/usr/bin/env bash
# Ортақ айнымалылар мен функциялар (басқа скриптер `source` жасайды)

set -Eeuo pipefail

: "${PGHOST:=db}"
: "${PGPORT:=5432}"
: "${POSTGRES_USER:?POSTGRES_USER is not set}"
: "${POSTGRES_DB:?POSTGRES_DB is not set}"
: "${BACKUP_DIR:=/backups}"
: "${BACKUP_RETENTION_DAYS:=7}"
: "${BACKUP_MIN_KEEP:=3}"
: "${BACKUP_MAX_AGE_HOURS:=26}"

export PGHOST PGPORT
export PGUSER="$POSTGRES_USER"
# pg_isready әдепкіде қолданушы атындағы қорға қосылады (appuser) - ол жоқ, сондықтан journal-да FATAL шығады
export PGDATABASE="${PGDATABASE:-postgres}"
# PGPASSWORD болмаса, POSTGRES_PASSWORD-тан аламыз
export PGPASSWORD="${PGPASSWORD:-${POSTGRES_PASSWORD:-}}"

LOG_FILE="$BACKUP_DIR/backup.log"
STATUS_FILE="$BACKUP_DIR/status.json"

# log LEVEL message...
log() {
    local level="$1"; shift
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$level] $*"
    echo "$line"
    echo "$line" >> "$LOG_FILE" 2>/dev/null || true
}

# write_status STATUS FILE SIZE MESSAGE  -> status.json (мониторинг үшін)
write_status() {
    local status="$1" file="${2:-}" size="${3:-0}" msg="${4:-}"
    msg="${msg//\"/\'}"; msg="${msg//$'\n'/ }"
    printf '{"status":"%s","timestamp":"%s","epoch":%s,"file":"%s","size_bytes":%s,"message":"%s"}\n' \
        "$status" "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$(date +%s)" "$file" "$size" "$msg" \
        > "$STATUS_FILE.tmp"
    mv "$STATUS_FILE.tmp" "$STATUS_FILE"
}

# Қолда бар көшірмелер: жаңадан ескіге қарай
list_backups() {
    ls -1t "$BACKUP_DIR"/"${POSTGRES_DB}"_*.sql.gz 2>/dev/null || true
}
