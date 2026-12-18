import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/ladder.dart';
import '../domain/ladder_group.dart';
import '../domain/ladder_repository.dart';

const String _ladders = 'ladders';
const String _entries = 'ladderEntries';
const String _rounds = 'ladderRounds';
const String _groups = 'ladderGroups';

/// Status que a lista de rankings lê (encerrado e cancelado ficam de fora).
const List<String> _activeStatuses = ['draft', 'running'];

/// Teto da leitura de rankings (são poucos; o teto só evita leitura sem fim).
const int _laddersLimit = 50;

/// `ladders/{id}` e subcoleções. Todas as consultas usam um campo só (índice
/// automático do Firestore); o resto é filtrado aqui.
class FirestoreLadderRepository implements LadderRepository {
  FirestoreLadderRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ladder(String id) =>
      _db.collection(_ladders).doc(id);

  @override
  Stream<List<Ladder>> watchActiveLadders() => _db
      .collection(_ladders)
      .where('status', whereIn: _activeStatuses)
      .limit(_laddersLimit)
      .snapshots()
      .map((snap) => List.unmodifiable(
            snap.docs.map((d) => Ladder.fromMap(d.id, withDates(d.data()))),
          ));

  @override
  Stream<Ladder?> watchLadder(String ladderId) =>
      _ladder(ladderId).snapshots().map((snap) {
        final data = snap.data();
        return data == null ? null : Ladder.fromMap(snap.id, withDates(data));
      });

  @override
  Stream<LadderEntry?> watchEntry({
    required String ladderId,
    required String uid,
  }) =>
      _ladder(ladderId).collection(_entries).doc(uid).snapshots().map((snap) {
        final data = snap.data();
        return data == null
            ? null
            : LadderEntry.fromMap(snap.id, withDates(data));
      });

  @override
  Stream<List<LadderEntry>> watchDivisionEntries({
    required String ladderId,
    required String divisionId,
  }) =>
      _ladder(ladderId)
          .collection(_entries)
          .where('divisionId', isEqualTo: divisionId)
          .snapshots()
          .map((snap) => List.unmodifiable(snap.docs.map(
                (d) => LadderEntry.fromMap(d.id, withDates(d.data())),
              )));

  @override
  Stream<List<LadderGroup>> watchRoundGroups({
    required String ladderId,
    required int round,
  }) =>
      _ladder(ladderId)
          .collection(_groups)
          .where('round', isEqualTo: round)
          .snapshots()
          .map(_groupsOf);

  @override
  Stream<List<LadderGroup>> watchAthleteGroups({
    required String ladderId,
    required String uid,
  }) =>
      _ladder(ladderId)
          .collection(_groups)
          .where('athleteIds', arrayContains: uid)
          .snapshots()
          .map(_groupsOf);

  @override
  Stream<LadderGroup?> watchGroup({
    required String ladderId,
    required String groupId,
  }) =>
      _ladder(ladderId).collection(_groups).doc(groupId).snapshots().map((s) {
        final data = s.data();
        return data == null ? null : LadderGroup.fromMap(s.id, withDates(data));
      });

  @override
  Stream<LadderRound?> watchRound({
    required String ladderId,
    required int round,
  }) =>
      _ladder(ladderId).collection(_rounds).doc('$round').snapshots().map((s) {
        final data = s.data();
        return data == null ? null : LadderRound.fromMap(s.id, withDates(data));
      });

  static List<LadderGroup> _groupsOf(QuerySnapshot<Map<String, dynamic>> snap) {
    final groups = snap.docs
        .map((d) => LadderGroup.fromMap(d.id, withDates(d.data())))
        .toList()
      ..sort((x, y) {
        final byRound = y.round.compareTo(x.round);
        if (byRound != 0) return byRound;
        final byDivision = x.divisionId.compareTo(y.divisionId);
        if (byDivision != 0) return byDivision;
        return x.index.compareTo(y.index);
      });
    return List.unmodifiable(groups);
  }
}

/// Troca os `Timestamp` por [DateTime] em qualquer profundidade: o domínio
/// não conhece o Firestore.
Map<Object?, Object?> withDates(Map<String, dynamic> data) =>
    _convert(data) as Map<Object?, Object?>;

Object? _convert(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is Map) {
    return <Object?, Object?>{
      for (final entry in value.entries) entry.key: _convert(entry.value),
    };
  }
  if (value is List) return value.map(_convert).toList();
  return value;
}
