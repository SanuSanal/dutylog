# CLAUDE.md

Guidance for Claude Code when working in this repository.

## What this is

DutyLog (Android ID `com.unidexis.dutylog`, Dart package `anjus_duties`, GitHub repo `SanuSanal/dutylog`) is a Flutter app that shows and edits a person's work-duty roster. Duties live in a Cloudflare D1 database behind the Worker in `worker/`; users sign in with Google to edit and share view-only links. Android is the only released target; the other platform folders are mostly Flutter scaffolding.

## Commands

```bash
flutter pub get
flutter run
flutter analyze
flutter test
flutter test test/widget_test.dart --plain-name "App builds without throwing"   # single test
```

- CI and local builds use Flutter **3.47.5** with Gradle 9.3.1, AGP 9.1.0 and Kotlin 2.4.0. Change the CI version in `.github/workflows/build.yml` when upgrading locally; a mismatch rewrites the tracked `pubspec.lock`. (`pubspec.lock` is listed in `.gitignore` but is tracked.)
- After switching Flutter versions, delete `build/unit_test_assets` if tests fail to decode `ink_sparkle.frag`.
- `flutter build apk --release` needs the env vars `HOME`, `KEY_ALIAS` and `KEYSTORE_PASSWORD`, and a keystore at `$HOME/.android/keystore.jks`.
- `android.builtInKotlin=false` and `android.newDsl=false` are needed until every plugin supports Built-in Kotlin.
- Worker commands (from `worker/`): `npm run dev`, `npm run typecheck`, `npm test`. Setup and deployment are described in `worker/README.md`.
- App tests replace `DutyApi.instance` with one using an `http` `MockClient`, and use `SharedPreferences.setMockInitialValues`.

## Configuration

`lib/config.dart` holds the Worker URL and the OAuth *web* client ID, both public. Everything in the app can be extracted from the APK, so **never ship a secret or a shared API key in it**. The web client ID must equal `GOOGLE_CLIENT_ID` in `worker/wrangler.jsonc`.

## Architecture

State is plain `setState`, with no state-management library, DI or named routes. Screens call services directly and navigate with `MaterialPageRoute`.

- `lib/util/theme.dart`: light and dark themes. Take colours from the theme or `DutyType`, never fixed ones, or dark mode breaks. The `Acme` font is for headings only. Pages opened from home use `TopBar` (`lib/widget/top_bar.dart`); home's own bar takes the colour of today's duty.
- `lib/screens/home_page.dart`: the hub. Holds the roster list, selected roster and `Future<DutyData>`; handles share links, swiping between rosters, the "home" roster, screenshot sharing, and the in-app updater (`AppUpdateWidget`, which checks GitHub releases).
- `lib/screens/rosters_page.dart`: sign in/out, create, share, stop sharing, delete.
- `lib/screens/duty_calendar_page.dart` → `lib/widget/calendar_widget.dart` → `lib/screens/edit_duty_page.dart`: month view, then tap a day to edit (owners only). The edit page pops `true` after saving, which triggers a refetch.
- `lib/service/duty_api.dart`: every HTTP call. Failures are `ApiException`s whose message can be shown to users. A 401 clears the saved session.
- `lib/service/auth_service.dart`: Google sign-in, sign-out, account deletion and syncing owned rosters.
- `lib/service/widget_service.dart` → `android/app/src/main/kotlin/com/unidexis/dutylog/DutyWidget.kt`: the home screen widget. Dart saves 60 days of duties, labels and colours as JSON (only if a widget exists); Kotlin only draws it, so a new day needs no connection. It is refreshed when the app is left and every 3 hours in the background. Large widgets show the scene, smaller ones only text; `store/make_scenes.py` makes the scenes for both the app and the widget.
- `lib/service/local_storage_service.dart`: rosters and the session token in SharedPreferences.
- `worker/src/index.ts` (routes, validation, SQL) and `worker/src/auth.ts` (Google ID token checks, token hashing). Schema changes need a new file in `worker/migrations/`.

`store/` holds the Play Store icon, banner, screenshots (`make_screenshots.py` frames them) and listing text (`listing.md`). `store/make_icons.py` draws them, the launcher icon and the splash image from one definition; change the logo there, never in the generated files.

`site/` is the website: plain HTML, CSS and JavaScript with no build step, served by the Worker next to the API (`/api/*`). Everything in that folder is public. `index.html` answers `/` and `/save`; `links.js` is tested in `worker/test/`. Keep `privacy.html` true whenever the app or Worker starts or stops storing or sending something; when the updater goes, so does its GitHub entry for the app, and the download links change to Google Play. `.well-known/assetlinks.json` lists the signing keys whose app may open share links. The site's address is in `lib/config.dart` (`siteUrl`), `AndroidManifest.xml`, `site/index.html` and `store/listing.md`. The old site, `dutylogshare.web.app`, belongs to a deleted Firebase project; once it is offline, remove it from `privacy.html`.

### Data contracts

**Access**: a Google ID token is exchanged for a 180-day session token. Every `/rosters/:id` request must go through `ownedRoster()`, which returns 404 for other people's rosters. Share tokens only work on `GET /shared/duties`. The database stores only hashes of both tokens.

**Roster** (`lib/models/roster.dart`): either owned (`id` set, editable) or shared (`shareToken` set, view-only). Owned ones are replaced from the server on sync; shared ones exist only on the device. A shared roster's `rosterId` (from `GET /shared/duties`) decides whether a new link replaces a saved one; never match by name, as different people's rosters can share one. It is null for rosters saved by 1.0.0 or offline, and `saveSharedRoster()` fills it in later. Show `displayName`, which is the viewer's own nickname if they chose one; `name` is the owner's, and is what links are matched and made with. The old SharedPreferences key `users` held Google Sheet IDs and is ignored.

**Duty types**: `M` morning, `E` evening, `D` day, `N` night, `O` off. Labels, icons and colours are in the `DutyType` enum (`lib/models/duty_type.dart`), which every page uses. Adding or changing one means updating that enum, its picture in `assets/scenes/` (drawn by `store/make_scenes.py`, named after the enum value), the Worker's `DUTY_TYPES` and the D1 `CHECK` constraint. A day with no entry counts as off, so the Worker deletes the row when a day is saved as off without a comment.

**Dates**: `yyyy-MM-dd` in the API and `Duty.date` as UTC midnight in Dart, so that it equals the UTC days `table_calendar` passes. A local `DateTime` will silently miss `dayMarkers[day]` lookups; use `dayOf()`. The API allows at most 100 days per request.

**Share link**: `<siteUrl>/save?name=…#token=…`, handled by `app_links` in `HomePage`. The token is in the fragment so that the website never receives it. Flutter's own deep linking is disabled in `AndroidManifest.xml`.

## Releasing

Pushing a tag `vMAJOR.MINOR.PATCH` runs `.github/workflows/build.yml`. It sets the version in `pubspec.yaml` from the tag, increments the build number, builds split-per-ABI APKs and an app bundle (kept as the workflow artifact `play-store-bundle`), creates a GitHub release and pushes the version bump to `main`.

- The build stops if `lib/config.dart` still contains `REPLACE_ME`.
- **Before the first Play Store upload**, and not earlier, remove the in-app updater (`AppUpdateWidget`, `app_autoupdate`) and the `REQUEST_INSTALL_PACKAGES` permission, which Google Play does not allow.
- Don't bump the version by hand; pull `main` after a release.
- APK names come from `base.archivesName` in `android/app/build.gradle` and must match the paths in the workflow.
- The commits titled "Update version to" with no version are from this workflow: `NEW_VERSION_NAME` isn't carried over to the commit step.
