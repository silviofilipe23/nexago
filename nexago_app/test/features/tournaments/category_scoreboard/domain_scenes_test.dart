import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';

import 'domain_fixtures.dart';

/// As três cenas aprovadas no protótipo, conferidas texto a texto.
void main() {
  group('sábado 15:12, com a Bia', () {
    final view = saturdayView();

    test('a cabeça conta os encerrados e os que estão em quadra', () {
      expect(view.head.title, '8 de 16 jogos encerrados');
      expect(view.head.subtitle, '2 ao vivo');
    });

    test('a régua tem um traço por jogo, com o próximo da Bia marcado', () {
      expect(view.head.ticks, [
        for (var i = 0; i < 8; i++) ScoreboardTick.done,
        ScoreboardTick.live,
        ScoreboardTick.live,
        ScoreboardTick.mineNext,
        for (var i = 0; i < 5; i++) ScoreboardTick.upcoming,
      ]);
    });

    test('o palco traz os dois jogos ao vivo, em ordem de jogo', () {
      expect(view.pageIds, ['j9', 'j10']);
      expect(view.stageSemanticsLabel, 'Em quadra agora');

      final page = view.page('j9');
      expect(page.kind, ScoreboardStageKind.score);
      expect(page.courtLabel, 'Quadra 1');
      expect(page.gameLabel, 'Jogo 9');
      expect(page.statusLabel, 'Ao vivo desde 14:52');
      expect(page.statusTone, ScoreboardStatusTone.live);
      expect(page.phaseLabel, 'Grupo A, set único');
      expect((page.sideA.name, page.sideA.score), ('Nina / Carol', '14'));
      expect((page.sideB.name, page.sideB.score), ('Sol / Vivi', '11'));
      expect((page.sideA.isServing, page.sideB.isServing), (true, false));
      expect(page.sideA.setsLabel, isEmpty);
      expect(page.infoLine, 'Depois, nesta quadra: jogo 12');
      expect(page.isGold, isFalse);
      expect(page.follow?.isFollowing, isTrue);
      expect(page.follow?.label, 'Placar na tela bloqueada');
      expect(page.follow?.semanticsLabel, 'Deixar de seguir o jogo 9');
      expect(
        page.semanticsLabel,
        'Jogo 9, Grupo A, Quadra 1, Nina e Carol contra Sol e Vivi, ao vivo, '
        '14 a 11, saque de Nina e Carol',
      );
    });

    test('a quadra em que a Bia joga depois avisa que o jogo é dela', () {
      final page = view.page('j10');

      expect(page.infoLine, 'Depois, nesta quadra: jogo 11, o seu');
      expect(page.shortLabel, 'jogo 10, Quadra 2');
      expect(
        page.follow?.semanticsLabel,
        'Seguir o jogo 10, o placar vai para a tela bloqueada',
      );
    });

    test('o bloco laranja é o jogo 11, com o que corre naquela quadra', () {
      final next = view.myNext;

      expect(next?.matchId, 'j11');
      expect(next?.timeLabel, '15:40');
      expect(next?.timeCaption, 'previsto');
      expect(next?.placeLabel, 'Quadra 2, jogo 11');
      expect(next?.rivalLabel, 'contra Duda / Jô');
      expect(next?.footLeading, 'Lá agora: jogo 10, 16 a 18');
      expect(next?.footTrailing, 'Chance de vitória 58%');
      expect(next?.follow?.label, 'Seguir na tela bloqueada');
      expect(
        next?.semanticsLabel,
        'Seu próximo jogo. Jogo 11, Grupo A, Quadra 2, Bia e Lu contra Duda e '
        'Jô, previsto 15:40. Pôr no palco',
      );
      expect(view.myDay, isEmpty);
      expect(view.peek, ScoreboardPeek.myNext);
    });

    test('as seções seguem o estado e contam o jogo do bloco laranja', () {
      expect(view.outline, [
        'A seguir | horário previsto | 2 | j12',
        'Encerrados | mais recente primeiro | 8 | j8 j7 j6 j5 j4 j3 j2 j1',
        'A definir | domingo, 14/03 | 4 | j13 j14 j15 j16',
      ]);
      expect(view.sections.map((s) => s.id), [
        'scheduled:2027-03-13',
        'done:2027-03-13',
        'pending:2027-03-14',
      ]);
    });

    test('a faixa traz um cartão por jogo ao vivo, com nome curto', () {
      final [first, second] = view.strip;

      expect(first.caption, 'Quadra 1, jogo 9');
      expect(first.isLive, isTrue);
      expect(first.isWide, isFalse);
      expect(first.tone, ScoreboardStripTone.neutral);
      expect(first.lines.map((l) => (l.label, l.score, l.sets)), [
        ('Nina / Carol', '14', ''),
        ('Sol / Vivi', '11', ''),
      ]);
      expect(second.lines.last.label, 'Maria E. / Ana C.');
      expect(
        first.semanticsLabel,
        startsWith('Voltar ao palco no jogo 9. Jogo 9, Grupo A'),
      );
    });

    test('os filtros são os dela e as fases, na ordem da chave', () {
      expect(view.filters.map((f) => f.label), [
        'Tudo',
        'Meus jogos',
        'Meu grupo',
        'Grupos',
        'Semifinais',
        '3º lugar',
        'Final',
      ]);
      expect(view.filters.where((f) => f.isSelected).single.id, 'all');
    });

    test('a linha encerrada abre o detalhe e destaca quem ganhou', () {
      final row = view.row('j1');

      expect(row.opensDetail, isTrue);
      expect(row.numberLabel, '#1');
      expect(row.placeLabel, 'Grupo A');
      expect(row.placeTone, ScoreboardRowTone.muted);
      expect(row.timeLabel, isEmpty);
      expect(row.follow, isNull);
      expect(row.sideA.isMine, isTrue);
      expect(row.sideA.weight, ScoreboardNameWeight.strong);
      expect(row.sideB.weight, ScoreboardNameWeight.soft);
      expect((row.sideA.isDimmed, row.sideB.isDimmed), (false, true));
      expect(row.sideA.cells.single.text, '21');
      expect(row.sideA.cells.single.tone, ScoreboardCellTone.won);
      expect(row.sideB.cells.single.tone, ScoreboardCellTone.lost);
      expect(
        row.semanticsLabel,
        'Abrir a partida 1. Jogo 1, Grupo A, Quadra 1, Bia e Lu contra Nina e '
        'Carol, encerrado, 21 a 16, venceu Bia e Lu',
      );
    });

    test('a linha agendada vai para o palco e pode ser seguida', () {
      final row = view.row('j12');

      expect(row.opensDetail, isFalse);
      expect(row.placeLabel, 'Quadra 1');
      expect(row.placeTone, ScoreboardRowTone.strong);
      expect((row.timeLabel, row.timeCaption), ('15:40', 'Grupo B'));
      expect(row.follow?.isFollowing, isFalse);
      expect(row.sideA.weight, ScoreboardNameWeight.regular);
      expect(row.sideA.cells, isEmpty);
      expect(row.semanticsLabel, startsWith('Pôr no palco o jogo 12. Jogo 12'));
    });

    test('a linha a definir mostra a vaga, a quadra curta e o tom da fase', () {
      final row = view.row('j16');

      expect(row.opensDetail, isTrue);
      expect(row.placeLabel, 'Central');
      expect(row.placeTone, ScoreboardRowTone.muted);
      expect((row.timeLabel, row.timeCaption), ('11:00', 'Final'));
      expect(row.timeCaptionTone, ScoreboardRowTone.gold);
      expect(view.row('j15').timeCaptionTone, ScoreboardRowTone.bronze);
      expect(row.sideA.name, 'Vencedor do jogo 13');
      expect(row.sideA.isDimmed, isTrue);
      expect(row.follow, isNull);
    });
  });

  group('sábado 08:40, antes do primeiro jogo', () {
    final view = openingView();

    test('a cabeça diz que nada começou', () {
      expect(view.head.title, '16 jogos, nenhum começou');
      expect(view.head.subtitle, isEmpty);
      expect(view.head.ticks.first, ScoreboardTick.mineNext);
    });

    test('o palco é o relógio do primeiro jogo da Bia', () {
      final page = view.page('j1');

      expect(view.stageSemanticsLabel, 'Próximo a entrar em quadra');
      expect(page.kind, ScoreboardStageKind.clock);
      expect(page.statusLabel, 'Seu primeiro jogo');
      expect(page.statusTone, ScoreboardStatusTone.mine);
      expect(page.clockCaption, 'Previsto para hoje');
      expect(page.clockTime, '09:00');
      expect((page.chance?.percentA, page.chance?.percentB), (54, 46));
      expect(page.sideA.isMine, isTrue);
      expect(page.sideA.score, isEmpty);
      expect(page.infoLine, isEmpty);
    });

    test('ao lado fica o outro jogo do mesmo horário', () {
      expect(view.pageIds, ['j1', 'j2']);
      expect(view.page('j2').statusLabel, 'Agendado');
      expect(view.page('j2').statusTone, ScoreboardStatusTone.quiet);
      expect(view.page('j2').chance, isNull);
    });

    test('os outros jogos dela hoje viram cartões numerados', () {
      expect(view.myNext, isNull);
      expect(view.peek, ScoreboardPeek.myDay);
      expect(
        view.myDay.map(
          (c) => (c.timeLabel, c.ordinalLabel, c.placeLabel, c.rivalLabel),
        ),
        [
          ('11:00', 'Seu 2º jogo', 'Quadra 1, jogo 5', 'contra Sol / Vivi'),
          ('15:40', 'Seu 3º jogo', 'Quadra 2, jogo 11', 'contra Duda / Jô'),
        ],
      );
      expect(view.myDay.first.semanticsLabel, endsWith('. Pôr no palco'));
    });

    test('a lista traz os 12 agendados, inclusive o do palco', () {
      expect(view.outline, [
        'A seguir | horário previsto | 12 | '
            'j1 j2 j3 j4 j5 j6 j7 j8 j9 j10 j11 j12',
        'A definir | domingo, 14/03 | 4 | j13 j14 j15 j16',
      ]);
    });

    test('a faixa é um cartão só, laranja', () {
      final strip = view.strip.single;

      expect(strip.caption, 'Seu primeiro jogo, previsto 09:00');
      expect(strip.tone, ScoreboardStripTone.mine);
      expect(strip.isLive, isFalse);
      expect(strip.lines.map((l) => l.label), [
        'Bia / Lu x Nina / Carol',
        'Quadra 1, jogo 1',
      ]);
    });

    test('os cartões do dia somem nos filtros do mata-mata', () {
      expect(openingView(filter: 'phase:Final').myDay, isEmpty);
      expect(openingView(filter: 'groups').myDay, hasLength(2));
      expect(openingView(filter: 'phase:Final').peek, ScoreboardPeek.myDay);
    });
  });

  group('domingo 11:24, a final, com visitante', () {
    final view = decisionView();

    test('a cabeça anuncia a final', () {
      expect(view.head.title, 'A final está em quadra');
      expect(view.head.subtitle, '15 de 16 encerrados');
    });

    test('o palco é a final em ouro, no 2º set', () {
      final page = view.stagePages.single;

      expect(page.isGold, isTrue);
      expect(page.phaseLabel, 'Final, 2º set');
      expect(page.statusLabel, 'Ao vivo desde 11:06');
      expect((page.sideA.score, page.sideB.score), ('12', '14'));
      expect((page.sideA.setsLabel, page.sideB.setsLabel), ('1 set', '0 sets'));
      expect(page.sideB.isServing, isTrue);
      expect(page.infoLine, 'Sets 1 a 0, parcial 21 a 19');
      expect(page.follow?.isFollowing, isTrue);
      expect(
        page.semanticsLabel,
        'Jogo 16, Final, Quadra Central, Sol e Vivi contra Bia e Lu, ao vivo, '
        '2º set, 12 a 14, sets 1 a 0, parcial 21 a 19, saque de Bia e Lu',
      );
    });

    test('a faixa é ouro e larga, com a parcial de cada lado', () {
      final strip = view.strip.single;

      expect(strip.caption, 'Quadra Central, jogo 16, final, 2º set');
      expect(strip.tone, ScoreboardStripTone.gold);
      expect(strip.isWide, isTrue);
      expect(strip.lines.map((l) => (l.label, l.score, l.sets)), [
        ('Sol / Vivi', '12', '21'),
        ('Bia / Lu', '14', '19'),
      ]);
    });

    test('os encerrados separam por dia, o mais recente primeiro', () {
      expect(view.outline, [
        'Encerrados hoje | 14/03 | 3 | j15 j14 j13',
        'Encerrados no sábado | 13/03 | 12 | '
            'j12 j11 j10 j9 j8 j7 j6 j5 j4 j3 j2 j1',
      ]);
    });

    test('a linha em melhor de 3 traz uma célula por set', () {
      final row = view.row('j13');

      expect(row.placeLabel, 'Semi');
      expect(row.sideA.cells.map((c) => c.text), ['21', '17', '15']);
      expect(row.sideA.cells.map((c) => c.tone), [
        ScoreboardCellTone.won,
        ScoreboardCellTone.lost,
        ScoreboardCellTone.won,
      ]);
      expect(view.row('j15').placeTone, ScoreboardRowTone.bronze);
    });

    test('visitante não tem bloco, cartões nem filtros próprios', () {
      expect(view.myNext, isNull);
      expect(view.myDay, isEmpty);
      expect(view.peek, ScoreboardPeek.results);
      expect(view.filters.map((f) => f.id), [
        'all',
        'groups',
        'phase:Semifinais',
        'phase:3º lugar',
        'phase:Final',
      ]);
    });
  });
}
