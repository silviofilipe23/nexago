import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_bracket_path.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';

import 'focus_chave_fixtures.dart';
import 'focus_passe_fixtures.dart';

List<TournamentMatch> _m(List<TournamentMatchCardViewModel> cards) => [
  for (final c in cards) c.match,
];

FocusBracketView _view(
  List<TournamentMatchCardViewModel> cards, {
  bool isDouble = false,
  bool ended = false,
  Set<String> me = const {myTeam},
}) => focusBracketViewOf(
  matches: _m(cards),
  categoryId: 'cat',
  myTeamIds: me,
  isDoubleElimination: isDouble,
  campaignEnded: ended,
);

const _quarters = ['t-pedro', 't-bruno', myTeam, 't-zeca'];

void main() {
  group('focusBracketViewOf — eliminação simples', () {
    test('nas quartas: 3 vitórias, semifinal e final pela frente', () {
      final v = _view([...chaveGrupo(), ...chaveSimples()]);
      expect(v.stage, FocusBracketStage.playing);
      expect(v.winsToTitle, 3);
      expect(v.winsDone, 0);
      expect(v.next?.matchNumber, 27);
      expect(v.steps.map((s) => s.label), ['Semifinal', 'Final']);
      expect(v.steps.map((s) => s.match?.matchNumber), [30, 31]);
    });

    test('na final: 1 vitória, duas feitas, nada bloqueado', () {
      final v = _view(
        chaveSimples(quarters: _quarters, semis: const ['t-pedro', myTeam]),
      );
      expect((v.winsToTitle, v.winsDone, v.steps.length), (1, 2, 0));
    });

    test('adversário já definido na fase seguinte aparece no caminho', () {
      final v = _view(
        chaveSimples(
          quarters: const ['t-pedro', 't-bruno', myTeam, null],
          semis: const ['t-pedro', null],
        ),
      );
      expect(v.steps.single.opponentTeamId, 't-pedro');
    });

    test('sem fiação: mesma contagem, e a semifinal fica sem partida', () {
      final v = _view(chaveSimples(wired: false));
      expect(v.winsToTitle, 3);
      expect(v.steps.map((s) => s.label), ['Semifinal', 'Final']);
      // São duas semifinais: escolher uma seria chute.
      expect(v.steps.first.match, isNull);
      expect(v.steps.last.match?.matchNumber, 31);
    });

    test('perdeu a semifinal: joga o 3º lugar, sem número', () {
      final v = _view(
        chaveSimples(quarters: _quarters, semis: const ['t-pedro', 't-zeca']),
        ended: true,
      );
      expect(v.stage, FocusBracketStage.playing);
      expect(v.next?.matchNumber, 32);
      expect(v.winsToTitle, isNull);
      expect(v.steps, isEmpty);
    });

    test('bye na primeira rodada não conta como vitória nem como próxima', () {
      final v = _view(chaveComBye());
      expect(v.next?.matchNumber, 5);
      expect((v.winsToTitle, v.winsDone), (2, 0));
      expect(v.steps.map((s) => s.label), ['Final']);
    });

    test('a disputa de 3º lugar não entra na conta do título', () {
      for (final wired in [true, false]) {
        for (final quarters in [
          const [null, null, null, null],
          const [null, null, myTeam, null],
        ]) {
          final cards = chaveSimples(quarters: quarters, wired: wired);
          final withThird = _view(cards);
          final without = _view([
            for (final c in cards)
              if (!isThirdPlaceMatch(c.match)) c,
          ]);
          final expected = quarters[2] == null ? 3 : 2;
          expect(withThird.winsToTitle, expected);
          expect(without.winsToTitle, expected);
          expect(
            withThird.steps.map((s) => s.match?.id),
            without.steps.map((s) => s.match?.id),
          );
          expect(
            withThird.steps.where(
              (s) => s.match != null && isThirdPlaceMatch(s.match!),
            ),
            isEmpty,
          );
        }
      }
    });

    test('3º e 4º lugar saem da disputa, sem número do título', () {
      for (final (winner, place) in [(myTeam, 3), ('t-bruno', 4)]) {
        final v = _view(
          chaveSimples(
            quarters: _quarters,
            semis: const ['t-pedro', 't-zeca'],
            thirdWinner: winner,
          ),
          ended: true,
        );
        expect(v.stage, FocusBracketStage.ended);
        expect(v.outcome?.place, place);
        expect(v.outcome?.match?.matchNumber, 32);
        expect(v.winsToTitle, isNull);
      }
    });

    test('eliminado, vice e campeão', () {
      final out = _view(
        chaveSimples(quarters: const [null, null, 't-marcos', null]),
        ended: true,
      );
      expect(out.stage, FocusBracketStage.ended);
      expect(out.winsToTitle, isNull);
      expect(out.outcome?.place, isNull);
      expect(out.outcome?.phaseLabel, 'Quartas de final');

      List<TournamentMatchCardViewModel> decided(String winner) => chaveSimples(
        quarters: _quarters,
        semis: const ['t-pedro', myTeam],
        finalWinner: winner,
      );
      final runnerUp = _view(decided('t-pedro'), ended: true);
      expect(runnerUp.outcome?.place, 2);
      final champion = _view(decided(myTeam));
      expect(champion.outcome?.place, 1);
      expect(champion.winsToTitle, isNull);
    });

    test('venceu e a chave ainda não avançou: não herda a chave inteira', () {
      final cards = chaveSimples(quarters: _quarters);
      final behind = [
        for (final c in cards)
          if (c.match.matchNumber != 30) c,
        chaveMatch(30, round: 2, winnerTo: 31, winnerSlot: 'B'),
      ];
      final v = _view(behind);
      expect(v.stage, FocusBracketStage.awaitingAdvance);
      expect(v.winsToTitle, isNull);
    });

    test('ainda nos grupos: chave desenhada, vaga por conquistar', () {
      final v = _view([
        ...chaveGrupo(open: true),
        ...chaveSimples(seated: false),
      ]);
      expect(v.stage, FocusBracketStage.awaitingSeat);
      expect(v.winsToTitle, 3);
      expect(v.steps.length, 3);
    });

    test('caiu nos grupos: nada de vitórias do título', () {
      final v = _view([
        ...chaveGrupo(),
        ...chaveSimples(seated: false),
      ], ended: true);
      expect(v.stage, FocusBracketStage.ended);
      expect(v.winsToTitle, isNull);
      expect(v.outcome?.match, isNull);
    });

    test('categoria sem final só classifica: caminho sem número', () {
      final v = _view([
        for (final c in chaveSimples())
          if (c.match.round < 3) c,
      ]);
      expect(v.stage, FocusBracketStage.playing);
      expect(v.winsToTitle, isNull);
    });

    test('sem chave gerada', () {
      expect(_view(const []).stage, FocusBracketStage.noBracket);
      expect(_view(chaveGrupo(open: true)).stage, FocusBracketStage.groupsOpen);
      expect(_view(chaveGrupo()).stage, FocusBracketStage.awaitingDraw);
    });

    test('quem não está inscrito não lê número', () {
      expect(_view(chaveSimples(), me: const {}).winsToTitle, isNull);
    });
  });

  group('focusGroupSeatOf', () {
    FocusGroupSeat? seat(
      List<TournamentMatchCardViewModel> cards, {
      bool ended = false,
      int perGroup = 2,
      int overall = 0,
      int extra = 0,
      Set<String> me = const {myTeam},
    }) => focusGroupSeatOf(
      category: _m(cards),
      myTeamIds: me,
      campaignEnded: ended,
      qualifiersPerGroup: perGroup,
      overallQualifiers: overall,
      extraQualifiers: extra,
    );

    test('meu grupo aberto, fechado dentro e fechado fora', () {
      expect(seat(chaveDoisGrupos(myOpen: true)), FocusGroupSeat.open);
      expect(seat(chaveDoisGrupos()), FocusGroupSeat.qualified);
      expect(seat(chaveDoisGrupos(myPlace: 2)), FocusGroupSeat.qualified);
      expect(seat(chaveDoisGrupos(myPlace: 3)), FocusGroupSeat.out);
      expect(seat(chaveDoisGrupos(), me: const {'x'}), isNull);
    });

    test('jogo encerrado sem vencedor não fecha o grupo', () {
      final cards = [
        for (final c in chaveDoisGrupos())
          if (c.match.matchNumber != 5) c,
        chaveMatch(
          5,
          round: 0,
          poolId: 'B',
          a: 't-bruno',
          b: 't-igor',
          status: 'Completed',
        ),
      ];
      expect(seat(cards), FocusGroupSeat.open);
    });

    test('vaga que depende da comparação entre grupos fica em aberto', () {
      // As vagas desses modos não citam o grupo ("2º · melhor campanha").
      final cards = [
        for (final c in chaveDoisGrupos(myPlace: 2))
          if (c.match.isPoolMatch) c,
        chaveMatch(
          7,
          type: 'Final',
          slotA: '1º · melhor campanha',
          slotB: '2º · melhor campanha',
        ),
      ];
      expect(seat(cards, extra: 1), FocusGroupSeat.undecided);
      expect(seat(cards, overall: 2), FocusGroupSeat.undecided);
      // O 1º do grupo tem vaga direta no modo de vagas extras.
      final first = [
        for (final c in chaveDoisGrupos())
          if (c.match.isPoolMatch) c,
        cards.last,
      ];
      expect(seat(first, extra: 1), FocusGroupSeat.qualified);
    });

    test('vaga já ocupada por outra dupla não é mais do atleta', () {
      final cards = chaveTodosContraTodos(
        order: const ['t-pedro', 't-bruno', myTeam, 't-vini'],
      );
      expect(seat(cards, ended: true), FocusGroupSeat.thirdPlace);
      final taken = [
        ...cards.take(cards.length - 1),
        chaveMatch(
          cards.last.match.matchNumber,
          type: 'Third Place',
          a: 't-vini',
          b: 't-igor',
          slotA: '3º Grupo A',
          slotB: '4º Grupo A',
        ),
      ];
      expect(seat(taken, ended: true), FocusGroupSeat.out);
    });
  });

  test('folga só existe na primeira rodada', () {
    final bracket = [
      for (final m in _m(chaveDeGruposComBye()))
        if (!m.isPoolMatch) m,
    ];
    expect(
      [
        for (final m in bracket)
          if (focusIsBye(m, bracket)) m.matchNumber,
      ],
      [4, 6],
    );
    final v = _view(chaveDeGruposComBye());
    expect(v.winsToTitle, isNull);
    expect(v.steps.map((s) => s.hasBye), [true, false, false]);
  });

  group('focusBracketViewOf — dupla eliminação', () {
    test('invicto segue pela chave dos vencedores', () {
      final v = _view(chaveDupla(), isDouble: true);
      expect(v.winsToTitle, 3);
      expect(v.steps.map((s) => s.label), [
        'Vencedores · Rodada 2',
        'Grande final',
      ]);
    });

    test('na repescagem segue a fiação de lá', () {
      final v = _view(chaveDupla(lostFirst: true), isDouble: true);
      expect(
        focusBracketPhaseLabel(v.next!, const []),
        'Repescagem · Rodada 1',
      );
      expect(v.winsToTitle, 2);
      expect(v.steps.map((s) => s.label), ['Grande final']);
    });

    test('perdeu uma e a repescagem ainda não o tem: não acabou', () {
      final v = _view([
        chaveDupla(lostFirst: true).first,
        ...chaveDupla().skip(1),
      ], isDouble: true);
      expect(v.stage, FocusBracketStage.awaitingAdvance);
    });
  });

  test('de onde vem o adversário', () {
    final semi = chaveMatch(
      30,
      slotA: 'Vencedor Jogo #27',
      slotB: '1º Grupo A',
    ).match;
    expect(focusSlotSourceLabel(semi, 'A', const []), 'Vencedor do Jogo 27');
    expect(focusSlotSourceLabel(semi, 'B', const []), '1º do Grupo A');

    // Sem o texto da vaga, a fiação responde.
    final bare = chaveMatch(30).match;
    final feeders = [
      chaveMatch(27, winnerTo: 30, winnerSlot: 'A').match,
      chaveMatch(9, loserTo: 30, loserSlot: 'B').match,
    ];
    expect(focusSlotSourceLabel(bare, 'A', feeders), 'Vencedor do Jogo 27');
    expect(focusSlotSourceLabel(bare, 'B', feeders), 'Perdedor do Jogo 9');
    expect(focusSlotSourceLabel(bare, 'A', const []), isNull);
  });

  test('a semente do grupo acompanha a dupla nas fases seguintes', () {
    final bracket = _m(chaveSimples(quarters: _quarters));
    expect(focusGroupSeedsByTeam(bracket)[myTeam], '2ºB');
    expect(focusGroupSeedOf('5ª melhor campanha'), isNull);
  });

  group('focusCurrentRoundOf', () {
    test('rodada grande sai no bloco do atleta', () {
      final round16 = [
        for (var i = 1; i <= 8; i++)
          chaveMatch(i, a: i == 6 ? myTeam : 'a$i', b: 'b$i').match,
      ];
      final round = focusCurrentRoundOf(round16, round16[5])!;
      expect(round.total, 8);
      expect(round.matches.map((m) => m.matchNumber), [5, 6, 7, 8]);
    });

    test('sem partida do atleta, a primeira em aberto; bye não prende', () {
      final matches = [
        chaveMatch(1, a: 'x').match,
        chaveMatch(2, a: 'y', b: 'z', winner: 'y').match,
        chaveMatch(3, type: 'Final', round: 2, a: 'x', b: 'y').match,
      ];
      final bracket = bracketMatchesForCategory(matches, 'cat');
      expect(focusCurrentRoundOf(bracket, null)!.label, 'Final');
    });
  });

  test('o dia só aparece quando não é hoje', () {
    final now = DateTime.utc(2026, 12, 27, 15);
    expect(focusBracketClock(DateTime.utc(2026, 12, 27, 20), now), (
      time: '17:00',
      day: null,
    ));
    expect(focusBracketClock(DateTime.utc(2026, 12, 28, 20), now), (
      time: '17:00',
      day: 'Seg 28/12',
    ));
  });
}
