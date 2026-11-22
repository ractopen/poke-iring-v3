import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img;

import '../../../core/contracts/v3_collections.dart';

class StoryItem {
  const StoryItem({
    required this.id,
    required this.userId,
    required this.userName,
    required this.imageUrl,
    required this.caption,
    required this.boops,
    required this.boopedBy,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String imageUrl;
  final String caption;
  final int boops;
  final List<String> boopedBy;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool isExpired([DateTime? now]) => expiresAt.isBefore(now ?? DateTime.now());

  factory StoryItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final created = data['createdAt'] is Timestamp
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.now();
    final expires = data['expiresAt'] is Timestamp
        ? (data['expiresAt'] as Timestamp).toDate()
        : created.add(const Duration(hours: 24));
    final rawBoopedBy = data['boopedBy'];
    return StoryItem(
      id: doc.id,
      userId: (data['userId'] as String?) ?? '',
      userName: (data['userName'] as String?) ?? 'Cat Explorer',
      imageUrl: (data['imageUrl'] as String?) ?? '',
      caption: (data['caption'] as String?) ?? '',
      boops: (data['boops'] as num?)?.toInt() ?? 0,
      boopedBy: rawBoopedBy is List
          ? rawBoopedBy.map((e) => e.toString()).toList()
          : const <String>[],
      createdAt: created,
      expiresAt: expires,
    );
  }
}

class StoryService {
  StoryService({FirebaseFirestore? firestore, FirebaseStorage? storage})
    : _firestoreOverride = firestore,
      _storageOverride = storage;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseStorage? _storageOverride;

  FirebaseFirestore get _db => _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseStorage get _bucket => _storageOverride ?? FirebaseStorage.instance;

  Stream<List<StoryItem>> watchActiveStories() {
    final now = Timestamp.fromDate(DateTime.now());
    return _db
        .collection(V3Collections.stories)
        .where('expiresAt', isGreaterThan: now)
        .orderBy('expiresAt', descending: false)
        .orderBy('createdAt', descending: true)
        .limit(40)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(StoryItem.fromDoc)
              .where((s) => s.imageUrl.isNotEmpty)
              .toList(),
        );
  }

  static Uint8List compressStoryJpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    final resized = decoded.width > 1280 || decoded.height > 1280
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 1280 : null,
            height: decoded.height > decoded.width ? 1280 : null,
          )
        : decoded;
    return Uint8List.fromList(img.encodeJpg(resized, quality: 82));
  }

  Future<String> createStory({
    required String uid,
    required String userName,
    required Uint8List imageBytes,
    String caption = '',
  }) async {
    final storyId = '${uid}_${DateTime.now().millisecondsSinceEpoch}';
    final compressed = compressStoryJpeg(imageBytes);
    final storagePath = V3StoragePrefixes.storyPath(uid, '$storyId.jpg');
    final ref = _bucket.ref().child(storagePath);
    await ref.putData(compressed, SettableMetadata(contentType: 'image/jpeg'));
    final url = await ref.getDownloadURL();
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(hours: 24));

    await _db.collection(V3Collections.stories).doc(storyId).set({
      'userId': uid,
      'userName': userName,
      'imageUrl': url,
      'storagePath': storagePath,
      'caption': caption.trim(),
      'boops': 0,
      'boopedBy': <String>[],
      'createdAt': Timestamp.fromDate(now),
      'expiresAt': Timestamp.fromDate(expiresAt),
    });
    return storyId;
  }

  Future<bool> boopStory({
    required StoryItem story,
    required String currentUid,
  }) async {
    if (story.boopedBy.contains(currentUid)) return false;
    await _db.collection(V3Collections.stories).doc(story.id).update({
      'boops': FieldValue.increment(1),
      'boopedBy': FieldValue.arrayUnion([currentUid]),
    });
    return true;
  }

  Future<void> deleteStory({required StoryItem story}) async {
    await _db.collection(V3Collections.stories).doc(story.id).delete();
    try {
      final path = V3StoragePrefixes.storyPath(story.userId, '${story.id}.jpg');
      await _bucket.ref().child(path).delete();
    } catch (_) {}
  }
}
