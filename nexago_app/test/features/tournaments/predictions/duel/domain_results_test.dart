import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_session.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_source.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'duel_domain_fixtures.dart';

TournamentMatchCardViewModel _decided(
  String id, {
  String winner = 'A',
  String sets = '21-10 21-10',
  String a = 'Lu Pri',
  String type = 'group',
}) => duelCard(
  id,
  status: kDuelDone,
  winner: winner,
  sets: sets,
  a: a,
  type: type,
);

void main() {
  final results = duelView(biaSource(), biaPicks).results;

  test('resumo e posição', () {
    expect(results.subtitle, '9 acertos em 13');
    expect(results.checkedSummary, '9 acertos em 13');
    expect(results.rankLabel, '9 pontos, 7º de 38');
    expect(results.rankSemanticLabel, '9 pontos, 7º de 38. Abrir o Ranking');
  });

  test('ao vivo: placar com o meu lado primeiro e a torcida', () {
    final [ahead, behind] = results.live;

    expect(ahead.pickedName, 'Hugo e Alê');
    expect(ahead.standingLabel, 'Você está na frente');
    expect(ahead.shortStanding, 'na frente');
    expect(ahead.myScore, '14-11');
    expect(ahead.courtLabel, 'Quadra 1, 2º set');
    expect(ahead.phaseLabel, 'Quartas, Masculino Intermediário');
    expect((ahead.crowd?.sideA, ahead.crowd?.sideB), (14, 12));
    expect(ahead.crowd?.label, '14 de 26 foram com você');
    expect(ahead.lines.map((l) => (l.sets, l.points, l.isMine)), [
      ('1', '14', true),
      ('0', '11', false),
    ]);

    expect(behind.pickedName, 'Pedro e Samuca');
    expect(behind.shortStanding, 'atrás');
    expect(behind.myScore, '13-16');
    expect(behind.crowd?.label, '8 de 24 foram com você');
    expect(results.noteTitle, isNull);
  });

  test('vão começar, por horário', () {
    expect(results.waiting.map((w) => (w.pickedName, w.subtitle)), [
      ('Tati e Mel', 'Contra Sol e Vivi, previsto 15:40'),
      ('Caio e Juca', 'Contra Léo e Tom, previsto 16:20'),
    ]);
    expect(
      results.waiting.first.semanticLabel,
      'Trocar o palpite em Tati e Mel',
    );
  });

  test('conferidos: do mais recente ao mais antigo, com o veredito', () {
    expect(results.checked, hasLength(14));
    PredictionDuelChecked game(String id) =>
        results.checked.firstWhere((g) => g.matchId == id);

    expect(results.checked.first.matchId, 'j14');
    expect(results.checked.last.matchId, 'j01');
    expect(game('j12').name, 'Léo e Tom');
    expect(game('j12').resultLine, 'Venceram Igor e Beto, 2 a 0');
    expect(game('j12').detailLine, 'Quartas, 24 de 32 foram com você');
    expect(game('j12').pointsLabel, '+1');
    expect(game('j13').name, 'Bel e Edu');
    expect(game('j13').resultLine, 'Perderam para Malu e Zé, 2 a 1');
    expect(game('j13').verdictLabel, 'Você errou');
    expect(game('j13').pointsLabel, '0');
    expect(game('j10').name, 'Tati e Mel');
    expect(game('j10').resultLine, 'Venceram Duda e Jô, 2 a 0');
    expect(game('j10').detailLine, 'Quartas, você não palpitou');
    expect(game('j10').verdictLabel, 'Sem palpite');
    expect(game('j10').pointsLabel, isEmpty);
  });

  test('o traço segue a ordem dos jogos', () {
    expect(results.trail, hasLength(14));
    expect(results.trail.first, PredictionDuelVerdict.miss);
    expect(results.trail[9], PredictionDuelVerdict.noPick);
    expect(results.trail.last, PredictionDuelVerdict.hit);
    expect(results.categories.map((c) => c.id), ['fem', 'masc', 'misto']);
  });

  test('singular, solo, final e placar que não serve', () {
    final view = duelView(
      duelSource([
        _decided('solo', a: 'Ana'),
        _decided('perdeu', a: 'Ana', winner: 'B', sets: '10-21'),
        _decided('final', type: 'Final'),
        _decided('desistiu', sets: '10-21'),
      ]),
      {'final': 'final-A', 'perdeu': 'perdeu-A'},
    ).results;
    PredictionDuelChecked game(String id) =>
        view.checked.firstWhere((g) => g.matchId == id);

    expect(view.subtitle, '1 acerto em 2');
    expect(game('solo').resultLine, 'Venceu Nina e Carol, 2 a 0');
    expect(game('perdeu').resultLine, 'Perdeu para Nina e Carol, 1 a 0');
    expect(game('final').pointsLabel, '+4');
    expect(game('desistiu').resultLine, 'Venceram Nina e Carol');
  });

  test('sem ranking: nem posição nem torcida, e o resto fica', () {
    final view = duelView(duelSource(duelCards), biaPicks).results;

    expect(view.rankLabel, 'Ver ranking');
    expect(view.rankSemanticLabel, 'Abrir o Ranking');
    expect(view.live.first.crowd, isNull);
    expect(view.subtitle, '9 acertos em 13');
    expect(
      view.checked.firstWhere((g) => g.matchId == 'j12').detailLine,
      'Quartas',
    );
  });

  test('torcida de um só, que sou eu, vai no singular', () {
    final view = duelView(
      duelSource(
        [duelCard('m', status: kDuelLive)],
        entries: [
          for (final person in ['x', 'y'])
            TournamentPredictionEntry(userId: person, picks: {'m': 'm-B'}),
        ],
      ),
      {'m': 'm-A'},
    );

    expect(view.results.live.single.crowd?.label, '1 de 3 foi com você');
  });

  group('recado da folha fechada', () {
    test('torcendo: o que ainda está em jogo', () {
      final source = biaSource();
      final picks = {...biaPicks, 'j18': 'j18-A', 'j20': 'j20-A'};
      final session = PredictionDuelSession.start(
        source,
        picks,
      ).cheer(source, picks);
      final note = duelView(source, picks, session).results;

      expect(note.noteTitle, 'Até 9 pontos ainda em jogo para você');
      expect(note.noteBody, '2 jogos ao vivo e 4 que vão começar');
    });

    test('largada', () {
      final cards = [
        duelCard('g1', time: '09:00'),
        duelCard('g2', time: '09:40'),
      ];
      List<TournamentPredictionEntry> people(int count) => [
        for (var i = 0; i < count; i++)
          TournamentPredictionEntry(userId: 'p$i', picks: {'g1': 'g1-A'}),
      ];
      PredictionDuelResults lineup(
        int count, [
        Map<String, String> picks = const {},
      ]) => duelView(duelSource(cards, entries: people(count)), picks).results;

      final none = lineup(21);
      expect(none.subtitle, 'Primeiro jogo previsto 09:00');
      expect(none.rankLabel, 'Ver ranking');
      expect(none.noteTitle, 'Nenhum jogo começou');
      expect(none.noteBody, '21 pessoas já palpitaram neste torneio');
      expect(none.isEmpty, isTrue);
      expect(lineup(1).noteBody, '1 pessoa já palpitou neste torneio');
      expect(lineup(0).noteBody, isNull);

      final one = lineup(21, {'g1': 'g1-A'});
      expect(one.noteTitle, '1 palpite dado');
      expect(one.noteBody, 'Dá para trocar até cada jogo começar');
      expect(
        lineup(21, {'g1': 'g1-A', 'g2': 'g2-B'}).noteTitle,
        '2 palpites dados',
      );
    });

    test('entre jogos, com e sem palpite em jogo', () {
      final cards = [_decided('d'), duelCard('m')];
      final waiting = duelView(duelSource(cards), {'m': 'm-A'}).results;
      expect(waiting.noteTitle, 'Até 1 ponto ainda em jogo para você');
      expect(waiting.noteBody, '1 jogo que vai começar');

      final idle = duelView(duelSource(cards)).results;
      expect(idle.subtitle, 'Nenhum palpite conferido');
      expect(idle.noteTitle, 'Nenhum palpite em jogo agora');
      expect(idle.noteBody, 'Falta 1 palpite em jogo aberto');
    });
  });

  group('lista de abertos', () {
    PredictionDuelQueueList list(
      Map<String, String> picks, [
      String category = '',
    ]) {
      final source = biaSource();
      final session = PredictionDuelSession.start(source, picks);
      return duelView(
        source,
        picks,
        session.filteredBy(source, picks, category),
      ).queueList;
    }

    test('por horário, com a etiqueta de cada jogo', () {
      final queue = list(biaPicks);

      expect(queue.title, 'Faltam 2 de 4');
      expect(queue.groups.map((g) => (g.label, g.games.length)), [
        ('Previsto 15:40', 2),
        ('Previsto 16:20', 1),
        ('Previsto 17:00', 1),
      ]);
      expect(
        [for (final g in queue.groups) ...g.games.map((x) => x.statusLabel)],
        ['Palpitado', 'Falta', 'Palpitado', 'Falta, vale 4'],
      );
      expect(
        queue.groups.first.games.first.semanticLabel,
        'Sol e Vivi contra Tati e Mel, seu palpite é Tati e Mel',
      );
      expect(
        queue.groups.last.games.single.status,
        PredictionDuelQueueStatus.missingFinal,
      );
    });

    test('ação no plural, no singular e em dia', () {
      final two = list(biaPicks);
      expect(two.actionLabel, 'Dar os 2 que faltam');
      expect(two.actionMatchId, 'j18');
      expect(two.actionIsPrimary, isTrue);

      final one = list({...biaPicks, 'j18': 'j18-A'});
      expect(one.title, 'Falta 1 de 4');
      expect(one.actionLabel, 'Dar o palpite que falta');
      expect(one.actionMatchId, 'j20');

      final none = list({...biaPicks, 'j18': 'j18-A', 'j20': 'j20-A'});
      expect(none.title, '4 jogos abertos');
      expect(none.actionLabel, 'Voltar ao palco');
      expect(none.actionMatchId, isNull);
      expect(none.actionIsPrimary, isFalse);

      expect(list(biaPicks, 'masc').title, '1 jogo aberto');
    });

    test('filtros com o que falta em cada categoria', () {
      final filters = list(biaPicks, 'fem').filters;

      expect(filters.map((f) => (f.label, f.missing, f.isSelected)), [
        ('Todas', 2, false),
        ('Feminino Iniciante', 1, true),
        ('Masculino Intermediário', 0, false),
        ('Misto Livre', 1, false),
      ]);
      expect(filters.first.semanticLabel, 'Todas as categorias, faltam 2');
      expect(filters[1].semanticLabel, 'Feminino Iniciante, falta 1');
      expect(filters[2].semanticLabel, 'Masculino Intermediário, em dia');
    });

    test('sem horário vai para o fim', () {
      final source = PredictionDuelSource(
        allCards: [duelCard('x', time: null), duelCard('y', number: 9)],
      );
      expect(duelView(source).queueList.groups.map((g) => g.label), [
        'Previsto 15:40',
        'Horário a definir',
      ]);
    });
  });
}
