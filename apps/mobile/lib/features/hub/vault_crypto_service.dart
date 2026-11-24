import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/contracts/v3_collections.dart';

class VaultCryptoService {
  const VaultCryptoService._();

  static bool isValidPinFormat(String pin) {
    return RegExp(r'^\d{4}$').hasMatch(pin);
  }

  static String hashPin({required String uid, required String pin}) {
    final bytes = utf8.encode('pokeiring_v3_vault::$uid::$pin');
    return sha256.convert(bytes).toString();
  }

  static Future<bool> hasPin(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(V3PrefsKeys.vaultPinHash(uid));
    return hash != null && hash.isNotEmpty;
  }

  static Future<void> setPin({required String uid, required String pin}) async {
    if (!isValidPinFormat(pin)) {
      throw ArgumentError('Vault PIN must be exactly 4 digits.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      V3PrefsKeys.vaultPinHash(uid),
      hashPin(uid: uid, pin: pin),
    );
  }

  static Future<bool> verifyPin({
    required String uid,
    required String pin,
  }) async {
    if (!isValidPinFormat(pin)) return false;
    final prefs = await SharedPreferences.getInstance();
    final expected = prefs.getString(V3PrefsKeys.vaultPinHash(uid));
    if (expected == null || expected.isEmpty) return false;
    return hashPin(uid: uid, pin: pin) == expected;
  }

  static Future<void> clearPin(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(V3PrefsKeys.vaultPinHash(uid));
  }

  static Future<void> uploadVaultPhoto({
    required String uid,
    required Uint8List bytes,
    String title = 'Private RAW Cat',
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  }) async {
    final db = firestore ?? FirebaseFirestore.instance;
    final bucket = storage ?? FirebaseStorage.instance;
    final photoId = 'vault_${DateTime.now().millisecondsSinceEpoch}';
    final storagePath = V3StoragePrefixes.vaultPath(uid, '$photoId.jpg');
    final ref = bucket.ref().child(storagePath);

    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    final url = await ref.getDownloadURL();

    await db
        .collection(V3Collections.users)
        .doc(uid)
        .collection(V3Subcollections.vaultPhotos)
        .doc(photoId)
        .set(<String, dynamic>{
          'url': url,
          'storagePath': storagePath,
          'nickname': title.trim(),
          'breed': 'Private Vault',
          'createdAt': FieldValue.serverTimestamp(),
        });
  }
}
