# Poke: Iring v3 (`ractopen/poke-iring-v3`)

## Pitch (Line-by-Line)
- **What it is**: A real-world, GPS-locked neighborhood cat discovery game and community catalog ("Gotta Spot 'Em All").
- **Why it exists**: Turns everyday barangay walks into an interactive feline expedition where explorers photograph, verify, and map live street cats.
- **How it works**: Point your camera with a real GPS fix, verify live cats via Gemini 2.5 Flash vision, generate a 320x320 die-cut sticker cutout, and pin it permanently onto the live community map.
- **V3 Release Focus**: Unifies the complete v1 Calico Dark/Light/Pink/White visual identity and feature set with cohesive v2 upgrades (live Open-Meteo weather pills and capture badges, bottom-nav Alerts and 2-minute Spark inactivity reminders, squishy mascot reactions, global SFX/BGM audio, online-first action queuing, one-tap Feline Club, ARM64 split-SDK self-updater, and Admin remote controls) under isolated `v3_*` Firestore and `v3/` Storage namespaces, with Cat Arcade focused strictly on Reyal or Pake community verification.

## Tech Stack
- **Mobile & Web Client (`apps/mobile`)**: Flutter (Dart), Material 3 with Calico Coat theming, `flutter_map` + OpenStreetMap + `geolocator` + `pedometer`, `audioplayers`, `lottie`, `flutter_svg`, `image`, `qr_flutter`.
- **AI Vision**: Gemini 2.5 Flash via Next.js `/api/vision` proxy (with optional user-supplied Gemini API key in Settings).
- **Weather & Geocoding**: Open-Meteo real-time weather snapshots (`WeatherService`) and Nominatim / Philippine territory catalogs (`v3_territories`).
- **Backend & Security (`firebase/`)**: Firebase Auth, Cloud Firestore (`v3_*` collections), Firebase Storage (`v3/` paths), and Firebase Cloud Messaging (Spark free-tier with Web Service Worker and Android `AlarmManager`).
- **Admin Console (`apps/admin`)**: Next.js 16 App Router, TypeScript, Tailwind CSS, Radix/shadcn primitives (`AdminShell`), Firebase Admin SDK API routes (`/api/admin/actions`, `/api/admin/seed`, `/api/admin/upload`, `/api/vision`).
- **APK Download Portal (`apps/download`)**: Standalone Flutter Web portal deployed to Vercel targeting `ractopen/poke-iring-v3` `dev-latest` ARM64 split-SDK APKs.
- **CI/CD**: GitHub Actions (`mobile-ci.yml`, `mobile-android-apk.yml`, `mobile-pages.yml`, `admin-ci.yml`, `download-web-ci.yml`).

## Workspace Layout
- `apps/mobile` -- Flutter mobile & web app (Calico Dark/Light/Pink/White themes, GPS-locked scanner, permanent pins, Iring-Dex, 24h Stories, Leaderboards, Hub/Store/Club/Vault/Arcade Reyal or Pake, Alerts).
- `apps/admin` -- Next.js 16 operations console (`AdminShell`, Config toggles & capture pause, Events & Donation Info modals, Territories, Moderation, Database Seeder, Vision Proxy).
- `apps/download` -- Standalone Flutter Web APK download portal for Vercel.
- `firebase` -- Isolated `v3_*` Firestore rules, `v3/` Storage rules, and `v3_*` composite indexes.
- `packages/contracts` -- Canonical `collections.json`, `tokens.json`, and `catalogs.json`.
- `scripts` -- `verify-contracts.mjs` policy/namespace verifier and `seed-admin-user.mjs` baseline seeder.
- `docs` -- `FEATURE_TREE.md`, `PITCH_AND_STACK.md`, and `SETUP.md`.

## Quick Verification
```bash
node scripts/verify-contracts.mjs
node scripts/verify-contracts.mjs --strict
cd apps/mobile && flutter analyze && flutter test
cd apps/download && flutter analyze && flutter test
pnpm --filter poke-iring-admin exec next typegen && pnpm --filter poke-iring-admin exec tsc --noEmit && pnpm --filter poke-iring-admin lint
```
