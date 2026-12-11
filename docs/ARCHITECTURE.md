# Архитектура

## Қызметтер

**db** — ресми `postgres:16-alpine` образы. Деректер `pgdata` volume-да (`/var/lib/postgresql/data`).
`db/init/*.sql` файлдары тек бос volume-мен бірінші рет іске қосылғанда орындалады.
Healthcheck `pg_isready -h 127.0.0.1` қолданады: инициализация кезіндегі уақытша сервер TCP тыңдамайды,
сондықтан `backup` қызметі қор шынымен дайын болғанда ғана басталады (`depends_on: service_healthy`).

**backup** — Alpine негізіндегі жеке образ: `bash`, `postgresql16-client` (сервер нұсқасымен бірдей),
`tzdata`, busybox `crond`. `entrypoint.sh`:
1. `BACKUP_SCHEDULE` өрісін тексереді (5 өріс);
2. cron орта айнымалыларын мұрагерлемейтіндіктен, оларды `/etc/backup.env` файлына сақтайды;
3. crontab жазып, `crond -f` іске қосады. cron шығысы `docker logs`-қа түседі.

## Көшіру ағыны (`backup.sh`)

```
flock (қосарлы іске қосудан қорғау)
  → pg_isready
  → pg_dump --clean --if-exists --no-owner | gzip -9  → *.part
  → gzip -t (бүтіндік)
  → mv *.part → shopdb_YYYYMMDD_HHMMSS.sql.gz
  → sha256sum → *.sha256
  → rotate.sh
  → status.json {status: ok}
```
Кез келген қатеде: `*.part` жойылады, `status.json` → `failed`, шығу коды 1.

## Қалпына келтіру ағыны (`restore.sh`)

```
файлды анықтау (latest / аты / жол)
  → gzip -t + sha256sum -c
  → растау (--yes немесе интерактивті y/N)
  → DROP DATABASE ... WITH (FORCE); CREATE DATABASE
  → gunzip | psql --single-transaction -v ON_ERROR_STOP=1
```
`--single-transaction` арқасында қалпына келтіру жартылай орындалмайды: не толық, не мүлде.

## Ротация (`rotate.sh`)

Көшірмелер жаңадан ескіге сұрыпталады. Ең жаңа `BACKUP_MIN_KEEP` көшірме қорғалады;
қалғандарынан `BACKUP_RETENTION_DAYS` күннен ескілері (`find -mtime`) `.sha256`-мен бірге жойылады.
Мұның мәні: көшіру бұзылып, көптеген күн жаңа көшірме болмаса да, жүйе бар көшірмелердің бәрін өшіріп алмайды.

## Мониторинг

| Құрал | Не көрсетеді |
| --- | --- |
| `docker logs shop_backup` | cron іске қосуы, көшіру/ротация хабарламалары |
| `/backups/backup.log` | көшіру журналы (хостта `./backups/backup.log`) |
| `/backups/status.json` | соңғы көшірменің күйі, уақыты, файлы, көлемі |
| `docker ps` → `healthy/unhealthy` | `crond` тірі ме; соңғы көшірме `ok` және `BACKUP_MAX_AGE_HOURS`-тан жаңа ма |
