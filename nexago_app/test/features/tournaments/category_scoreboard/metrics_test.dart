import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';

ScoreboardMetrics _metrics({
  Size size = const Size(390, 844),
  EdgeInsets padding = const EdgeInsets.only(top: 59, bottom: 34),
  ScoreboardPeek peek = ScoreboardPeek.myNext,
}) => ScoreboardMetrics.resolve(size: size, padding: padding, peek: peek);

void main() {
  group('encaixes da folha', () {
    test('no iPhone do desenho os três encaixes batem com o protótipo', () {
      final metrics = _metrics();

      expect(metrics.high, 184);
      expect(metrics.mid, 460);
      expect(metrics.low, 554);
      expect(metrics.dockTop, 754);
      expect(metrics.snapOffsets, [0, 94, 370]);
      expect(metrics.initialOffset, 94);
    });

    test('quanto menos a cabeça da folha mostra, mais baixo ela encaixa', () {
      final myNext = _metrics();
      final myDay = _metrics(peek: ScoreboardPeek.myDay);
      final results = _metrics(peek: ScoreboardPeek.results);

      expect(myDay.low, myNext.low + 8);
      expect(results.low, myNext.low + 20);
    });

    test('tela baixa não tem placar grande: sobram o meio e o alto', () {
      final metrics = _metrics(
        size: const Size(375, 667),
        padding: const EdgeInsets.only(top: 20),
      );

      expect(metrics.hasBigScore, isFalse);
      expect(metrics.low, metrics.mid);
      expect(metrics.snapOffsets, [0, metrics.highOffset]);
      expect(metrics.initialOffset, 0);
      expect(metrics.bigToMid(0), 1);
    });

    test('celular deitado: a folha fica só no alto e o palco vira faixa', () {
      final metrics = _metrics(
        size: const Size(844, 390),
        padding: const EdgeInsets.only(bottom: 21),
      );

      expect(metrics.hasStage, isFalse);
      expect(metrics.hasBigScore, isFalse);
      expect(metrics.low, metrics.high);
      expect(metrics.snapOffsets, [0]);
      expect(metrics.initialOffset, 0);
      expect(metrics.midToHigh(0), 1);
      expect(metrics.sheetTop(0), metrics.high);
      expect(metrics.stageHeight(0), metrics.high);
      expect(metrics.settleTarget(offset: 0, restOffset: 0), isNull);
    });

    test('sem área segura embaixo a doca ainda descola da borda', () {
      final metrics = _metrics(padding: const EdgeInsets.only(top: 24));

      expect(metrics.dockBottom, ScoreboardMetrics.minDockBottom);
    });
  });

  group('palco e folha para uma rolagem', () {
    test('a folha sobe com a rolagem e para no encaixe alto', () {
      final metrics = _metrics();

      expect(metrics.sheetTop(0), 554);
      expect(metrics.sheetTop(94), 460);
      expect(metrics.sheetTop(370), 184);
      expect(metrics.sheetTop(900), 184);
    });

    test('o palco passa por baixo dos cantos da folha até prender', () {
      final metrics = _metrics();

      expect(metrics.stageHeight(94), 460 + ScoreboardMetrics.sheetCorner);
      expect(metrics.stageHeight(370), 184);
      expect(metrics.stageHeight(900), 184);
    });

    test('os dois trechos da viagem vão de 0 a 1 e não passam', () {
      final metrics = _metrics();

      expect(metrics.bigToMid(0), 0);
      expect(metrics.bigToMid(47), 0.5);
      expect(metrics.bigToMid(500), 1);
      expect(metrics.midToHigh(94), 0);
      expect(metrics.midToHigh(232), 0.5);
      expect(metrics.midToHigh(900), 1);
    });
  });

  group('onde a folha assenta ao ser solta', () {
    final metrics = _metrics();

    test('puxão curto volta ao encaixe mais próximo', () {
      expect(metrics.settleTarget(offset: 120, restOffset: 94), 94);
      expect(metrics.settleTarget(offset: 70, restOffset: 94), 94);
    });

    test('passou do limiar, vai ao encaixe seguinte no sentido do gesto', () {
      expect(metrics.settleTarget(offset: 140, restOffset: 94), 370);
      expect(metrics.settleTarget(offset: 50, restOffset: 94), 0);
      expect(metrics.settleTarget(offset: 300, restOffset: 370), 94);
    });

    test('acima do encaixe alto a lista rola livre', () {
      expect(metrics.settleTarget(offset: 370, restOffset: 94), isNull);
      expect(metrics.settleTarget(offset: 800, restOffset: 370), isNull);
    });
  });
}
