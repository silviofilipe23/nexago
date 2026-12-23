import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import 'tournament_poster_test_support.dart';

TournamentPosterView _view(
  List<TournamentMatchCardViewModel> cards, {
  AthleteProfile? profile,
  TournamentDetail? tournament,
  DateTime? now,
}) => buildTournamentPosterView(
  TournamentPosterInput(
    tournament:
        tournament ?? posterTournament(status: TournamentListingStatus.live),
    now: now ?? posterGameDay,
    profile: profile,
    profileResolved: profile != null,
    teamIdsByCategoryId: const {'fem': 'me'},
    cards: cards,
  ),
);

TournamentMatchCardViewModel _next({String court = '3'}) =>
    posterCard('next', at: eventAt(15, 40), court: court, number: 5);

/// Vitória às 13:20 como lado B: o placar tem de aparecer do meu lado.
TournamentMatchCardViewModel _won({String type = 'Group', String pool = 'B'}) =>
    posterCard(
      'won',
      a: 'rj',
      b: 'me',
      status: TournamentMatchStatus.completed,
      at: eventAt(12, 50),
      endedAt: eventAt(13, 20),
      winner: 'me',
      type: type,
      pool: pool,
      sets: const [TournamentMatchSet(a: 17, b: 21)],
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('ingresso', () {
    test('próximo jogo: horário de São Paulo, quadra e adversárias', () {
      final ticket = _view([_next()], profile: posterProfile()).ticket!;
      expect(ticket.matchId, 'next');
      expect(ticket.eyebrow, 'Você joga');
      expect(ticket.timeLabel, '15:40');
      expect(ticket.countdown, 'em 30 min');
      expect(ticket.courtLabel, 'Quadra 3');
      expect(ticket.versusLead, 'você e Bia Rocha contra');
      expect(ticket.opponentsLabel, 'Carol Nunes e Dani Farias');
      expect([for (final o in ticket.opponents) o.initials], ['CN', 'DF']);
      expect(ticket.isLive, isFalse);
      expect(ticket.lastResult, isNull);
      expect(ticket.group, isNull);
      expect(ticket.next, isNull);
    });

    test('sem reconhecer o atleta no elenco, não chuta quem joga junto', () {
      expect(_view([_next()]).ticket!.versusLead, 'contra');
      expect(
        _view([
          _next(),
        ], profile: posterProfile(id: 'outro')).ticket!.versusLead,
        'contra',
      );
    });

    test('em quadra vence o jogo mais cedo e mostra o meu placar', () {
      final ticket = _view([
        posterCard('cedo', at: eventAt(14)),
        posterCard(
          'live',
          a: 'cd',
          b: 'me',
          at: eventAt(15),
          status: TournamentMatchStatus.inProgress,
          live: const MatchLiveScore(
            setsA: 0,
            setsB: 0,
            currentGamesA: 12,
            currentGamesB: 14,
          ),
        ),
      ]).ticket!;
      expect(ticket.matchId, 'live');
      expect(ticket.isLive, isTrue);
      expect(ticket.eyebrow, 'Você está em quadra');
      expect(ticket.timeLabel, '14 × 12');
      expect(ticket.countdown, isNull);
      expect(ticket.next!.matchId, 'cedo');
    });

    test('em quadra sem placar ao vivo não inventa número', () {
      final ticket = _view([
        posterCard('live', status: TournamentMatchStatus.inProgress),
      ]).ticket!;
      expect(ticket.timeLabel, 'Agora');
    });

    test('chamada para a quadra ainda não começou', () {
      final ticket = _view([
        posterCard('cedo', at: eventAt(14)),
        posterCard('called', at: eventAt(15), queue: 'on_court'),
      ]).ticket!;
      expect(ticket.matchId, 'called');
      expect(ticket.eyebrow, 'Chamaram seu jogo');
      expect(ticket.isLive, isFalse);
      expect(ticket.countdown, isNull);
      expect(ticket.timeLabel, '15:00');
    });

    test('sem horário nem quadra nem adversário', () {
      final ticket = _view([posterCard('m', b: '')]).ticket!;
      expect(ticket.timeLabel, 'Hoje');
      expect(ticket.countdown, isNull);
      expect(ticket.courtLabel, isNull);
      expect(ticket.opponentsLabel, 'A definir');
      expect(ticket.opponents, isEmpty);
    });

    test('com horário vem antes de sem horário; o seguinte fecha o dia', () {
      final ticket = _view([
        posterCard('sem', b: 'rj', number: 1),
        posterCard('17h', b: 'tn', at: eventAt(17), court: 'Quadra 2'),
        _next(),
      ]).ticket!;
      expect(ticket.matchId, 'next');
      expect(ticket.next!.timeLabel, '17:00');
      expect(ticket.next!.detail, 'Quadra 2 · Tati Melo e Nina Costa');
      final last = _view([_next(), posterCard('sem', b: 'rj')]).ticket!.next!;
      expect(last.timeLabel, 'Depois');
      expect(last.detail, 'Rafa Lima e Ju Paes');
    });

    test('atraso é dito como atraso', () {
      final ticket = _view([posterCard('m', at: eventAt(14, 40))]).ticket!;
      expect(ticket.countdown, 'atrasada 30 min');
    });

    test('jogo das 22h é hoje, mesmo já sendo amanhã em UTC', () {
      final ticket = _view([posterCard('m', at: eventAt(22))]).ticket!;
      expect(ticket.timeLabel, '22:00');
    });

    test('jogo de amanhã não vira ingresso', () {
      final view = _view([posterCard('m', at: eventAt(9, 0, 17))]);
      expect(view.ticket, isNull);
      expect(view.moment, TournamentPosterMoment.running);
    });
  });

  group('canhoto', () {
    test('último resultado na ótica do atleta', () {
      final result = _view([_won(), _next()]).ticket!.lastResult!;
      expect(result.matchId, 'won');
      expect(result.title, 'Vitória às 13:20');
      expect(result.tone, SpotlightTone.win);
      expect(result.score, '21 × 17');
      expect(result.opponentsLabel, 'Rafa Lima e Ju Paes');
    });

    test('melhor de três mostra sets; derrota em vermelho', () {
      final lost = posterCard(
        'lost',
        status: TournamentMatchStatus.completed,
        endedAt: eventAt(14, 5),
        winner: 'cd',
        bestOf: 3,
        sets: const [
          TournamentMatchSet(a: 21, b: 15),
          TournamentMatchSet(a: 18, b: 21),
          TournamentMatchSet(a: 9, b: 15),
        ],
      );
      final result = _view([_won(), lost, _next()]).ticket!.lastResult!;
      expect(result.title, 'Derrota às 14:05');
      expect(result.tone, SpotlightTone.live);
      expect(result.score, '1 × 2');
    });

    test('posição no grupo com jogo encerrado', () {
      final group = _view([_won(), _next()]).ticket!.group!;
      expect(group.title, 'Grupo B');
      expect(group.poolId, 'B');
      expect(group.rankLabel, '1º lugar');
      expect(group.caption, 'passam 2 por grupo');
    });

    test('jogo encerrado só em outro grupo não dá posição', () {
      final other = posterCard(
        'o',
        a: 'rj',
        b: 'tn',
        pool: 'A',
        status: TournamentMatchStatus.completed,
        winner: 'rj',
      );
      expect(_view([other, _next()]).ticket!.group, isNull);
    });

    test('melhores campanhas e todos contra todos não prometem corte', () {
      for (final offer in [
        posterOffer(overall: 8),
        posterOffer(extra: 2),
        posterOffer(format: 'Round Robin'),
      ]) {
        final group = _view([
          _won(),
          _next(),
        ], tournament: posterTournament(offers: [offer])).ticket!.group!;
        expect(group.caption, isNull);
      }
    });

    test('no mata-mata o grupo sai do ingresso', () {
      final semi = posterCard(
        'semi',
        type: 'Semi-Final',
        pool: '',
        at: eventAt(16),
      );
      expect(_view([_won(), semi]).ticket!.group, isNull);
    });
  });

  group('ao vivo agora', () {
    TournamentMatchCardViewModel live(
      String id, {
      String a = 'rj',
      String pool = 'A',
      String type = 'Group',
      MatchLiveScore? score,
    }) => posterCard(
      id,
      a: a,
      b: 'tn',
      pool: pool,
      type: type,
      court: '2',
      status: TournamentMatchStatus.inProgress,
      live: score,
    );

    test('as do atleta primeiro, até seis', () {
      final matches = _view([
        for (var i = 0; i < 7; i++) live('$i'),
        live('mine', a: 'me'),
      ]).liveMatches;
      expect(matches, hasLength(6));
      expect(matches.first.matchId, 'mine');
      expect(matches.first.isMine, isTrue);
      expect(matches[1].isMine, isFalse);
    });

    test('quadra, fase, nomes e placar corrente', () {
      final m = _view([
        live(
          'x',
          score: const MatchLiveScore(
            setsA: 0,
            setsB: 0,
            currentGamesA: 14,
            currentGamesB: 12,
          ),
        ),
      ]).liveMatches.single;
      expect(m.courtLabel, 'Quadra 2');
      expect(m.phaseLine, 'Feminino Iniciante · Grupo A');
      expect(m.teamA, 'Rafa Lima e Ju Paes');
      expect((m.scoreA, m.scoreB), ('14', '12'));
    });

    test('sem placar mostra traço; mata-mata fala a fase', () {
      final matches = _view([
        live('q', pool: '', type: 'knockout'),
        live('f', pool: '', type: 'Final'),
      ]).liveMatches;
      expect(matches.first.scoreA, '–');
      expect(
        [for (final m in matches) m.phaseLine],
        ['Feminino Iniciante · Eliminatórias', 'Feminino Iniciante · Final'],
      );
    });

    test('partida esquecida aberta não fica ao vivo em torneio concluído', () {
      final view = _view(
        [live('x')],
        tournament: posterTournament(status: TournamentListingStatus.completed),
        now: DateTime(2027, 1, 20),
      );
      expect(view.liveMatches, isEmpty);
      expect(view.header.statusPulses, isFalse);
    });
  });

  test('pódio só das categorias com final decidida', () {
    final cards = [
      posterCard(
        'final',
        a: 'cd',
        b: 'tn',
        pool: '',
        type: 'Final',
        status: TournamentMatchStatus.completed,
        winner: 'tn',
      ),
      posterCard('f2', category: 'masc', pool: '', type: 'Final'),
    ];
    final offers = [posterOffer(), posterOffer(id: 'masc')];
    final done = _view(
      cards,
      tournament: posterTournament(
        offers: offers,
        status: TournamentListingStatus.completed,
      ),
      now: DateTime(2027, 1, 20),
    ).podium.single;
    expect(done.categoryId, 'fem');
    expect(done.championLabel, 'Tati Melo e Nina Costa');
    expect([for (final p in done.players) p.initials], ['TM', 'NC']);

    // Não fica refém de o organizador encerrar o evento.
    final live = posterTournament(
      offers: offers,
      status: TournamentListingStatus.live,
    );
    final running = _view([cards.first], tournament: live);
    expect(running.moment, TournamentPosterMoment.running);
    expect(running.podium.single.categoryId, 'fem');
    final gameDay = _view([...cards, _next()], tournament: live);
    expect(gameDay.moment, TournamentPosterMoment.gameDay);
    expect(gameDay.podium.single.categoryId, 'fem');

    expect(_view([cards.last], tournament: live).podium, isEmpty);
    final cancelled = posterTournament(offers: offers, raw: 'cancelled');
    expect(_view(cards, tournament: cancelled).podium, isEmpty);
  });

  group('quem já está dentro', () {
    TournamentEnrolledTeam team(
      String id,
      List<String> names, {
      String? name,
    }) => TournamentEnrolledTeam(
      registrationId: 'r$id',
      teamId: id,
      displayName: name ?? names.join(' / '),
      members: [
        for (final n in names)
          TournamentEnrolledTeamMember(uid: n, name: n, initials: n[0]),
      ],
      categoryId: 'fem',
      categoryName: 'Feminino',
    );

    test('vazio é nulo', () => expect(buildPosterTeamsPreview([]), isNull));

    test('primeiros nomes na dupla, nome da equipe no trio', () {
      final preview = buildPosterTeamsPreview([
        team('1', ['Bia Rocha', 'Lu Prado']),
        team('2', ['Ana', 'Bel', 'Cris'], name: 'Trio do Sol'),
        team('3', ['Rafa Lima']),
      ])!;
      expect(
        [for (final t in preview.teams) t.label],
        ['Bia e Lu', 'Trio do Sol', 'Rafa'],
      );
      expect(preview.teams.first.fullName, 'Bia Rocha e Lu Prado');
      expect(preview.teams.first.members, hasLength(2));
      expect(preview.moreCount, 0);
    });

    test('corta em seis e conta o resto', () {
      final preview = buildPosterTeamsPreview([
        for (var i = 0; i < 38; i++) team('$i', ['Bia', 'Lu']),
      ])!;
      expect(preview.teams, hasLength(6));
      expect(preview.moreCount, 32);
    });
  });
}
