import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:poke_iring_download/main.dart';
import 'package:poke_iring_download/nyan_meme_sky.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  group('ReleaseRepository.parseUserAgent', () {
    test('detects Android 12, 13, 14, and 15+ tiers accurately', () {
      final a12 = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (Linux; Android 12; Pixel 6) AppleWebKit/537.36',
      );
      expect(a12.isAndroid, isTrue);
      expect(a12.majorVersion, 12);
      expect(a12.recommendedTier, AndroidTargetTier.android12);

      final a13 = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (Linux; Android 13; SM-S918B) AppleWebKit/537.36',
      );
      expect(a13.recommendedTier, AndroidTargetTier.android13);

      final a14 = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36',
      );
      expect(a14.recommendedTier, AndroidTargetTier.android14);

      final a15 = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36',
      );
      expect(a15.recommendedTier, AndroidTargetTier.android15up);

      final a16 = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36',
      );
      expect(a16.recommendedTier, AndroidTargetTier.android15up);
    });

    test('handles desktop / non-Android User-Agent safely', () {
      final desktop = ReleaseRepository.parseUserAgent(
        'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/130.0.0.0',
      );
      expect(desktop.isAndroid, isFalse);
      expect(desktop.majorVersion, isNull);
      expect(desktop.recommendedTier, AndroidTargetTier.android14);
    });
  });

  group('ReleaseRepository.fetchLatestRelease', () {
    test(
      'parses live GitHub Release ARM64 assets and ignores non-ARM64',
      () async {
        final client = MockClient((request) async {
          expect(request.url.toString(), ReleaseRepository.releaseApiUrl);
          return http.Response(
            jsonEncode({
              'tag_name': 'dev-latest',
              'published_at': '2026-12-05T00:00:00Z',
              'assets': [
                {
                  'name': 'pokeiring-android14-arm64-v8a.apk',
                  'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android14-arm64-v8a.apk',
                  'size': 28 * 1024 * 1024,
                },
                {
                  'name': 'pokeiring-dev.apk',
                  'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-dev.apk',
                  'size': 27 * 1024 * 1024,
                },
                {
                  'name': 'pokeiring-android14-x86_64.apk',
                  'browser_download_url':
                      'https://example.com/ignored-x86_64.apk',
                  'size': 29 * 1024 * 1024,
                },
              ],
            }),
            200,
          );
        });

        final snapshot = await ReleaseRepository.fetchLatestRelease(
          client: client,
        );
        expect(snapshot.isLiveFromApi, isTrue);
        expect(
          snapshot.resolveApkSize(AndroidTargetTier.android14),
          28 * 1024 * 1024,
        );
        expect(
          snapshot.assetsByName.containsKey('pokeiring-android14-x86_64.apk'),
          isFalse,
        );
      },
    );

    test(
      'falls back cleanly to static GitHub URLs when rate-limited',
      () async {
        final client = MockClient(
          (_) async => http.Response('rate limited', 403),
        );
        final snapshot = await ReleaseRepository.fetchLatestRelease(
          client: client,
        );
        expect(snapshot.isLiveFromApi, isFalse);
        expect(
          snapshot.resolveApkUrl(AndroidTargetTier.android15up),
          'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android15up-arm64-v8a.apk',
        );
        expect(
          snapshot.resolveUniversalApkUrl(),
          'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-dev.apk',
        );
      },
    );
  });

  group('DownloadPortalPage widget & NyanMemeSky', () {
    testWidgets(
      'renders branding, ARM64-only pills, QR code, NyanMemeSky, and triggers direct APK download',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semanticsHandle = tester.ensureSemantics();
        try {
          final downloaded = <({String url, String? fileName})>[];
          final client = MockClient(
            (_) async => http.Response(
              jsonEncode({
                'tag_name': 'dev-latest',
                'published_at': '2026-12-05T01:00:00Z',
                'assets': [
                  {
                    'name': 'pokeiring-android13-arm64-v8a.apk',
                    'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android13-arm64-v8a.apk',
                    'size': 26 * 1024 * 1024,
                  },
                  {
                    'name': 'pokeiring-android15up-arm64-v8a.apk',
                    'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android15up-arm64-v8a.apk',
                    'size': 27 * 1024 * 1024,
                  },
                  {
                    'name': 'pokeiring-dev.apk',
                    'browser_download_url': 'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-dev.apk',
                    'size': 26 * 1024 * 1024,
                  },
                ],
              }),
              200,
            ),
          );

          await tester.pumpWidget(
            PokeIringDownloadApp(
              httpClient: client,
              userAgentOverride: 'Mozilla/5.0 (Linux; Android 13; SM-A546E) AppleWebKit/537.36',
              onDownloadTriggered: (url, {fileName}) {
                downloaded.add((url: url, fileName: fileName));
              },
            ),
          );
          await tester.pump(const Duration(milliseconds: 120));

          expect(find.text('Poke: Iring'), findsOneWidget);
          expect(find.text("Gotta Spot 'Em All"), findsOneWidget);
          expect(find.text('v3.0.0 Calico Edition'), findsOneWidget);
          expect(find.text('Android 12'), findsOneWidget);
          expect(find.text('Android 13'), findsOneWidget);
          expect(find.text('Android 14'), findsOneWidget);
          expect(find.text('Android 15+'), findsOneWidget);

          // Strictly zero ARMv7 or x86_64 options
          expect(find.textContaining('armeabi-v7a'), findsNothing);
          expect(find.textContaining('x86_64'), findsNothing);
          expect(find.textContaining('ARMv7'), findsNothing);

          // Auto-detected Android 13 selected
          expect(find.text('Download Android 13 APK'), findsOneWidget);
          expect(find.byType(QrImageView), findsOneWidget);
          expect(find.byKey(const Key('apk-qr-code')), findsOneWidget);
          expect(
            find.bySemanticsLabel(
              'QR code for https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android13-arm64-v8a.apk',
            ),
            findsOneWidget,
          );

          // Animated Nyan Cat sky renders 6+ sprites and spawns sparkle burst on tap without blocking UI
          expect(defaultNyanMemeSprites.length, greaterThanOrEqualTo(6));
          expect(find.byType(NyanMemeSky), findsOneWidget);
          await tester.tapAt(const Offset(24, 24));
          await tester.pump(const Duration(milliseconds: 50));
          final skyState = tester.state<NyanMemeSkyState>(
            find.byType(NyanMemeSky),
          );
          expect(skyState.activeBurstCount, greaterThan(0));

          // Switch target pill to Android 15+ and trigger primary download
          await tester.tap(find.text('Android 15+'));
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.text('Download Android 15+ APK'), findsOneWidget);

          await tester.tap(find.byKey(const Key('primary-download-button')));
          await tester.pump(const Duration(milliseconds: 50));

          expect(downloaded, hasLength(1));
          expect(
            downloaded.first.url,
            'https://github.com/ractopen/poke-iring-v3/releases/download/dev-latest/pokeiring-android15up-arm64-v8a.apk',
          );
          expect(
            downloaded.first.fileName,
            'pokeiring-android15up-arm64-v8a.apk',
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });
}
