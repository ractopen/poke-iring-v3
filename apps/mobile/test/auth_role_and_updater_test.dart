import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:pokeiring/core/services/arm64_release_updater.dart';
import 'package:pokeiring/core/services/remote_config_service.dart';
import 'package:pokeiring/core/theme/app_theme.dart';
import 'package:pokeiring/core/theme/calico_theme_controller.dart';
import 'package:pokeiring/core/tutorial/tutorial_coordinator.dart';
import 'package:pokeiring/core/widgets/release_qr_dialog.dart';
import 'package:pokeiring/features/auth/bootstrap_gate_evaluator.dart';
import 'package:pokeiring/features/auth/domain/entities/auth_user.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'AuthUser scoped mobile role (ractenopen@gmail.com is normal explorer)',
    () {
      test(
        'AuthUser.isAdminRole excludes ractenopen@gmail.com and regular emails',
        () {
          const personalAdminInConsole = AuthUser(
            id: 'uid_royette',
            email: 'ractenopen@gmail.com',
            emailVerified: true,
            isAdmin: false,
          );
          expect(personalAdminInConsole.isAdminRole, isFalse);

          const regularUser = AuthUser(
            id: 'uid_player',
            email: 'catspotter@example.com',
            emailVerified: true,
          );
          expect(regularUser.isAdminRole, isFalse);

          const adminApp = AuthUser(
            id: 'uid_admin_1',
            email: 'admin@pokeiring.app',
            emailVerified: true,
          );
          expect(adminApp.isAdminRole, isTrue);

          const adminDomain = AuthUser(
            id: 'uid_admin_2',
            email: 'ops@iring.ph',
            emailVerified: true,
          );
          expect(adminDomain.isAdminRole, isTrue);

          const claimedAdmin = AuthUser(
            id: 'uid_admin_3',
            email: 'custom@example.com',
            isAdmin: true,
          );
          expect(claimedAdmin.isAdminRole, isTrue);
        },
      );
    },
  );

  group('SplitAbiReleaseResolver, Arm64ReleaseUpdater & ReleaseQrDialog', () {
    test(
      'resolves ractopen/poke-iring-v3 ARM64-only tiers and release URLs',
      () {
        expect(SplitAbiReleaseResolver.repoSlug, 'ractopen/poke-iring-v3');
        expect(SplitAbiReleaseResolver.releaseTag, 'dev-latest');
        expect(
          SplitAbiReleaseResolver.releaseApiUrl,
          'https://api.github.com/repos/ractopen/poke-iring-v3/releases/tags/dev-latest',
        );
        expect(
          SplitAbiReleaseResolver.releasePageUrl,
          'https://github.com/ractopen/poke-iring-v3/releases/tag/dev-latest',
        );

        expect(AndroidTargetTier.fromSdkInt(31), AndroidTargetTier.android12);
        expect(AndroidTargetTier.fromSdkInt(32), AndroidTargetTier.android12);
        expect(AndroidTargetTier.fromSdkInt(33), AndroidTargetTier.android13);
        expect(AndroidTargetTier.fromSdkInt(34), AndroidTargetTier.android14);
        expect(AndroidTargetTier.fromSdkInt(35), AndroidTargetTier.android15up);
        expect(AndroidTargetTier.fromSdkInt(36), AndroidTargetTier.android15up);

        expect(DeviceAbiOption.values, const <DeviceAbiOption>[
          DeviceAbiOption.arm64V8a,
        ]);
        expect(
          DeviceAbiOption.isArm64Supported(const <String>['arm64-v8a']),
          isTrue,
        );
        expect(
          DeviceAbiOption.isArm64Supported(const <String>['armeabi-v7a']),
          isFalse,
        );

        expect(
          SplitAbiReleaseResolver.apkFileName(
            tier: AndroidTargetTier.android14,
          ),
          'pokeiring-android14-arm64-v8a.apk',
        );
        expect(
          SplitAbiReleaseResolver.directApkUrl(
            tier: AndroidTargetTier.android15up,
          ),
          'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android15up-arm64-v8a.apk',
        );

        expect(
          SplitAbiReleaseResolver.isArm64ReleaseAsset(
            'pokeiring-android13-arm64-v8a.apk',
          ),
          isTrue,
        );
        expect(
          SplitAbiReleaseResolver.isArm64ReleaseAsset('pokeiring-dev.apk'),
          isTrue,
        );
        expect(
          SplitAbiReleaseResolver.isArm64ReleaseAsset(
            'pokeiring-android13-armeabi-v7a.apk',
          ),
          isFalse,
        );
      },
    );

    test('ReleaseInfo.fromJson filters strictly to ARM64 assets and pokeiring-dev.apk', () {
      final info = ReleaseInfo.fromJson(<String, dynamic>{
        'tag_name': 'dev-latest',
        'name': 'Poke: Iring v3 Dev',
        'published_at': '2026-11-28T10:00:00Z',
        'body': 'ARM64 release',
        'assets': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'pokeiring-android14-arm64-v8a.apk',
            'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android14-arm64-v8a.apk',
            'size': 25000000,
          },
          <String, dynamic>{
            'name': 'pokeiring-dev.apk',
            'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-dev.apk',
            'size': 25000000,
          },
          <String, dynamic>{
            'name': 'pokeiring-armeabi-v7a.apk',
            'browser_download_url': 'https://example.com/v7a.apk',
            'size': 20000000,
          },
        ],
      });

      expect(info, isNotNull);
      expect(info!.tagName, 'dev-latest');
      expect(info.assets.keys.toSet(), const <String>{
        'pokeiring-android14-arm64-v8a.apk',
        'pokeiring-dev.apk',
      });
    });

    test('Arm64ReleaseUpdater.downloadAndInstallApk downloads APK and handles install outcomes', () async {
      final tempDir = await Directory.systemTemp.createTemp('pokeiring_apk_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final client = MockClient.streaming((request, bodyStream) async {
        final bytes = utf8.encode('PK_FAKE_APK_PAYLOAD');
        return http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          200,
          contentLength: bytes.length,
        );
      });

      final launchedResult = await Arm64ReleaseUpdater.downloadAndInstallApk(
        apkUrl: 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android14-arm64-v8a.apk',
        fileName: 'pokeiring-android14-arm64-v8a.apk',
        cacheDirOverride: tempDir.path,
        client: client,
        installInvoker: (path) async {
          expect(File(path).existsSync(), isTrue);
          return 'launched';
        },
      );
      expect(launchedResult.status, Arm64InstallStatus.launched);
      expect(launchedResult.downloadedFilePath, isNotNull);

      final permResult = await Arm64ReleaseUpdater.downloadAndInstallApk(
        apkUrl: 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android14-arm64-v8a.apk',
        fileName: 'pokeiring-android14-arm64-v8a.apk',
        cacheDirOverride: tempDir.path,
        client: client,
        installInvoker: (_) async => 'permission_required',
      );
      expect(permResult.status, Arm64InstallStatus.permissionRequired);
      expect(permResult.message, contains('Install unknown apps'));

      final failClient = MockClient.streaming((_, _) async {
        return http.StreamedResponse(const Stream.empty(), 404);
      });
      final errorResult = await Arm64ReleaseUpdater.downloadAndInstallApk(
        apkUrl: 'https://example.com/missing.apk',
        fileName: 'missing.apk',
        cacheDirOverride: tempDir.path,
        client: failClient,
      );
      expect(errorResult.status, Arm64InstallStatus.error);
    });

    testWidgets(
      'ReleaseQrDialog toggles direct ARM64 APK vs Download Web Page URLs and respects tutorial guard',
      (WidgetTester tester) async {
        final coordinator = TutorialCoordinator();
        final targetKey = GlobalKey();
        late BuildContext capturedContext;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    capturedContext = context;
                    return SizedBox(key: targetKey, width: 40, height: 40);
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        const apkUrl =
            'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android14-arm64-v8a.apk';
        const webUrl = 'https://poke-iring-download.vercel.app';

        await coordinator.startPageTutorial(
          TutorialPage.hub,
          <TutorialStepSpec>[
            TutorialStepSpec(
              targetKey: targetKey,
              title: 'Wait',
              instruction: 'Active tutorial blocks QR dialog',
            ),
          ],
        );
        await ReleaseQrDialog.show(
          capturedContext,
          apkUrl: apkUrl,
          webUrl: webUrl,
          tutorialCoordinator: coordinator,
        );
        expect(find.byType(ReleaseQrDialog), findsNothing);

        await coordinator.skipPage();

        final showFuture = ReleaseQrDialog.show(
          capturedContext,
          apkUrl: apkUrl,
          webUrl: webUrl,
          tierLabel: 'Android 14 (API 34)',
          tutorialCoordinator: coordinator,
        );
        await tester.pumpAndSettle();

        expect(find.byType(ReleaseQrDialog), findsOneWidget);
        expect(coordinator.isModalOverlayOpen, isTrue);
        expect(find.text(apkUrl), findsOneWidget);

        await tester.tap(find.text('Download Web Page'));
        await tester.pumpAndSettle();
        expect(find.text(webUrl), findsOneWidget);

        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        await showFuture;
        expect(coordinator.isModalOverlayOpen, isFalse);

        coordinator.dispose();
      },
    );
  });

  group('RemoteConfigService feature toggles (showcase, notifications, capturePaused)', () {
    test('GlobalAppConfig parses showcaseEnabled, notificationsEnabled, capturePaused, and capturePausedMessage', () {
      final fromMap = GlobalAppConfig.fromMap(<String, dynamic>{
        'maintenanceMode': false,
        'minAppVersion': '3.0.0',
        'showcaseEnabled': false,
        'notificationsEnabled': false,
        'capturePaused': true,
        'capturePausedMessage': 'Scanner paused for maintenance.',
      });
      expect(fromMap.showcaseEnabled, isFalse);
      expect(fromMap.notificationsEnabled, isFalse);
      expect(fromMap.capturePaused, isTrue);
      expect(fromMap.capturePausedMessage, 'Scanner paused for maintenance.');

      final fromRest = GlobalAppConfig.fromFirestoreRest(<String, dynamic>{
        'fields': <String, dynamic>{
          'minAppVersion': <String, dynamic>{'stringValue': '3.0.0'},
          'showcaseEnabled': <String, dynamic>{'booleanValue': false},
          'notificationsEnabled': <String, dynamic>{'booleanValue': false},
          'capturePaused': <String, dynamic>{'booleanValue': true},
          'capturePausedMessage': <String, dynamic>{
            'stringValue': 'Camera paused temporarily.',
          },
        },
      });
      expect(fromRest.showcaseEnabled, isFalse);
      expect(fromRest.notificationsEnabled, isFalse);
      expect(fromRest.capturePaused, isTrue);
      expect(fromRest.capturePausedMessage, 'Camera paused temporarily.');
    });
  });
}
