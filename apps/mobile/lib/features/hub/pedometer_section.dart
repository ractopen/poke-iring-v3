import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';

import '../../core/contracts/v3_collections.dart';
import '../../core/services/audio_haptic_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_card.dart';

class PedometerSection extends StatefulWidget {
  const PedometerSection({
    super.key,
    required this.uid,
    required this.userDoc,
    this.firestore,
  });

  final String uid;
  final Map<String, dynamic> userDoc;
  final FirebaseFirestore? firestore;

  @override
  State<PedometerSection> createState() => _PedometerSectionState();
}

class _PedometerSectionState extends State<PedometerSection> {
  static const List<({int steps, int reward})> _milestones = [
    (steps: 1000, reward: 40),
    (steps: 3000, reward: 90),
    (steps: 5000, reward: 160),
  ];

  StreamSubscription<StepCount>? _stepSub;
  int? _baselineSteps;
  int _sessionSteps = 0;
  bool _pedometerUnsupported = kIsWeb;
  String? _claimingKey;

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _startPedometer();
    } else {
      _pedometerUnsupported = true;
    }
  }

  void _startPedometer() {
    try {
      _stepSub = Pedometer.stepCountStream.listen(
        (event) {
          if (!mounted) return;
          _baselineSteps ??= event.steps;
          final delta = (event.steps - _baselineSteps!).clamp(0, 200000);
          setState(() => _sessionSteps = delta);
        },
        onError: (_) {
          if (mounted) setState(() => _pedometerUnsupported = true);
        },
      );
    } catch (_) {
      _pedometerUnsupported = true;
    }
  }

  @override
  void dispose() {
    _stepSub?.cancel();
    super.dispose();
  }

  Future<void> _claimMilestone(int targetSteps, int reward) async {
    final key = 'steps_${_todayKey}_$targetSteps';
    setState(() => _claimingKey = key);
    try {
      await _db.collection(V3Collections.users).doc(widget.uid).set({
        'claimedQuests': FieldValue.arrayUnion([key]),
        'totalPawPoints': FieldValue.increment(reward),
        'spendablePoints': FieldValue.increment(reward),
        'seasonPawPoints': FieldValue.increment(reward),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      AudioHapticService.instance.playQuestWin();
    } catch (_) {
      AudioHapticService.instance.playError();
    } finally {
      if (mounted) setState(() => _claimingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final savedSteps = (widget.userDoc['dailySteps'] as num?)?.toInt() ?? 0;
    final currentSteps = savedSteps + _sessionSteps;
    final rawClaimed = widget.userDoc['claimedQuests'];
    final claimed = rawClaimed is List
        ? rawClaimed.map((e) => e.toString()).toSet()
        : <String>{};

    return CalicoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.directions_walk_rounded, color: palette.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pedometer Walk Rewards',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$currentSteps steps',
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_pedometerUnsupported)
            Text(
              'Hardware step sensor is unavailable on Web browsers; install the Android APK to stream live patrol steps.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            )
          else
            Text(
              'Walk while patrolling cat spots to unlock daily step milestones.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _milestones.map((m) {
              final key = 'steps_${_todayKey}_${m.steps}';
              final isClaimed = claimed.contains(key);
              final unlocked = currentSteps >= m.steps && !isClaimed;
              return CalicoButton(
                label: isClaimed
                    ? '${m.steps} Claimed'
                    : '${m.steps} (+${m.reward})',
                expanded: false,
                isLoading: _claimingKey == key,
                variant: unlocked
                    ? CalicoButtonVariant.primary
                    : CalicoButtonVariant.secondary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                onPressed: unlocked
                    ? () => _claimMilestone(m.steps, m.reward)
                    : null,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
