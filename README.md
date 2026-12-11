# Lectric Loco THT

Android reader in Flutter, Node.js API, MySQL catalog, and React admin. The reader covers Three Phase, Conventional, and EMU/MEMU.

## Run locally on Windows

Install Node.js 22 or later, Docker Desktop, and the Flutter Android SDK. Copy the local database settings before starting the API.

```powershell
Copy-Item .env.example .env
npm.cmd ci
docker compose up -d --wait mysql
npm.cmd run migrate
npm.cmd run dev:api
```

In another terminal, run `npm.cmd run dev:admin` and open http://127.0.0.1:8173. The API runs at http://127.0.0.1:8100.

To create a reader or reset their password, set `ACCOUNT_EMAIL` and `ACCOUNT_PASSWORD` in the shell environment and run `npm.cmd run account:password`. Passwords must be 12–256 characters. To grant admin access, also put the account email in `ADMIN_EMAILS` before restarting the API. Resetting an existing password ends its active sessions.

For a physical Android device, connect it with USB debugging enabled.

```powershell
adb reverse tcp:8100 tcp:8100
Set-Location mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8100
```

The Android emulator can use `http://10.0.2.2:8100`. Release builds default to `https://locotsd.shikshaksaathi.in`.

## Import the TSD catalog

To copy the catalog from the previous PostgreSQL database, set `POSTGRES_URL`, then export and import through phpMyAdmin or a MySQL client into a fresh database. The export includes entries and media. Provision user accounts separately.

```powershell
node --env-file=.env server/src/export-mysql-catalog.js data/lectric-loco-catalog.sql.gz
```

The original archives can also be reimported with `npm.cmd run import:tsd -- <archive-path> [dexdump-text-path]` and `npm.cmd run import:three-phase -- <directory-apk-path>`. The optional Android SDK `dexdump -d` output from the original `classes.dex` supplies routes for additional sections and diagrams. Reimport preserves articles edited in the admin.

## Hostinger deployment

Configure the web app with the repository root as its source, Node.js 22 or later, `npm run build` as the build command and `server.js` as the entry point. The API serves the React admin at the same HTTPS origin.

Set `DB_HOST=127.0.0.1`, `DB_PORT=3306`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `ADMIN_EMAILS`, and `TRUST_PROXY_HOPS=1` in the web app settings. Import the catalog into the dedicated database before releasing to users. Check `/api/health` and sign in to the React admin and Android app.

## Catalog coverage

The reference is *Indian Railways e-Locos TSD v1.1*. Import normalizes headings, lists, tables, and diagram links while preserving technical wording, values, and step order. Browse, search, and article views use the selected language. The source contains the Three Phase, Conventional, and EMU/MEMU library, with WAG-9 within Three Phase. A dedicated WAG-12 catalog needs its own source. For operating procedures, use the applicable official TSD.

The separate *Three Phase Troubleshooting Directory v2.1* contains troubleshooting, manuals, diagrams, and timed quizzes. Its original documents and questions are English. The directory has its own search and also appears in the home search when English is selected. Both menus and their content work from the downloaded catalog.

## Verify

```powershell
npm.cmd run build
Set-Location mobile
flutter analyze
flutter test
```

After the first online sign-in and catalog download, the app reads and searches articles and diagrams from SQLite. A refresh compares the catalog revision and applies a completed update together. The home screen searches the whole library. Three Phase → Detailed troubleshooting has its own fault-number and fault-message search, plus the source groups for faults without numbers, MCB tripping, running faults, and special equipment.
