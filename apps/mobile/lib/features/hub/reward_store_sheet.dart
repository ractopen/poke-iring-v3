import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/contracts/v3_catalogs.dart';
import '../../core/contracts/v3_collections.dart';
import '../../core/services/audio_haptic_service.dart';
import '../../core/theme/calico_theme_controller.dart';
import '../../core/tutorial/tutorial_coordinator.dart';
import '../../core/widgets/calico_button.dart';
import '../../core/widgets/calico_card.dart';

class RewardStoreSheet extends StatefulWidget {
  const RewardStoreSheet({
    super.key,
    required this.uid,
    required this.userDoc,
    this.firestore,
  });

  final String uid;
  final Map<String, dynamic> userDoc;
  final FirebaseFirestore? firestore;

  static Future<void> show(
    BuildContext context, {
    required String uid,
    Map<String, dynamic> userDoc = const <String, dynamic>{},
    FirebaseFirestore? firestore,
  }) async {
    TutorialCoordinator.instance.beginModalOverlay();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RewardStoreSheet(
            uid: uid,
            userDoc: userDoc,
            firestore: firestore,
          ),
        ),
      );
    } finally {
      TutorialCoordinator.instance.endModalOverlay();
    }
  }

  @override
  State<RewardStoreSheet> createState() => _RewardStoreSheetState();
}

class _RewardStoreSheetState extends State<RewardStoreSheet> {
  String? _buyingId;
  bool _activatingClub = false;
  late int _spendablePoints;
  late int _totalPoints;
  late bool _clubActive;
  late Set<String> _unlockedItems;
  late String _activeBorderId;
  late String _activeTitle;
  late String _activeStickerFrame;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _syncFromMap(widget.userDoc);
    if (widget.firestore != null || Firebase.apps.isNotEmpty) {
      try {
        _userSub = _db
            .collection(V3Collections.users)
            .doc(widget.uid)
            .snapshots()
            .listen((snap) {
              if (!mounted || !snap.exists) return;
              final data = snap.data();
              if (data != null) {
                setState(() => _syncFromMap(data));
              }
            });
      } catch (_) {}
    }
  }

  void _syncFromMap(Map<String, dynamic> data) {
    _spendablePoints = (data['spendablePoints'] as num?)?.toInt() ?? 0;
    _totalPoints = (data['totalPawPoints'] as num?)?.toInt() ?? 0;
    _clubActive = data['felineClubActive'] == true;
    final rawUnlocked = data['unlockedItems'];
    _unlockedItems = rawUnlocked is List
        ? rawUnlocked.map((e) => e.toString()).toSet()
        : <String>{};
    _activeBorderId = (data['activeBorderId'] as String?) ?? '';
    _activeTitle = (data['activeTitle'] as String?) ?? '';
    _activeStickerFrame = (data['activeStickerFrame'] as String?) ?? '';
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  Future<void> _purchaseItem(RewardStoreItem item) async {
    if (_spendablePoints < item.price) {
      AudioHapticService.instance.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Need ${item.price - _spendablePoints} more spendable Paw Points.',
          ),
        ),
      );
      return;
    }

    setState(() => _buyingId = item.id);
    try {
      final userRef = _db.collection(V3Collections.users).doc(widget.uid);
      await _db.runTransaction((tx) async {
        final snap = await tx.get(userRef);
        final data = snap.data() ?? const <String, dynamic>{};
        final currentSpendable =
            (data['spendablePoints'] as num?)?.toInt() ?? 0;
        if (currentSpendable < item.price) {
          throw StateError('Insufficient spendable points.');
        }

        final updates = <String, dynamic>{
          'spendablePoints': FieldValue.increment(-item.price),
          'unlockedItems': FieldValue.arrayUnion([item.id]),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (item.category == 'border') {
          updates['activeBorderId'] = item.id;
        } else if (item.category == 'title') {
          updates['activeTitle'] = item.name;
        } else if (item.category == 'stickerFrame') {
          updates['activeStickerFrame'] = item.id;
        }
        tx.set(userRef, updates, SetOptions(merge: true));
      });

      AudioHapticService.instance.playQuestWin();
      if (mounted) {
        setState(() {
          _spendablePoints = (_spendablePoints - item.price).clamp(0, 9999999);
          _unlockedItems.add(item.id);
          if (item.category == 'border') {
            _activeBorderId = item.id;
          } else if (item.category == 'title') {
            _activeTitle = item.name;
          } else if (item.category == 'stickerFrame') {
            _activeStickerFrame = item.id;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unlocked and equipped ${item.name}!')),
        );
      }
    } catch (_) {
      AudioHapticService.instance.playError();
    } finally {
      if (mounted) setState(() => _buyingId = null);
    }
  }

  Future<void> _equipItem(RewardStoreItem item) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (item.category == 'border') {
      updates['activeBorderId'] = item.id;
    } else if (item.category == 'title') {
      updates['activeTitle'] = item.name;
    } else if (item.category == 'stickerFrame') {
      updates['activeStickerFrame'] = item.id;
    }
    await _db
        .collection(V3Collections.users)
        .doc(widget.uid)
        .set(updates, SetOptions(merge: true));
    AudioHapticService.instance.playCoin();
    if (mounted) {
      setState(() {
        if (item.category == 'border') {
          _activeBorderId = item.id;
        } else if (item.category == 'title') {
          _activeTitle = item.name;
        } else if (item.category == 'stickerFrame') {
          _activeStickerFrame = item.id;
        }
      });
    }
  }

  bool _isEquipped(RewardStoreItem item) {
    if (item.category == 'border') return _activeBorderId == item.id;
    if (item.category == 'title') return _activeTitle == item.name;
    if (item.category == 'stickerFrame') return _activeStickerFrame == item.id;
    return false;
  }

  Future<void> _approveFelineClubOneTap() async {
    if (_clubActive || _activatingClub) return;
    setState(() => _activatingClub = true);
    try {
      final epoch = DateTime.now().millisecondsSinceEpoch;
      await _db.collection(V3Collections.users).doc(widget.uid).set({
        'felineClubActive': true,
        'felineClubSandboxRef': 'ONETAP_CLUB_$epoch',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      AudioHapticService.instance.playQuestWin();
      if (mounted) {
        setState(() => _clubActive = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Welcome to Feline Club! +15% Paw Points active.'),
          ),
        );
      }
    } catch (_) {
      AudioHapticService.instance.playError();
    } finally {
      if (mounted) setState(() => _activatingClub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = CalicoThemeRebuildScope.paletteOf(context);
    final spendable = _spendablePoints;
    final total = _totalPoints;
    final clubActive = _clubActive;
    final unlocked = _unlockedItems;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Reward Store & Feline Club')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CalicoCard(
              useAltSurface: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$spendable Spendable Pts',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Lifetime Rank Points: $total (never spent)',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            CalicoCard(
              borderColor: palette.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clubActive ? 'Feline Club Active' : 'Join Feline Club',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    clubActive
                        ? 'Enjoy +15% Paw Points per scan, HD Vault storage, and your Feline Club badge.'
                        : 'Unlock +15% scan multiplier, HD RAW Vault, and Feline Club badge in one tap.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  CalicoButton(
                    label: clubActive
                        ? 'Membership Active'
                        : 'One-Tap Approve Feline Club',
                    icon: Icons.workspace_premium_rounded,
                    isLoading: _activatingClub,
                    onPressed: clubActive ? null : _approveFelineClubOneTap,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Explorer Cosmetics',
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ...V3Catalogs.rewardStoreItems.map((item) {
              final isUnlocked = unlocked.contains(item.id);
              final isEquipped = _isEquipped(item);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CalicoCard(
                  child: Row(
                    children: [
                      if (item.assetKey != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Image.asset(
                            item.assetKey!,
                            width: 44,
                            height: 44,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.pets_rounded,
                              color: palette.primary,
                              size: 32,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.description,
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      CalicoButton(
                        label: isEquipped
                            ? 'Equipped'
                            : (isUnlocked ? 'Equip' : '${item.price} Pts'),
                        expanded: false,
                        isLoading: _buyingId == item.id,
                        variant: isUnlocked
                            ? CalicoButtonVariant.secondary
                            : CalicoButtonVariant.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        onPressed: isEquipped
                            ? null
                            : () => isUnlocked
                                  ? _equipItem(item)
                                  : _purchaseItem(item),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
