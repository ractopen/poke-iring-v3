import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pokeiring/core/constants/app_colors.dart';
import 'package:pokeiring/core/contracts/v3_collections.dart';
import 'package:pokeiring/core/services/audio_haptic_service.dart';
import 'package:pokeiring/core/theme/app_theme.dart';
import 'package:pokeiring/core/theme/calico_theme_controller.dart';
import 'package:pokeiring/core/tutorial/tutorial_coordinator.dart';
import 'package:pokeiring/core/widgets/app_version_badge.dart';
import 'package:pokeiring/core/widgets/calico_button.dart';
import 'package:pokeiring/core/widgets/calico_card.dart';
import 'package:pokeiring/core/widgets/calico_chip.dart';
import 'package:pokeiring/core/widgets/calico_icon_button.dart';
import 'package:pokeiring/core/widgets/calico_mascot_widget.dart';
import 'package:pokeiring/core/widgets/calico_music_toggle_button.dart';
import 'package:pokeiring/core/widgets/calico_tap.dart';
import 'package:pokeiring/core/widgets/calico_ui_kit.dart';
import 'package:pokeiring/features/auth/presentation/widgets/calico_login_mascot.dart';

File _resolveTokensFile() {
  var dir = Directory.current;
  for (var i = 0; i < 6; i++) {
    final direct = File('${dir.path}/packages/contracts/tokens.json');
    if (direct.existsSync()) return direct;
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError('Unable to find packages/contracts/tokens.json');
}

Color _hexToColor(String hex) {
  final normalized = hex.replaceFirst('#', '').trim();
  return Color(int.parse('FF$normalized', radix: 16));
}

Future<Uint8List> _renderPainterBytes(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CalicoThemeController.instance.debugReset();
    await AudioHapticService.instance.setBgmEnabled(true);
  });

  group('Calico theme system & AppColors token parity', () {
    test('supports Calico Dark, Light, Pink, White, System and matches tokens.json', () async {
      expect(CalicoCoatMode.values, const <CalicoCoatMode>[
        CalicoCoatMode.calicoDark,
        CalicoCoatMode.calicoLight,
        CalicoCoatMode.calicoPink,
        CalicoCoatMode.calicoWhite,
        CalicoCoatMode.system,
      ]);

      final tokensMap = jsonDecode(
        await _resolveTokensFile().readAsString(),
      ) as Map<String, dynamic>;
      final themes = tokensMap['themes'] as Map<String, dynamic>;
      expect(themes.keys.toSet(), <String>{
        'calicoDark',
        'calicoLight',
        'calicoPink',
        'calicoWhite',
      });

      for (final mode in const <CalicoCoatMode>[
        CalicoCoatMode.calicoDark,
        CalicoCoatMode.calicoLight,
        CalicoCoatMode.calicoPink,
        CalicoCoatMode.calicoWhite,
      ]) {
        final palette = CalicoPalette.of(mode);
        final raw = themes[mode.name] as Map<String, dynamic>;
        expect(palette.id, raw['id']);
        expect(palette.background, _hexToColor(raw['background'] as String));
        expect(palette.surface, _hexToColor(raw['surface'] as String));
        expect(palette.creamSurface, _hexToColor(raw['surfaceAlt'] as String));
        expect(palette.primary, _hexToColor(raw['primary'] as String));
        expect(palette.primaryDark, _hexToColor(raw['primaryDark'] as String));
        expect(palette.textPrimary, _hexToColor(raw['textPrimary'] as String));
        expect(
          palette.textSecondary,
          _hexToColor(raw['textSecondary'] as String),
        );
        expect(palette.border, _hexToColor(raw['border'] as String));
        expect(palette.success, _hexToColor(raw['success'] as String));
        expect(palette.danger, _hexToColor(raw['danger'] as String));
      }

      final geometry = tokensMap['geometry'] as Map<String, dynamic>;
      expect(
        CalicoGeometry.cardRadius,
        (geometry['cardRadius'] as num).toDouble(),
      );
      expect(
        CalicoGeometry.buttonRadius,
        (geometry['buttonRadius'] as num).toDouble(),
      );
      expect(
        CalicoGeometry.borderWidth,
        (geometry['borderWidth'] as num).toDouble(),
      );
      expect(
        CalicoGeometry.tactileLipHeight,
        (geometry['tactileLipHeight'] as num).toDouble(),
      );
    });

    test('CalicoThemeController loads saved coat mode, switches modes, and updates AppColors', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        V3PrefsKeys.calicoCoatMode: 'calicoPink',
      });

      final controller = CalicoThemeController.instance;
      await controller.loadSavedMode();
      expect(controller.mode, CalicoCoatMode.calicoPink);
      expect(controller.isCalicoPink, isTrue);
      expect(controller.isCalicoLight, isTrue);
      expect(AppColors.dynamicPrimary, CalicoPalette.calicoPink.primary);

      await controller.setMode(CalicoCoatMode.calicoWhite);
      expect(controller.isCalicoWhite, isTrue);
      expect(AppColors.dynamicBackground, CalicoPalette.calicoWhite.background);

      await controller.setMode(CalicoCoatMode.calicoDark);
      expect(controller.isCalicoDark, isTrue);
      expect(AppColors.dynamicBackground, CalicoPalette.calicoDark.background);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(V3PrefsKeys.calicoCoatMode), 'calicoDark');
    });

    testWidgets(
      'CalicoThemeRebuildScope updates MaterialApp theme without losing stateful child state',
      (WidgetTester tester) async {
        final controller = CalicoThemeController.instance;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) {
              return MaterialApp(
                theme: AppTheme.themeFor(controller.effectiveMode),
                home: const _StatefulThemeProbe(),
              );
            },
          ),
        );

        await tester.tap(find.byKey(const Key('increment_probe')));
        await tester.pump();
        expect(find.text('Count: 1'), findsOneWidget);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          CalicoPalette.calicoDark.background,
        );

        await controller.setMode(CalicoCoatMode.calicoPink);
        await tester.pumpAndSettle();
        expect(find.text('Count: 1'), findsOneWidget);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          CalicoPalette.calicoPink.background,
        );

        await controller.setMode(CalicoCoatMode.calicoLight);
        await tester.pumpAndSettle();
        expect(find.text('Count: 1'), findsOneWidget);
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          CalicoPalette.calicoLight.background,
        );
      },
    );
  });

  group('AudioHapticService, CalicoPressable, CalicoTap & Music Toggle', () {
    test(
      'AudioHapticService exposes 6 SFX types (no flap) and persists toggles',
      () async {
        expect(CalicoSfxType.values, const <CalicoSfxType>[
          CalicoSfxType.clickPop,
          CalicoSfxType.shutterMeow,
          CalicoSfxType.boop,
          CalicoSfxType.coin,
          CalicoSfxType.questWin,
          CalicoSfxType.error,
        ]);

        final audio = AudioHapticService.instance;
        await audio.dispose();
        await audio.init();

        expect(audio.isInitialized, isTrue);
        expect(audio.isWebUnlocked, isTrue);
        expect(audio.bgmEnabled, isTrue);
        expect(audio.sfxEnabled, isTrue);
        expect(audio.hapticsEnabled, isTrue);
        expect(audio.bgmVolume, 0.35);
        expect(audio.sfxVolume, 0.75);

        await audio.setBgmEnabled(false);
        await audio.setSfxEnabled(false);
        await audio.setHapticsEnabled(false);
        await audio.setBgmVolume(1.4);
        await audio.setSfxVolume(-0.2);
        await audio.setBgmTrack(BgmTrack.arcadeHype);

        expect(audio.bgmEnabled, isFalse);
        expect(audio.sfxEnabled, isFalse);
        expect(audio.hapticsEnabled, isFalse);
        expect(audio.bgmVolume, 1.0);
        expect(audio.sfxVolume, 0.0);
        expect(audio.activeTrack, BgmTrack.arcadeHype);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool(V3PrefsKeys.audioBgmEnabled), isFalse);
        expect(prefs.getBool(V3PrefsKeys.audioSfxEnabled), isFalse);
        expect(prefs.getBool(V3PrefsKeys.audioHapticsEnabled), isFalse);
        expect(prefs.getDouble(V3PrefsKeys.audioBgmVolume), 1.0);
        expect(prefs.getDouble(V3PrefsKeys.audioSfxVolume), 0.0);

        await audio.unlockFromUserGesture();
        await audio.playClickPop();
        await audio.playShutterMeow();
        await audio.playBoop();
        await audio.playCoin();
        await audio.playQuestWin();
        await audio.playError();
        await audio.dispose();
      },
    );

    testWidgets(
      'CalicoPressable, CalicoTap, CalicoButton, and CalicoSpotCard trigger taps cleanly',
      (WidgetTester tester) async {
        var buttonTaps = 0;
        var pressableTaps = 0;
        var spotCardTaps = 0;
        var disabledTaps = 0;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.themeFor(
                CalicoThemeController.instance.effectiveMode,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      CalicoButton(
                        label: 'Tap Me',
                        sfx: CalicoSfxType.boop,
                        onPressed: () => buttonTaps++,
                      ),
                      CalicoPressable(
                        onTap: () => pressableTaps++,
                        child: const Text('Pressable Item'),
                      ),
                      CalicoSpotCard(
                        onTap: () => spotCardTaps++,
                        child: const Text('Spot Card'),
                      ),
                      CalicoTap(
                        enabled: false,
                        onTap: () => disabledTaps++,
                        child: const Text('Disabled Tap'),
                      ),
                      CalicoChip(label: 'All', selected: true, onTap: () {}),
                      CalicoCard(onTap: () {}, child: const Text('Card Item')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Tap Me'));
        await tester.pumpAndSettle();
        expect(buttonTaps, 1);

        await tester.tap(find.text('Pressable Item'));
        await tester.pumpAndSettle();
        expect(pressableTaps, 1);

        await tester.tap(find.text('Spot Card'));
        await tester.pumpAndSettle();
        expect(spotCardTaps, 1);

        await tester.tap(find.text('Disabled Tap'));
        await tester.pump();
        expect(disabledTaps, 0);
      },
    );

    testWidgets(
      'CalicoMusicToggleButton sits cleanly beside ? button and syncs bgmEnabled',
      (WidgetTester tester) async {
        expect(AudioHapticService.instance.bgmEnabled, isTrue);

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const CalicoMusicToggleButton(key: Key('music_btn_1')),
                    const SizedBox(width: 8),
                    CalicoIconButton(
                      icon: const Icon(Icons.help_outline_rounded),
                      tooltip: 'Replay Page Tutorial',
                      onPressed: () {},
                    ),
                    const CalicoMusicToggleButton(key: Key('music_btn_2')),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final musicRect = tester.getRect(find.byKey(const Key('music_btn_1')));
        final helpRect = tester.getRect(find.byTooltip('Replay Page Tutorial'));
        expect(musicRect.right, lessThanOrEqualTo(helpRect.left));
        expect(musicRect.overlaps(helpRect), isFalse);
        expect(find.byIcon(Icons.music_note_rounded), findsNWidgets(2));
        expect(find.byTooltip('Music On'), findsNWidgets(2));

        await tester.tap(find.byKey(const Key('music_btn_1')));
        await tester.pump();

        expect(AudioHapticService.instance.bgmEnabled, isFalse);
        expect(find.byIcon(Icons.music_off_rounded), findsNWidgets(2));
        expect(find.byTooltip('Music Off'), findsNWidgets(2));

        await tester.tap(find.byKey(const Key('music_btn_2')));
        await tester.pump();

        expect(AudioHapticService.instance.bgmEnabled, isTrue);
        expect(find.byIcon(Icons.music_note_rounded), findsNWidgets(2));
      },
    );
  });

  group('CalicoMascotWidget, CalicoLoginMascot & VersionPill', () {
    testWidgets(
      'CalicoMascotWidget supports 6 MascotReaction modes, squash/stretch, and non-repeating taps',
      (WidgetTester tester) async {
        expect(MascotReaction.values.length, 6);

        var reactionCalls = 0;

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Center(
                  child: CalicoMascotWidget(
                    size: 120,
                    onReaction: () => reactionCalls++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(CalicoMascotWidget));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        expect(reactionCalls, 1);

        final scaleTransform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byType(CalicoMascotWidget),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Transform &&
                      w.alignment == Alignment.bottomCenter &&
                      w.transform.storage[0] != 1.0,
                ),
              )
              .first,
        );
        expect(scaleTransform.transform.storage[0], greaterThan(1.0));
        expect(scaleTransform.transform.storage[5], lessThan(1.0));

        await tester.pump(const Duration(milliseconds: 4710));

        Uint8List? previousBytes;
        for (var tapIdx = 0; tapIdx < 6; tapIdx++) {
          await tester.tap(find.byType(CalicoMascotWidget));
          await tester.pump(const Duration(milliseconds: 40));

          final paintWidget = tester.widget<CustomPaint>(
            find
                .descendant(
                  of: find.byType(CalicoMascotWidget),
                  matching: find.byType(CustomPaint),
                )
                .first,
          );

          final bytes = await tester.runAsync(
            () =>
                _renderPainterBytes(paintWidget.painter!, const Size(120, 120)),
          );
          expect(bytes, isNotNull);
          if (previousBytes != null) {
            expect(
              _bytesEqual(previousBytes, bytes!),
              isFalse,
              reason:
                  'Consecutive mascot tap $tapIdx must not immediately repeat previous reaction.',
            );
          }
          previousBytes = bytes;

          await tester.pump(const Duration(milliseconds: 4760));
        }

        expect(reactionCalls, 7);
      },
    );

    testWidgets(
      'CalicoLoginMascot renders idle, email gaze, password cover, error shake, and tap boop',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    CalicoLoginMascot(isEmailFocused: true, gazeAlignment: 0.8),
                    CalicoLoginMascot(
                      isPasswordFocused: true,
                      isPasswordVisible: false,
                    ),
                    CalicoLoginMascot(hasError: true),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));

        expect(find.byType(CalicoLoginMascot), findsNWidgets(3));
        await tester.tap(find.byType(CalicoLoginMascot).first);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VersionPill displays v3.44.10, opens breakdown dialog, and respects tutorial lock',
      (WidgetTester tester) async {
        expect(AppVersion.current, '3.0.0');
        expect(AppVersion.displaySemVer, 'v3.44.10');

        final coordinator = TutorialCoordinator();
        final hostKey = GlobalKey();

        await tester.pumpWidget(
          CalicoThemeRebuildScope(
            builder: (context) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(key: hostKey, width: 40, height: 20),
                      VersionPill(tutorialCoordinator: coordinator),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('v3.44.10'), findsOneWidget);

        await coordinator.startPageTutorial(
          TutorialPage.home,
          <TutorialStepSpec>[
            TutorialStepSpec(
              targetKey: hostKey,
              title: 'Active',
              instruction: 'Blocking modal',
            ),
          ],
        );
        await tester.tap(find.byType(VersionPill));
        await tester.pumpAndSettle();
        expect(find.text('Semantic Version Formula'), findsNothing);

        await coordinator.skipPage();
        await tester.tap(find.byType(VersionPill));
        await tester.pumpAndSettle();

        expect(find.text('Poke: Iring v3.44.10'), findsOneWidget);
        expect(find.text('Semantic Version Formula'), findsOneWidget);
        expect(
          find.textContaining('33 existing + 11 new = +0.44.0'),
          findsOneWidget,
        );
        expect(find.text('New Features (11)'), findsOneWidget);
        expect(find.text('Fixes & Refactors (10)'), findsOneWidget);
        expect(find.text('Baseline Existing Features (33)'), findsOneWidget);
        expect(
          find.text('Compatibility gate version remains 3.0.0.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Semantic Version Formula'), findsNothing);

        coordinator.dispose();
      },
    );
  });
}

class _StatefulThemeProbe extends StatefulWidget {
  const _StatefulThemeProbe();

  @override
  State<_StatefulThemeProbe> createState() => _StatefulThemeProbeState();
}

class _StatefulThemeProbeState extends State<_StatefulThemeProbe> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          Text('Count: $_count'),
          CalicoButton(
            key: const Key('increment_probe'),
            label: 'Increment',
            onPressed: () => setState(() => _count++),
          ),
        ],
      ),
    );
  }
}
