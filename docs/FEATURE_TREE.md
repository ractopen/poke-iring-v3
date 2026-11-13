# Poke: Iring v3 -- Deterministic Feature & Click Interaction Tree

Every user action maps explicitly to **Normal**, **Invalid/Denied**, **Empty**, and **Offline** states across `v3_*` Firestore collections and `v3/` Storage prefixes. Cat Arcade in v3 hosts Reyal or Pake community verification exclusively.

## 1. App Bootstrap & Remote Gates

| User Action / State | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| App launches | `v3_app_config/global.maintenanceMode == true` | Render blocking `MaintenanceLockoutView` with Retry button; block all tabs. |
| App launches | `appVersion < minAppVersion` (`3.0.0`) | Render blocking `VersionUpdateRequiredView`; auto-detect Android SDK (`12`, `13`, `14`, `15+`) and ABI (`arm64-v8a`) via `MethodChannel('com.ryme.pokeiring/device')` pointing to `ractopen/poke-iring-v3` release `dev-latest`. |
| App launches | Signed out | Render `LoginPage` inside `CalicoAmbientBackdrop` with interactive `CalicoLoginMascot` and full-color `google_logo.png`. |
| App launches | Signed in, `!emailVerified` | Render blocking `EmailVerificationPage` (`Resend`, `Refresh`, `Sign Out`). Main tabs remain inaccessible until verified. |
| App launches | `v3_users/{uid}.status == 'banned'` or `suspendedUntil > now` | Render `AccountSuspendedLockoutView` with reason and `Sign Out` button. |
| App launches | Firestore returns `permission-denied` / `not-found` or `metadata.isFromCache == true` while online | Do NOT trigger the offline banner (`bootstrap_gate` false-offline fix); fall back cleanly to default `GlobalAppConfig` if REST config returns 403/404. |
| App launches | `NetworkInfo.isConnected == false` or network error (`unavailable`, `SocketException`, `TimeoutException`) | Proceed using cached config/auth state and display non-blocking offline banner. |
| App launches | Active verified explorer | Enter 3+3 `MainNavigationShell` (`Home`, `Radar`, `Dex` | `SNAP CAT` FAB | `Ranks`, `Hub`, `Alerts`) and trigger first-visit interactive spotlight tutorial for current tab. |

## 2. Authentication Screen & Mascot

| User Click / Event | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Click "Sign In" | Valid email & password | Play `sfx_quest_win`, trigger mascot happy reaction, authenticate Firebase Auth, enter Main Shell (or Email Verification gate if unverified). |
| Click "Sign In" | Empty or invalid format | Show inline field error, play `sfx_error`, trigger mascot oops shake + sweat drop. |
| Click "Sign In" | Wrong password or offline | Show formatted auth error banner, play `sfx_error`, trigger mascot oops state. |
| Click "Create Account" | Valid email, password >= 6 chars, display name | Create Firebase Auth user, initialize `v3_users/{uid}` (`role: 'player'`, `totalPawPoints: 0`, `spendablePoints: 0`, `status: 'active'`), send verification email, enter Email Verification gate. |
| Click "Continue with Google" | User approves Google dialog | Sign in via Google OAuth (Android native / Web popup), ensure `v3_users/{uid}` exists with `role: 'player'`. |
| Click "Continue with Google" | User cancels dialog | Reset loading state silently with no error banner. |
| Click "Continue with Google" | Web popup blocked | Show clear retry message prompting user to allow popups. |
| Click "Forgot Password" -> "Send Reset Link" | Valid email | Send Firebase reset email, play `sfx_coin`, show confirmation notice. |
| Focus Password / Click Eye Icon | Obscured vs Visible | Play `sfx_click_pop`, toggle password visibility, mascot raises hands to cover eyes. |
| Tap `CalicoLoginMascot` / `CalicoMascotWidget` | Any time | Play `sfx_boop`, trigger squash/stretch bounce and cycle 6 random reactions (`purrBliss`, `winkSparkle`, `blepTongue`, `earWiggle`, `cozySleepy`, `excitedMeow`). |

## 3. Global Audio, Theme, Semantic Version Pill & Tutorial Lockdown

| User Click / Event | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Any button, tab, chip, card, pin, or `CalicoPressable` | SFX enabled | Unlock Web AudioContext if needed, play `sfx_click_pop` (or action-specific SFX) + spring scale animation (`1.0 -> 0.95 -> 1.0`). |
| Any pointer-down on Web | First user gesture | Unlock Web AudioContext (`isWebUnlocked = true`) and start looping upbeat BGM (`bgm_calico_walk.ogg`) if BGM enabled. |
| Click `CalicoMusicToggleButton` (beside `?`) | Any main page | Toggle looping BGM immediately, persist `v3_audio_bgm_enabled` in `SharedPreferences`. |
| Click Theme Chip (`Calico Dark`, `Calico Light`, `Calico Pink`, `Calico White`, `System`) | Settings | Swap theme immediately via `CalicoThemeRebuildScope` without resetting active tab or scroll position. |
| Click `VersionPill` (`AppVersionBadge`) | Profile / Settings | Open Calico breakdown dialog displaying `v3.<features>.<fixes>`, base version (`3.0.0`), existing features, new features, and fixes/refactors. |
| Visit any main page first time | `v3_tutorial_seen_{uid}_{page} == false` and not skipped | Engage full-UI tutorial lockdown (`PopScope(canPop: false)`, `ExcludeFocus`, `AbsorbPointer` on underlying shell, pause `InactivityNotificationService`) and launch spotlight tutorial. |
| Click Tutorial "Next" / "Skip" / "Skip All" | Mid-tutorial | Advance or dismiss cleanly, release lockdown, resume `InactivityNotificationService`, persist `v3_tutorial_seen_{uid}_{page}` or `v3_tutorial_skipped_all_{uid}`. |

## 4. Tab 0 -- Home Feed & Stories

| User Click / State | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Click Territory Pill | Year unlocked | Open `TerritorySetupDialog` (GPS reverse geocode via Nominatim or manual PH City/Barangay picker from `v3_territories`) -> save & set `territoryLockedYear` on `v3_users/{uid}`. |
| Click Territory Pill | Locked for current year | Open `TerritoryLockedDialog` displaying locked city/barangay and reset year. |
| Click Territory Pill | Offline | Allow manual selection from bundled `v3_territories` catalog or show offline geocoding notice. |
| Click "+ Add Story" | Online & media permitted | Pick/snap photo, compress, upload to `v3/stories/{uid}/`, write `v3_stories` doc (`expiresAt = now + 24h`, `boops: 0`, `boopedBy: []`). |
| Click "+ Add Story" | Offline or permission denied | Disable upload / show clear permission or offline notice with `sfx_error`. |
| Click Story Ring Avatar | Active story (`expiresAt > now`) | Open fullscreen Story Viewer; tap left/right to navigate; click `Boop` (`isStoryBoopUpdate` + `sfx_boop`); owner can delete. |
| Story Ring | No active stories | Render empty-state prompt inviting explorer to post the first 24h story. |
| Click Event Banner / Launch Popup | Active `v3_events` doc exists | Open `EventCenterSheet` or `EventPopupModal`; if `modalKind == 'donation_info'` or `'info'`, render structured `infoBullets`, `ctaLabel`, and non-transactional Care Drive notice. |
| Event Carousel | No active events | Show "No active seasonal event right now" empty state. |
| Click Quest "Claim" | Progress >= Target & unclaimed | Atomically grant `rewardPawPoints` to `totalPawPoints` and `spendablePoints` (queued in `ActionQueueService` as `claim_quest` if offline), mark claimed, play `sfx_quest_win` + confetti. |
| Click "Replay Tutorial" (`?`) | Any time | Restart spotlight tutorial for active page immediately. |

## 5. Tab 1 -- Live Radar Map (Open-Meteo Weather & Permanent Pins)

| User Click / Event | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Map initializes | Online (Android / Web) | Load OSM tiles (`CachedTileProvider` with 3km x 3km auto-precache on Android; `NetworkTileProvider` on Web), query `v3_sightings` ordered by `createdAt DESC` with zero `expiresAt` or TTL decay (`AppConfig.keepMapSightingsAlive = true`), and render permanent `CatMarkerAvatar` cutout sticker pins. |
| Pan Radar Map | `>= 0.01 deg` move & `450ms` debounce | Fetch Open-Meteo `WeatherSnapshot` (5-min TTL cache) and update compact top-left Calico weather pill without overlapping top-right `Offline Cache`, `CalicoMusicToggleButton`, `?`, or `CutePawCompassPointer`. |
| Map initializes | Offline | Render cached OSM tiles (Android) and locally cached sightings cleanly; weather pill degrades gracefully. |
| Map initializes | Zero sightings match filter | Display non-blocking empty overlay inviting user to scan a cat or clear filters. |
| Click Filter Chip (`All`, `My Spots`, `Rare Breeds`, `3d Heatmap`) | Any | Filter visible cat cutout pins or toggle 3-day heatmap (`sfx_click_pop`). |
| Click `PeekingCatRecenterButton` | Positioned above `AppBottomNavBar` | Center map on user GPS position (`sfx_click_pop`), or prompt to enable Location Services if disabled. |
| Click Cat Cutout Pin | Any sighting | Play `sfx_boop` + pin bounce, open `SightingInspectionSheet` (full photo, cutout, AI breed, coat pattern, rarity, quirk, capture weather badge, coordinates, Showcase badge, boop count). |
| Click "Boop Cat (+5 Pts)" | `currentUid != ownerId` and not yet in `boopedBy` | Atomic update (`isBoopUpdate` + `isPointsIncrement` locked to exact `+5`, queued via `ActionQueueService` `boop_sighting` if offline/timed-out), playing `sfx_boop` + `sfx_coin`. |
| Click "Boop Cat" | Own sighting or already booped | Button disabled with explicit status label. |
| Click "Directions" | GPS enabled | Open `CatArmCompassPointer` bearing arrow, haversine distance, and walking ETA. |
| Click "Flag Sighting" | Any | Submit `v3_moderation_flags` doc (`reporterId == uid`, `sfx_click_pop`). |
| Click "Offline Map Crop" | Native Android vs Web | On Android: estimate tile count & MB and download OSM tiles with cancel option. On Web: display clear Web notice explaining browser `NetworkTileProvider` mode. |

## 6. Center FAB -- GPS-Enforced AI Cat Scanner

| User Click / Event | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Click Center `IringCenterButton` FAB | `v3_app_config/global.capturePaused == true` | Block shutter and upload; display Calico feature-pause announcement banner with `capturePausedMessage` (`sfx_error`). |
| Click Center `IringCenterButton` FAB | GPS off OR Location/Camera permission denied | Hard-lock shutter (`enabled == false`), show `GpsGuard` card `"Turn On GPS to Tag Your Cat"` with `"Retry GPS"` and `"Open Settings"` (plus browser instructions on Web), play `sfx_error`. |
| Viewfinder active | GPS enabled, awaiting fix | Show `Acquiring GPS...` badge with shutter disabled until a real `Position` fix arrives. |
| Viewfinder active | GPS fix acquired & `!capturePaused` | Show green `GPS Locked +/- Xm` pill and enable shutter / Web gallery upload. |
| Click Shutter / Upload Photo | GPS locked | Play `sfx_shutter_meow`, lock exact `[latitude, longitude]`, snapshot Open-Meteo `WeatherSnapshot` (`weatherCode`, `weatherCondition`, `weatherBadgeTitle`, `weatherTempC`), compress (`<= 1400px` JPEG), send to Gemini 2.5 Flash via `/api/vision` or user Gemini key. |
| AI Vision returns `is_cat == true && confidence >= 0.70` | Live domestic cat | Generate 320x320 transparent RGBA PNG die-cut sticker with `8px` white border, compute Paw Points, open `CatSightingDetailSheet` (nickname, notes, capture weather badge, `Save Copy to Private Vault`, `Share to 24h Story`). |
| Click "Save to Map & Iring-Dex" | Online | Upload JPEG to `v3/sightings/{uid}/` and PNG to `v3/stickers/{uid}/`; write `v3_sightings/{id}` (with capture weather fields, zero `expiresAt`) and `v3_live_sightings/{id}`; increment `v3_users/{uid}` points/snaps; update quests/achievements; play `sfx_quest_win`; offer `"View on Map"` centered on the new permanent cutout pin. |
| Click "Save to Map & Iring-Dex" | Offline | Persist photo, cutout, weather fields, and locked `[latitude, longitude]` in `OfflineUploadQueue` (`v3_offline_upload_queue`) for automatic/one-tap retry when online. |
| AI Vision returns `is_cat == false` or `< 0.70` | Screen, drawing, toy, wild cat, blurry, no cat | Play `sfx_error`, display exact AI `reason`, keep GPS lock active for instant retake. |

## 7. Tab 2 -- Iring-Dex & Personal Journal

| User Click / State | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Switch Sub-Tab (`Species Catalog`, `My Journal`, `My Heatmap`) | Any | Switch view with `sfx_click_pop`, preserving state; responsive cards prevent vertical strip stretching. |
| Click Species Card | Discovered vs Locked | Open `CatDetailSheet` showing breed lore, rarity multiplier, habitat, and user's captures (or silhouette locked hint). |
| Click Journal Card | Own sighting | Edit nickname/notes (queued via `ActionQueueService` `journal_edit` if offline), view capture weather badge, export sticker bytes/file, or delete sighting (`v3_sightings/{id}`, `v3_live_sightings/{id}`, and Storage files). |
| Journal / Heatmap | Zero personal sightings | Show empty state with direct CTA to open the GPS Cat Scanner. |

## 8. Tab 3 & Tab 4 -- Ranks, Hub (Store, One-Tap Club, Vault, Arcade) & Alerts Modal

| User Click / State | Condition | Expected System Behavior |
| :--- | :--- | :--- |
| Click Leaderboard Filter (`Territory`/`Global`, `Season`/`All-Time`) | Any | Query `v3_users` with matching `v3_*` composite index (`sfx_click_pop`). |
| Click Explorer Row | `v3_app_config/global.showcaseEnabled == true` | Open 9-Card `ExplorerShowcaseSheet` (title, border, 3 pinned badges, top 3 rare cats, sightings/boops/points). If `showcaseEnabled == false`, show disabled notice. |
| Arcade -> "Reyal or Pake" -> Click `Reyal` or `Pake` | Community sighting queued | Atomically record `isAuditUpdate` on `v3_sightings/{id}` (queued via `ActionQueueService` `arcade_audit` if offline), award `+5` Paw Points (`sfx_boop` + `sfx_coin`), advance card. |
| Arcade -> "Reyal or Pake" | Queue empty or offline | Render sleeping cat Lottie (`cat_sleep_empty.json`) with clear status notice. |
| Pedometer -> Click "Claim Step Milestone" | Android `pedometer` active & milestone met | Claim `1,000` / `3,000` / `5,000` daily step Paw Points (`sfx_quest_win`). On Web, show graceful unsupported notice. |
| Reward Store -> Click "Unlock Item" | `spendablePoints >= price` | Deduct `spendablePoints` only (never modifies `totalPawPoints`), unlock & equip border/title/sticker frame (`sfx_quest_win`). Show insufficient points state otherwise. |
| Feline Club -> Click "Activate Feline Club" | Signed-in explorer | One-tap immediate activation: writes `felineClubActive: true`, `felineClubSandboxRef: 'ONETAP_CLUB_<epoch>'`, `updatedAt: serverTimestamp` to `v3_users/{uid}`, plays `sfx_quest_win`, updates UI immediately (+15% scan multiplier, HD Vault badge, Showcase badge). |
| Private RAW Vault -> Enter 4-digit PIN | Matches SHA-256 hash (`v3_vault_pin_hash_{uid}`) | Unlock owner-only RAW photos from local cache and `v3/vault/{uid}/` + `v3_users/{uid}/vault_photos/`. Invalid PIN plays `sfx_error`. |
| Settings -> Click "Check App Updates" | Online | Query `https://api.github.com/repos/ractopen/poke-iring-v3/releases/tags/dev-latest`, detect Android SDK + `arm64-v8a`, download APK into `cacheDir/apks`, check `REQUEST_INSTALL_PACKAGES`, launch `FileProvider` installer, or open `ReleaseQrDialog` for direct APK / Vercel download portal QR share. |
| Bottom Nav -> Click "Alerts" | Any time (not locked by tutorial) | Call `beginModalOverlay()`, open `NotificationsModalSheet` backed by `NotificationCenterService` and `v3_users/{uid}/notifications`, allow mark-read/clear/test reminder, call `endModalOverlay()` on close. |
| User idle for 120 seconds | `notificationsEnabled == true` & permitted & no active tutorial | Fire autonomous 2-minute inactivity reminder via Web Service Worker (`apps/mobile/web/firebase-messaging-sw.js`) or Android `AlarmManager` (`InactivityNotificationReceiver.kt`) and record in `v3_users/{uid}/notifications`. |
