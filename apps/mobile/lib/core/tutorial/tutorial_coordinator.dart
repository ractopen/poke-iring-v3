import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/v3_collections.dart';
import '../services/audio_haptic_service.dart';
import '../services/inactivity_notification_service.dart';
import '../services/onboarding_tutorial_service.dart';
import '../theme/calico_theme_controller.dart';
import '../widgets/calico_button.dart';
import '../widgets/calico_mascot_widget.dart';

enum TutorialPage { home, radar, scanner, dex, hub }

class TutorialStepSpec {
  const TutorialStepSpec({
    required this.targetKey,
    required this.title,
    required this.instruction,
  });

  final GlobalKey targetKey;
  final String title;
  final String instruction;
}

class TutorialCoordinator extends ChangeNotifier {
  TutorialCoordinator();

  static final TutorialCoordinator instance = TutorialCoordinator();

  TutorialPage? _activePage;
  String? _activeUid;
  List<TutorialStepSpec> _steps = const <TutorialStepSpec>[];
  int _currentIndex = 0;
  int _modalOverlayCount = 0;

  bool get isActive => _activePage != null && _steps.isNotEmpty;
  bool get isModalOverlayOpen => _modalOverlayCount > 0;
  TutorialPage? get activePage => _activePage;
  int get currentIndex => _currentIndex;
  int get totalSteps => _steps.length;
  TutorialStepSpec? get currentStep =>
      isActive && _currentIndex >= 0 && _currentIndex < _steps.length
      ? _steps[_currentIndex]
      : null;

  bool isActiveForPages(List<TutorialPage>? pages) {
    if (!isActive || _activePage == null) return false;
    if (pages == null) return true;
    return pages.contains(_activePage);
  }

  void beginModalOverlay() {
    _modalOverlayCount++;
    OnboardingTutorialService.instance.beginModalOverlay();
  }

  void endModalOverlay() {
    _modalOverlayCount = math.max(0, _modalOverlayCount - 1);
    OnboardingTutorialService.instance.endModalOverlay();
  }

  void _syncTutorialServices() {
    final active = isActive;
    OnboardingTutorialService.instance.setTutorialActive(active);
    InactivityNotificationService.instance.onTutorialStateChanged(active);
  }

  void clearActive() {
    if (_activePage == null &&
        _activeUid == null &&
        _steps.isEmpty &&
        _currentIndex == 0 &&
        _modalOverlayCount == 0) {
      return;
    }
    _activePage = null;
    _activeUid = null;
    _steps = const <TutorialStepSpec>[];
    _currentIndex = 0;
    _modalOverlayCount = 0;
    _syncTutorialServices();
    notifyListeners();
  }

  Future<bool> shouldAutoShow(String uid, TutorialPage page) async {
    if (uid.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final skippedAll =
          prefs.getBool(V3PrefsKeys.tutorialSkippedAll(uid)) ?? false;
      if (skippedAll) return false;
      final repeat = prefs.getBool(V3PrefsKeys.tutorialRepeat(uid)) ?? false;
      if (repeat) return true;
      final seen =
          prefs.getBool(V3PrefsKeys.tutorialSeen(uid, page.name)) ?? false;
      return !seen;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isRepeatEveryVisit(String uid) async {
    if (uid.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(V3PrefsKeys.tutorialRepeat(uid)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setRepeatEveryVisit(String uid, bool value) async {
    if (uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(V3PrefsKeys.tutorialRepeat(uid), value);
      if (value) {
        await prefs.setBool(V3PrefsKeys.tutorialSkippedAll(uid), false);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> resetAllTutorials(String uid) async {
    if (uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(V3PrefsKeys.tutorialSkippedAll(uid), false);
      for (final page in TutorialPage.values) {
        await prefs.setBool(V3PrefsKeys.tutorialSeen(uid, page.name), false);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> maybeStartFirstVisit({
    required String uid,
    required TutorialPage page,
    required List<TutorialStepSpec> steps,
  }) async {
    if (isActive || isModalOverlayOpen) return;
    final show = await shouldAutoShow(uid, page);
    if (!show || isActive || isModalOverlayOpen) return;
    await startPageTutorial(page, steps, uid: uid);
  }

  Future<void> startPageTutorial(
    TutorialPage page,
    List<TutorialStepSpec> steps, {
    String? uid,
  }) async {
    if (steps.isEmpty) return;
    _activePage = page;
    _activeUid = uid;
    _steps = List<TutorialStepSpec>.unmodifiable(steps);
    _currentIndex = 0;

    final validIdx = await _findNextMountedIndex(0);
    if (validIdx == null) {
      await _finish(playWinSound: false);
      return;
    }
    _currentIndex = validIdx;
    _syncTutorialServices();
    notifyListeners();
  }

  Future<void> nextStep() async {
    if (!isActive) return;
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playClickPop();
    final nextIdx = await _findNextMountedIndex(_currentIndex + 1);
    if (nextIdx == null) {
      await _finish(playWinSound: true);
      return;
    }
    _currentIndex = nextIdx;
    notifyListeners();
  }

  Future<void> skipPage() async {
    if (!isActive) return;
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playClickPop();
    await _finish(playWinSound: false);
  }

  Future<void> skipAll() async {
    if (!isActive) return;
    AudioHapticService.instance.unlockFromUserGesture();
    AudioHapticService.instance.playClickPop();
    final uid = _activeUid;
    if (uid != null && uid.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(V3PrefsKeys.tutorialSkippedAll(uid), true);
        for (final page in TutorialPage.values) {
          await prefs.setBool(V3PrefsKeys.tutorialSeen(uid, page.name), true);
        }
      } catch (_) {}
    }
    _activePage = null;
    _steps = const <TutorialStepSpec>[];
    _currentIndex = 0;
    _syncTutorialServices();
    notifyListeners();
  }

  Future<void> _finish({required bool playWinSound}) async {
    final page = _activePage;
    final uid = _activeUid;
    _activePage = null;
    _steps = const <TutorialStepSpec>[];
    _currentIndex = 0;
    _syncTutorialServices();
    notifyListeners();

    if (playWinSound) {
      AudioHapticService.instance.playQuestWin();
    }

    if (uid != null && uid.isNotEmpty && page != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(V3PrefsKeys.tutorialSeen(uid, page.name), true);
      } catch (_) {}
    }
  }

  Future<int?> _findNextMountedIndex(int startIndex) async {
    for (var i = startIndex; i < _steps.length; i++) {
      final ctx = _steps[i].targetKey.currentContext;
      if (ctx != null && ctx.mounted) {
        try {
          await Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 220),
            alignment: 0.4,
            curve: Curves.easeOut,
          );
        } catch (_) {}
        return i;
      }
    }
    return null;
  }
}

class TutorialSpotlightOverlay extends StatefulWidget {
  const TutorialSpotlightOverlay({
    super.key,
    required this.coordinator,
    this.allowedPages,
  });

  final TutorialCoordinator coordinator;
  final List<TutorialPage>? allowedPages;

  @override
  State<TutorialSpotlightOverlay> createState() =>
      _TutorialSpotlightOverlayState();
}

class _TutorialSpotlightOverlayState extends State<TutorialSpotlightOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ringController;

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ringController.dispose();
    super.dispose();
  }

  Rect? _resolveTargetRect(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final overlayBox = context.findRenderObject();
    if (overlayBox is! RenderBox) return null;
    final topLeft = renderObj.localToGlobal(Offset.zero, ancestor: overlayBox);
    return topLeft & renderObj.size;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.coordinator,
        _ringController,
      ]),
      builder: (context, _) {
        final step = widget.coordinator.currentStep;
        if (!widget.coordinator.isActiveForPages(widget.allowedPages) ||
            step == null) {
          return const SizedBox.shrink();
        }

        final palette = CalicoThemeRebuildScope.paletteOf(context);
        final rawRect = _resolveTargetRect(step.targetKey);
        final spotlightRect = rawRect?.inflate(8);
        final screenSize = MediaQuery.sizeOf(context);
        final placeBelow =
            spotlightRect == null ||
            spotlightRect.center.dy < screenSize.height * 0.55;
        final isLast =
            widget.coordinator.currentIndex >=
            widget.coordinator.totalSteps - 1;
        final topMax = math.max(72.0, screenSize.height - 250.0);
        final bottomMax = math.max(24.0, screenSize.height - 240.0);

        return Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ModalBarrier(
                    dismissible: false,
                    color: Colors.transparent,
                  ),
                ),
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.coordinator.nextStep(),
                    onDoubleTap: () {},
                    onLongPress: () {},
                    onPanStart: (_) {},
                    child: CustomPaint(
                      painter: _SpotlightScrimPainter(
                        spotlight: spotlightRect,
                        ringColor: palette.primary,
                        pulse: _ringController.value,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  top: placeBelow
                      ? (spotlightRect != null
                            ? (spotlightRect.bottom + 18).clamp(72.0, topMax)
                            : screenSize.height * 0.3)
                      : null,
                  bottom: !placeBelow
                      ? (screenSize.height - spotlightRect.top + 18).clamp(
                          24.0,
                          bottomMax,
                        )
                      : null,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(
                        CalicoGeometry.cardRadius,
                      ),
                      border: Border.all(color: palette.primary, width: 2.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.max(180.0, screenSize.height * 0.55),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CalicoMascotWidget(
                                  size: 48,
                                  isHappy: true,
                                  interactive: false,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Step ${widget.coordinator.currentIndex + 1} of ${widget.coordinator.totalSteps}',
                                        style: TextStyle(
                                          color: palette.primary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        step.title,
                                        style: TextStyle(
                                          color: palette.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              step.instruction,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      TextButton(
                                        onPressed: () =>
                                            widget.coordinator.skipAll(),
                                        child: Text(
                                          'Skip All',
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            widget.coordinator.skipPage(),
                                        child: Text(
                                          'Skip',
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  CalicoButton(
                                    label: isLast ? 'Got It' : 'Next',
                                    onPressed: () =>
                                        widget.coordinator.nextStep(),
                                    expanded: false,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.spotlight,
    required this.ringColor,
    required this.pulse,
  });

  final Rect? spotlight;
  final Color ringColor;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final scrimPaint = Paint()..color = Colors.black.withValues(alpha: 0.64);

    if (spotlight == null) {
      canvas.drawPath(full, scrimPaint);
      return;
    }

    final rrect = RRect.fromRectAndRadius(
      spotlight!,
      const Radius.circular(18),
    );
    final cutout = Path()..addRRect(rrect);
    final combined = Path.combine(PathOperation.difference, full, cutout);
    canvas.drawPath(combined, scrimPaint);

    final pulseRect = RRect.fromRectAndRadius(
      spotlight!.inflate(2 + pulse * 4),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      pulseRect,
      Paint()
        ..color = ringColor.withValues(alpha: 0.85 - pulse * 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.spotlight != spotlight ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.pulse != pulse;
  }
}
