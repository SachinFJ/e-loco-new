# Electric Loco TSD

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

Configure the web app with the repository root as its source, Node.js 22 or later, and `server.js` as the entry point. The npm install hook builds the React admin, which the API serves at the same HTTPS origin.

Set `DB_HOST=127.0.0.1`, `DB_PORT=3306`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and `TRUST_PROXY_HOPS=1` in the web app settings. Set `ADMIN_EMAIL` and `ADMIN_PASSWORD` for the primary admin, then redeploy. Updating either value on a later deploy preserves the account and ends its existing sessions. The password must be 12–256 characters. Use `ADMIN_EMAILS` for additional admin accounts provisioned with the account command.

To transfer an existing primary admin into this setup, set `ADMIN_PREVIOUS_EMAIL` to its current address on the first deploy. After that deploy succeeds, remove `ADMIN_PREVIOUS_EMAIL` and the legacy `BOOTSTRAP_ADMIN_EMAIL` and `BOOTSTRAP_ADMIN_PASSWORD_HASH` variables. Remove the primary admin's address from any additional admin list if it was listed there.

Import the catalog into the dedicated database before releasing to users. Check `/api/health` and sign in to the React admin and Android app.

## Book Slice

Book Slice is available in the admin navigation. MySQL stores the books, chapters, sections, and source-page references. WAG5 Book is also available to signed-in Android readers under Conventional. The app downloads it into SQLite and searches its original Hindi content, equipment codes, and matching English equipment terms. The reader endpoint serves the same WAG5 document as the admin.

Import private extraction manifests with an authenticated `PUT /api/admin/book-slices/<slug>` request containing the JSON document. The manifest includes the source filename and SHA-256, every PDF page, contiguous chapter ranges, and ordered text or table blocks. Re-importing the slug updates that book as a single database operation. Keep source PDFs and extracted imports outside the public repository.

ABB Data & Equipment Locations is available in Book Slice and in the Android Three Phase equipment and directory Locations screens. Upload each original-page JPEG with `PUT /api/admin/book-slices/media/<sha256>` and `Content-Type: image/jpeg`, then publish the manifest at `PUT /api/admin/book-slices/abb-locations`. The server checks all 55 page references, publishes the book and bilingual search entries together, and stores the images in the existing MySQL media table. Deployments do not run this import. Include `book_slice_books` and `tsd_media` in database backups.

Underframe Checking of Electric Locos uses the same workflow. Publish its manifest at `PUT /api/admin/book-slices/underframe-checking`. Its 64 original pages include a separate WAP-4 and WAG-7 reference chapter.

Publish Three Phase Quick Tips and Three Phase Hindi Manual at `PUT /api/admin/book-slices/three-phase-quick-tips` and `PUT /api/admin/book-slices/three-phase-hindi-manual`. Both are available in Book Slice and directly under Three Phase. The app syncs their search indexes, saves opened page images locally, and offers a full-book offline download. The Hindi manual uses its original page images for reading and a separate index for Hindi phrases, chapter names, and fault codes.

### Three Phase MCB Reset

The private `data/book-slices/three-phase-mcb-reset/` directory contains `book.json` and `media/<sha256>.jpg`. The bilingual guide has seven headings in one article, eleven inline figures and nine archived source pages. Run `node tools/three_phase/mcb.mjs --bundle` before building the Android release to include the offline reading copy. The app prefers synced entries and matches figures by content hash. Builds without these private assets receive the guide through normal catalog sync.

After deploying the server, set `EMAIL` and `PASSWORD` in the process environment for an authorised admin. Run `node tools/three_phase/mcb.mjs --publish` to upload and check the guide or use `--verify-live` to compare without importing. The importer stops if a different guide already exists.

### Traffic reference notes

Traffic is separate from the locomotive directories. The 2012 Hindi edition has 34 chapters plus an appendix, with English and Hindi navigation. Use the private original PDF with PyMuPDF to rebuild the chapter document and private Android assets from the repository root.

```powershell
python tools/traffic/build.py "V:/LOCO TSD HUB/loco app books/Traffic Ref Hindi Notes.pdf" --render
node tools/traffic/publish.mjs --bundle
```

The extractor checks the edition hash and the nonspace glyphs on each page. It uses physical page and baseline positions at shared chapter boundaries. Search includes the table text. Only the 28 inline figures and the chapter text go into the reading bundle. Keep the 203 source page renders and extracted document private.

After server deployment, run `node tools/traffic/publish.mjs --publish` with the same admin environment as the MCB importer. This verifies media before publication and checks the returned document and catalog. For a staged upload, first run `--stage` and then `--publish --staged` only after every media record has been verified. To check an existing deployment use `--verify-live`.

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
