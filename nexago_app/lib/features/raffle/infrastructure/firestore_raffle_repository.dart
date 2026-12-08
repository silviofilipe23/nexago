import 'package:cloud_firestore/cloud_firestore.dart';

import '../../tournaments/data/nexago_artifacts_paths.dart';
import '../domain/raffle.dart';
import '../domain/raffle_entry.dart';
import '../domain/raffle_repository.dart';

/// Quantos sorteios a lista traz (a equipe cria poucos; o teto só evita uma
/// leitura sem fim).
const int _listLimit = 50;

/// Status que a regra deixa listar (rascunho e cancelado ficam de fora).
const List<String> _listedStatuses = ['open', 'closed', 'drawn'];

/// `artifacts/{projectId}/public/data/raffles/{raffleId}` (público fora de
/// rascunho) e `.../entries/{uid}` (só o dono lê). Nada é gravado daqui.
class FirestoreRaffleRepository implements RaffleRepository {
  FirestoreRaffleRepository(this._db, {String? publicDataBase})
    : _base = publicDataBase;

  final FirebaseFirestore _db;
  final String? _base;

  String get _rafflesPath =>
      '${_base ?? NexagoArtifactsPaths.publicDataBase}/raffles';

  @override
  Stream<List<Raffle>> watchRaffles() => _db
      .collection(_rafflesPath)
      .where('status', whereIn: _listedStatuses)
      .limit(_listLimit)
      .snapshots()
      .map(
        (snap) => List.unmodifiable(
          snap.docs.map((d) => Raffle.fromMap(d.id, _withDates(d.data()))),
        ),
      );

  @override
  Stream<Raffle?> watchRaffle(String raffleId) =>
      _db.doc('$_rafflesPath/$raffleId').snapshots().map((snap) {
        final data = snap.data();
        if (data == null) return null;
        return Raffle.fromMap(raffleId, _withDates(data));
      });

  @override
  Stream<RaffleEntry?> watchEntry({
    required String raffleId,
    required String uid,
  }) => _db.doc('$_rafflesPath/$raffleId/entries/$uid').snapshots().map((snap) {
    final data = snap.data();
    if (data == null) return null;
    return RaffleEntry.fromMap(uid, _withDates(data));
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
Map<Object?, Object?> _withDates(Map<String, dynamic> data) =>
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
