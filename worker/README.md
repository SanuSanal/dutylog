# DutyLog server

One Cloudflare Worker for the DutyLog app: the website in `../site/`, the API under `/api`, and a D1 database. Needs Node 22.19 or newer.

## First deployment

Run these from `worker/`:

1. `npm ci`
2. `npx wrangler login`
3. `npx wrangler d1 create dutylog`, then put the printed `database_id` in `wrangler.jsonc`.
4. In Google Cloud Console, set up the OAuth consent screen (External, In production, basic scopes only) and create three OAuth clients:
   - **Web**, with `https://dutylog.unidexis.com` as an authorized JavaScript origin: its client ID goes in `GOOGLE_CLIENT_ID` in `wrangler.jsonc`, `googleServerClientId` in `../lib/config.dart` and `GOOGLE_CLIENT_ID` in `../site/delete-account.html`.
   - **Android** with package `com.unidexis.dutylog` and the release keystore's SHA-1.
   - **Android** with the same package and the debug keystore's SHA-1.
5. `npm run migrate`
6. `npm run deploy`. It publishes the website and the API together. Google Play asks for two of its addresses: `/privacy` and `/delete-account`.

## Changing the address

The address is the custom domain in `routes` in `wrangler.jsonc`. To change it, add the new one there, then change `siteUrl` in `../lib/config.dart`, the host in `AndroidManifest.xml`, `og:image` in `../site/index.html`, the addresses in `../store/listing.md` and the origin of the Web OAuth client. Keep the old address working and in the manifest: shared links contain it.

None of these values are secrets, so commit them.

## Moving a Google Sheet to D1

The sheet's owner first signs in to the new app and creates a roster. Then:

```bash
npm run import -- --list --remote
npm run import -- --sheet <spreadsheetId> --roster <rosterId> --remote
```

This reads `ENCODED_JSON_KEY` from `../.env`. Add `--from 2026-12-01` to skip older days. Days already in the roster are kept, so it is safe to run again. Without `--remote` it uses the local database.

When every sheet is moved and users have the new app, **delete the old service account key in Google Cloud Console** and remove the `ENCODED_JSON_KEY` GitHub secret. Older APKs contain that key, so it stays usable by anyone until it is deleted.

## Development

```bash
npm run dev         # local website, API and database on http://localhost:8787
npm run types       # regenerate types after changing wrangler.jsonc; run once before typecheck
npm run typecheck
npm test
```

Run the app against it from the Android emulator with
`flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787/api`.
