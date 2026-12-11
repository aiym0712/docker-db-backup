# Docker контейнерлерінде деректер қорын орналастыру және резервтік көшіру жүйесі

«DevOps инженерия» пәні бойынша СОӨЖ · Сәтбаев университеті · Ақпараттық жүйелер кафедрасы
Орындаушылар: Серікбол Айым, Базылжан Жанерке, Пірімбай Айгерім · Оқытушы: Мамырова А.К.

**Мақсат:** PostgreSQL-ді Docker контейнерінде орналастыру және деректерді жоғалтудан қорғайтын
автоматты резервтік көшіру мен қалпына келтіру жүйесін құру.

## Мүмкіндіктер

- PostgreSQL 16 контейнері, деректер **Docker volume**-да (контейнер жойылса да сақталады)
- Бастапқы іске қосуда схема және тестілік деректер автоматты жүктеледі
- **cron** бойынша автоматты `pg_dump` → `gzip` → SHA-256 → бүтіндікті тексеру
- **Ротация**: ескі көшірмелер жойылады, бірақ ең жаңа N көшірме әрдайым қалады
- Бір команда арқылы **қалпына келтіру** (checksum тексерілгеннен кейін)
- **Мониторинг**: `status.json`, `backup.log`, Docker `HEALTHCHECK`
- **CI (GitHub Actions)**: shellcheck + толық «көшіру → апат → қалпына келтіру → салыстыру» тесті

## Архитектура

```mermaid
flowchart LR
    subgraph Docker host
        subgraph compose[docker compose]
            DB[(db: PostgreSQL 16)]
            BK[backup: cron + pg_dump]
        end
        V[(volume pgdata)]
        D[/backups/ - хост папкасы/]
    end
    DB --- V
    BK -- pg_dump (TCP 5432) --> DB
    BK -- .sql.gz + .sha256 --> D
    D -- restore.sh --> BK
```

| Компонент | Міндеті |
| --- | --- |
| `db` | PostgreSQL, `pgdata` volume, healthcheck |
| `backup` | Alpine + `postgresql16-client` + `crond`; көшіру, ротация, қалпына келтіру скриптері |
| `./backups` | Көшірмелер қоймасы. Хостта тұрғандықтан, `docker compose down -v` кезінде де сақталады |

Толығырақ: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## Жылдам бастау

Талап: Docker және Docker Compose v2.

```bash
git clone <репозиторий-URL> && cd docker-db-backup
cp .env.example .env          # құпиясөзді өзгертіңіз!
make up                       # немесе: docker compose up -d --build --wait
```

## Күнделікті қолдану

| Әрекет | Команда |
| --- | --- |
| Қазір көшірме жасау | `make backup` |
| Көшірмелер тізімі | `make list` |
| Соңғы көшірмеден қалпына келтіру | `make restore` |
| Нақты көшірмеден қалпына келтіру | `make restore FILE=shopdb_20261211_020000.sql.gz` |
| Көшіру күйін көру | `make status` |
| Журналдар | `make logs` |
| psql консолі | `make psql` |
| Деректер хэштерін көру | `make check` |
| Авто-тест | `make test` |
| Қорғауға демо | `make demo` |

`make` орнатылмаған жағдайда (мысалы, Windows) тікелей `docker compose exec backup /scripts/backup.sh`,
`docker compose exec backup /scripts/restore.sh latest --yes` командаларын қолданыңыз.

## Баптаулар (`.env`)

| Айнымалы | Әдепкі | Сипаттамасы |
| --- | --- | --- |
| `POSTGRES_USER / PASSWORD / DB` | appuser / — / shopdb | Қор параметрлері |
| `DB_PORT` | 5432 | Хосттағы порт (тек `127.0.0.1`) |
| `BACKUP_SCHEDULE` | `0 2 * * *` | cron өрнегі (күн сайын 02:00) |
| `BACKUP_RETENTION_DAYS` | 7 | Көшірмелерді сақтау мерзімі (күн) |
| `BACKUP_MIN_KEEP` | 3 | Мерзімі өтсе де міндетті түрде сақталатын жаңа көшірме саны |
| `BACKUP_MAX_AGE_HOURS` | 26 | Соңғы сәтті көшірме осыдан ескі болса — `unhealthy` |
| `TZ` | Asia/Almaty | Уақыт белдеуі |

## Қалпына келтіру сценарийлері

| Апат | Шешім |
| --- | --- |
| Деректер кездейсоқ жойылды | `make restore` |
| Қор (database) жойылды | `make restore` (қор қайта құрылады) |
| `db` контейнері жойылды | `docker compose up -d` — деректер volume-да тұр |
| Volume жоғалды (`down -v`, диск ақауы) | `docker compose up -d --wait` → `make restore` |

## Тестілеу

```bash
make test
```

`scripts/test_recovery.sh` 7 бөлімнен тұрады: көшіру, `TRUNCATE`, `DROP DATABASE`, контейнерді жою,
volume жоғалту, ротация, мониторинг. Әр қалпына келтіруден кейін кестелердің жол саны және MD5 хэші
бастапқы мәнмен салыстырылады. Есеп: `reports/test_report.md`. Толығырақ: [docs/TESTING.md](docs/TESTING.md)

## Жоба құрылымы

```
docker-db-backup/
├── docker-compose.yml          # db + backup қызметтері, volume
├── .env.example                # баптаулар үлгісі
├── Makefile                    # қысқа командалар
├── db/
│   ├── init/01_schema.sql      # схема (4 кесте)
│   ├── init/02_seed.sql        # тестілік деректер
│   └── checks/fingerprint.sql  # бүтіндік хэштері
├── backup/
│   ├── Dockerfile
│   └── scripts/
│       ├── entrypoint.sh       # crontab жасау, crond іске қосу
│       ├── backup.sh           # pg_dump + gzip + sha256 + ротация
│       ├── rotate.sh           # ескі көшірмелерді жою
│       ├── restore.sh          # қалпына келтіру
│       ├── healthcheck.sh      # Docker HEALTHCHECK
│       ├── cron_run.sh, common.sh
├── scripts/                    # хостта іске қосылатындар
│   ├── test_recovery.sh        # авто-тест (CI-да да)
│   ├── demo.sh, fingerprint.sh, lib.sh
├── .github/workflows/ci.yml    # GitHub Actions
├── docs/                       # ARCHITECTURE, TESTING, GIT_WORKFLOW, PROJECT_PLAN
├── backups/                    # көшірмелер (git-ке кірмейді)
└── reports/                    # тест есептері
```

## Қауіпсіздік және шектеулер

- `.env` git-ке жіберілмейді; порт тек `127.0.0.1`-ге ашылған.
- Көшірмелер қазір сол хостта сақталады. Нақты өндірісте оларды **басқа машинаға/бұлтқа** (S3, rsync, NFS)
  қосымша көшіру керек — бұл жүйенің келесі даму қадамы.
- Көшірме логикалық (`pg_dump`): қалпына келтіру нүктесі = көшірме жасалған сәт. Үздіксіз қорғау (PITR) үшін
  WAL-архивтеу (pgBackRest, WAL-G) қажет.
- Көшірмелер шифрланбаған; қажет болса `gpg`/`age` қосуға болады.
