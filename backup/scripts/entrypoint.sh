#!/usr/bin/env bash
# Контейнер іске қосылғанда: ортаны сақтап, crontab жасап, crond-ты бастайды
set -Eeuo pipefail

: "${BACKUP_SCHEDULE:=0 2 * * *}"
: "${POSTGRES_USER:?}" "${POSTGRES_DB:?}"

if [ "$(echo "$BACKUP_SCHEDULE" | wc -w)" -ne 5 ]; then
    echo "[FATAL] BACKUP_SCHEDULE must have 5 cron fields, got: '$BACKUP_SCHEDULE'" >&2
    exit 1
fi

mkdir -p "$BACKUP_DIR"
date +%s > /var/run/backup_started

# cron орта айнымалыларын мұрагерлемейді, сондықтан файлға сақтаймыз
{
    for v in POSTGRES_USER POSTGRES_DB POSTGRES_PASSWORD PGHOST PGPORT BACKUP_DIR \
             BACKUP_RETENTION_DAYS BACKUP_MIN_KEEP BACKUP_MAX_AGE_HOURS TZ; do
        if [ -n "${!v-}" ]; then printf 'export %s=%q\n' "$v" "${!v}"; fi
    done
} > /etc/backup.env
chmod 600 /etc/backup.env

echo "$BACKUP_SCHEDULE /scripts/cron_run.sh >> /proc/1/fd/1 2>&1" > /etc/crontabs/root

echo "[INFO] Backup service started. Schedule: '$BACKUP_SCHEDULE', retention: ${BACKUP_RETENTION_DAYS:-7} days, min keep: ${BACKUP_MIN_KEEP:-3}"
exec crond -f -l 8 -L /dev/stdout
