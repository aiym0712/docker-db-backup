#!/usr/bin/env bash
# Авто-тест: көшіру -> апат симуляциясы -> қалпына келтіру -> деректерді салыстыру.
# Жергілікті де, GitHub Actions-та да осы скрипт жұмыс істейді.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

PASS=0; FAIL=0
declare -a RESULTS=()

ok()   { PASS=$((PASS+1)); RESULTS+=("| $1 | PASS |"); echo "  [PASS] $1"; }
bad()  { FAIL=$((FAIL+1)); RESULTS+=("| $1 | **FAIL** |"); echo "  [FAIL] $1"; }
check() { # check "сипаттама" команда...
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}
same() { # same "сипаттама" A B
    if [ "$2" = "$3" ]; then ok "$1"; else bad "$1"; echo "    expected:"; echo "$2" | sed 's/^/      /'; echo "    actual:"; echo "$3" | sed 's/^/      /'; fi
}
section() { echo; echo "=== $* ==="; RESULTS+=("| **$*** | |"); }

wait_db() { dc up -d --wait db backup >/dev/null 2>&1; }

# ------------------------------------------------------------
section "0. Жүйені көтеру"
dc up -d --build --wait || { echo "Cannot start the stack"; exit 1; }
check "db контейнері healthy" bash -c "[ \"\$(docker inspect -f '{{.State.Health.Status}}' shop_db)\" = healthy ]"
check "backup контейнері жұмыс істеп тұр" bash -c "[ \"\$(docker inspect -f '{{.State.Running}}' shop_backup)\" = true ]"

# Бастапқы деректерден ерекшеленетін таңбалы жазба қосамыз
db_psql -q -c "INSERT INTO customers(full_name,email) VALUES ('Marker Test','marker@example.kz');
               UPDATE products SET stock = stock + 1000 WHERE id = 1;" >/dev/null
FP_BEFORE="$(fingerprint)"
echo "$FP_BEFORE" | sed 's/^/    /'

# ------------------------------------------------------------
section "1. Резервтік көшірме жасау"
check "backup.sh сәтті аяқталды" bk /scripts/backup.sh
LATEST="$(bk bash -c 'ls -1t /backups/*.sql.gz | head -n1' | tr -d '\r')"
echo "    latest: $LATEST"
check "архив файлы бар"            bk test -s "$LATEST"
check "SHA-256 файлы бар"          bk test -s "$LATEST.sha256"
check "архив бүтін (gzip -t)"      bk gzip -t "$LATEST"
check "SHA-256 сәйкес келеді"      bk bash -c "cd /backups && sha256sum -c \"\$(basename $LATEST).sha256\""
check "status.json: status=ok"     bk grep -q '"status":"ok"' /backups/status.json
check "healthcheck.sh = healthy"   bk /scripts/healthcheck.sh

# ------------------------------------------------------------
section "2. Сценарий: деректер жойылды (TRUNCATE)"
db_psql -q -c "TRUNCATE order_items, orders, customers, products RESTART IDENTITY CASCADE" >/dev/null
FP_BROKEN="$(fingerprint)"
[ "$FP_BROKEN" != "$FP_BEFORE" ] && ok "деректер шынымен жойылды" || bad "деректер шынымен жойылды"
check "restore.sh сәтті аяқталды" bk /scripts/restore.sh latest --yes
same  "деректер толық қалпына келді" "$FP_BEFORE" "$(fingerprint)"

# ------------------------------------------------------------
section "3. Сценарий: деректер қоры толық жойылды (DROP DATABASE)"
DB_NAME=postgres db_psql -q -c "DROP DATABASE \"$POSTGRES_DB\" WITH (FORCE)" >/dev/null
check "қор жойылды (қосылу мүмкін емес)" bash -c "! docker compose exec -T db psql -U $POSTGRES_USER -d $POSTGRES_DB -c 'select 1'"
check "restore.sh сәтті аяқталды" bk /scripts/restore.sh latest --yes
same  "деректер толық қалпына келді" "$FP_BEFORE" "$(fingerprint)"

# ------------------------------------------------------------
section "4. Сценарий: db контейнері жойылды (volume сақталды)"
dc stop db >/dev/null 2>&1; dc rm -f db >/dev/null 2>&1
wait_db
same "volume арқасында деректер сақталды" "$FP_BEFORE" "$(fingerprint)"

# ------------------------------------------------------------
section "5. Сценарий: volume жоғалды (docker compose down -v)"
dc down -v >/dev/null 2>&1
dc up -d --wait >/dev/null 2>&1
FP_FRESH="$(fingerprint)"
[ "$FP_FRESH" != "$FP_BEFORE" ] && ok "жаңа бос қор көтерілді (деректер жоғалған)" || bad "жаңа бос қор көтерілді"
check "көшірме хост папкасында аман қалды" bk test -s "$LATEST"
check "restore.sh сәтті аяқталды" bk /scripts/restore.sh latest --yes
same  "деректер көшірмеден қалпына келді" "$FP_BEFORE" "$(fingerprint)"

# ------------------------------------------------------------
section "6. Ротация (ескі көшірмелерді жою)"
# Нақты ./backups папкасына тимеу үшін уақытша папкада тексереміз
RT=/tmp/rotation_test
bk sh -c "rm -rf $RT && mkdir -p $RT" >/dev/null
for n in 1 2 3 4 5; do
    bk bash -c "f=$RT/${POSTGRES_DB}_2020010${n}_000000.sql.gz; echo x | gzip > \$f; echo x > \$f.sha256; touch -d '2020-01-0${n} 00:00:00' \$f \$f.sha256" >/dev/null
done
bk bash -c "echo x | gzip > $RT/${POSTGRES_DB}_20261231_000000.sql.gz" >/dev/null   # жаңа көшірме
check "rotate.sh сәтті аяқталды (MIN_KEEP=3)" dc exec -T -e BACKUP_DIR=$RT backup /scripts/rotate.sh
check "ең ескі 3 көшірме жойылды" bash -c "! docker compose exec -T backup sh -c 'ls $RT | grep -E \"_2020010[123]_\"'"
check "MIN_KEEP қорғауы: 2 ескі көшірме қалды" bk sh -c "ls $RT | grep -qE '_20200104_' && ls $RT | grep -qE '_20200105_'"
check "rotate.sh (MIN_KEEP=1)" dc exec -T -e BACKUP_DIR=$RT -e BACKUP_MIN_KEEP=1 backup /scripts/rotate.sh
check "барлық ескі көшірмелер жойылды" bash -c "! docker compose exec -T backup sh -c 'ls $RT | grep -E \"_2020\"'"
check "жаңа көшірме сақталды" bk sh -c "ls $RT | grep -q _20261231_"
check "нақты көшірмелер өзгермеген" bk test -s "$LATEST"
bk rm -rf "$RT" >/dev/null

# ------------------------------------------------------------
section "7. Мониторинг: қате жағдайын анықтау"
dc stop db >/dev/null 2>&1
check "db өшірулі кезде backup.sh қате қайтарады" bash -c "! docker compose exec -T backup /scripts/backup.sh"
check "status.json: status=failed" bk grep -q '"status":"failed"' /backups/status.json
check "healthcheck.sh = unhealthy" bash -c "! docker compose exec -T backup /scripts/healthcheck.sh"
dc up -d --wait db >/dev/null 2>&1
check "db қайта көтерілгеннен кейін backup.sh сәтті" bk /scripts/backup.sh
check "healthcheck.sh қайтадан healthy" bk /scripts/healthcheck.sh
same  "деректер өзгермеген" "$FP_BEFORE" "$(fingerprint)"

# ------------------------------------------------------------
echo
echo "=============================="
echo " Нәтиже: PASS=$PASS  FAIL=$FAIL"
echo "=============================="

mkdir -p "$ROOT_DIR/reports"
{
    echo "# Тестілеу есебі"
    echo
    echo "- Күні: $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "- PostgreSQL: $(dc exec -T db postgres --version 2>/dev/null | tr -d '\r')"
    echo "- Нәтиже: **PASS=$PASS, FAIL=$FAIL**"
    echo
    echo "| Тексеріс | Нәтиже |"
    echo "| --- | --- |"
    printf '%s\n' "${RESULTS[@]}"
} > "$ROOT_DIR/reports/test_report.md"
echo "Report: reports/test_report.md"

[ "$FAIL" -eq 0 ]
