#!/usr/bin/env bash
# Көшірмеден қалпына келтіру.
#   restore.sh [latest | файл_аты | толық_жол] [--yes]
# Деректер қоры толық қайта құрылады (DROP DATABASE -> CREATE DATABASE -> жүктеу).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

TARGET="latest"
ASSUME_YES=0
for arg in "$@"; do
    case "$arg" in
        -y|--yes) ASSUME_YES=1 ;;
        *) TARGET="$arg" ;;
    esac
done

die() { log ERROR "$*"; exit 1; }

# --- Файлды анықтау ---
if [ "$TARGET" = "latest" ]; then
    FILE="$(list_backups | head -n 1 || true)"
    [ -n "$FILE" ] || die "No backups found in $BACKUP_DIR"
elif [ -f "$TARGET" ]; then
    FILE="$TARGET"
elif [ -f "$BACKUP_DIR/$TARGET" ]; then
    FILE="$BACKUP_DIR/$TARGET"
else
    die "Backup file not found: $TARGET"
fi
BASE="$(basename "$FILE")"

# --- Көшірме бүтіндігін тексеру ---
gzip -t "$FILE" || die "Archive is corrupted: $BASE"
if [ -f "$FILE.sha256" ]; then
    ( cd "$(dirname "$FILE")" && sha256sum -c "$BASE.sha256" >/dev/null ) \
        || die "SHA-256 mismatch: $BASE"
    log INFO "Checksum OK: $BASE"
else
    log WARN "No .sha256 file for $BASE, checksum not verified"
fi

# --- Растау ---
if [ "$ASSUME_YES" -ne 1 ]; then
    if [ -t 0 ]; then
        read -r -p "Database '$POSTGRES_DB' will be REPLACED with $BASE. Continue? [y/N] " ans
        [[ "$ans" =~ ^[yY]$ ]] || { echo "Cancelled."; exit 1; }
    else
        die "Non-interactive mode: pass --yes to confirm"
    fi
fi

log INFO "Restore started: $BASE -> db=$POSTGRES_DB"
pg_isready -q -t 10 || die "database is not ready"

psql -d postgres -v ON_ERROR_STOP=1 -q \
    -c "DROP DATABASE IF EXISTS \"$POSTGRES_DB\" WITH (FORCE)" \
    -c "CREATE DATABASE \"$POSTGRES_DB\""

gzip -dc "$FILE" | psql -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 --single-transaction -q >/dev/null

TABLES="$(psql -d "$POSTGRES_DB" -At -c "SELECT count(*) FROM information_schema.tables WHERE table_schema='public'")"
log INFO "Restore finished successfully: $TABLES tables in public schema"
