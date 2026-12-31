import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class CoinService {
  CoinService(this._firestore);
  final FirebaseFirestore _firestore;

  DocumentReference userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  Future<void> ensureUserDoc(String uid, String email) async {
    await userDoc(uid).set(
      {
        'email': email,
        'name': email.split('@').first,
        'coins': 100,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> addCoins(String uid, int amount) async {
    final ref = userDoc(uid);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final raw = snap.data();
      final data = raw is Map ? raw : const {};
      final current = (data['coins'] as num?)?.toInt() ?? 0;
      tx.set(ref, {'coins': max(0, current + amount)}, SetOptions(merge: true));
    });
  }

  Future<void> spendCoins(String uid, int cost) async {
    final ref = userDoc(uid);
    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final raw = snap.data();
      final data = raw is Map ? raw : const {};
      final current = (data['coins'] as num?)?.toInt() ?? 0;
      if (current < cost) {
        throw Exception('Not enough coins');
      }
      tx.set(ref, {'coins': current - cost}, SetOptions(merge: true));
    });
  }
}
