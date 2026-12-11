import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/friendly_match_models.dart';

/// Bora Jogar — leitura de `friendlyMatches` e da config do recurso.
///
/// IMPORTANTE: as rules só liberam leitura de quem é organizador
/// (`organizerUid`), participante (`participantUids`) ou convidado com vaga
/// pendente (`pendingSlotUids`). Toda query daqui DEVE filtrar por um desses
/// campos com o próprio uid, senão o app toma permission-denied.
/// Cobertura: functions/test/friendly-matches-app-queries.rules.test.mjs.
class FriendlyMatchRepository {
  FriendlyMatchRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const activeStatuses = ['confirmed', 'completed'];
  static const historyStatuses = [
    'reviewed',
    'no_show',
    'cancelled',
    'unfilled'
  ];

  CollectionReference<Map<String, dynamic>> get _matches =>
      _db.collection('friendlyMatches');

  List<FriendlyMatch> _parse(QuerySnapshot<Map<String, dynamic>> snap) {
    return snap.docs
        .map((doc) => FriendlyMatch.fromDoc(doc.id, doc.data()))
        .whereType<FriendlyMatch>()
        .toList();
  }

  /// Jogos em que tenho vaga pendente (convidado, `invited`/`countered`).
  ///
  /// Sem filtro de status na query: só o índice automático do array, sem
  /// composto a publicar. O backend só tira o uid de `pendingSlotUids` quando
  /// a vaga é respondida/vence — um convite cancelado continua aqui, e é
  /// assim que o convidado vê "convite retirado" no histórico.
  Stream<List<FriendlyMatch>> invitedMatches(String uid) => _matches
      .where('pendingSlotUids', arrayContains: uid)
      .snapshots()
      .map(_parse);

  /// Jogos que organizo ou em que já aceitei a vaga, ainda montando o grupo.
  /// O organizador entra em `participantUids` desde a criação do jogo.
  Stream<List<FriendlyMatch>> fillingMatches(String uid) => _matches
      .where('participantUids', arrayContains: uid)
      .where('status', isEqualTo: 'filling')
      .orderBy('scheduledAt')
      .snapshots()
      .map(_parse);

  /// Jogos vivos: confirmados e realizados aguardando avaliação.
  Stream<List<FriendlyMatch>> activeMatches(String uid) => _matches
      .where('participantUids', arrayContains: uid)
      .where('status', whereIn: activeStatuses)
      .orderBy('scheduledAt')
      .snapshots()
      .map(_parse);

  /// Histórico: estados terminais. Ordenado do mais recente para o mais
  /// antigo em memória (o índice composto existente é ascendente).
  Stream<List<FriendlyMatch>> historyMatches(String uid) => _matches
      .where('participantUids', arrayContains: uid)
      .where('status', whereIn: historyStatuses)
      .orderBy('scheduledAt')
      .snapshots()
      .map((snap) => _parse(snap).reversed.toList());

  Stream<FriendlyMatch?> watchMatch(String matchId) => _matches
      .doc(matchId)
      .snapshots()
      .map((doc) => FriendlyMatch.fromDoc(doc.id, doc.data()));

  Stream<FriendlyMatchConfig> watchConfig() => _db
      .doc('appConfig/friendlyMatch')
      .snapshots()
      .map((doc) => FriendlyMatchConfig.fromMap(doc.data()));
}

final friendlyMatchRepositoryProvider =
    Provider<FriendlyMatchRepository>((ref) {
  return FriendlyMatchRepository();
});
