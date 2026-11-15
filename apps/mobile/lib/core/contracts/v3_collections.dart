class AndroidApkTarget {
  final String id;
  final String label;
  final String apiBadge;
  final String subtitle;
  final String downloadUrl;

  const AndroidApkTarget({
    required this.id,
    required this.label,
    required this.apiBadge,
    required this.subtitle,
    required this.downloadUrl,
  });
}

class AppVersion {
  AppVersion._();

  static const String current = '3.0.0';
  static const String stage = 'Production';
  static const String buildDate = '2026.11.28';

  static const String androidTargetLabel = String.fromEnvironment(
    'ANDROID_TARGET_LABEL',
    defaultValue: 'arm64-v8a',
  );
  static const String buildCommitSha = String.fromEnvironment(
    'BUILD_COMMIT_SHA',
    defaultValue: '',
  );

  static const String repoSlug = 'ractopen/poke-iring-v3';
  static const String _devReleaseBaseUrl =
      'https://github.com/$repoSlug/releases/download/dev-latest';

  static const String devApkDownloadUrl =
      '$_devReleaseBaseUrl/pokeiring-dev.apk';
  static const String android12ApkDownloadUrl =
      '$_devReleaseBaseUrl/pokeiring-android12-arm64-v8a.apk';
  static const String android13ApkDownloadUrl =
      '$_devReleaseBaseUrl/pokeiring-android13-arm64-v8a.apk';
  static const String android14ApkDownloadUrl =
      '$_devReleaseBaseUrl/pokeiring-android14-arm64-v8a.apk';
  static const String android15UpApkDownloadUrl =
      '$_devReleaseBaseUrl/pokeiring-android15up-arm64-v8a.apk';
  static const String devReleasePageUrl =
      'https://github.com/$repoSlug/releases/tag/dev-latest';

  static const List<AndroidApkTarget> apkTargets = [
    AndroidApkTarget(
      id: 'android12',
      label: 'Android 12',
      apiBadge: 'API 31-32',
      subtitle: 'Android 12 (arm64-v8a)',
      downloadUrl: android12ApkDownloadUrl,
    ),
    AndroidApkTarget(
      id: 'android13',
      label: 'Android 13',
      apiBadge: 'API 33',
      subtitle: 'Android 13 (arm64-v8a)',
      downloadUrl: android13ApkDownloadUrl,
    ),
    AndroidApkTarget(
      id: 'android14',
      label: 'Android 14',
      apiBadge: 'API 34',
      subtitle: 'Android 14 (arm64-v8a)',
      downloadUrl: android14ApkDownloadUrl,
    ),
    AndroidApkTarget(
      id: 'android15up',
      label: 'Android 15+',
      apiBadge: 'API 35+',
      subtitle: 'Android 15 & 16+ (arm64-v8a)',
      downloadUrl: android15UpApkDownloadUrl,
    ),
  ];

  static AndroidApkTarget targetById(String id) =>
      apkTargets.firstWhere((t) => t.id == id, orElse: () => apkTargets.first);

  static AndroidApkTarget get defaultApkTarget => targetById('android14');

  static const int existingFeatureCount = 33;
  static const int newFeatureCount = 11;
  static const int fixAndRefactorCount = 10;
  static const int totalMinorFeatureCount =
      existingFeatureCount + newFeatureCount;
  static const String displaySemVer =
      'v3.$totalMinorFeatureCount.$fixAndRefactorCount';

  static String get semanticVersion => current;
  static String get releaseTag => displaySemVer;
  static String get badgeDisplay => '$displaySemVer ($stage)';
  static String get buildSubtitle =>
      'Build $buildDate - Cohesive Calico v3 Release';

  static const List<String> existingFeatures = <String>[
    'Remote Maintenance Gate (v3_app_config)',
    'Minimum Version Gate & ARM64 Split-ABI GitHub Release Updater',
    'Email/Password Sign-In, Sign-Up & Password Reset',
    'Google OAuth Sign-In (Android native + Web popup)',
    'Email Verification Blocking Gate',
    'Account Moderation Lockout Gate (Banned / Timed Suspension)',
    'Calico Coat Theme System (Calico Dark, Light, Pink, White, System)',
    'Responsive Web Phone Frame Shell (380-440px)',
    'Interactive 5-Page Spotlight Tutorial System',
    'Annual Philippine Territory Lock & Nominatim Reverse Geocoding',
    '24-Hour Cat Stories Ring & Fullscreen Story Viewer',
    'Seasonal Events Carousel & Event Center Sheet',
    'Daily & Weekly Paw Quests System (15 quests, atomic claim + confetti)',
    'Offline Mode Detection & Offline Sighting Upload Queue',
    'Live OpenStreetMap Radar Map & Permanent Cutout Pins',
    'Android 3km x 3km Offline Map Tile Precaching',
    'Sighting Inspection Sheet & Locked +5 Community Boop',
    'Cat-Arm Compass Bearing & Walking ETA Directions',
    'Community Sighting Moderation Flagging (v3_moderation_flags)',
    'GPS-Enforced AI Cat Scanner & GpsGuard',
    'Gemini 2.5 Flash Cat Verification & Die-Cut Sticker Generator',
    'CalicoLoginMascot Eye-Tracking & Password Cover Animation',
    'Iring-Dex 16-Breed Species Catalog',
    'Personal Cat Sighting Journal & Sticker Exporter',
    'Personal Cat Heatmap',
    'Explorer Leaderboards & 9-Card Explorer Showcase',
    'Reyal or Pake Community Verification Arcade',
    'Android Pedometer Walk Milestone Rewards',
    'Reward Store & Spendable vs Lifetime Points Split',
    'Feline Club Membership (+15% Bonus & HD Vault)',
    'PIN-Gated Private RAW Vault',
    'Explorer Settings Workspace',
    'Next.js Admin Control Tower & Vision Proxy (apps/admin)',
  ];

  static const List<String> newFeatures = <String>[
    'Global Click SFX & Upbeat Looping BGM + Web Autoplay Unlock + CalicoMusicToggleButton',
    'Squishy Interactive Mascot Reactions (6 distinct random reactions + squash/stretch)',
    'Live Open-Meteo Map Weather Tooltip (pan-reactive pill with 5-minute TTL cache)',
    'Capture-Time Cat Weather Recording & Calico Weather Badges',
    'Bottom Navigation Bar Alerts Notifications Modal (NotificationsModalSheet)',
    'Free-Tier 2-Minute Inactivity Notification Scheduler (Web SW + Android AlarmManager)',
    'Online-First Gameplay Action Queue & Auto-Reconcile (ActionQueueService)',
    'One-Tap Immediate Feline Club Approval in Reward Store',
    'Remote Feature-Pause (capturePaused), Showcase & Notification Toggles',
    'Event & Non-Transactional Care Drive Donation-Info Modals',
    'Semantic Version Pill & Interactive Changelog Breakdown Dialog (VersionPill)',
  ];

  static const List<String> fixesAndRefactors = <String>[
    'Fix false-offline banner caused by Firestore isFromCache metadata and 403/404 config fallbacks',
    'Fix mobile Web viewport rendering in top-left corner at 414x846 DPR 3.5',
    'Fix Radar Map narrow top-strip collapse (IndexedStack expand + SizedBox.expand)',
    'Fix Radar Map control overlap & relocate Recenter above bottom navigation bar',
    'Fix symmetric 3+3 bottom navigation geometry at 380px width with Alerts badge',
    'Preserve permanent map cutout sticker pins (zero TTL decay or silhouette hiding)',
    'Enforce full-UI tutorial input/focus/back lockdown & pause inactivity reminders during tutorials',
    'Isolate all v3 Firestore collections (v3_*) and Storage paths (v3/)',
    'Keep admin allowlist account strictly as a standard explorer in mobile app',
    'Unify v1 Calico SpotCard/Pressable aesthetic across all integrated v3 features',
  ];

  static bool isBelowMinimum(String currentVersion, String minVersion) {
    final currentParts = _parseParts(currentVersion);
    final minParts = _parseParts(minVersion);
    final length = currentParts.length > minParts.length
        ? currentParts.length
        : minParts.length;
    for (var i = 0; i < length; i++) {
      final a = i < currentParts.length ? currentParts[i] : 0;
      final b = i < minParts.length ? minParts[i] : 0;
      if (a < b) return true;
      if (a > b) return false;
    }
    return false;
  }

  static List<int> _parseParts(String version) {
    final clean = version.split('+').first.split('-').first.trim();
    if (clean.isEmpty) return const [0, 0, 0];
    return clean
        .split('.')
        .map((segment) => int.tryParse(segment.trim()) ?? 0)
        .toList(growable: false);
  }
}

class V3Collections {
  V3Collections._();

  static const String namespace = 'v3';

  static const String appConfig = 'v3_app_config';
  static const String users = 'v3_users';
  static const String sightings = 'v3_sightings';
  static const String liveSightings = 'v3_live_sightings';
  static const String stories = 'v3_stories';
  static const String dexSpecies = 'v3_dex_species';
  static const String territories = 'v3_territories';
  static const String events = 'v3_events';
  static const String questPool = 'v3_quest_pool';
  static const String achievementTracks = 'v3_achievement_tracks';
  static const String seasons = 'v3_seasons';
  static const String moderationFlags = 'v3_moderation_flags';
  static const String moderationLogs = 'v3_moderation_logs';

  static const List<String> allTopLevel = [
    appConfig,
    users,
    sightings,
    liveSightings,
    stories,
    dexSpecies,
    territories,
    events,
    questPool,
    achievementTracks,
    seasons,
    moderationFlags,
    moderationLogs,
  ];
}

class V3Subcollections {
  V3Subcollections._();

  static const String vaultPhotos = 'vault_photos';
  static const String eventWallets = 'event_wallets';
  static const String notifications = 'notifications';

  static const List<String> userSubcollections = [
    vaultPhotos,
    eventWallets,
    notifications,
  ];
}

class V3StoragePrefixes {
  V3StoragePrefixes._();

  static const String root = 'v3';
  static const String sightings = 'v3/sightings';
  static const String stickers = 'v3/stickers';
  static const String stories = 'v3/stories';
  static const String vault = 'v3/vault';
  static const String users = 'v3/users';
  static const String events = 'v3/events';

  static const List<String> allBuckets = [
    sightings,
    stickers,
    stories,
    vault,
    users,
    events,
  ];

  static String sightingPhotoPath(String uid, String fileName) =>
      '$sightings/$uid/$fileName';

  static String stickerPath(String uid, String fileName) =>
      '$stickers/$uid/$fileName';

  static String storyPath(String uid, String fileName) =>
      '$stories/$uid/$fileName';

  static String vaultPath(String uid, String fileName) =>
      '$vault/$uid/$fileName';

  static String userAvatarPath(String uid, String fileName) =>
      '$users/$uid/$fileName';
}

class V3PrefsKeys {
  V3PrefsKeys._();

  static const String prefix = 'v3_';

  static String key(String suffix) =>
      suffix.startsWith(prefix) ? suffix : '$prefix$suffix';

  static const String calicoCoatMode = 'v3_calico_coat_mode';
  static const String audioBgmEnabled = 'v3_audio_bgm_enabled';
  static const String audioSfxEnabled = 'v3_audio_sfx_enabled';
  static const String audioHapticsEnabled = 'v3_audio_haptics_enabled';
  static const String audioBgmVolume = 'v3_audio_bgm_volume';
  static const String audioSfxVolume = 'v3_audio_sfx_volume';
  static const String offlineUploadQueue = 'v3_offline_upload_queue';
  static const String actionQueue = 'v3_action_queue';
  static const String lastActiveAt = 'v3_last_active_at';
  static const String inactivityScheduledAt = 'v3_inactivity_scheduled_at';
  static const String geminiApiKey = 'v3_gemini_api_key';

  static String notificationsCache(String uid) => 'v3_notifications_cache_$uid';

  static String tutorialSeen(String uid, String page) =>
      'v3_tutorial_seen_${uid}_$page';

  static String tutorialSkippedAll(String uid) =>
      'v3_tutorial_skipped_all_$uid';

  static String tutorialRepeat(String uid) => 'v3_tutorial_repeat_$uid';

  static String vaultPinHash(String uid) => 'v3_vault_pin_hash_$uid';
}
