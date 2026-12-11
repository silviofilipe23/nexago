import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_related_logic.dart';
import 'package:nexago_app/features/organizer/presentation/match_ops/widgets/organizer_court_schedule_grid_queue.dart';
import 'package:nexago_app/features/tournaments/data/tournament_match_enrichment_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_teams_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

TournamentMatch _match({
  required String id,
  int matchNumber = 1,
  String categoryId = 'cat1',
  String status = TournamentMatchStatus.scheduled,
  String matchType = 'wb',
  String teamAId = 'a',
  String teamBId = 'b',
  List<String> kocTeamIds = const [],
  List<String> kocQualifierSlots = const [],
  DateTime? scheduleTime,
  String? teamADescription,
  String? teamBDescription,
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: categoryId,
    round: 1,
    matchType: matchType,
    poolId: '',
    isGroupMatch: false,
    teamAId: teamAId,
    teamBId: teamBId,
    status: status,
    resultA: '',
    resultB: '',
    matchNumber: matchNumber,
    scheduleTime: scheduleTime,
    kocTeamIds: kocTeamIds,
    kocQualifierSlots: kocQualifierSlots,
    teamADescription: teamADescription,
    teamBDescription: teamBDescription,
  );
}

DateTime _at(int hour, [int minute = 0]) => nexagoEventDateTime(
      year: 2026,
      month: 6,
      day: 16,
      hour: hour,
      minute: minute,
    );

const _labels = {
  'a': 'Ana / Bia',
  'b': 'Caio / Duda',
  'c': 'Edu / Fabi',
  'd': 'Gabi / Hugo',
  'x': 'Ana / Iara',
};

String _label(TournamentMatch match, String teamId) =>
    _labels[teamId] ?? teamId;

List<ScheduleGridRelatedMatch> _related(
  TournamentMatch target,
  List<TournamentMatch> all, {
  Map<String, List<ScheduleGridRosterMember>> roster = const {},
}) =>
    ScheduleGridRelatedLogic.related(
      target: target,
      allMatches: all,
      rosterByTeamId: roster,
      teamLabel: _label,
    );

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('ScheduleGridRelatedLogic.related', () {
    test('acha os outros jogos das duas equipes e diz qual está em comum', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final result = _related(target, [
        target,
        _match(id: 'm1', teamAId: 'a', teamBId: 'c', matchNumber: 4),
        _match(id: 'm2', teamAId: 'd', teamBId: 'b', matchNumber: 6),
        _match(id: 'm3', teamAId: 'c', teamBId: 'd', matchNumber: 2),
      ]);

      expect(result.map((r) => r.match.id), ['m1', 'm2']);
      expect(result.first.sharedNames, ['Ana / Bia']);
      expect(result.last.sharedNames, ['Caio / Duda']);
    });

    test('a mesma atleta em outra categoria entra pelo uid', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final otherCategory = _match(
        id: 'm1',
        categoryId: 'cat2',
        teamAId: 'x',
        teamBId: 'd',
      );
      final result = _related(
        target,
        [target, otherCategory],
        roster: const {
          'a': [
            ScheduleGridRosterMember(uid: 'u-ana', name: 'Ana'),
            ScheduleGridRosterMember(uid: 'u-bia', name: 'Bia'),
          ],
          'x': [
            ScheduleGridRosterMember(uid: 'u-ana', name: 'Ana'),
            ScheduleGridRosterMember(uid: 'u-iara', name: 'Iara'),
          ],
        },
      );

      expect(result, hasLength(1));
      expect(result.single.sharedNames, ['Ana']);
    });

    test('atleta em comum vence o nome da equipe', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final result = _related(
        target,
        [target, _match(id: 'm1', teamAId: 'a', teamBId: 'c')],
        roster: const {
          'a': [
            ScheduleGridRosterMember(uid: 'u-ana', name: 'Ana'),
            ScheduleGridRosterMember(uid: 'u-bia', name: 'Bia'),
          ],
        },
      );
      expect(result.single.sharedNames, ['Ana', 'Bia']);
    });

    test('deixa de fora a própria, encerradas e canceladas', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final result = _related(target, [
        target,
        _match(id: 'done', status: TournamentMatchStatus.completed),
        _match(id: 'canceled', status: TournamentMatchStatus.canceled),
        _match(id: 'live', status: TournamentMatchStatus.inProgress),
      ]);
      expect(result.map((r) => r.match.id), ['live']);
    });

    test('com horário primeiro, pelo relógio; sem horário depois, pelo nº', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final result = _related(target, [
        _match(id: 'sem-9', matchNumber: 9, teamAId: 'a', teamBId: 'c'),
        _match(
          id: '10h',
          matchNumber: 3,
          teamAId: 'a',
          teamBId: 'd',
          scheduleTime: _at(10),
        ),
        _match(id: 'sem-2', matchNumber: 2, teamAId: 'c', teamBId: 'b'),
        _match(
          id: '08h',
          matchNumber: 7,
          teamAId: 'd',
          teamBId: 'b',
          scheduleTime: _at(8),
        ),
      ]);
      expect(result.map((r) => r.match.id), ['08h', '10h', 'sem-2', 'sem-9']);
      expect(result.first.scheduled, isTrue);
      expect(result.last.scheduled, isFalse);
    });

    test('rodada KOTC casa pelas equipes do elenco', () {
      final target = _match(id: 't', teamAId: 'a', teamBId: 'b');
      final koc = _match(
        id: 'koc',
        matchType: 'koc round',
        teamAId: '',
        teamBId: '',
        kocTeamIds: const ['c', 'a', 'd'],
      );
      final result = _related(target, [target, koc]);
      expect(result.single.match.id, 'koc');
      expect(result.single.sharedNames, ['Ana / Bia']);
    });

    test('partida sem ninguém definido não tem "também jogam"', () {
      final target = _match(id: 't', teamAId: '', teamBId: '');
      expect(_related(target, [_match(id: 'm1')]), isEmpty);
    });
  });

  group('ScheduleGridRelatedLogic.highlightIds', () {
    test('só os relacionados com horário são contornados na grade', () {
      final ids = ScheduleGridRelatedLogic.highlightIds([
        ScheduleGridRelatedMatch(
          match: _match(id: 'com', scheduleTime: _at(9)),
          sharedNames: const ['Ana'],
        ),
        ScheduleGridRelatedMatch(
          match: _match(id: 'sem'),
          sharedNames: const ['Ana'],
        ),
      ]);
      expect(ids, {'com'});
    });

    test('sem relacionados, nada', () {
      expect(ScheduleGridRelatedLogic.highlightIds(const []), isEmpty);
    });
  });

  group('ScheduleGridRelatedLogic — ver jogos', () {
    const roster = {
      'a': [
        ScheduleGridRosterMember(uid: 'u-ana', name: 'Ana'),
        ScheduleGridRosterMember(uid: 'u-bia', name: 'Bia'),
      ],
      'x': [
        ScheduleGridRosterMember(uid: 'u-ana', name: 'Ana'),
        ScheduleGridRosterMember(uid: 'u-iara', name: 'Iara'),
      ],
    };

    test('a partida da própria equipe entra', () {
      expect(
        ScheduleGridRelatedLogic.sharesTeam(
          _match(id: 'm', teamAId: 'c', teamBId: 'a'),
          'a',
          rosterByTeamId: const {},
        ),
        isTrue,
      );
    });

    test('a atleta da equipe em outra categoria também entra', () {
      expect(
        ScheduleGridRelatedLogic.sharesTeam(
          _match(id: 'm', categoryId: 'cat2', teamAId: 'x', teamBId: 'd'),
          'a',
          rosterByTeamId: roster,
        ),
        isTrue,
      );
    });

    test('partida sem ninguém da equipe fica de fora', () {
      expect(
        ScheduleGridRelatedLogic.sharesTeam(
          _match(id: 'm', teamAId: 'c', teamBId: 'd'),
          'a',
          rosterByTeamId: roster,
        ),
        isFalse,
      );
      expect(
        ScheduleGridRelatedLogic.sharesTeam(
          _match(id: 'm'),
          '  ',
          rosterByTeamId: roster,
        ),
        isFalse,
      );
    });

    test('rodada KOTC com a equipe no elenco entra', () {
      expect(
        ScheduleGridRelatedLogic.sharesTeam(
          _match(
            id: 'k',
            matchType: 'koc round',
            teamAId: '',
            teamBId: '',
            kocTeamIds: const ['c', 'a'],
          ),
          'a',
          rosterByTeamId: const {},
        ),
        isTrue,
      );
    });

    test('recorte: os ids das partidas da equipe', () {
      final ids = ScheduleGridRelatedLogic.teamMatchIds(
        [
          _match(id: 'm1', teamAId: 'a', teamBId: 'b'),
          _match(id: 'm2', teamAId: 'c', teamBId: 'd'),
          _match(id: 'm3', categoryId: 'cat2', teamAId: 'x', teamBId: 'd'),
        ],
        'a',
        rosterByTeamId: roster,
      );
      expect(ids, {'m1', 'm3'});
    });

    test('texto do chip do filtro', () {
      expect(
        ScheduleGridRelatedLogic.teamFilterLabel(' Ana / Bia '),
        'Jogos de Ana / Bia',
      );
      expect(ScheduleGridRelatedLogic.teamFilterLabel(''), 'Jogos de equipe');
    });
  });

  group('ScheduleGridRelatedLogic — textos', () {
    test('título: "A vs B" e, na KOTC, elenco ou vagas', () {
      expect(
        ScheduleGridRelatedLogic.title(
          _match(id: 'm'),
          labelA: 'Ana / Bia ',
          labelB: 'Caio / Duda',
        ),
        'Ana / Bia vs Caio / Duda',
      );
      String koc(
              {List<String> teams = const [], List<String> slots = const []}) =>
          ScheduleGridRelatedLogic.title(
            _match(
              id: 'k',
              matchType: 'koc round',
              teamAId: '',
              teamBId: '',
              kocTeamIds: teams,
              kocQualifierSlots: slots,
            ),
            labelA: '',
            labelB: '',
          );
      expect(koc(teams: ['a']), '1 dupla');
      expect(koc(teams: ['a', 'b', 'c']), '3 duplas');
      expect(koc(slots: ['1º A', '2º B']), '2 vagas');
      expect(koc(), 'Elenco a definir');
    });

    test('meta: quem está nas duas, número, fase e categoria', () {
      expect(
        ScheduleGridRelatedLogic.meta(
          sharedNames: const ['Ana', 'Bia'],
          numberLabel: '#4',
          phaseLabel: 'Quartas',
          categoryName: 'Open Fem',
        ),
        'Ana, Bia · #4 · Quartas · Open Fem',
      );
      expect(
        ScheduleGridRelatedLogic.meta(sharedNames: const [], numberLabel: ''),
        '#—',
      );
    });
  });

  group('elenco e nomes vindos dos cards', () {
    const player = TournamentMatchCardPlayerViewModel(
      initials: 'A',
      avatarColor: Colors.orange,
    );

    TournamentMatchCardViewModel card(
      TournamentMatch match, {
      required TournamentMatchCardTeamViewModel teamA,
      required TournamentMatchCardTeamViewModel teamB,
    }) =>
        TournamentMatchCardViewModel(match: match, teamA: teamA, teamB: teamB);

    test('monta o elenco por equipe com uid e nome', () {
      final roster = scheduleGridRosterByTeamId({
        'm1': card(
          _match(id: 'm1', teamAId: 'a', teamBId: 'b'),
          teamA: const TournamentMatchCardTeamViewModel(
            displayName: 'Ana / Bia',
            players: [player],
            rosterNames: ['Ana', 'Bia'],
            rosterUids: ['u-ana', 'u-bia'],
          ),
          teamB: const TournamentMatchCardTeamViewModel(
            displayName: 'Caio / Duda',
            players: [player],
          ),
        ),
      });

      expect(roster.keys, ['a']);
      expect(roster['a']!.map((m) => '${m.uid}:${m.name}'), [
        'u-ana:Ana',
        'u-bia:Bia',
      ]);
    });

    test('nome da equipe: o do card, a descrição gravada ou "Equipe"', () {
      final labels = scheduleGridTeamLabelById({
        'm1': card(
          _match(id: 'm1', teamAId: 'a', teamBId: 'b'),
          teamA: const TournamentMatchCardTeamViewModel(
            displayName: 'Ana / Bia',
            players: [],
          ),
          teamB: const TournamentMatchCardTeamViewModel(
            displayName: 'b',
            players: [],
          ),
        ),
      });
      final match = _match(
        id: 'm2',
        teamAId: 'a',
        teamBId: 'b',
        teamBDescription: 'Caio / Duda',
      );
      expect(scheduleGridTeamLabel(match, 'a', labels), 'Ana / Bia');
      expect(scheduleGridTeamLabel(match, 'b', labels), 'Caio / Duda');
      expect(scheduleGridTeamLabel(match, 'z', labels), 'Equipe');
    });
  });

  test('enriquecimento leva os uids do elenco na ordem dos nomes', () async {
    final service = TournamentMatchEnrichmentService(
      teamsRepository: _FakeTeams({
        'trio': TournamentTeam.fromMap('trio', const {
          'player1Id': 'u1',
          'player2Id': 'u2',
          'memberUids': ['u1', 'u2', 'u3'],
          'teamSize': 3,
          'teamName': 'Os Três',
        }),
      }),
      usersRepository: _FakeUsers({
        'u1': const AppUserProfile(uid: 'u1', fullName: 'Ana'),
        'u2': const AppUserProfile(uid: 'u2', fullName: 'Bia'),
        'u3': const AppUserProfile(uid: 'u3', fullName: 'Caio'),
      }),
    );

    final card = (await service.enrichMatches([
      _match(id: 'm1', teamAId: 'trio', teamBId: ''),
    ]))
        .single;

    expect(card.teamA.rosterUids, ['u1', 'u2', 'u3']);
    expect(card.teamA.rosterNames, ['Ana', 'Bia', 'Caio']);
    expect(card.teamB.rosterUids, isEmpty);
  });
}

class _FakeTeams implements TournamentTeamsRepository {
  _FakeTeams(this.teams);
  final Map<String, TournamentTeam> teams;

  @override
  Future<Map<String, TournamentTeam>> getTeamsByIds(
    Set<String> teamIds,
  ) async =>
      {
        for (final id in teamIds)
          if (teams[id] != null) id: teams[id]!,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
        'TournamentTeamsRepository.${invocation.memberName}',
      );
}

class _FakeUsers implements UsersRepository {
  _FakeUsers(this.profiles);
  final Map<String, AppUserProfile> profiles;

  @override
  Future<Map<String, AppUserProfile>> getUsersByIds(
    Iterable<String> uids,
  ) async =>
      {
        for (final uid in uids)
          if (profiles[uid] != null) uid: profiles[uid]!,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('UsersRepository.${invocation.memberName}');
}
