import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/v3_collections.dart';

class QueuedActionTypes {
  QueuedActionTypes._();

  static const String boopSighting = 'boop_sighting';
  static const String claimQuest = 'claim_quest';
  static const String arcadeAudit = 'arcade_audit';
  static const String journalEdit = 'journal_edit';
}

class QueuedAction {
  const QueuedAction({
    required this.id,
    required this.type,
    required this.targetId,
    required this.payload,
    required this.createdAtIso,
    this.attempts = 0,
  });

  final String id;
  final String type;
  final String targetId;
  final Map<String, dynamic> payload;
  final String createdAtIso;
  final int attempts;

  QueuedAction copyWith({
    String? id,
    String? type,
    String? targetId,
    Map<String, dynamic>? payload,
    String? createdAtIso,
    int? attempts,
  }) {
    return QueuedAction(
      id: id ?? this.id,
      type: type ?? this.type,
      targetId: targetId ?? this.targetId,
      payload: payload ?? this.payload,
      createdAtIso: createdAtIso ?? this.createdAtIso,
      attempts: attempts ?? this.attempts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type,
    'targetId': targetId,
    'payload': payload,
    'createdAtIso': createdAtIso,
    'attempts': attempts,
  };

  factory QueuedAction.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    final payload = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : <String, dynamic>{};
    return QueuedAction(
      id: (json['id'] as String?)?.trim() ?? '',
      type: (json['type'] as String?)?.trim() ?? '',
      targetId: (json['targetId'] as String?)?.trim() ?? '',
      payload: payload,
      createdAtIso: (json['createdAtIso'] as String?)?.trim() ?? '',
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    );
  }
}

class ActionQueueFlushResult {
  const ActionQueueFlushResult({
    required this.succeeded,
    required this.dropped,
    required this.remaining,
    this.skippedBecauseBusy = false,
  });

  final int succeeded;
  final int dropped;
  final int remaining;
  final bool skippedBecauseBusy;

  int get processed => succeeded + dropped;
}

class _InvalidQueuedActionException implements Exception {
  const _InvalidQueuedActionException(this.reason);

  final String reason;

  @override
  String toString() => 'InvalidQueuedActionException: $reason';
}

class ActionQueueService extends ChangeNotifier {
  ActionQueueService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static final ActionQueueService instance = ActionQueueService();

  static const Duration operationTimeout = Duration(seconds: 10);
  static const Set<String> permanentFirestoreErrorCodes = <String>{
    'permission-denied',
    'not-found',
    'invalid-argument',
    'already-exists',
  };

  final DateTime Function() _clock;
  final List<QueuedAction> _items = <QueuedAction>[];
  bool _loaded = false;
  bool _flushing = false;
  String? _inFlightActionId;

  List<QueuedAction> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get hasPending => _items.isNotEmpty;
  bool get isFlushing => _flushing;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(V3PrefsKeys.actionQueue);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _items
          ..clear()
          ..addAll(
            decoded.whereType<Map<String, dynamic>>().map(
              QueuedAction.fromJson,
            ),
          );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> enqueueAction({
    String? id,
    required String type,
    required String targetId,
    Map<String, dynamic> payload = const <String, dynamic>{},
  }) async {
    final now = _clock().toUtc();
    final resolvedId = (id != null && id.trim().isNotEmpty)
        ? id.trim()
        : '${type}_${targetId}_${now.microsecondsSinceEpoch}';
    await enqueue(
      QueuedAction(
        id: resolvedId,
        type: type,
        targetId: targetId,
        payload: Map<String, dynamic>.from(payload),
        createdAtIso: now.toIso8601String(),
      ),
    );
  }

  Future<void> enqueue(QueuedAction action) async {
    await load();
    var resolvedId = action.id.trim();
    if (resolvedId.isEmpty || resolvedId == _inFlightActionId) {
      resolvedId =
          '${action.type}_${action.targetId}_${_clock().toUtc().microsecondsSinceEpoch}_${_items.length}';
    }
    final normalized = resolvedId == action.id
        ? action
        : action.copyWith(id: resolvedId);

    _items.removeWhere(
      (item) =>
          item.id != _inFlightActionId &&
          (item.id == normalized.id ||
              (item.type == normalized.type &&
                  item.targetId == normalized.targetId)),
    );
    _items.add(normalized);

    notifyListeners();
    await _persist();
  }

  Future<void> removeById(String id) async {
    await load();
    _items.removeWhere((item) => item.id == id);
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _loaded = true;
    _items.clear();
    notifyListeners();
    await _persist();
  }

  Future<ActionQueueFlushResult> flush({
    required String uid,
    FirebaseFirestore? firestore,
  }) async {
    await load();
    if (_flushing) {
      return ActionQueueFlushResult(
        succeeded: 0,
        dropped: 0,
        remaining: _items.length,
        skippedBecauseBusy: true,
      );
    }

    final normalizedUid = uid.trim();
    if (normalizedUid.isEmpty || _items.isEmpty) {
      return ActionQueueFlushResult(
        succeeded: 0,
        dropped: 0,
        remaining: _items.length,
      );
    }

    FirebaseFirestore? db = firestore;
    if (db == null) {
      if (Firebase.apps.isEmpty) {
        return ActionQueueFlushResult(
          succeeded: 0,
          dropped: 0,
          remaining: _items.length,
        );
      }
      try {
        db = FirebaseFirestore.instance;
      } catch (_) {
        return ActionQueueFlushResult(
          succeeded: 0,
          dropped: 0,
          remaining: _items.length,
        );
      }
    }

    _flushing = true;
    notifyListeners();

    int succeeded = 0;
    int dropped = 0;
    final snapshot = List<QueuedAction>.from(_items);

    try {
      for (final action in snapshot) {
        _inFlightActionId = action.id;
        try {
          await _executeAction(db: db, uid: normalizedUid, action: action);
          _removeFlushedAction(action);
          succeeded += 1;
        } on _InvalidQueuedActionException {
          _removeFlushedAction(action);
          dropped += 1;
        } on FirebaseException catch (e) {
          final code = e.code.toLowerCase().trim();
          if (permanentFirestoreErrorCodes.contains(code)) {
            _removeFlushedAction(action);
            dropped += 1;
          } else {
            _incrementAttempts(action.id);
          }
        } catch (_) {
          _incrementAttempts(action.id);
        } finally {
          _inFlightActionId = null;
        }
      }

      await _persist();
      return ActionQueueFlushResult(
        succeeded: succeeded,
        dropped: dropped,
        remaining: _items.length,
      );
    } finally {
      _inFlightActionId = null;
      _flushing = false;
      notifyListeners();
    }
  }

  void _removeFlushedAction(QueuedAction flushed) {
    final idx = _items.indexWhere((item) => item.id == flushed.id);
    if (idx < 0) return;

    final current = _items[idx];
    if (current.createdAtIso != flushed.createdAtIso) {
      return;
    }

    _items.removeAt(idx);
  }

  void _incrementAttempts(String actionId) {
    final idx = _items.indexWhere((item) => item.id == actionId);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(attempts: _items[idx].attempts + 1);
    }
  }

  Future<void> _executeAction({
    required FirebaseFirestore db,
    required String uid,
    required QueuedAction action,
  }) async {
    switch (action.type) {
      case QueuedActionTypes.boopSighting:
        await _executeBoopSighting(db: db, uid: uid, action: action);
      case QueuedActionTypes.claimQuest:
        await _executeClaimQuest(db: db, uid: uid, action: action);
      case QueuedActionTypes.arcadeAudit:
        await _executeArcadeAudit(db: db, uid: uid, action: action);
      case QueuedActionTypes.journalEdit:
        await _executeJournalEdit(db: db, action: action);
      default:
        throw _InvalidQueuedActionException(
          'Unknown action type ${action.type}',
        );
    }
  }

  Future<void> _executeBoopSighting({
    required FirebaseFirestore db,
    required String uid,
    required QueuedAction action,
  }) async {
    final sightingId = action.targetId.trim();
    if (sightingId.isEmpty) {
      throw const _InvalidQueuedActionException('Missing sightingId');
    }

    final sightingRef = db.collection(V3Collections.sightings).doc(sightingId);
    final booperRef = db.collection(V3Collections.users).doc(uid);

    await db
        .runTransaction((tx) async {
          final snap = await tx.get(sightingRef);
          if (!snap.exists) {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'not-found',
              message: 'Sighting $sightingId does not exist.',
            );
          }

          final data = snap.data() ?? const <String, dynamic>{};
          final ownerId =
              (data['userId'] as String?)?.trim() ??
              (action.payload['ownerId'] as String?)?.trim() ??
              '';
          if (ownerId == uid) {
            throw const _InvalidQueuedActionException(
              'Cannot boop own sighting',
            );
          }

          final rawBoopedBy = data['boopedBy'];
          final boopedBy = rawBoopedBy is List
              ? rawBoopedBy.map((e) => e.toString()).toSet()
              : <String>{};
          if (boopedBy.contains(uid)) {
            return;
          }

          tx.update(sightingRef, <String, dynamic>{
            'boopsCount': FieldValue.increment(1),
            'boopedBy': FieldValue.arrayUnion(<String>[uid]),
          });

          if (ownerId.isNotEmpty) {
            final ownerRef = db.collection(V3Collections.users).doc(ownerId);
            tx.update(ownerRef, <String, dynamic>{
              'totalPawPoints': FieldValue.increment(5),
              'spendablePoints': FieldValue.increment(5),
            });
          }

          tx.update(booperRef, <String, dynamic>{
            'totalBoopsGiven': FieldValue.increment(1),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        })
        .timeout(operationTimeout);
  }

  Future<void> _executeClaimQuest({
    required FirebaseFirestore db,
    required String uid,
    required QueuedAction action,
  }) async {
    final questId = action.targetId.trim();
    if (questId.isEmpty) {
      throw const _InvalidQueuedActionException('Missing questId');
    }
    final rewardPts =
        (action.payload['rewardPawPoints'] as num?)?.toInt() ?? 30;
    if (rewardPts <= 0) {
      throw const _InvalidQueuedActionException('Invalid rewardPawPoints');
    }

    final userRef = db.collection(V3Collections.users).doc(uid);
    await db
        .runTransaction((tx) async {
          final snap = await tx.get(userRef);
          final data = snap.data() ?? const <String, dynamic>{};
          final rawClaimed = data['claimedQuests'];
          final claimed = rawClaimed is List
              ? rawClaimed.map((e) => e.toString()).toSet()
              : <String>{};
          if (claimed.contains(questId)) {
            return;
          }

          tx.set(userRef, <String, dynamic>{
            'claimedQuests': FieldValue.arrayUnion(<String>[questId]),
            'totalPawPoints': FieldValue.increment(rewardPts),
            'spendablePoints': FieldValue.increment(rewardPts),
            'seasonPawPoints': FieldValue.increment(rewardPts),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        })
        .timeout(operationTimeout);
  }

  Future<void> _executeArcadeAudit({
    required FirebaseFirestore db,
    required String uid,
    required QueuedAction action,
  }) async {
    final sightingId = action.targetId.trim();
    if (sightingId.isEmpty) {
      throw const _InvalidQueuedActionException('Missing sightingId');
    }
    final isReyal = action.payload['isReyal'] == true;
    final rewardPts = (action.payload['rewardPoints'] as num?)?.toInt() ?? 5;

    final sightingRef = db.collection(V3Collections.sightings).doc(sightingId);
    final userRef = db.collection(V3Collections.users).doc(uid);

    await db
        .runTransaction((tx) async {
          final snap = await tx.get(sightingRef);
          if (!snap.exists) {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'not-found',
              message: 'Sighting $sightingId does not exist.',
            );
          }

          final data = snap.data() ?? const <String, dynamic>{};
          final verifiedBy = data['verifiedByUsers'] is List
              ? (data['verifiedByUsers'] as List)
                    .map((e) => e.toString())
                    .toSet()
              : <String>{};
          final rejectedBy = data['rejectedByUsers'] is List
              ? (data['rejectedByUsers'] as List)
                    .map((e) => e.toString())
                    .toSet()
              : <String>{};

          if (verifiedBy.contains(uid) || rejectedBy.contains(uid)) {
            return;
          }

          if (isReyal) {
            tx.update(sightingRef, <String, dynamic>{
              'humanUpvotes': FieldValue.increment(1),
              'verifiedByUsers': FieldValue.arrayUnion(<String>[uid]),
            });
          } else {
            tx.update(sightingRef, <String, dynamic>{
              'humanDownvotes': FieldValue.increment(1),
              'rejectedByUsers': FieldValue.arrayUnion(<String>[uid]),
            });
          }

          tx.set(userRef, <String, dynamic>{
            'totalPawPoints': FieldValue.increment(rewardPts),
            'spendablePoints': FieldValue.increment(rewardPts),
            'seasonPawPoints': FieldValue.increment(rewardPts),
            'totalAudits': FieldValue.increment(1),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        })
        .timeout(operationTimeout);
  }

  Future<void> _executeJournalEdit({
    required FirebaseFirestore db,
    required QueuedAction action,
  }) async {
    final sightingId = action.targetId.trim();
    if (sightingId.isEmpty) {
      throw const _InvalidQueuedActionException('Missing sightingId');
    }

    final nickname = (action.payload['nickname'] as String?)?.trim() ?? '';
    final notes = (action.payload['notes'] as String?)?.trim() ?? '';

    await db
        .collection(V3Collections.sightings)
        .doc(sightingId)
        .update(<String, dynamic>{
          'nickname': nickname,
          'notes': notes,
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .timeout(operationTimeout);
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_items.map((e) => e.toJson()).toList());
      await prefs.setString(V3PrefsKeys.actionQueue, payload);
    } catch (_) {}
  }
}
