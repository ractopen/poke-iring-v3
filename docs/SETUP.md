# Setup and Deployment Guide (`ractopen/poke-iring-v3`)

## Prerequisites
- Flutter SDK >= 3.27 / Dart >= 3.6 (CI targets Flutter 3.41+ / Dart 3.13+)
- Node.js >= 22 and pnpm >= 10
- Shared Firebase Spark project (`poke-iring` with Auth, Cloud Firestore, Cloud Storage, FCM)
- Gemini API key (configured on the Next.js Admin `/api/vision` proxy or optionally per-user in Mobile Settings)

## 1. Namespace Isolation (`v3_*` and `v3/`)
All v3 Firestore collections use the `v3_` prefix (`v3_app_config`, `v3_users`, `v3_sightings`, `v3_live_sightings`, `v3_stories`, `v3_dex_species`, `v3_territories`, `v3_events`, `v3_quest_pool`, `v3_achievement_tracks`, `v3_seasons`, `v3_moderation_flags`, `v3_moderation_logs`) with `v3_users/{uid}` subcollections (`vault_photos`, `event_wallets`, `notifications`), and all v3 Storage objects live under `v3/` (`v3/sightings`, `v3/stickers`, `v3/stories`, `v3/vault`, `v3/users`, `v3/events`).

Run contract & policy verification:
```bash
pnpm install
node scripts/verify-contracts.mjs
```

Run full strict verification once all apps (`apps/mobile`, `apps/admin`, `apps/download`) are present:
```bash
node scripts/verify-contracts.mjs --strict
```

## 2. CRITICAL WARNING: Shared `poke-iring` Firebase Rules Deployment
**STOP AND READ BEFORE DEPLOYING FIREBASE RULES!**

`poke-iring-v3` reuses the existing live `poke-iring` Firebase project that currently hosts active **v1** (unprefixed) and **v2** (`v2_*`, `v2/`) collections and storage rules. Inside this repository, `firebase/firestore.rules` and `firebase/storage.rules` strictly contain **only** `v3_*` and `v3/` rules so contract checks remain isolated.

- **DO NOT** run `firebase deploy --only firestore:rules` or `firebase deploy --only storage` standalone from `poke-iring-v3/firebase/` against the live `poke-iring` project! Doing so would overwrite the live v1 and v2 security rules and immediately break active v1 and v2 clients.
- **Required Procedure**: Before deploying security rules to the live `poke-iring` project, copy the active v1 and v2 `match` blocks from the live Firebase Console (or merged ruleset) together with the `v3_*` / `v3/` blocks from `poke-iring-v3/firebase/{firestore.rules,storage.rules}` into a single combined ruleset, verify all three versions (`v1`, `v2`, `v3`) in the Firebase Rules Simulator, and deploy the merged ruleset.
- Composite indexes in `firebase/firestore.indexes.json` may be merged or added via Firebase Console / CLI without removing existing v1/v2 indexes.

## 3. Seeding the Scoped Account & Baseline `v3_*` Catalogs
Set Firebase Admin credentials in `apps/admin/.env.local` (or `FIREBASE_SERVICE_ACCOUNT_JSON`), then run:
```bash
node scripts/seed-admin-user.mjs --dry-run
node scripts/seed-admin-user.mjs
```
This script:
1. Creates or updates `ractenopen@gmail.com` / `Royette2005` (`emailVerified: true`).
2. Explicitly calls `auth.setCustomUserClaims(uid, null)` so the account has zero Firebase Auth admin claims.
3. Writes a standard explorer profile (`role: "player"`, `status: "active"`) in `v3_users/{uid}` so the account behaves strictly as a normal explorer in `apps/mobile`.
4. Seeds `v3_app_config/global`, `v3_seasons/season_1`, `v3_dex_species` (16), `v3_territories` (14), `v3_quest_pool` (15), and `v3_achievement_tracks` (6) from `packages/contracts/catalogs.json`.

## 4. Mobile App (`apps/mobile`) -- Lightweight Local Checks Only
Never run heavy Android APK or Gradle builds locally (`flutter build apk`, `assembleRelease`). Limit local checks to:
```bash
cd apps/mobile
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```
Cloud builds run on GitHub repository `ractopen/poke-iring-v3`:
- `.github/workflows/mobile-ci.yml`: Contract check, `dart format`, `flutter analyze`, `flutter test`.
- `.github/workflows/mobile-pages.yml`: Builds Flutter Web (`--base-href "/poke-iring-v3/"`) and deploys to GitHub Pages.
- `.github/workflows/mobile-android-apk.yml`: Builds ARM64-only (`arm64-v8a`) split-SDK APKs (`android12`, `android13`, `android14`, `android15up`) plus `pokeiring-dev.apk` and publishes to release tag `dev-latest`.

## 5. Admin Portal (`apps/admin`) & Download Portal (`apps/download`)
Copy `apps/admin/.env.example` to `apps/admin/.env.local` and configure:
- Client SDK: `NEXT_PUBLIC_FIREBASE_API_KEY`, `NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN`, `NEXT_PUBLIC_FIREBASE_PROJECT_ID`, `NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET`, `NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID`, `NEXT_PUBLIC_FIREBASE_APP_ID`
- Admin SDK: `FIREBASE_ADMIN_PROJECT_ID`, `FIREBASE_ADMIN_CLIENT_EMAIL`, `FIREBASE_ADMIN_PRIVATE_KEY` (or `FIREBASE_SERVICE_ACCOUNT_JSON`), `FIREBASE_STORAGE_BUCKET`
- AI Vision: `GEMINI_API_KEY`, `GEMINI_VISION_MODEL=gemini-2.5-flash`
- Optional: `ADMIN_ACTION_SECRET`

Run lightweight Admin checks locally:
```bash
pnpm --filter poke-iring-admin dev
pnpm --filter poke-iring-admin exec next typegen
pnpm --filter poke-iring-admin exec tsc --noEmit
pnpm --filter poke-iring-admin lint
```

Run lightweight Download Portal checks locally:
```bash
cd apps/download
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## 6. GitHub Actions Repository Secrets & Variables (`ractopen/poke-iring-v3`)
Configure the following in GitHub Repository Settings -> Secrets and variables -> Actions:
- **Secrets**:
  - `GOOGLE_SERVICES_JSON` (optional override; fallback embedded for `com.ryme.pokeiring`)
  - `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`
  - `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID` (for `apps/download` Vercel deployment and/or `apps/admin` Vercel project)
- **Variables**:
  - `VISION_PROXY_URL` (e.g. deployed `apps/admin` `/api/vision` URL)
  - `DOWNLOAD_WEB_URL` (deployed Vercel URL for `apps/download`)
  - `FCM_WEB_VAPID_KEY` (Firebase Console -> Cloud Messaging -> Web Push certificates public key)

## 7. Free-Tier 2-Minute Inactivity Notifications (Firebase Spark, Zero Laptop)
1. **Android**: Grant notification permission on Android 13+; backgrounded sessions schedule a 120-second `AlarmManager` reminder via `InactivityNotificationReceiver` and log into `v3_users/{uid}/notifications`.
2. **Web**: Pass `FCM_WEB_VAPID_KEY` at build time (`--dart-define=FCM_WEB_VAPID_KEY=...`). `apps/mobile/web/firebase-messaging-sw.js` and `InactivityNotificationService` deliver permitted browser notifications without Blaze Cloud Functions.
3. **Remote Toggle**: Setting `v3_app_config/global.notificationsEnabled = false` in Admin `/config` suppresses inactivity reminders and alert badges across mobile and web clients.
