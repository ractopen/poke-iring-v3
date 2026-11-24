import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pokeiring/core/contracts/v3_catalogs.dart';
import 'package:pokeiring/core/contracts/v3_collections.dart';
import 'package:pokeiring/core/services/action_queue_service.dart';
import 'package:pokeiring/core/services/remote_config_service.dart';
import 'package:pokeiring/features/auth/bootstrap_gate_evaluator.dart';

// ignore: subtype_of_sealed_class
class _FakeDocSnap implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocSnap(this.id, this._data);

  @override
  final String id;
  final Map<String, dynamic>? _data;

  @override
  bool get exists => _data != null;

  @override
  Map<String, dynamic>? data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _FakeDocRef implements DocumentReference<Map<String, dynamic>> {
  _FakeDocRef(this.collectionPath, this.id, this._db);

  final String collectionPath;
  @override
  final String id;
  final _FakeActionFirestore _db;

  Map<String, dynamic>? get _record => _db.store[collectionPath]?[id];

  void _checkError(String op) {
    final err = _db.errorForDoc['$collectionPath/$id'];
    if (err != null) {
      throw err;
    }
    final opErr = _db.errorForOp[op];
    if (opErr != null) {
      throw opErr;
    }
  }

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    _checkError('get');
    return _FakeDocSnap(id, _record);
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    _checkError('update');
    if (_record == null) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'not-found',
        message: 'Document $collectionPath/$id not found.',
      );
    }
    final casted = <String, dynamic>{
      for (final entry in data.entries) entry.key.toString(): entry.value,
    };
    _db.applyWrite(collectionPath, id, casted, merge: true);
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    _checkError('set');
    _db.applyWrite(collectionPath, id, data, merge: options?.merge ?? false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _FakeColRef implements CollectionReference<Map<String, dynamic>> {
  _FakeColRef(this.collectionPath, this._db);

  final String collectionPath;
  final _FakeActionFirestore _db;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    final docId = path ?? 'auto';
    return _FakeDocRef(collectionPath, docId, _db);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTx implements Transaction {
  _FakeTx(this._db);

  final _FakeActionFirestore _db;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    return documentReference.get();
  }

  @override
  Transaction update(
    DocumentReference<Object?> documentReference,
    Map<String, dynamic> data,
  ) {
    final ref = documentReference as _FakeDocRef;
    final err = _db.errorForDoc['${ref.collectionPath}/${ref.id}'];
    if (err != null) throw err;
    _db.applyWrite(ref.collectionPath, ref.id, data, merge: true);
    return this;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    final ref = documentReference as _FakeDocRef;
    final err = _db.errorForDoc['${ref.collectionPath}/${ref.id}'];
    if (err != null) throw err;
    _db.applyWrite(
      ref.collectionPath,
      ref.id,
      Map<String, dynamic>.from(data as Map),
      merge: options?.merge ?? false,
    );
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeActionFirestore implements FirebaseFirestore {
  final Map<String, Map<String, Map<String, dynamic>>> store =
      <String, Map<String, Map<String, dynamic>>>{
        V3Collections.users: <String, Map<String, dynamic>>{},
        V3Collections.sightings: <String, Map<String, dynamic>>{},
      };

  final Map<String, Object> errorForDoc = <String, Object>{};
  final Map<String, Object> errorForOp = <String, Object>{};
  final List<Map<String, dynamic>> writeLog = <Map<String, dynamic>>[];

  void applyWrite(
    String collectionPath,
    String docId,
    Map<String, dynamic> data, {
    required bool merge,
  }) {
    final col = store.putIfAbsent(
      collectionPath,
      () => <String, Map<String, dynamic>>{},
    );
    final target = merge
        ? Map<String, dynamic>.from(col[docId] ?? const <String, dynamic>{})
        : <String, dynamic>{};

    for (final entry in data.entries) {
      target[entry.key] = entry.value;
    }
    col[docId] = target;
    writeLog.add(<String, dynamic>{
      'path': '$collectionPath/$docId',
      'data': Map<String, dynamic>.from(data),
    });
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return _FakeColRef(collectionPath, this);
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final tx = _FakeTx(this);
    return transactionHandler(tx);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ActionQueueService.instance.clear();
  });

  group('ActionQueueService v3 queue, deduplication & error handling', () {
    test('enqueues 4 v3 action types under v3_action_queue, deduplicates by (type, targetId), and persists', () async {
      expect(QueuedActionTypes.boopSighting, 'boop_sighting');
      expect(QueuedActionTypes.claimQuest, 'claim_quest');
      expect(QueuedActionTypes.arcadeAudit, 'arcade_audit');
      expect(QueuedActionTypes.journalEdit, 'journal_edit');
      expect(V3PrefsKeys.actionQueue, 'v3_action_queue');

      var tick = 0;
      final queue = ActionQueueService(
        clock: () => DateTime.utc(2026, 11, 20, 10, 0, tick++),
      );

      await queue.enqueueAction(
        type: QueuedActionTypes.boopSighting,
        targetId: 'sight_1',
        payload: const <String, dynamic>{'ownerId': 'owner_1'},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.boopSighting,
        targetId: 'sight_1',
        payload: const <String, dynamic>{'ownerId': 'owner_1'},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.claimQuest,
        targetId: 'quest_daily_1',
        payload: const <String, dynamic>{'rewardPawPoints': 30},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.claimQuest,
        targetId: 'quest_daily_1',
        payload: const <String, dynamic>{'rewardPawPoints': 45},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.arcadeAudit,
        targetId: 'sight_2',
        payload: const <String, dynamic>{'isReyal': true, 'rewardPoints': 5},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.journalEdit,
        targetId: 'sight_3',
        payload: const <String, dynamic>{
          'nickname': 'Mochi',
          'notes': 'By the gate',
        },
      );

      expect(queue.count, 4);

      final questItem = queue.items.firstWhere(
        (a) => a.type == QueuedActionTypes.claimQuest,
      );
      expect(questItem.payload['rewardPawPoints'], 45);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(V3PrefsKeys.actionQueue), isNotNull);

      final reloaded = ActionQueueService();
      await reloaded.load();
      expect(reloaded.count, 4);
      expect(reloaded.items.map((a) => a.type).toSet(), <String>{
        QueuedActionTypes.boopSighting,
        QueuedActionTypes.claimQuest,
        QueuedActionTypes.arcadeAudit,
        QueuedActionTypes.journalEdit,
      });
    });

    test('flush writes to v3_ collections, drops permanent & unknown errors, and retains transient errors', () async {
      final fakeDb = _FakeActionFirestore();
      fakeDb.store[V3Collections.users]!['u_1'] = <String, dynamic>{
        'claimedQuests': <String>[],
      };
      fakeDb.store[V3Collections.users]!['owner_1'] = <String, dynamic>{};
      fakeDb.store[V3Collections.sightings]!['sight_ok'] = <String, dynamic>{
        'userId': 'owner_1',
        'boopedBy': <String>[],
      };
      fakeDb.store[V3Collections.sightings]!['sight_perm_denied'] =
          <String, dynamic>{'userId': 'owner_1'};
      fakeDb.store[V3Collections.sightings]!['sight_transient'] =
          <String, dynamic>{'userId': 'owner_1'};

      fakeDb.errorForDoc['${V3Collections.sightings}/sight_perm_denied'] =
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'Denied',
          );
      fakeDb.errorForDoc['${V3Collections.sightings}/sight_transient'] =
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'unavailable',
            message: 'Offline',
          );

      final queue = ActionQueueService();
      await queue.enqueueAction(
        type: QueuedActionTypes.boopSighting,
        targetId: 'sight_ok',
        payload: const <String, dynamic>{'ownerId': 'owner_1'},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.claimQuest,
        targetId: 'q_daily_1',
        payload: const <String, dynamic>{'rewardPawPoints': 30},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.arcadeAudit,
        targetId: 'sight_missing',
        payload: const <String, dynamic>{'isReyal': true},
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.journalEdit,
        targetId: 'sight_perm_denied',
        payload: const <String, dynamic>{'nickname': 'Denied', 'notes': ''},
      );
      await queue.enqueueAction(
        type: 'unsupported_legacy_action',
        targetId: 'u_1',
      );
      await queue.enqueueAction(
        type: QueuedActionTypes.journalEdit,
        targetId: 'sight_transient',
        payload: const <String, dynamic>{'nickname': 'Retry', 'notes': ''},
      );

      final res = await queue.flush(uid: 'u_1', firestore: fakeDb);
      expect(res.succeeded, 2);
      expect(res.dropped, 3);
      expect(res.remaining, 1);
      expect(queue.count, 1);
      expect(queue.items.single.targetId, 'sight_transient');
      expect(queue.items.single.attempts, 1);

      expect(
        fakeDb.writeLog.every(
          (entry) => (entry['path'] as String).startsWith('v3_'),
        ),
        isTrue,
      );
    });
  });

  group('BootstrapGateEvaluator false-offline fix & RemoteConfigService REST fallback', () {
    test('never flags permission-denied, not-found, or non-offline Firestore codes as offline', () {
      for (final code in const <String>[
        'permission-denied',
        'not-found',
        'invalid-argument',
        'already-exists',
        'failed-precondition',
        'unauthenticated',
      ]) {
        final err = FirebaseException(
          plugin: 'cloud_firestore',
          code: code,
          message: 'Non-offline $code',
        );
        expect(
          BootstrapGateEvaluator.isGenuineOfflineError(err),
          isFalse,
          reason: 'Code $code must NOT trigger offline banner',
        );
        expect(
          BootstrapGateEvaluator.resolveOfflineFromConnectivity(
            isConnected: true,
            lastError: err,
          ),
          isFalse,
        );
      }
    });

    test(
      'flags genuine connectivity loss and transport failures as offline',
      () {
        expect(
          BootstrapGateEvaluator.resolveOfflineFromConnectivity(
            isConnected: false,
          ),
          isTrue,
        );
        expect(
          BootstrapGateEvaluator.isGenuineOfflineError(
            TimeoutException('timed out'),
          ),
          isTrue,
        );
        expect(
          BootstrapGateEvaluator.isGenuineOfflineError(
            const SocketException('No route to host'),
          ),
          isTrue,
        );
        expect(
          BootstrapGateEvaluator.isGenuineOfflineError(
            const RemoteConfigException('network error'),
          ),
          isTrue,
        );
        for (final code in const <String>[
          'unavailable',
          'network-request-failed',
          'deadline-exceeded',
        ]) {
          final err = FirebaseException(
            plugin: 'cloud_firestore',
            code: code,
            message: 'Offline $code',
          );
          expect(BootstrapGateEvaluator.isGenuineOfflineError(err), isTrue);
          expect(
            BootstrapGateEvaluator.resolveOfflineFromConnectivity(
              isConnected: true,
              lastError: err,
            ),
            isTrue,
          );
        }
      },
    );

    test('RemoteConfigService REST fetchConfig falls back cleanly on 403/404 without throwing offline', () async {
      expect(
        RemoteConfigService.restDocumentUrl,
        'https://firestore.googleapis.com/v1/projects/poke-iring/databases/(default)/documents/v3_app_config/global',
      );

      final notFoundClient = MockClient(
        (_) async => http.Response('{"error":{"code":404}}', 404),
      );
      final cfg404 = await RemoteConfigService.instance.fetchConfig(
        httpClient: notFoundClient,
      );
      expect(cfg404.minAppVersion, '3.0.0');
      expect(cfg404.maintenanceMode, isFalse);

      final forbiddenClient = MockClient(
        (_) async => http.Response('{"error":{"code":403}}', 403),
      );
      final cfg403 = await RemoteConfigService.instance.fetchConfig(
        httpClient: forbiddenClient,
      );
      expect(cfg403.minAppVersion, '3.0.0');
      expect(cfg403.notificationsEnabled, isTrue);

      final unavailableClient = MockClient(
        (_) async => http.Response('Service Unavailable', 503),
      );
      await expectLater(
        RemoteConfigService.instance.fetchConfig(httpClient: unavailableClient),
        throwsA(isA<RemoteConfigException>()),
      );
    });

    test('evaluates bootstrap gate precedence accurately', () {
      const baseConfig = AppConfigSnapshot(
        maintenanceMode: false,
        minAppVersion: '3.0.0',
        doublePointsGlobal: false,
        isBroadcastActive: false,
        broadcastBanner: '',
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: const AppConfigSnapshot(
            maintenanceMode: true,
            minAppVersion: '3.0.0',
            doublePointsGlobal: false,
            isBroadcastActive: false,
            broadcastBanner: '',
          ),
          currentVersion: '3.0.0',
          isSignedIn: true,
          emailVerified: true,
        ).outcome,
        BootstrapGateOutcome.maintenance,
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: baseConfig,
          currentVersion: '2.9.0',
          isSignedIn: true,
          emailVerified: true,
        ).outcome,
        BootstrapGateOutcome.updateRequired,
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: baseConfig,
          currentVersion: '3.0.0',
          isSignedIn: false,
          emailVerified: false,
        ).outcome,
        BootstrapGateOutcome.signedOut,
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: baseConfig,
          currentVersion: '3.0.0',
          isSignedIn: true,
          emailVerified: false,
        ).outcome,
        BootstrapGateOutcome.emailUnverified,
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: baseConfig,
          currentVersion: '3.0.0',
          isSignedIn: true,
          emailVerified: true,
          accountStatus: 'banned',
        ).outcome,
        BootstrapGateOutcome.lockedOut,
      );

      expect(
        BootstrapGateEvaluator.evaluate(
          config: baseConfig,
          currentVersion: '3.0.0',
          isSignedIn: true,
          emailVerified: true,
          accountStatus: 'active',
        ).outcome,
        BootstrapGateOutcome.ready,
      );
    });
  });
}
