import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/tournament_team.dart';
import 'nexago_artifacts_paths.dart';

class TournamentTeamsRepository {
  TournamentTeamsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _teams =>
      _firestore.collection(NexagoArtifactsPaths.teamsCollection());

  Future<Set<String>> teamIdsForAthlete(String uid) async => {
    for (final team in await teamsForAthlete(uid)) team.id,
  };

  /// Como [teamIdsForAthlete], mais as equipes em que o atleta está no elenco
  /// (`memberUids`): o 3º integrante em diante de trio, quarteto e quinteto não
  /// aparece em `player1Id`/`player2Id`, e o ranking da liga pontua o elenco.
  Future<Set<String>> teamIdsForRosterMember(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return const {};
    final results = await Future.wait([
      teamIdsForAthlete(id),
      _teams
          .where('memberUids', arrayContains: id)
          .get()
          .then((snap) => {for (final doc in snap.docs) doc.id}),
    ]);
    return {...results[0], ...results[1]};
  }

  /// As equipes do atleta com o elenco, para quem precisa saber quais são solo
  /// (`TournamentTeam.isSolo`) além dos ids.
  Future<List<TournamentTeam>> teamsForAthlete(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return const [];

    final results = await Future.wait([
      _teams.where('player1Id', isEqualTo: id).get(),
      _teams.where('player2Id', isEqualTo: id).get(),
    ]);

    final teams = <String, TournamentTeam>{};
    for (final snap in results) {
      for (final doc in snap.docs) {
        teams[doc.id] = TournamentTeam.fromFirestore(doc);
      }
    }
    return teams.values.toList();
  }

  Future<Map<String, TournamentTeam>> getTeamsByIds(Set<String> teamIds) async {
    if (teamIds.isEmpty) return {};

    final ids = teamIds.where((id) => id.trim().isNotEmpty).toList();
    if (ids.isEmpty) return {};

    final teams = <String, TournamentTeam>{};
    const chunkSize = 10;
    // Lotes em paralelo: em série, cada lote esperava o anterior (latência somada).
    final batches = <Future<List<DocumentSnapshot<Map<String, dynamic>>>>>[];
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(
        i,
        i + chunkSize > ids.length ? ids.length : i + chunkSize,
      );
      batches.add(Future.wait(chunk.map((id) => _teams.doc(id).get())));
    }
    for (final snaps in await Future.wait(batches)) {
      for (final snap in snaps) {
        if (!snap.exists) continue;
        final team = _fromSnapshot(snap);
        if (team != null) teams[team.id] = team;
      }
    }
    return teams;
  }

  TournamentTeam? _fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    if (!doc.exists) return null;
    return TournamentTeam.fromFirestore(doc);
  }
}
