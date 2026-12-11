# Репозиторий және бірлескен жұмыс ережелері

## Тармақтар
- `main` — тұрақты нұсқа, тек Pull Request арқылы өзгереді, CI жасыл болуы тиіс
- `develop` — біріктіру тармағы
- `feature/<тақырып>` — әр тапсырма үшін жеке тармақ (мыс. `feature/backup-script`, `feature/ci`)

## Коммит хабарламалары
`тип: қысқаша сипаттама` — `feat:`, `fix:`, `docs:`, `ci:`, `test:`, `chore:`
Мысал: `feat: add pg_dump backup script with sha256 checksum`

## Pull Request
1. `feature/*` → `develop` (кемінде 1 мүшенің тексеруімен)
2. CI (`lint` және `test`) өтуі міндетті
3. `develop` → `main` — жоба кезеңі аяқталғанда

## Қауіпсіздік
`.env`, құпиясөздер және `backups/` ешқашан коммитке кірмейді (`.gitignore`).

## Жұмысты бастау
```bash
git init && git add . && git commit -m "chore: initial project"
git branch -M main
git remote add origin <URL> && git push -u origin main
git checkout -b develop && git push -u origin develop
```
GitHub: *Settings → Branches → Add rule* (`main`): «Require a pull request» және «Require status checks» (CI).
