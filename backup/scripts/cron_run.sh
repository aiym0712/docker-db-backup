#!/usr/bin/env bash
# cron осы скриптті шақырады: ортаны жүктеп, көшіруді іске қосады
# shellcheck disable=SC1091
source /etc/backup.env
exec /scripts/backup.sh
