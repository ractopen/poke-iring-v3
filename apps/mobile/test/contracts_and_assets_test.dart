import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:pokeiring/core/contracts/v3_catalogs.dart';
import 'package:pokeiring/core/contracts/v3_collections.dart';

const String _prohibitedMiniGameToken =
    'flapp'
    'y';
const String _prohibitedV2RepoSlug =
    'poke-iring-'
    'v2';

Directory _resolveMobileRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 6; i++) {
    final manifest = File('${dir.path}/assets/manifest.json');
    if (manifest.existsSync()) {
      return dir;
    }
    final nested = Directory('${dir.path}/apps/mobile');
    if (File('${nested.path}/assets/manifest.json').existsSync()) {
      return nested;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError('Unable to locate apps/mobile from ${Directory.current}');
}

Directory _resolveMonorepoRoot(Directory mobileRoot) {
  return mobileRoot.parent.parent;
}

int _readUint32Be(Uint8List bytes, int offset) {
  return (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}

void main() {
  late Directory mobileRoot;
  late Directory monorepoRoot;

  setUpAll(() {
    mobileRoot = _resolveMobileRoot();
    monorepoRoot = _resolveMonorepoRoot(mobileRoot);
  });

  group('V3Contracts isolation & parity', () {
    test(
      'V3Collections & V3StoragePrefixes enforce strict v3_ / v3/ isolation',
      () async {
        expect(V3Collections.namespace, 'v3');
        expect(V3Collections.allTopLevel.length, 13);
        expect(
          V3Collections.allTopLevel.toSet().length,
          V3Collections.allTopLevel.length,
        );

        for (final collection in V3Collections.allTopLevel) {
          expect(
            collection.startsWith('v3_'),
            isTrue,
            reason: 'Collection $collection must start with v3_',
          );
          expect(collection.startsWith('v2_'), isFalse);
        }

        const forbiddenLegacyNames = <String>[
          'app_config',
          'users',
          'sightings',
          'live_sightings',
          'stories',
          'dex_species',
          'territories',
          'events',
          'quest_pool',
          'achievement_tracks',
          'seasons',
          'moderation_flags',
          'moderation_logs',
          'v2_app_config',
          'v2_users',
          'v2_sightings',
        ];
        for (final legacy in forbiddenLegacyNames) {
          expect(V3Collections.allTopLevel, isNot(contains(legacy)));
        }

        expect(V3Subcollections.userSubcollections, <String>[
          'vault_photos',
          'event_wallets',
          'notifications',
        ]);
        expect(V3Subcollections.notifications, 'notifications');

        expect(V3StoragePrefixes.root, 'v3');
        expect(V3StoragePrefixes.allBuckets.length, 6);
        for (final bucket in V3StoragePrefixes.allBuckets) {
          expect(bucket.startsWith('v3/'), isTrue);
          expect(bucket.startsWith('v2/'), isFalse);
        }

        expect(
          V3StoragePrefixes.sightingPhotoPath('u1', 'cat.jpg'),
          'v3/sightings/u1/cat.jpg',
        );
        expect(
          V3StoragePrefixes.stickerPath('u1', 'cat.png'),
          'v3/stickers/u1/cat.png',
        );
        expect(
          V3StoragePrefixes.storyPath('u1', 'story.jpg'),
          'v3/stories/u1/story.jpg',
        );
        expect(
          V3StoragePrefixes.vaultPath('u1', 'raw.jpg'),
          'v3/vault/u1/raw.jpg',
        );
        expect(
          V3StoragePrefixes.userAvatarPath('u1', 'avatar.png'),
          'v3/users/u1/avatar.png',
        );

        final collectionsFile = File(
          '${monorepoRoot.path}/packages/contracts/collections.json',
        );
        expect(collectionsFile.existsSync(), isTrue);
        final jsonMap = jsonDecode(
          await collectionsFile.readAsString(),
        ) as Map<String, dynamic>;
        expect(jsonMap['namespace'], V3Collections.namespace);
        expect(jsonMap['storageRoot'], V3StoragePrefixes.root);
        expect(
          List<String>.from(jsonMap['collections'] as List<dynamic>),
          V3Collections.allTopLevel,
        );
        expect(
          List<String>.from(jsonMap['storageBuckets'] as List<dynamic>),
          V3StoragePrefixes.allBuckets,
        );
      },
    );

    test('V3PrefsKeys isolate local persistence with v3_ prefix', () {
      const staticKeys = <String>[
        V3PrefsKeys.calicoCoatMode,
        V3PrefsKeys.audioBgmEnabled,
        V3PrefsKeys.audioSfxEnabled,
        V3PrefsKeys.audioHapticsEnabled,
        V3PrefsKeys.audioBgmVolume,
        V3PrefsKeys.audioSfxVolume,
        V3PrefsKeys.offlineUploadQueue,
        V3PrefsKeys.actionQueue,
        V3PrefsKeys.lastActiveAt,
        V3PrefsKeys.inactivityScheduledAt,
        V3PrefsKeys.geminiApiKey,
      ];
      for (final key in staticKeys) {
        expect(key.startsWith('v3_'), isTrue);
        expect(key.startsWith('v2_'), isFalse);
      }
      expect(V3PrefsKeys.key('custom'), 'v3_custom');
      expect(V3PrefsKeys.key('v3_custom'), 'v3_custom');
      expect(
        V3PrefsKeys.notificationsCache('uid1'),
        'v3_notifications_cache_uid1',
      );
      expect(
        V3PrefsKeys.tutorialSeen('uid1', 'home'),
        'v3_tutorial_seen_uid1_home',
      );
      expect(
        V3PrefsKeys.tutorialSkippedAll('uid1'),
        'v3_tutorial_skipped_all_uid1',
      );
      expect(V3PrefsKeys.tutorialRepeat('uid1'), 'v3_tutorial_repeat_uid1');
      expect(V3PrefsKeys.vaultPinHash('uid1'), 'v3_vault_pin_hash_uid1');
    });

    test('AppVersion matches 3.0.0, targets ractopen/poke-iring-v3, and excludes legacy mini-game', () {
      expect(AppVersion.current, '3.0.0');
      expect(AppVersion.repoSlug, 'ractopen/poke-iring-v3');
      expect(
        AppVersion.devApkDownloadUrl,
        'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-dev.apk',
      );
      expect(
        AppVersion.devReleasePageUrl,
        'https://github.com/ractopen/poke-iring-v3/releases/tag/dev-latest',
      );
      expect(AppVersion.apkTargets.length, 4);
      for (final target in AppVersion.apkTargets) {
        expect(target.downloadUrl, contains('ractopen/poke-iring-v3'));
        expect(target.downloadUrl, contains('arm64-v8a'));
      }

      expect(AppVersion.existingFeatureCount, 33);
      expect(AppVersion.newFeatureCount, 11);
      expect(AppVersion.fixAndRefactorCount, 10);
      expect(
        AppVersion.totalMinorFeatureCount,
        AppVersion.existingFeatureCount + AppVersion.newFeatureCount,
      );
      expect(AppVersion.displaySemVer, 'v3.44.10');
      expect(
        AppVersion.existingFeatures.length,
        AppVersion.existingFeatureCount,
      );
      expect(AppVersion.newFeatures.length, AppVersion.newFeatureCount);
      expect(
        AppVersion.fixesAndRefactors.length,
        AppVersion.fixAndRefactorCount,
      );

      final allChangelogText = <String>[
        ...AppVersion.existingFeatures,
        ...AppVersion.newFeatures,
        ...AppVersion.fixesAndRefactors,
      ].join('\n').toLowerCase();
      expect(allChangelogText.contains(_prohibitedMiniGameToken), isFalse);

      expect(AppVersion.isBelowMinimum('2.9.9', '3.0.0'), isTrue);
      expect(AppVersion.isBelowMinimum('2.0.0+5', '3.0.0'), isTrue);
      expect(AppVersion.isBelowMinimum('', '3.0.0'), isTrue);
      expect(AppVersion.isBelowMinimum('3.0.0', '3.0.0'), isFalse);
      expect(AppVersion.isBelowMinimum('3.0.0+1', '3.0.0'), isFalse);
      expect(AppVersion.isBelowMinimum('3.0.1', '3.0.0'), isFalse);
      expect(AppVersion.isBelowMinimum('3.1.0', '3.0.0'), isFalse);
    });

    test(
      'V3Catalogs counts and parity match contracts/catalogs.json',
      () async {
        expect(V3Catalogs.dexSpecies.length, 16);
        expect(V3Catalogs.territories.length, 14);
        expect(V3Catalogs.questPool.length, 15);
        expect(V3Catalogs.achievementTracks.length, 6);
        expect(V3Catalogs.rewardStoreItems.length, 8);

        final speciesIds = V3Catalogs.dexSpecies.map((e) => e.id).toSet();
        expect(speciesIds.length, 16);
        final dexNumbers = V3Catalogs.dexSpecies
            .map((e) => e.dexNumber)
            .toSet();
        expect(dexNumbers, <int>{for (var i = 1; i <= 16; i++) i});
        const validRarities = <String>{
          'common',
          'uncommon',
          'rare',
          'veryRare',
          'mythic',
        };
        for (final species in V3Catalogs.dexSpecies) {
          expect(validRarities, contains(species.rarity));
          expect(species.rarityMultiplier, greaterThan(1.0));
        }

        final territoryIds = V3Catalogs.territories.map((e) => e.docId).toSet();
        expect(territoryIds.length, 14);
        for (final t in V3Catalogs.territories) {
          expect(t.barangays, isNotEmpty);
        }

        final questIds = V3Catalogs.questPool.map((e) => e.id).toSet();
        expect(questIds.length, 15);
        for (final q in V3Catalogs.questPool) {
          expect(q.targetValue, greaterThan(0));
          expect(q.rewardPawPoints, greaterThan(0));
        }

        for (final track in V3Catalogs.achievementTracks) {
          expect(track.milestones.length, 4);
          expect(track.milestones.map((m) => m.tier).toList(), <String>[
            'bronze',
            'silver',
            'gold',
            'platinum',
          ]);
        }

        final storeIds = V3Catalogs.rewardStoreItems.map((e) => e.id).toSet();
        expect(storeIds.length, 8);
        for (final item in V3Catalogs.rewardStoreItems) {
          expect(item.price, greaterThan(0));
        }

        expect(V3Catalogs.defaultAppConfig.maintenanceMode, isFalse);
        expect(V3Catalogs.defaultAppConfig.minAppVersion, '3.0.0');
        expect(V3Catalogs.defaultAppConfig.showcaseEnabled, isTrue);
        expect(V3Catalogs.defaultAppConfig.notificationsEnabled, isTrue);
        expect(V3Catalogs.defaultAppConfig.capturePaused, isFalse);
        expect(AppConfigSnapshot.fromMap(null).minAppVersion, '3.0.0');

        final catalogsFile = File(
          '${monorepoRoot.path}/packages/contracts/catalogs.json',
        );
        expect(catalogsFile.existsSync(), isTrue);
        final catalogsJson = jsonDecode(
          await catalogsFile.readAsString(),
        ) as Map<String, dynamic>;
        expect((catalogsJson['dexSpecies'] as List<dynamic>).length, 16);
        expect((catalogsJson['territories'] as List<dynamic>).length, 14);
        expect((catalogsJson['questPool'] as List<dynamic>).length, 15);
        expect((catalogsJson['achievementTracks'] as List<dynamic>).length, 6);
        expect((catalogsJson['rewardStoreItems'] as List<dynamic>).length, 8);

        final defaultCfg =
            catalogsJson['defaultAppConfig'] as Map<String, dynamic>;
        expect(defaultCfg['minAppVersion'], '3.0.0');
        expect(defaultCfg['showcaseEnabled'], isTrue);
        expect(defaultCfg['notificationsEnabled'], isTrue);
        expect(defaultCfg['capturePaused'], isFalse);
      },
    );

    test(
      'Admin TS v3_collections.ts aligns with packages/contracts/*',
      () async {
        final collectionsFile = File(
          '${monorepoRoot.path}/packages/contracts/collections.json',
        );
        final catalogsFile = File(
          '${monorepoRoot.path}/packages/contracts/catalogs.json',
        );
        final adminContractsFile = File(
          '${monorepoRoot.path}/apps/admin/src/lib/contracts/v3_collections.ts',
        );

        expect(adminContractsFile.existsSync(), isTrue);
        final adminSource = await adminContractsFile.readAsString();
        final collectionsJson = jsonDecode(
          await collectionsFile.readAsString(),
        ) as Map<String, dynamic>;
        final catalogsJson = jsonDecode(
          await catalogsFile.readAsString(),
        ) as Map<String, dynamic>;

        for (final col in List<String>.from(
          collectionsJson['collections'] as List<dynamic>,
        )) {
          expect(
            adminSource.contains('"$col"'),
            isTrue,
            reason: 'Admin V3_COLLECTIONS missing $col',
          );
        }

        for (final prefix in List<String>.from(
          collectionsJson['storageBuckets'] as List<dynamic>,
        )) {
          expect(
            adminSource.contains('"$prefix"'),
            isTrue,
            reason: 'Admin V3_STORAGE_PREFIXES missing $prefix',
          );
        }

        for (final species in List<Map<String, dynamic>>.from(
          catalogsJson['dexSpecies'] as List<dynamic>,
        )) {
          expect(
            adminSource.contains('"${species['id']}"'),
            isTrue,
            reason: 'Admin DEFAULT_CATALOGS missing species ${species['id']}',
          );
        }

        final territories = List<Map<String, dynamic>>.from(
          catalogsJson['territories'] as List<dynamic>,
        );
        expect(territories.length, 14);
        for (final territory in territories) {
          final docId = territory['docId'] as String;
          expect(docId.contains('-'), isTrue);
          expect(
            adminSource.contains('docId: "$docId"'),
            isTrue,
            reason: 'Admin DEFAULT_CATALOGS missing territory $docId',
          );
        }

        final quests = List<Map<String, dynamic>>.from(
          catalogsJson['questPool'] as List<dynamic>,
        );
        expect(quests.length, 15);
        for (final quest in quests) {
          final id = quest['id'] as String;
          expect(
            adminSource.contains('id: "$id"'),
            isTrue,
            reason: 'Admin DEFAULT_CATALOGS missing quest $id',
          );
        }

        expect(adminSource.contains('minAppVersion: "3.0.0"'), isTrue);
        expect(
          adminSource.toLowerCase().contains(_prohibitedMiniGameToken),
          isFalse,
        );
      },
    );
  });

  group(
    'Bundled assets, manifest.json & zero-mini-game / zero-v2-leak checks',
    () {
      test('every file in assets/manifest.json exists with valid header and zero legacy mini-game assets', () async {
        final manifestFile = File('${mobileRoot.path}/assets/manifest.json');
        expect(manifestFile.existsSync(), isTrue);

        final rawManifest = await manifestFile.readAsString();
        expect(
          rawManifest.toLowerCase().contains(_prohibitedMiniGameToken),
          isFalse,
        );
        expect(rawManifest.toLowerCase().contains('sfx_flap'), isFalse);

        final manifest = jsonDecode(rawManifest) as Map<String, dynamic>;
        expect(manifest['license'], 'CC0-1.0');
        expect(manifest['version'], '3.0.0');
        expect(manifest.containsKey('sprites'), isFalse);

        final icons = List<Map<String, dynamic>>.from(
          manifest['icons'] as List<dynamic>,
        );
        expect(icons.length, 10);
        for (final icon in icons) {
          final file = File('${mobileRoot.path}/assets/${icon['path']}');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing icon ${icon['path']}',
          );
          final content = await file.readAsString();
          expect(icon['format'], 'svg');
          expect(content.contains('<svg'), isTrue);
          expect(content.contains('</svg>'), isTrue);
        }

        final animations = List<Map<String, dynamic>>.from(
          manifest['animations'] as List<dynamic>,
        );
        expect(animations.length, 4);
        for (final anim in animations) {
          final file = File('${mobileRoot.path}/assets/${anim['path']}');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing animation ${anim['path']}',
          );
          expect(anim['format'], 'lottie-v5');
          final lottie =
              jsonDecode(await file.readAsString()) as Map<String, dynamic>;
          for (final key in const <String>[
            'v',
            'fr',
            'ip',
            'op',
            'w',
            'h',
            'layers',
          ]) {
            expect(
              lottie.containsKey(key),
              isTrue,
              reason: 'Lottie ${anim['path']} missing key $key',
            );
          }
          expect(lottie['layers'], isA<List<dynamic>>());
          expect((lottie['layers'] as List<dynamic>), isNotEmpty);
        }

        final mascotFallback =
            manifest['mascotFallback'] as Map<String, dynamic>;
        expect(
          File('${mobileRoot.path}/assets/${mascotFallback['fallbackVector']}')
              .existsSync(),
          isTrue,
        );
        expect(
          File('${mobileRoot.path}/assets/${mascotFallback['fallbackLottie']}')
              .existsSync(),
          isTrue,
        );

        final pngAssets = List<Map<String, dynamic>>.from(
          manifest['images'] as List<dynamic>,
        );
        expect(pngAssets.length, 8);
        for (final asset in pngAssets) {
          final file = File('${mobileRoot.path}/assets/${asset['path']}');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing PNG ${asset['path']}',
          );
          final bytes = await file.readAsBytes();
          expect(bytes.length, greaterThan(24));
          expect(bytes.sublist(0, 8), <int>[
            0x89,
            0x50,
            0x4E,
            0x47,
            0x0D,
            0x0A,
            0x1A,
            0x0A,
          ]);
          expect(ascii.decode(bytes.sublist(12, 16)), 'IHDR');
          final width = _readUint32Be(bytes, 16);
          final height = _readUint32Be(bytes, 20);
          expect(width, greaterThan(0));
          expect(height, greaterThan(0));
          if (asset['width'] != null) {
            expect(width, asset['width']);
          }
          if (asset['height'] != null) {
            expect(height, asset['height']);
          }
        }

        final sfxList = List<Map<String, dynamic>>.from(
          manifest['sfx'] as List<dynamic>,
        );
        expect(sfxList.length, 6);
        for (final sfx in sfxList) {
          final file = File('${mobileRoot.path}/assets/${sfx['path']}');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing SFX ${sfx['path']}',
          );
          final bytes = await file.readAsBytes();
          expect(bytes.length, greaterThan(44));
          expect(sfx['format'], 'wav');
          expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
          expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');
        }

        final bgmList = List<Map<String, dynamic>>.from(
          manifest['bgm'] as List<dynamic>,
        );
        expect(bgmList.length, 2);
        for (final bgm in bgmList) {
          final file = File('${mobileRoot.path}/assets/${bgm['path']}');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing BGM ${bgm['path']}',
          );
          final bytes = await file.readAsBytes();
          expect(bytes.length, greaterThan(64));
          final fmt = bgm['format'] as String;
          if (fmt == 'ogg') {
            expect(ascii.decode(bytes.sublist(0, 4)), 'OggS');
          } else {
            fail('Unexpected BGM format $fmt');
          }
        }
      });

      test('pubspec.yaml and mobile assets exclude legacy mini-game sprites and sfx_flap', () async {
        final pubspec = await File('${mobileRoot.path}/pubspec.yaml')
            .readAsString();
        expect(pubspec.contains('version: 3.0.0+1'), isTrue);
        expect(pubspec.contains('assets/sprites/'), isFalse);
        expect(pubspec.contains('assets/music/'), isFalse);
        expect(
          pubspec.toLowerCase().contains(_prohibitedMiniGameToken),
          isFalse,
        );

        expect(
          Directory('${mobileRoot.path}/assets/sprites').existsSync(),
          isFalse,
        );
        expect(
          File('${mobileRoot.path}/assets/audio/sfx/sfx_flap.wav').existsSync(),
          isFalse,
        );

        final libDir = Directory('${mobileRoot.path}/lib');
        final dartFiles = libDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'));
        for (final file in dartFiles) {
          final text = await file.readAsString();
          expect(
            text.toLowerCase().contains(_prohibitedMiniGameToken),
            isFalse,
            reason:
                'Found prohibited legacy mini-game reference in ${file.path}',
          );
          expect(
            text.contains('v2_'),
            isFalse,
            reason: 'Found prohibited v2_ leak in ${file.path}',
          );
          expect(
            text.contains(_prohibitedV2RepoSlug),
            isFalse,
            reason: 'Found prohibited legacy v2 repo reference in ${file.path}',
          );
        }
      });
    },
  );
}
