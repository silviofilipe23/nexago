import 'package:cloud_firestore/cloud_firestore.dart';

import '../../tournaments/data/nexago_artifacts_paths.dart';
import '../domain/prize_draw.dart';
import '../domain/prize_draw_entry.dart';
import '../domain/prize_draw_repository.dart';

/// `artifacts/{projectId}/public/data/prizeDraws/{tournamentId}` (público) e
/// `.../entries/{uid}` (só o dono lê). Nada é gravado daqui.
class FirestorePrizeDrawRepository implements PrizeDrawRepository {
  FirestorePrizeDrawRepository(this._db, {String? publicDataBase})
      : _base = publicDataBase;

  final FirebaseFirestore _db;
  final String? _base;

  String get _drawsPath =>
      '${_base ?? NexagoArtifactsPaths.publicDataBase}/prizeDraws';

  @override
  Stream<PrizeDraw?> watchDraw(String tournamentId) =>
      _db.doc('$_drawsPath/$tournamentId').snapshots().map((snap) {
        final data = snap.data();
        if (data == null) return null;
        return PrizeDraw.fromMap(tournamentId, withDates(data));
      });

  @override
  Stream<PrizeDrawEntry?> watchEntry({
    required String tournamentId,
    required String uid,
  }) =>
      _db.doc('$_drawsPath/$tournamentId/entries/$uid').snapshots().map((
        snap,
      ) {
        final data = snap.data();
        if (data == null) return null;
        return PrizeDrawEntry.fromMap(uid, withDates(data));
      });

  @override
  Future<String?> fetchSavedInstagramHandle(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    final raw = snap.data()?['instagramHandle'];
    return raw is String && raw.trim().isNotEmpty ? raw.trim() : null;
  }
}

/// Troca os `Timestamp` por [DateTime] em qualquer profundidade: o domínio
/// não conhece o Firestore.
Map<Object?, Object?> withDates(Map<String, dynamic> data) =>
    _convert(data) as Map<Object?, Object?>;

Object? _convert(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key: _convert(entry.value),
    };
  }
  if (value is List) return [for (final item in value) _convert(item)];
  return value;
}
