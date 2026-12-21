import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../prize_draw/infrastructure/firestore_prize_draw_repository.dart'
    show withDates;
import '../domain/tournament_voting.dart';
import '../domain/tournament_voting_repository.dart';

/// `tournamentVoting/{tid}` (+ `votingStandings/{cat}`, `votingBallots/{cat}_{uid}`)
/// e `votingAwards`. Coleções na raiz. Nada é gravado daqui.
class FirestoreTournamentVotingRepository
    implements TournamentVotingRepository {
  FirestoreTournamentVotingRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<VotingConfig?> watchConfig(String tournamentId) =>
      _db.doc('tournamentVoting/$tournamentId').snapshots().map((snap) {
        final data = snap.data();
        if (data == null) return null;
        return VotingConfig.fromMap(withDates(data));
      });

  @override
  Stream<Map<String, VotingStandings>> watchStandings(String tournamentId) =>
      _db
          .collection('tournamentVoting/$tournamentId/votingStandings')
          .snapshots()
          .map(
            (snap) => {
              for (final doc in snap.docs)
                doc.id: VotingStandings.fromMap(
                  withDates({
                    'tournamentId': tournamentId,
                    'categoryId': doc.id,
                    ...doc.data(),
                  }),
                ),
            },
          );

  @override
  Stream<VotingBallot?> watchBallot({
    required String tournamentId,
    required String categoryId,
    required String uid,
  }) =>
      _db
          .doc(
              'tournamentVoting/$tournamentId/votingBallots/${categoryId}_$uid')
          .snapshots()
          .map((snap) {
        final data = snap.data();
        return data == null ? null : VotingBallot.fromMap(withDates(data));
      })
          // permission-denied (doc ainda inexistente) ou qualquer erro = sem voto.
          .transform(
        StreamTransformer<VotingBallot?, VotingBallot?>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(null),
        ),
      );

  @override
  Future<List<VotingAward>> fetchAwards(String uid) async {
    final snap = await _db
        .collection('votingAwards')
        .where('uid', isEqualTo: uid)
        .orderBy('announcedAt', descending: true)
        .get();
    return List.unmodifiable([
      for (final doc in snap.docs)
        VotingAward.fromMap(doc.id, withDates(doc.data())),
    ]);
  }
}
