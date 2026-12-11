#!/usr/bin/env bash
# Docker HEALTHCHECK: cron жұмыс істей ме және соңғы көшірме жаңа ма?
# Шығу коды 0 = healthy, 1 = unhealthy.
BACKUP_DIR="${BACKUP_DIR:-/backups}"
MAX_AGE_H="${BACKUP_MAX_AGE_HOURS:-26}"
STATUS_FILE="$BACKUP_DIR/status.json"
now=$(date +%s)

pgrep crond >/dev/null || { echo "crond is not running"; exit 1; }

if [ ! -f "$STATUS_FILE" ]; then
    # Көшірме әлі жасалмаған: контейнер жаңа көтерілген болса - қалыпты жағдай
    started=$(cat /var/run/backup_started 2>/dev/null || echo "$now")
    if [ $(( now - started )) -gt $(( MAX_AGE_H * 3600 )) ]; then
        echo "no backup has been made since container start"; exit 1
    fi
    echo "no backup yet (waiting for schedule)"; exit 0
fi

status=$(grep -o '"status":"[a-z]*"' "$STATUS_FILE" | cut -d'"' -f4)
epoch=$(grep -o '"epoch":[0-9]*' "$STATUS_FILE" | cut -d: -f2)

[ "$status" = "ok" ] || { echo "last backup status: $status"; exit 1; }
age=$(( now - epoch ))
[ "$age" -le $(( MAX_AGE_H * 3600 )) ] || { echo "last successful backup is too old: $(( age / 3600 ))h"; exit 1; }
echo "ok: last backup $(( age / 60 )) min ago"
