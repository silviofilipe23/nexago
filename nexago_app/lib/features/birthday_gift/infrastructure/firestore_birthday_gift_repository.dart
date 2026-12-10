import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/birthday_gift.dart';

/// Lê o presente do ano em `birthdayGiftGrants/{ano}_{uid}` (só o dono lê) e
/// marca a abertura (a rule só deixa gravar `openedAt` uma vez).
abstract class BirthdayGiftRepository {
  Stream<BirthdayGift?> watch(String uid, int year);

  Future<void> markOpened(String uid, int year);
}

class FirestoreBirthdayGiftRepository implements BirthdayGiftRepository {
  FirestoreBirthdayGiftRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid, int year) =>
      _db.collection('birthdayGiftGrants').doc('${year}_$uid');

  @override
  Stream<BirthdayGift?> watch(String uid, int year) =>
      _doc(uid, year).snapshots().map((snap) {
        final data = snap.data();
        return data == null ? null : BirthdayGift.fromMap(snap.id, data);
      });

  @override
  Future<void> markOpened(String uid, int year) =>
      _doc(uid, year).update({'openedAt': FieldValue.serverTimestamp()});
}
