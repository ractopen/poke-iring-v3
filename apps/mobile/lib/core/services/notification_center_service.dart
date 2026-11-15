import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../contracts/v3_collections.dart';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.createdAt,
    required this.read,
    required this.source,
  });

  final String id;
  final String title;
  final String body;
  final String category;
  final DateTime createdAt;
  final bool read;
  final String source;

  AppNotificationItem copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    DateTime? createdAt,
    bool? read,
    String? source,
  }) {
    return AppNotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      read: read ?? this.read,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'read': read,
    'source': source,
  };

  Map<String, dynamic> toFirestoreMap() => <String, dynamic>{
    'id': id,
    'title': title,
    'body': body,
    'category': category,
    'createdAt': Timestamp.fromDate(createdAt.toUtc()),
    'createdAtIso': createdAt.toUtc().toIso8601String(),
    'read': read,
    'source': source,
  };

  static DateTime _parseDateTime(dynamic raw, {DateTime? fallback}) {
    if (raw is Timestamp) {
      return raw.toDate().toUtc();
    }
    if (raw is DateTime) {
      return raw.toUtc();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed.toUtc();
    }
    return (fallback ?? DateTime.now()).toUtc();
  }

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    return AppNotificationItem(
      id: id.isNotEmpty ? id : 'notif_${DateTime.now().microsecondsSinceEpoch}',
      title: (json['title'] as String?)?.trim() ?? 'Poke: Iring Alert',
      body: (json['body'] as String?)?.trim() ?? '',
      category: (json['category'] as String?)?.trim().isNotEmpty == true
          ? (json['category'] as String).trim()
          : 'system',
      createdAt: _parseDateTime(json['createdAt'] ?? json['createdAtIso']),
      read: json['read'] == true,
      source: (json['source'] as String?)?.trim().isNotEmpty == true
          ? (json['source'] as String).trim()
          : 'system',
    );
  }

  factory AppNotificationItem.fromFirestoreMap(
    String docId,
    Map<String, dynamic> data,
  ) {
    final rawId = (data['id'] as String?)?.trim();
    final id = (rawId != null && rawId.isNotEmpty) ? rawId : docId;
    return AppNotificationItem(
      id: id,
      title: (data['title'] as String?)?.trim() ?? 'Poke: Iring Alert',
      body: (data['body'] as String?)?.trim() ?? '',
      category: (data['category'] as String?)?.trim().isNotEmpty == true
          ? (data['category'] as String).trim()
          : 'system',
      createdAt: _parseDateTime(data['createdAt'] ?? data['createdAtIso']),
      read: data['read'] == true,
      source: (data['source'] as String?)?.trim().isNotEmpty == true
          ? (data['source'] as String).trim()
          : 'system',
    );
  }
}

class NotificationCenterService extends ChangeNotifier {
  NotificationCenterService({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  NotificationCenterService._() : _firestoreOverride = null;

  static final NotificationCenterService instance =
      NotificationCenterService._();

  static const int maxItems = 50;
  static const Duration _remoteTimeout = Duration(seconds: 8);

  FirebaseFirestore? _firestoreOverride;
  final List<AppNotificationItem> _items = <AppNotificationItem>[];
  String? _activeUid;
  bool _loaded = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _remoteSub;

  List<AppNotificationItem> get items => List.unmodifiable(_items);
  int get unreadCount => _items.where((item) => !item.read).length;
  String? get activeUid => _activeUid;

  String get _cacheKey {
    final uid = _activeUid?.trim() ?? '';
    return V3PrefsKeys.notificationsCache(uid.isEmpty ? 'guest' : uid);
  }

  FirebaseFirestore? get _db {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  void setFirestoreForTesting(FirebaseFirestore? firestore) {
    _firestoreOverride = firestore;
  }

  Future<void> loadLocal() async {
    await _loadCacheForKey(_cacheKey);
    _loaded = true;
  }

  Future<void> bindUser(String? uid) async {
    final normalizedUid = uid?.trim();
    final effectiveUid = (normalizedUid != null && normalizedUid.isNotEmpty)
        ? normalizedUid
        : null;

    if (_loaded && _activeUid == effectiveUid) {
      return;
    }

    await _remoteSub?.cancel();
    _remoteSub = null;

    _activeUid = effectiveUid;
    _items.clear();
    await _loadCacheForKey(_cacheKey);
    _loaded = true;
    notifyListeners();

    if (effectiveUid == null) {
      return;
    }

    final db = _db;
    if (db == null) return;

    try {
      final colRef = db
          .collection(V3Collections.users)
          .doc(effectiveUid)
          .collection(V3Subcollections.notifications);

      _remoteSub = colRef
          .orderBy('createdAt', descending: true)
          .limit(maxItems)
          .snapshots()
          .listen((snapshot) async {
            final incoming = snapshot.docs
                .map(
                  (doc) =>
                      AppNotificationItem.fromFirestoreMap(doc.id, doc.data()),
                )
                .toList(growable: false);
            await _mergeRemoteItems(incoming);
          }, onError: (_) {});
    } catch (_) {}
  }

  Future<AppNotificationItem> addNotification({
    String? id,
    required String title,
    required String body,
    String category = 'system',
    String source = 'system',
    DateTime? createdAt,
    bool read = false,
  }) async {
    if (!_loaded) {
      await loadLocal();
    }
    final now = (createdAt ?? DateTime.now()).toUtc();
    final resolvedId = (id != null && id.trim().isNotEmpty)
        ? id.trim()
        : '${source}_${now.microsecondsSinceEpoch}';
    final item = AppNotificationItem(
      id: resolvedId,
      title: title.trim(),
      body: body.trim(),
      category: category.trim().isNotEmpty ? category.trim() : 'system',
      createdAt: now,
      read: read,
      source: source.trim().isNotEmpty ? source.trim() : 'system',
    );
    await addItem(item);
    return item;
  }

  Future<void> addItem(
    AppNotificationItem item, {
    bool syncRemote = true,
  }) async {
    if (!_loaded) {
      await loadLocal();
    }
    _upsertInMemory(item);
    notifyListeners();
    await _persistCache();

    if (syncRemote) {
      await _writeRemoteItem(item);
    }
  }

  Future<void> markRead(String id) async {
    if (!_loaded) {
      await loadLocal();
    }
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return;
    if (_items[index].read) return;

    _items[index] = _items[index].copyWith(read: true);
    notifyListeners();
    await _persistCache();

    final uid = _activeUid;
    final db = _db;
    if (uid == null || db == null) return;
    try {
      await db
          .collection(V3Collections.users)
          .doc(uid)
          .collection(V3Subcollections.notifications)
          .doc(id)
          .set(<String, dynamic>{'read': true}, SetOptions(merge: true))
          .timeout(_remoteTimeout);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    if (!_loaded) {
      await loadLocal();
    }
    final unreadIds = _items
        .where((item) => !item.read)
        .map((item) => item.id)
        .toList(growable: false);
    if (unreadIds.isEmpty) return;

    for (var i = 0; i < _items.length; i++) {
      if (!_items[i].read) {
        _items[i] = _items[i].copyWith(read: true);
      }
    }
    notifyListeners();
    await _persistCache();

    final uid = _activeUid;
    final db = _db;
    if (uid == null || db == null) return;
    try {
      final batch = db.batch();
      final colRef = db
          .collection(V3Collections.users)
          .doc(uid)
          .collection(V3Subcollections.notifications);
      for (final id in unreadIds) {
        batch.set(colRef.doc(id), <String, dynamic>{
          'read': true,
        }, SetOptions(merge: true));
      }
      await batch.commit().timeout(_remoteTimeout);
    } catch (_) {}
  }

  Future<void> clearAll() async {
    if (!_loaded) {
      await loadLocal();
    }
    final idsToDelete = _items.map((e) => e.id).toList(growable: false);
    _items.clear();
    notifyListeners();
    await _persistCache();

    final uid = _activeUid;
    final db = _db;
    if (uid == null || db == null || idsToDelete.isEmpty) return;
    try {
      final colRef = db
          .collection(V3Collections.users)
          .doc(uid)
          .collection(V3Subcollections.notifications);
      final batch = db.batch();
      for (final id in idsToDelete) {
        batch.delete(colRef.doc(id));
      }
      await batch.commit().timeout(_remoteTimeout);
    } catch (_) {}
  }

  Future<AppNotificationItem?> ingestRemotePayload(
    Map<String, dynamic> payload, {
    String source = 'fcm',
  }) async {
    final notificationRaw = payload['notification'];
    final dataRaw = payload['data'];
    final notificationMap = notificationRaw is Map
        ? Map<String, dynamic>.from(notificationRaw)
        : const <String, dynamic>{};
    final dataMap = dataRaw is Map
        ? Map<String, dynamic>.from(dataRaw)
        : payload;

    final title =
        (notificationMap['title'] as String?) ??
        (dataMap['title'] as String?) ??
        (payload['title'] as String?) ??
        'Poke: Iring Alert';
    final body =
        (notificationMap['body'] as String?) ??
        (dataMap['body'] as String?) ??
        (payload['body'] as String?) ??
        '';
    if (title.trim().isEmpty && body.trim().isEmpty) {
      return null;
    }

    final rawId =
        (payload['messageId'] as String?) ??
        (dataMap['id'] as String?) ??
        (payload['id'] as String?) ??
        '';
    final id = rawId.trim().isNotEmpty
        ? rawId.trim()
        : '${source}_${DateTime.now().toUtc().microsecondsSinceEpoch}';

    final category =
        (dataMap['category'] as String?) ??
        (payload['category'] as String?) ??
        'reminder';
    final resolvedSource =
        (dataMap['source'] as String?) ??
        (payload['source'] as String?) ??
        source;
    final createdAt = AppNotificationItem._parseDateTime(
      dataMap['createdAt'] ?? payload['createdAt'] ?? payload['sentTime'],
    );
    final read = dataMap['read'] == true || payload['read'] == true;

    final item = AppNotificationItem(
      id: id,
      title: title.trim(),
      body: body.trim(),
      category: category.trim().isNotEmpty ? category.trim() : 'reminder',
      createdAt: createdAt,
      read: read,
      source: resolvedSource.trim().isNotEmpty ? resolvedSource.trim() : source,
    );
    await addItem(item);
    return item;
  }

  void _upsertInMemory(AppNotificationItem incoming) {
    final existingIdx = _items.indexWhere((item) => item.id == incoming.id);
    if (existingIdx >= 0) {
      final existing = _items[existingIdx];
      _items[existingIdx] = incoming.copyWith(
        read: existing.read || incoming.read,
      );
    } else {
      _items.add(incoming);
    }
    _sortAndTrim();
  }

  void _sortAndTrim() {
    _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (_items.length > maxItems) {
      _items.removeRange(maxItems, _items.length);
    }
  }

  Future<void> _mergeRemoteItems(List<AppNotificationItem> incoming) async {
    if (incoming.isEmpty) return;
    bool changed = false;
    for (final remote in incoming) {
      final idx = _items.indexWhere((item) => item.id == remote.id);
      if (idx < 0) {
        _items.add(remote);
        changed = true;
      } else {
        final local = _items[idx];
        final mergedRead = local.read || remote.read;
        if (local.title != remote.title ||
            local.body != remote.body ||
            local.read != mergedRead) {
          _items[idx] = remote.copyWith(read: mergedRead);
          changed = true;
        }
      }
    }
    if (changed) {
      _sortAndTrim();
      notifyListeners();
      await _persistCache();
    }
  }

  Future<void> _writeRemoteItem(AppNotificationItem item) async {
    final uid = _activeUid;
    final db = _db;
    if (uid == null || db == null) return;
    try {
      await db
          .collection(V3Collections.users)
          .doc(uid)
          .collection(V3Subcollections.notifications)
          .doc(item.id)
          .set(item.toFirestoreMap(), SetOptions(merge: true))
          .timeout(_remoteTimeout);
    } catch (_) {}
  }

  Future<void> _loadCacheForKey(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final seen = <String>{};
        _items.clear();
        for (final entry in decoded.whereType<Map<String, dynamic>>()) {
          final item = AppNotificationItem.fromJson(entry);
          if (seen.add(item.id)) {
            _items.add(item);
          }
        }
        _sortAndTrim();
      }
    } catch (_) {}
  }

  Future<void> _persistCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode(_items.map((e) => e.toJson()).toList());
      await prefs.setString(_cacheKey, payload);
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await _remoteSub?.cancel();
    _remoteSub = null;
    super.dispose();
  }
}
