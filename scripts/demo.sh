#!/usr/bin/env bash
# Қорғауға арналған демо: деректерді жою -> қалпына келтіру
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

pause() { read -r -p "  [Enter] ..." _; echo; }
count() { db_psql -At -c "SELECT 'customers=' || (SELECT count(*) FROM customers) || ', orders=' || (SELECT count(*) FROM orders) || ', order_items=' || (SELECT count(*) FROM order_items)"; }

echo "1) Жүйені көтеру"; dc up -d --build --wait; pause
echo "2) Бастапқы деректер:"; count; pause
echo "3) Резервтік көшірме жасау"; bk /scripts/backup.sh; bk ls -lh /backups; pause
echo "4) АПАТ: барлық деректерді жоямыз!"
db_psql -q -c "TRUNCATE order_items, orders, customers, products RESTART IDENTITY CASCADE"; count; pause
echo "5) Соңғы көшірмеден қалпына келтіру"; bk /scripts/restore.sh latest --yes; pause
echo "6) Нәтиже:"; count
echo; echo "Хэштер:"; fingerprint
