#!/usr/bin/env bash
# Ротация: BACKUP_RETENTION_DAYS күннен ескі көшірмелерді жояды,
# бірақ ең жаңа BACKUP_MIN_KEEP көшірме әрдайым қалады.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

mapfile -t ALL < <(list_backups)
total=${#ALL[@]}
deleted=0

for (( i = BACKUP_MIN_KEEP; i < total; i++ )); do
    f="${ALL[$i]}"
    if [ -n "$(find "$f" -mtime +"$BACKUP_RETENTION_DAYS" 2>/dev/null)" ]; then
        rm -f "$f" "$f.sha256"
        log INFO "Rotation: deleted $(basename "$f")"
        deleted=$(( deleted + 1 ))
    fi
done

# Ақаулы (аяқталмаған) уақытша файлдарды тазалау
find "$BACKUP_DIR" -maxdepth 1 -name '*.part' -mtime +0 -delete 2>/dev/null || true

log INFO "Rotation finished: total=$total deleted=$deleted kept=$(( total - deleted ))"
