import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_logic.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'domain_fixtures.dart';

const _completed = TournamentMatchStatus.completed;

/// Partida de rodada do mata-mata como o gerador grava: "knockout" + rodada.
TournamentMatchCardViewModel ko(
  int number,
  int round,
  int winnerTo, {
  String a = '',
  String b = '',
  String slotA = '',
  String slotB = '',
  String? winner,
}) => card(
  number,
  type: 'knockout',
  round: round,
  winnerTo: winnerTo,
  a: a,
  b: b,
  slotA: slotA,
  slotB: slotB,
  bestOf: 1,
  status: winner == null ? TournamentMatchStatus.scheduled : _completed,
  winner: winner,
  sets: winner == null ? const [] : [winner == a ? (21, 15) : (15, 21)],
);

TournamentMatchCardViewModel end(
  int number,
  int round, {
  String type = 'Final',
  String a = '',
  String b = '',
  String slotA = '',
  String slotB = '',
  String? winner,
}) => card(
  number,
  type: type,
  round: round,
  a: a,
  b: b,
  slotA: slotA,
  slotB: slotB,
  bestOf: 1,
  status: winner == null ? TournamentMatchStatus.scheduled : _completed,
  winner: winner,
  sets: winner == null ? const [] : [winner == a ? (21, 15) : (15, 21)],
);

/// 3 duplas: a Bia folga (jogo 1) e já está na final.
List<TournamentMatchCardViewModel> threeTeams() => [
  ko(1, 0, 3, a: 'bia'),
  ko(2, 0, 3, a: 'nina', b: 'sol'),
  end(3, 1, a: 'bia', slotB: 'Vencedor Jogo #2'),
];

/// 5 duplas: três folgas (jogos 1, 3 e 4).
List<TournamentMatchCardViewModel> fiveTeams() => [
  ko(1, 0, 5, a: 'bia'),
  ko(2, 0, 5, a: 'nina', b: 'sol'),
  ko(3, 0, 6, a: 'duda'),
  ko(4, 0, 6, a: 'tati'),
  ko(5, 1, 7, a: 'bia', slotB: 'Vencedor Jogo #2'),
  ko(6, 1, 7, a: 'duda', b: 'tati'),
  end(7, 2, slotA: 'Vencedor Jogo #5', slotB: 'Vencedor Jogo #6'),
  end(
    8,
    2,
    type: 'Third Place',
    slotA: 'Perdedor Jogo #5',
    slotB: 'Perdedor Jogo #6',
  ),
];

/// 6 duplas, tudo jogado. A Bia folgou, perdeu a semi e o 3º lugar.
List<TournamentMatchCardViewModel> sixTeamsPlayed() => [
  ko(1, 0, 5, a: 'bia'),
  ko(2, 0, 5, a: 'nina', b: 'sol', winner: 'sol'),
  ko(3, 0, 6, a: 'duda'),
  ko(4, 0, 6, a: 'tati', b: 're', winner: 'tati'),
  ko(5, 1, 7, a: 'bia', b: 'sol', winner: 'sol'),
  ko(6, 1, 7, a: 'duda', b: 'tati', winner: 'duda'),
  end(7, 2, a: 'sol', b: 'duda', winner: 'sol'),
  end(8, 2, type: 'Third Place', a: 'bia', b: 'tati', winner: 'tati'),
];

List<String> listed(CategoryScoreboardView view) => [
  for (final section in view.sections) ...section.rows.map((r) => r.matchId),
];

List<String> chanceIds(
  List<TournamentMatchCardViewModel> cards, {
  Set<String> teams = biaTeams,
}) => [
  for (final match in scoreboardChanceCandidates(
    cards: cards,
    athleteTeamIds: teams,
  ))
    match.id,
];

void main() {
  group('folga da chave não é jogo', () {
    test('3 duplas: o próximo de quem folgou é a final', () {
      final view = viewOf(threeTeams(), teams: biaTeams);

      expect(view.pageIds, ['j3']);
      expect(view.head.title, '2 jogos, nenhum começou');
      expect(view.head.ticks, [
        ScoreboardTick.upcoming,
        ScoreboardTick.mineNext,
      ]);
      expect(listed(view), ['j2', 'j3']);
    });

    test('5 duplas: as três folgas saem, a vaga à espera fica', () {
      final view = viewOf(fiveTeams(), teams: biaTeams);

      expect(listed(view), unorderedEquals(['j2', 'j5', 'j6', 'j7', 'j8']));
      expect(view.pageIds, ['j5']);
      expect(view.head.ticks, hasLength(5));
    });

    test('o rótulo da rodada não muda por tirar as folgas', () {
      final view = viewOf(fiveTeams());

      expect(view.row('j2').timeCaption, 'Quartas de final');
      expect(view.filters.map((f) => f.label), [
        'Tudo',
        'Quartas de final',
        'Semifinais',
        '3º lugar',
        'Final',
      ]);
      expect(listed(viewOf(fiveTeams(), filter: 'phase:Quartas de final')), [
        'j2',
      ]);
    });

    test('6 duplas com tudo jogado chega ao último jogo', () {
      final view = viewOf(sixTeamsPlayed());

      expect(view.stageSemanticsLabel, 'Último jogo');
      expect(view.pageIds, ['j8']);
      expect(view.head.title, '6 de 6 jogos encerrados');
      expect(view.sections.map((s) => s.title), ['Encerrados']);
    });

    test('quem folgou e já foi eliminado não tem próximo jogo', () {
      final view = viewOf(sixTeamsPlayed(), teams: biaTeams);

      expect(view.myNext, isNull);
      expect(view.stagePages.single.state, ScoreboardMatchState.done);
      final mine = viewOf(
        sixTeamsPlayed(),
        teams: biaTeams,
        filter: ScoreboardFilterIds.mine,
      );
      expect(listed(mine), ['j8', 'j5']);
      expect(mine.head.subtitle, '0 vitórias, 2 derrotas');
    });

    test('antes de os grupos fecharem a folga é uma vaga, e também sai', () {
      final view = viewOf([
        ko(1, 0, 3, slotA: '1º Grupo A'),
        ko(2, 0, 3, slotA: '2º Grupo A', slotB: '1º Grupo B'),
        end(3, 1, slotA: '1º Grupo A', slotB: 'Vencedor Jogo #2'),
      ]);

      expect(listed(view), ['j2', 'j3']);
    });

    test('chave antiga, sem fiação, reconhece pela rodada seguinte', () {
      final view = viewOf([
        card(1, type: 'knockout', a: 'bia'),
        card(2, type: 'knockout', a: 'nina', b: 'sol'),
        card(3, round: 1, a: 'bia', slotB: 'Vencedor Jogo #2'),
      ], teams: biaTeams);

      expect(listed(view), ['j2', 'j3']);
    });

    test('a folga não pede chance de vitória', () {
      expect(chanceIds(threeTeams()), isEmpty);
      expect(chanceIds(threeTeams(), teams: visitor), ['j2']);
    });

    test('lista só de folga, ou vazia, não estoura', () {
      // Mesma equipe nas duas: a segunda também está à espera, com folga.
      final onlyByes = [ko(1, 0, 2, a: 'bia'), ko(2, 1, 1, a: 'bia')];

      expect(
        buildCategoryScoreboardView(
          cards: onlyByes,
          athleteTeamIds: biaTeams,
          followedMatchIds: const {},
          winProbabilityA: const {},
          now: saturdayNow,
        ),
        isNull,
      );
      expect(chanceIds(onlyByes), isEmpty);
    });
  });

  group('chamado para a quadra', () {
    TournamentMatchCardViewModel called(int number, String a, String b) => card(
      number,
      a: a,
      b: b,
      pool: 'A',
      time: at(saturday, '16:00'),
      queueStatus: 'on_court',
    );

    final cards = [
      card(1, a: 'bia', b: 'nina', pool: 'A', time: at(saturday, '15:30')),
      card(2, a: 're', b: 'malu', pool: 'A', time: at(saturday, '15:30')),
      called(3, 'sol', 'duda'),
      called(4, 'tati', 'maria'),
    ];

    test('ocupa o palco antes do próximo do atleta, que vira o bloco', () {
      final view = viewOf(cards, teams: biaTeams);

      expect(view.pageIds, ['j3', 'j4']);
      expect(view.stageSemanticsLabel, 'Próximo a entrar em quadra');
      expect(view.stagePages.first.statusLabel, 'Chamado para a quadra');
      expect(view.myNext?.matchId, 'j1');
      expect(view.peek, ScoreboardPeek.myNext);
    });

    test('não tira do palco o que está ao vivo', () {
      final view = viewOf([
        ...cards,
        card(
          5,
          a: 'nina',
          b: 'sol',
          pool: 'A',
          status: TournamentMatchStatus.inProgress,
          time: at(saturday, '17:00'),
        ),
      ]);

      expect(view.pageIds, ['j5']);
    });

    test('outro jogo do atleta chamado antes não se diz o primeiro', () {
      final view = viewOf([
        cards.first,
        called(3, 'bia', 'duda'),
      ], teams: biaTeams);

      expect(view.strip.single.caption, 'Seu jogo, chamado para a quadra');
      expect(view.myNext?.matchId, 'j1');
    });

    test('não tem teto de páginas', () {
      final many = [for (var i = 1; i <= 8; i++) called(i, 'a$i', 'b$i')];

      expect(viewOf(many).stagePages, hasLength(8));
    });
  });

  test('categoria inteira às 08:00 não passa de 6 páginas nem de 6 buscas', () {
    final cards = [
      for (var i = 1; i <= 16; i++)
        card(
          i,
          a: i == 9 ? 'bia' : 'a$i',
          b: 'b$i',
          pool: 'A',
          time: at(saturday, '08:00'),
        ),
    ];

    expect(viewOf(cards, teams: biaTeams).pageIds, [
      'j9',
      'j1',
      'j2',
      'j3',
      'j4',
      'j5',
    ]);
    expect(chanceIds(cards), hasLength(6));
  });
}
