import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_group_view.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_scenarios.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'focus_passe_grupo_fixtures.dart';

RoundScenario _s({
  required bool won,
  int? rank,
  bool? qualifies,
  String text = '',
}) => RoundScenario(won: won, rank: rank, qualifies: qualifies, text: text);

void main() {
  group('focusGroupVerdictOf', () {
    test('vencer passa e perder não: "Vença e você avança."', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 2, qualifies: true),
          _s(won: false, rank: 3, qualifies: false),
        ]),
        'Vença e\nvocê avança.',
      );
    });

    test('perder em aberto não muda o que a vitória garante', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1, qualifies: true),
          _s(won: false),
        ]),
        'Vença e\nvocê avança.',
      );
    });

    test('os dois desfechos passam', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1, qualifies: true),
          _s(won: false, rank: 2, qualifies: true),
        ]),
        'Você avança\nde qualquer jeito.',
      );
    });

    test('sem garantia na vitória, não promete nada', () {
      expect(focusGroupVerdictOf(const []), isNull);
      expect(focusGroupVerdictOf([_s(won: true), _s(won: false)]), isNull);
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1),
          _s(won: false, rank: 3, qualifies: false),
        ]),
        isNull,
      );
    });
  });

  group('focusScenarioFaceOf', () {
    test('avança, com e sem destino declarado', () {
      final s = _s(won: true, rank: 1, qualifies: true, text: '1º do grupo');
      expect(focusScenarioFaceOf(s), (title: 'Avança em 1º', detail: ''));
      expect(focusScenarioFaceOf(s, destination: 'quartas às 14:30'), (
        title: 'Avança em 1º',
        detail: 'Quartas às 14:30',
      ));
    });

    test('fora', () {
      expect(
        focusScenarioFaceOf(
          _s(won: false, rank: 3, qualifies: false, text: '3º do grupo'),
        ),
        (title: 'Fica fora', detail: '3º do grupo'),
      );
    });

    test('posição certa, vaga em disputa', () {
      expect(
        focusScenarioFaceOf(
          _s(
            won: true,
            rank: 2,
            text: '2º do grupo · a vaga depende da classificação geral',
          ),
        ),
        (title: '2º do grupo', detail: 'A vaga depende da classificação geral'),
      );
    });

    test('posição em aberto', () {
      expect(
        focusScenarioFaceOf(
          _s(won: false, text: 'Perdendo, sua posição depende do placar.'),
        ),
        (title: 'Em aberto', detail: 'Sua posição depende do placar.'),
      );
    });
  });

  group('focusGroupCutsOf', () {
    List<(int, String, bool)> cuts(
      int rows,
      int qualifiers, {
      int overall = 0,
      int extra = 0,
    }) => [
      for (final c in focusGroupCutsOf(
        rowCount: rows,
        qualifiersPerGroup: qualifiers,
        overallQualifiers: overall,
        extraQualifiers: extra,
      ))
        (c.after, c.label, c.disputed),
    ];

    test('por grupo', () {
      expect(cuts(4, 2), [(2, 'avançam 2', false)]);
      expect(cuts(3, 1), [(1, 'avança 1', false)]);
      expect(cuts(2, 3), [(2, 'avançam 2', false)]);
      expect(cuts(0, 2), isEmpty);
    });

    test('vagas extras: diretos e a colocação disputada', () {
      expect(cuts(4, 3, extra: 4), [
        (2, 'avançam 2', false),
        (3, '+ os 4 melhores 3ºs', true),
      ]);
      expect(cuts(4, 2, extra: 1), [
        (1, 'avança 1', false),
        (2, '+ o melhor 2º', true),
      ]);
      expect(cuts(2, 3, extra: 4), [(2, 'avançam 2', false)]);
    });

    test('melhores campanhas: a posição não corta ninguém', () {
      expect(cuts(4, 2, overall: 8), isEmpty);
    });
  });

  test('rodada só fecha com todos os jogos encerrados', () {
    int closed(List<TournamentMatchCardViewModel> cards) =>
        focusGroupClosedRoundsOf([for (final c in cards) c.match]);
    expect(closed(grupoB()), 2);
    expect(closed(grupoB(othersDone: false)), 2);
    expect(closed(grupoB(mine: const [(21, 15), (21, 12)])), 3);
    expect(closed(const []), 0);
  });
}
