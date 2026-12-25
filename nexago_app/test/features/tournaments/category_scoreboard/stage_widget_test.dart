import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_dots.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_motion.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_strip.dart';

import 'stage_view_fixtures.dart';

double _atQ(ScoreboardMetrics m, double q) =>
    m.midOffset + (m.highOffset - m.midOffset) * q;

void main() {
  setUpAll(loadStageFonts);

  Finder glyph(ScoreboardStageGlyph glyph) => find.byWidgetPredicate(
    (w) => w is ScoreboardStageIcon && w.glyph == glyph,
  );

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  ScoreboardPalette paletteOf(WidgetTester tester) =>
      ScoreboardPalette.of(tester.element(find.byType(StageHarness)));

  group('toques', () {
    testWidgets('tocar no cabeçalho e no placar abre a partida', (
      tester,
    ) async {
      final calls = await pumpStage(tester, pages: [livePage]);

      await tester.tapAt(tester.getCenter(find.text('Quadra 1')));
      await tester.tapAt(tester.getCenter(find.text('14')));

      expect(calls.log, ['open m9', 'open m9']);
    });

    testWidgets('seguir, placar grande e próxima avisam cada um o seu', (
      tester,
    ) async {
      final calls = await pumpStage(
        tester,
        pages: [livePage, liveBestOfThreePage],
      );

      await tester.tap(find.text('Placar na tela bloqueada'));
      await tester.tap(glyph(ScoreboardStageGlyph.expand));
      await tester.tap(glyph(ScoreboardStageGlyph.next));

      expect(calls.log, ['follow m9', 'zoom', 'next']);
    });

    testWidgets('sem seguir, o botão abre a partida', (tester) async {
      final calls = await pumpStage(tester, pages: [donePage]);

      await tester.tap(find.text('Abrir a partida'));

      expect(calls.log, ['open m5']);
      expect(glyph(ScoreboardStageGlyph.bell), findsNothing);
    });

    testWidgets('arrastar para o lado passa a página sem abrir a partida', (
      tester,
    ) async {
      final calls = await pumpStage(
        tester,
        pages: [livePage, liveBestOfThreePage],
      );

      await tester.dragFrom(
        tester.getCenter(find.text('11')),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jogo 10'), findsOneWidget);
      expect(find.text('Jogo 9'), findsNothing);
      expect(
        tester
            .widget<ScoreboardStageDots>(find.byType(ScoreboardStageDots))
            .current,
        1,
      );
      expect(calls.log, isEmpty);
    });

    testWidgets('todo botão tem ao menos 44 por 44', (tester) async {
      await pumpStage(tester, pages: [livePage, liveBestOfThreePage]);

      final buttons = find.byType(ScoreboardStagePressable);
      expect(buttons, findsNWidgets(3));
      for (final element in buttons.evaluate()) {
        final size = element.size ?? Size.zero;
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });
  });

  group('página de placar', () {
    testWidgets('melhor de 3 no placar grande mostra sets e parciais', (
      tester,
    ) async {
      await pumpStage(tester, pages: [liveBestOfThreePage], at: (_) => 0);

      expect(find.text('1 set'), findsOneWidget);
      expect(find.text('0 sets'), findsOneWidget);
      expect(find.text('saque'), findsOneWidget);
      expect(find.text('Sets 1 a 0, parcial 21 a 19'), findsOneWidget);
      expect(
        tester.getCenter(find.text('16')).dy,
        lessThan(tester.getCenter(find.text('18')).dy),
      );
      expect(glyph(ScoreboardStageGlyph.shrink), findsOneWidget);
    });

    testWidgets('encerrada apaga quem perdeu e mantém a minha dupla', (
      tester,
    ) async {
      await pumpStage(tester, pages: [donePage]);

      final palette = paletteOf(tester);
      expect(colorOf(tester, '19'), palette.faintInk);
      expect(colorOf(tester, '21'), palette.ink);
      expect(colorOf(tester, 'Bia e\u00a0Lu'), palette.mineInk);
      expect(find.byType(ScoreboardStagePulse), findsNothing);
      expect(find.text('saque'), findsNothing);
    });

    testWidgets('a final pinta a página de ouro e o laranja some', (
      tester,
    ) async {
      await pumpStage(tester, pages: [goldPage]);

      final palette = paletteOf(tester);
      final page = tester.widget<ScoreboardStagePageView>(
        find.byType(ScoreboardStagePageView),
      );
      expect(page.colors.ground, palette.gold);
      expect(colorOf(tester, 'Bia e\u00a0Lu'), palette.onGold);
      expect(colorOf(tester, 'Ao vivo desde 11:06'), palette.onGoldSolidInk);
    });

    testWidgets('nome comprido aparece inteiro no meio e no placar grande', (
      tester,
    ) async {
      const name = 'Maria Eduarda Albuquerque e\u00a0Ana Carolina Vasconcelos';
      final page = _withNames(liveBestOfThreePage, name);

      for (final offset in [0.0, metricsFor().midOffset]) {
        await pumpStage(tester, pages: [page], at: (_) => offset);

        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(name).first,
            matching: find.byType(RichText),
          ),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
      }
    });
  });

  group('página de relógio', () {
    testWidgets('mostra hora, nomes e chance com a minha dupla em laranja', (
      tester,
    ) async {
      await pumpStage(tester, pages: [clockPage]);

      final palette = paletteOf(tester);
      expect(find.text('Previsto para hoje'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
      expect(find.text('x'), findsOneWidget);
      expect(find.text('chance de vitória antes do jogo'), findsOneWidget);
      expect(colorOf(tester, '54%'), palette.mineInk);
      expect(colorOf(tester, '46%'), palette.ink);
      expect(colorOf(tester, 'Seu primeiro jogo'), palette.mineInk);
    });

    testWidgets('sem o dado, não fala em chance', (tester) async {
      await pumpStage(tester, pages: [clockWithoutChancePage]);

      expect(find.text('chance de vitória antes do jogo'), findsNothing);
      expect(find.text('Seguir na tela bloqueada'), findsOneWidget);
    });

    testWidgets('a definir mostra a hora apagada e abre a partida', (
      tester,
    ) async {
      await pumpStage(tester, pages: [pendingPinnedPage]);

      expect(colorOf(tester, '--:--'), paletteOf(tester).softInk);
      expect(find.text('Abrir a partida'), findsOneWidget);
    });
  });

  group('botões redondos', () {
    testWidgets('com uma página só, some o de próxima', (tester) async {
      await pumpStage(tester, pages: [livePage]);

      expect(glyph(ScoreboardStageGlyph.next), findsNothing);
      expect(glyph(ScoreboardStageGlyph.previous), findsNothing);
      expect(find.byType(ScoreboardStageDots), findsNothing);
    });

    testWidgets('na página fixada vira X e avisa', (tester) async {
      final calls = await pumpStage(tester, pages: [pendingPinnedPage]);

      expect(
        find.bySemanticsLabel('Tirar o jogo 14 do palco e voltar ao agora'),
        findsOneWidget,
      );
      await tester.tap(glyph(ScoreboardStageGlyph.close));

      expect(calls.log, ['next']);
    });

    testWidgets('na última do agora aponta para trás', (tester) async {
      await pumpStage(tester, pages: [livePage, liveBestOfThreePage]);

      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(glyph(ScoreboardStageGlyph.previous), findsOneWidget);
      expect(
        find.bySemanticsLabel('Ir para o jogo 9, Quadra 1'),
        findsOneWidget,
      );
    });

    testWidgets('com uma fixada depois, a última do agora segue em frente', (
      tester,
    ) async {
      await pumpStage(tester, pages: [livePage, pendingPinnedPage]);

      expect(glyph(ScoreboardStageGlyph.next), findsOneWidget);
    });

    testWidgets('em tela baixa some o de placar grande', (tester) async {
      await pumpStage(
        tester,
        pages: [livePage],
        metrics: metricsFor(size: const Size(375, 667)),
      );

      expect(glyph(ScoreboardStageGlyph.expand), findsNothing);
      expect(glyph(ScoreboardStageGlyph.shrink), findsNothing);
    });
  });

  group('faixa', () {
    final pages = [livePage, liveBestOfThreePage];
    final cards = [stripCard(9), stripCard(10)];

    bool pagesVisible(WidgetTester tester) => tester
        .widget<Visibility>(
          find.ancestor(
            of: find.byType(PageView, skipOffstage: false),
            matching: find.byType(Visibility),
          ),
        )
        .visible;

    testWidgets('no meio só há páginas', (tester) async {
      await pumpStage(tester, pages: pages, strip: cards);

      expect(find.byType(ScoreboardStageStrip), findsNothing);
      expect(pagesVisible(tester), isTrue);
    });

    testWidgets('subindo, a faixa entra antes de as páginas saírem', (
      tester,
    ) async {
      await pumpStage(
        tester,
        pages: pages,
        strip: cards,
        at: (m) => _atQ(m, 0.42),
      );

      expect(find.byType(ScoreboardStageStrip), findsOneWidget);
      expect(pagesVisible(tester), isTrue);
    });

    testWidgets('no alto as páginas somem, mas seguem montadas', (
      tester,
    ) async {
      final calls = await pumpStage(
        tester,
        pages: pages,
        strip: cards,
        at: (m) => m.highOffset,
      );

      expect(pagesVisible(tester), isFalse);
      expect(find.byType(PageView, skipOffstage: false), findsOneWidget);
      expect(find.bySemanticsLabel(livePage.semanticsLabel), findsNothing);

      await tester.tap(find.text('Quadra 2, jogo 10'));
      expect(calls.log, ['strip m10']);
    });

    testWidgets('com três cartões rola para o lado, o largo em 212', (
      tester,
    ) async {
      await pumpStage(
        tester,
        pages: pages,
        strip: [stripCard(9), stripCard(10, isWide: true), stripCard(11)],
        at: (m) => m.highOffset,
      );

      double widthOf(String id) =>
          tester.getSize(find.byKey(ValueKey('scoreboard-strip-$id'))).width;
      expect(widthOf('m9'), 168);
      expect(widthOf('m10'), 212);

      final before = tester.getTopLeft(find.text('Quadra 3, jogo 11')).dx;
      await tester.drag(
        find.byType(ScoreboardStageStrip),
        const Offset(-150, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Quadra 3, jogo 11')).dx,
        lessThan(before),
      );
    });
  });

  group('leitor de tela', () {
    testWidgets('lê a página inteira, o seguir ligado e a próxima', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpStage(tester, pages: [livePage, liveBestOfThreePage]);

      expect(
        tester.getSemantics(find.bySemanticsLabel(livePage.semanticsLabel)),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Deixar de seguir o jogo 9')),
        isSemantics(isButton: true, isToggled: true, hasTapAction: true),
      );
      expect(find.bySemanticsLabel('Placar grande'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Ir para o jogo 10, Quadra 2'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('14'), findsNothing);
      handle.dispose();
    });
  });

  group('movimento', () {
    double pulseOpacity(WidgetTester tester) => tester
        .widget<FadeTransition>(
          find.descendant(
            of: find.byType(ScoreboardStagePulse),
            matching: find.byType(FadeTransition),
          ),
        )
        .opacity
        .value;

    testWidgets('o ponto do ao vivo pulsa', (tester) async {
      await pumpStage(tester, pages: [livePage], reduceMotion: false);
      await tester.pump(const Duration(milliseconds: 600));

      expect(pulseOpacity(tester), lessThan(1));
    });

    testWidgets('com reduzir movimento ele fica parado', (tester) async {
      await pumpStage(tester, pages: [livePage]);
      await tester.pump(const Duration(milliseconds: 600));

      expect(pulseOpacity(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('escondida atrás da faixa, a página para de pulsar', (
      tester,
    ) async {
      await pumpStage(
        tester,
        pages: [livePage],
        strip: const [],
        at: (m) => m.highOffset,
        reduceMotion: false,
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  for (final size in const [Size(320, 844), Size(430, 932), Size(834, 1194)]) {
    testWidgets('desenha todas as páginas em $size sem estouro', (
      tester,
    ) async {
      final pages = [
        livePage,
        liveBestOfThreePage,
        donePage,
        clockPage,
        pendingPinnedPage,
        goldPage,
      ];
      for (final page in pages) {
        for (final fraction in [0.0, 0.5, 1.0]) {
          await pumpStage(
            tester,
            pages: [page],
            strip: [stripCard(9, isWide: true), stripCard(10, isWide: true)],
            metrics: metricsFor(size: size),
            at: (m) => m.highOffset * fraction,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  }

  testWidgets('no ouro a cor do botão cheio é a mesma nos dois temas', (
    tester,
  ) async {
    Future<Color> solidIn(Brightness brightness) async {
      await pumpStage(tester, pages: [goldPage], brightness: brightness);
      await tester.pumpAndSettle();
      return ScoreboardStageColors.of(paletteOf(tester), isGold: true).onSolid;
    }

    expect(await solidIn(Brightness.dark), await solidIn(Brightness.light));
  });
}

ScoreboardStagePage _withNames(ScoreboardStagePage page, String name) =>
    ScoreboardStagePage(
      matchId: page.matchId,
      state: page.state,
      kind: page.kind,
      courtLabel: page.courtLabel,
      gameLabel: page.gameLabel,
      statusLabel: page.statusLabel,
      statusTone: page.statusTone,
      phaseLabel: page.phaseLabel,
      sideA: ScoreboardStageSide(name: name, score: '16'),
      sideB: page.sideB,
      shortLabel: page.shortLabel,
      semanticsLabel: page.semanticsLabel,
    );
