# Poke: Iring v3 -- Pitch and Tech Stack

## Concise Line-by-Line Pitch
- **Title**: Poke: Iring ("Gotta Spot 'Em All") -- Cebuano for *cat* (*iring*).
- **Problem**: Everyday neighborhood walks feel routine, while street cats go undocumented and unmapped across local barangays.
- **Solution**: A gamified real-world feline discovery app where explorers photograph live cats with GPS lock, verify breeds using AI vision, and collect die-cut cat stickers on a live community map.
- **V3 Cohesion**: Preserves 100% of v1's warm Calico Dark/Light/Pink/White visual language and `ResponsiveWebShell` UX while cleanly integrating v2's weather pills, capture weather badges, interactive mascot reactions, global SFX/BGM audio, Alerts and 2-minute Spark inactivity reminders, tutorial lockdown, online-first action queue, one-tap Feline Club, ARM64 self-updater, and Admin remote controls -- with Cat Arcade hosting Reyal or Pake community verification.
- **Data Isolation**: Shares the existing `poke-iring` Firebase Spark project safely by isolating all v3 collections under `v3_*` and all Storage files under `v3/`.

## Tech Stack Breakdown

### 1. Mobile & Web Client (`apps/mobile`)
- **Framework**: Flutter (Dart), Material 3 (`useMaterial3: true`), `ResponsiveWebShell` (`380..440px` phone frame on desktop Web; full-bleed on mobile).
- **Theme System**: `CalicoThemeController` (`calicoDark`, `calicoLight`, `calicoPink`, `calicoWhite`, `system`) with `CalicoThemeRebuildScope` in-place repainting.
- **Maps & GPS**: `flutter_map` + OpenStreetMap (`CachedTileProvider` + 3km x 3km Android offline precache; `NetworkTileProvider` on Web), `latlong2`, `geolocator` (`GpsGuard` mandatory lock), `CatArmCompassPointer` bearing/ETA.
- **AI Vision & Stickers**: Gemini 2.5 Flash via `/api/vision` proxy (or optional user API key), `image` pure-Dart compression and `320x320` transparent RGBA PNG die-cut sticker generator.
- **Audio & Animations**: `audioplayers` (`bgm_calico_walk.ogg`, 6 `sfx_*.wav`, Web gesture unlock, `CalicoMusicToggleButton`), `lottie`, `flutter_svg`, squishy `CalicoLoginMascot` / `CalicoMascotWidget` (6 reactions).
- **Weather & Geocoding**: Open-Meteo real-time panning weather snapshots (`WeatherService`) + capture weather badges; Nominatim reverse geocoding + Philippine territory catalog (`v3_territories`).
- **Offline & Notifications**: `ActionQueueService` + `OfflineUploadQueue` (`SharedPreferences`), Spark-tier `InactivityNotificationService` (Web Service Worker + Android `AlarmManager` 2-minute receiver) + `NotificationsModalSheet`.
- **Distribution & Self-Update**: `Arm64ReleaseUpdater` + `ReleaseQrDialog` (`qr_flutter`, `package_info_plus`, Android `FileProvider` + `REQUEST_INSTALL_PACKAGES`) targeting `ractopen/poke-iring-v3` `dev-latest` releases.

### 2. Admin Operations Console (`apps/admin`)
- **Framework**: Next.js 16 (App Router), React, TypeScript, Tailwind CSS.
- **UI System**: V1 `AdminShell` (`bg-neutral-950`, `#FF8C1A` calico amber accents, zero tutorial text) and Radix/shadcn UI primitives.
- **Backend & Auth**: Firebase Admin SDK API routes (`/api/admin/actions`, `/api/admin/seed`, `/api/admin/upload`, `/api/admin/auth/session`, `/api/vision`) with `ADMIN_SESSION_COOKIE = "poke_iring_v3_admin_session"` and scoped `ractenopen@gmail.com` admin-only allowlist (keeping that account as a standard `role: "player"` explorer in `apps/mobile`).
- **Remote Controls**: Maintenance mode, minimum version (`3.0.0`), global 2x points, broadcast banner, `showcaseEnabled` toggle, `notificationsEnabled` toggle, `capturePaused` + `capturePausedMessage` pause control, and `event` / `info` / `donation_info` modal editor.

### 3. APK Download Portal (`apps/download`)
- **Framework**: Standalone Flutter Web portal deployed to Vercel (`apps/download/vercel.json`) with animated Nyan-style calico sky and direct ARM64 split-SDK APK download links from `ractopen/poke-iring-v3` `dev-latest`.

### 4. Backend, Contracts & CI/CD
- **Firebase Spark**: Firebase Auth, Cloud Firestore (`v3_*`), Cloud Storage (`v3/`), FCM.
- **Contracts (`packages/contracts`)**: `collections.json`, `tokens.json`, `catalogs.json` verified by `scripts/verify-contracts.mjs`.
- **CI/CD (`.github/workflows`)**: `mobile-ci.yml`, `mobile-android-apk.yml` (ARM64 split-SDK APKs: `android12`, `android13`, `android14`, `android15up`), `mobile-pages.yml`, `admin-ci.yml`, `download-web-ci.yml`.
