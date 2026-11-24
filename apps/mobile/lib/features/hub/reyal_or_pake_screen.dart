import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/contracts/v3_collections.dart';
import '../../core/services/action_queue_service.dart';
import '../../core/services/audio_haptic_service.dart';
import '../../core/services/inactivity_notification_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_card.dart';
import '../../core/widgets/cat_empty_state.dart';
import '../scanner/domain/entities/cat_sighting.dart';

class ReyalOrPakeScreen extends StatefulWidget {
  const ReyalOrPakeScreen({super.key, required this.uid, this.firestore});

  final String uid;
  final FirebaseFirestore? firestore;

  @override
  State<ReyalOrPakeScreen> createState() => _ReyalOrPakeScreenState();
}

class _ReyalOrPakeScreenState extends State<ReyalOrPakeScreen> {
  final Set<String> _votedIds = <String>{};
  bool _submitting = false;

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    AudioHapticService.instance.setBgmTrack(BgmTrack.arcadeHype);
  }

  @override
  void dispose() {
    AudioHapticService.instance.setBgmTrack(BgmTrack.calicoWalk);
    super.dispose();
  }

  Future<void> _submitAudit({
    required CatSighting sighting,
    required bool isReyal,
  }) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    InactivityNotificationService.instance.markActive();

    try {
      final batch = _db.batch();
      final sightingRef = _db
          .collection(V3Collections.sightings)
          .doc(sighting.id);
      final userRef = _db.collection(V3Collections.users).doc(widget.uid);

      if (isReyal) {
        batch.update(sightingRef, <String, dynamic>{
          'humanUpvotes': FieldValue.increment(1),
          'verifiedByUsers': FieldValue.arrayUnion([widget.uid]),
        });
      } else {
        batch.update(sightingRef, <String, dynamic>{
          'humanDownvotes': FieldValue.increment(1),
          'rejectedByUsers': FieldValue.arrayUnion([widget.uid]),
        });
      }

      batch.set(userRef, <String, dynamic>{
        'totalPawPoints': FieldValue.increment(5),
        'spendablePoints': FieldValue.increment(5),
        'seasonPawPoints': FieldValue.increment(5),
        'totalAudits': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit().timeout(ActionQueueService.operationTimeout);

      AudioHapticService.instance.playBoop();
      AudioHapticService.instance.playCoin();
      if (mounted) {
        setState(() {
          _votedIds.add(sighting.id);
          _submitting = false;
        });
      }
    } on FirebaseException catch (e) {
      final code = e.code.toLowerCase().trim();
      if (ActionQueueService.permanentFirestoreErrorCodes.contains(code)) {
        AudioHapticService.instance.playError();
        if (mounted) {
          setState(() {
            _votedIds.add(sighting.id);
            _submitting = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sighting unavailable for voting (${e.message ?? code}).',
              ),
            ),
          );
        }
        return;
      }
      await _enqueueOfflineVote(sighting: sighting, isReyal: isReyal);
    } catch (_) {
      await _enqueueOfflineVote(sighting: sighting, isReyal: isReyal);
    }
  }

  Future<void> _enqueueOfflineVote({
    required CatSighting sighting,
    required bool isReyal,
  }) async {
    await ActionQueueService.instance.enqueueAction(
      type: QueuedActionTypes.arcadeAudit,
      targetId: sighting.id,
      payload: <String, dynamic>{'isReyal': isReyal, 'rewardPoints': 5},
    );
    AudioHapticService.instance.playBoop();
    AudioHapticService.instance.playCoin();
    if (mounted) {
      setState(() {
        _votedIds.add(sighting.id);
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Offline: vote queued and will sync automatically (+5 Pts).',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Reyal or Pake')),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db
              .collection(V3Collections.sightings)
              .orderBy('createdAt', descending: true)
              .limit(60)
              .snapshots(),
          builder: (context, snapshot) {
            final queue = (snapshot.data?.docs ?? const [])
                .map((d) {
                  final map = Map<String, dynamic>.from(d.data());
                  map['id'] = d.id;
                  if (map['createdAt'] is Timestamp) {
                    map['createdAt'] = (map['createdAt'] as Timestamp)
                        .toDate()
                        .toIso8601String();
                  }
                  return CatSighting.fromMap(map);
                })
                .where(
                  (s) =>
                      s.userId != widget.uid &&
                      !_votedIds.contains(s.id) &&
                      !s.verifiedByUsers.contains(widget.uid) &&
                      !s.rejectedByUsers.contains(widget.uid),
                )
                .toList(growable: false);

            if (queue.isEmpty) {
              return const CatEmptyState(
                title: 'All Caught Up!',
                subtitle: 'No unverified community sightings left to judge right now. Check back after more cats are pinned.',
              );
            }

            final current = queue.first;
            return Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Is this a real live domestic cat? Earn +5 Paw Points per judgment.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Dismissible(
                      key: ValueKey(current.id),
                      onDismissed: (dir) {
                        _submitAudit(
                          sighting: current,
                          isReyal: dir == DismissDirection.startToEnd,
                        );
                      },
                      child: CalicoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: current.photoUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: current.photoUrl,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => Center(
                                          child: Icon(
                                            Icons.pets_rounded,
                                            size: 54,
                                            color: palette.primary,
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Icon(
                                          Icons.pets_rounded,
                                          size: 54,
                                          color: palette.primary,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${current.breed} • ${current.coatPattern}',
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Spotted by ${current.authorName}',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: CalicoButton(
                          label: 'Pake (Fake)',
                          variant: CalicoButtonVariant.danger,
                          icon: Icons.close_rounded,
                          isLoading: _submitting,
                          onPressed: () =>
                              _submitAudit(sighting: current, isReyal: false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CalicoButton(
                          label: 'Reyal (Real)',
                          icon: Icons.check_rounded,
                          isLoading: _submitting,
                          onPressed: () =>
                              _submitAudit(sighting: current, isReyal: true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
