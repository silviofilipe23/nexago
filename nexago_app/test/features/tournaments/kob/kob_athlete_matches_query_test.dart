// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/tournament_matches_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

import 'kob_fixtures.dart';

/// Coleção de partidas em memória: responde às mesmas três consultas do
/// repositório e anota o que foi pedido por elenco.
class _FakeFirestore extends Fake implements FirebaseFirestore {
  _FakeFirestore(this.matches);

  final Map<String, Map<String, dynamic>> matches;
  final rosterQueries = <List<Object?>>[];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _FakeMatches(this);
}

class _FakeMatches extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _FakeMatches(this.db);

  final _FakeFirestore db;

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    final wanted = arrayContainsAny?.toList();
    if (wanted != null) db.rosterQueries.add(wanted);
    return _FakeQuery([
      for (final entry in db.matches.entries)
        if (wanted == null
            ? entry.value[field] == isEqualTo
            : (entry.value[field] as List? ?? const []).any(wanted.contains))
          _FakeDoc(entry.key, entry.value),
    ]);
  }
}

class _FakeQuery extends Fake implements Query<Map<String, dynamic>> {
  _FakeQuery(this.found);

  final List<_FakeDoc> found;

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get(
          [GetOptions? options]) async =>
      _FakeSnapshot(found);
}

class _FakeSnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  _FakeSnapshot(this.docs);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

class _FakeDoc extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _FakeDoc(this.id, this._data);

  @override
  final String id;
  final Map<String, dynamic> _data;

  @override
  bool get exists => true;

  @override
  Map<String, dynamic> data() => _data;
}

const _duo = TournamentTeam(id: 'duo', player1Id: 'eu', player2Id: 'par');
const _solo = TournamentTeam(id: 'solo', player1Id: 'eu', player2Id: 'eu');
const _trio = TournamentTeam(
  id: 'trio',
  player1Id: 'eu',
  player2Id: '',
  memberUids: ['eu'],
  teamSize: 3,
);

Map<String, dynamic> _kobDoc() => {
      'matchType': 'kob_round',
      'teamAId': 'kobside_solo_x',
      'teamBId': 'kobside_y_z',
      'kobSideA': ['solo', 'x'],
      'kobSideB': ['y', 'z'],
      'kobTeamIds': ['solo', 'x', 'y', 'z'],
    };

void main() {
  test('junta os jogos da dupla fixa e os do rodízio, sem repetir', () async {
    final db = _FakeFirestore({
      'fixo': {'teamAId': 'duo', 'teamBId': 'outra', 'matchType': 'Final'},
      'rodizio': _kobDoc(),
      'alheio': {'teamAId': 'a', 'teamBId': 'b', 'matchType': 'Final'},
    });

    final matches = await TournamentMatchesRepository(db)
        .getByAthleteTeams([_duo, _solo, _trio]);

    expect(matches.map((m) => m.id), unorderedEquals(['fixo', 'rodizio']));
  });

  test('só a equipe solo entra na consulta por elenco', () async {
    final db = _FakeFirestore({'rodizio': _kobDoc()});

    await TournamentMatchesRepository(db)
        .getByAthleteTeams([_duo, _solo, _trio]);

    expect(db.rosterQueries, [
      ['solo'],
    ]);
  });

  test('sem equipe solo não há consulta por elenco', () async {
    final db = _FakeFirestore({});

    await TournamentMatchesRepository(db).getByAthleteTeams([_duo]);

    expect(db.rosterQueries, isEmpty);
  });

  test('dois atletas do mesmo jogo trazem o jogo uma vez', () async {
    final db = _FakeFirestore({'rodizio': _kobDoc()});

    final matches = await TournamentMatchesRepository(db)
        .getKobBySoloTeamIds(['solo', 'x', 'y']);

    expect(matches, hasLength(1));
  });

  group('meu lado, nos dois formatos', () {
    final kob = kobMatch(id: 'k', sideA: ['a', 'b'], sideB: ['c', 'd']);
    const fixed = TournamentMatch(
      id: 'f',
      tournamentId: 't',
      categoryId: 'c',
      round: 1,
      matchType: 'Final',
      poolId: '',
      teamAId: 'duo',
      teamBId: 'outra',
      status: '',
      resultA: '',
      resultB: '',
      isGroupMatch: false,
      matchNumber: 1,
    );

    test('a chave é o id da equipe na dupla fixa e a do lado no rodízio', () {
      expect(athleteSideKey(fixed, {'outra'}), 'outra');
      expect(athleteSideKey(kob, {'c'}), kob.teamBId);
      expect(athleteSideKey(kob, {'fora'}), isNull);
      expect(athleteTeamIdInMatch(kob, {'duo', 'c'}), 'c');
    });
  });
}
