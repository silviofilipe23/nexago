import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_outsider_strip.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_panel.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_top_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/tournament_podium_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';

import 'podium_page_test_support.dart';
import 'podium_panel_test_support.dart';

void main() {
  setUpAll(loadPodiumFonts);

  /// Destinos tocados, na ordem.
  late List<String> opened;
  setUp(() => opened = []);

  Widget app(
    PodiumScreenView view, {
    Brightness brightness = Brightness.dark,
    bool reduceMotion = true,
    ScrollBehavior behavior = const MaterialScrollBehavior(),
  }) => podiumApp(
    ScrollConfiguration(
      behavior: behavior,
      child: TournamentPodiumBody(
        view: view,
        onBack: () => opened.add('voltar'),
        onOpenMatch: (id) => opened.add('partida $id'),
        onOpenTeam: (id) => opened.add('equipe $id'),
        onOpenAward: (id) => opened.add('destaque $id'),
        onOpenBracket: (id) => opened.add('chave $id'),
        onShareCampaign: (story) => opened.add('story ${story.campaign.wins}V'),
      ),
    ),
    brightness: brightness,
    reduceMotion: reduceMotion,
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    PodiumScreenView? view,
    double width = 390,
    double height = 844,
    bool reduceMotion = true,
  }) async {
    useScreen(tester, width: width, height: height);
    await tester.pumpWidget(
      app(view ?? screenView(), reduceMotion: reduceMotion),
    );
    await settle(tester);
  }

  PodiumStage stage(WidgetTester tester) =>
      tester.widget(find.byType(PodiumStage));
  double stageHeight(WidgetTester tester) =>
      tester.getSize(find.byType(PodiumStage)).height;
  PodiumPanel panel(WidgetTester tester) =>
      tester.widget(find.byType(PodiumPanel));
  String title(WidgetTester tester) =>
      tester.widget<PodiumTopBar>(find.byType(PodiumTopBar)).categoryName;
  double scrollOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;
  Finder stepAt(int place) => find.descendant(
    of: find.byType(PodiumStage),
    matching: find.bySemanticsLabel(RegExp('^$placeº lugar')),
  );

  Future<void> tapCategory(WidgetTester tester, String name) async {
    final item = find.descendant(
      of: find.byType(PodiumDock),
      matching: find.text(name),
    );
    await tester.ensureVisible(item);
    await tester.pump();
    await tester.tap(item);
    await settle(tester);
  }

  Future<void> scrollBy(WidgetTester tester, double distance) async {
    await tester.dragFrom(const Offset(195, 600), Offset(0, -distance));
    await settle(tester);
  }

  /// O painel encosta no palco: nem fresta, nem sobreposição.
  void expectNoSeam(WidgetTester tester) => expect(
    tester.getBottomLeft(find.byType(PodiumStage)).dy,
    moreOrLessEquals(
      tester.getTopLeft(find.byType(PodiumPanel)).dy,
      epsilon: 0.01,
    ),
  );

  group('ao abrir', () {
    testWidgets('mostra a categoria inicial com o degrau do atleta aceso', (
      tester,
    ) async {
      await open(tester);

      expect(title(tester), 'Feminino Iniciante');
      expect(stage(tester).selectedPlace, 2);
      expect(stage(tester).collapse, 0);
      expect(find.text('Você foi vice-campeã'), findsOneWidget);
      expect(stageHeight(tester), PodiumStage.expandedHeightOf(femCategory));
      expectNoSeam(tester);
    });

    testWidgets('soma a área segura ao palco', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      await open(tester);

      expect(
        stageHeight(tester),
        PodiumStage.expandedHeightOf(femCategory) + 59,
      );
      expectNoSeam(tester);
    });

    testWidgets('conteúdo que cabe não rola', (tester) async {
      await open(tester, view: screenView(initial: 'rainha'), height: 1000);
      await scrollBy(tester, 300);

      expect(scrollOffset(tester), 0);
      expect(stage(tester).collapse, 0);
    });
  });

  group('degrau', () {
    testWidgets('tocar troca o painel e a cor da campanha', (tester) async {
      await open(tester);
      final silver = panel(tester).accent;
      await tester.tap(stepAt(1));
      await settle(tester);

      expect(stage(tester).selectedPlace, 1);
      expect(find.text('Campeãs'), findsOneWidget);
      expect(find.text('Você foi vice-campeã'), findsNothing);
      expect(panel(tester).accent, isNot(silver));
    });

    testWidgets('a faixa de quem ficou de fora abre o painel dele', (
      tester,
    ) async {
      await open(tester, view: screenView(initial: 'quarteto'));
      expect(find.text('Você ficou em 4º'), findsOneWidget);

      await tester.tap(stepAt(1));
      await settle(tester);
      expect(find.text('Você ficou em 4º'), findsNothing);

      await tester.tap(find.byType(PodiumOutsiderStrip));
      await settle(tester);
      expect(stage(tester).selectedPlace, PodiumPanel.outsiderPlace);
      expect(find.text('Você ficou em 4º'), findsOneWidget);
    });
  });

  group('rolagem', () {
    testWidgets('encolhe o palco, que fica preso e tocável', (tester) async {
      await open(tester);
      await scrollBy(tester, 254);

      expect(stage(tester).collapse, closeTo(1, 0.01));
      expect(stageHeight(tester), closeTo(PodiumStage.collapsedHeight, 0.5));
      expect(tester.getTopLeft(find.byType(PodiumStage)).dy, 0);

      await tester.tap(stepAt(1));
      await settle(tester);
      expect(stage(tester).selectedPlace, 1);
    });

    testWidgets('arrastar pelo palco também rola', (tester) async {
      await open(tester);
      await tester.drag(find.byType(PodiumStage), const Offset(0, -120));
      await settle(tester);

      // Os primeiros pontos só decidem que o gesto é um arrasto.
      expect(scrollOffset(tester), closeTo(100, 1));
      expect(stage(tester).collapse, greaterThan(0));
      expectNoSeam(tester);
    });

    testWidgets('o degrau responde com a lista ainda deslizando', (
      tester,
    ) async {
      await open(tester, height: 640);
      await tester.flingFrom(
        const Offset(195, 440),
        const Offset(0, -60),
        2400,
      );
      await tester.pump();
      final before = scrollOffset(tester);
      await tester.pump(const Duration(milliseconds: 30));
      expect(scrollOffset(tester), greaterThan(before), reason: 'em inércia');

      await tester.tap(stepAt(3));
      await settle(tester);
      expect(stage(tester).selectedPlace, 3);
    });

    testWidgets('passar para um painel mais curto não move a rolagem', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(stepAt(1));
      await settle(tester);
      await scrollBy(tester, 600);
      final before = scrollOffset(tester);
      expect(before, greaterThan(200));

      await tester.tap(stepAt(3));
      await settle(tester);
      expect(scrollOffset(tester), before);
      expect(stage(tester).selectedPlace, 3);
    });

    testWidgets('no fim, o último atalho fica acima da barra', (tester) async {
      await open(tester);
      await scrollBy(tester, 900);

      expect(
        tester.getBottomLeft(find.text('Chave da categoria')).dy,
        lessThan(tester.getTopLeft(find.byType(PodiumDock)).dy),
      );
    });

    testWidgets('puxar além do topo no iOS não abre fresta', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(
        app(screenView(), behavior: const _BouncingBehavior()),
      );
      await settle(tester);
      final gesture = await tester.startGesture(const Offset(195, 300));
      await gesture.moveBy(const Offset(0, 40));
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();

      expect(scrollOffset(tester), lessThan(0));
      expectNoSeam(tester);
      await gesture.up();
      await settle(tester);
      expect(scrollOffset(tester), closeTo(0, 0.5));
    });
  });

  group('categoria', () {
    testWidgets('o trilho troca palco, painel, título e botão', (tester) async {
      await open(tester);
      await scrollBy(tester, 254);
      await tapCategory(tester, 'Masculino Intermediário');

      expect(stage(tester).category.categoryId, 'masc');
      expect(title(tester), 'Masculino Intermediário');
      expect(find.text('Campeões'), findsOneWidget);
      expect(find.text('Ver a chave da categoria'), findsOneWidget);
      expect(find.text('Compartilhar meu pódio'), findsNothing);
      expect(scrollOffset(tester), 0);
      expect(stage(tester).collapse, 0);
    });

    testWidgets('volta ao degrau inicial da categoria', (tester) async {
      await open(tester);
      await tester.tap(stepAt(3));
      await settle(tester);
      await tapCategory(tester, 'Misto Livre');
      await tapCategory(tester, 'Feminino Iniciante');

      expect(stage(tester).selectedPlace, 2);
    });

    testWidgets('deslizar o palco troca, e para nas pontas', (tester) async {
      await open(tester);
      Future<void> swipe(double dx) async {
        await tester.drag(find.byType(PodiumStage), Offset(dx, 0));
        await settle(tester);
      }

      await swipe(120);
      expect(title(tester), 'Feminino Iniciante');
      await swipe(-120);
      expect(title(tester), 'Masculino Intermediário');
      await swipe(120);
      expect(title(tester), 'Feminino Iniciante');
      for (var i = 0; i < 6; i++) {
        await swipe(-120);
      }
      expect(title(tester), 'Rainha da Praia');
    });

    testWidgets('deslize curto ou inclinado não troca', (tester) async {
      await open(tester);
      await tester.drag(find.byType(PodiumStage), const Offset(-40, 0));
      await settle(tester);
      expect(title(tester), 'Feminino Iniciante');

      final gesture = await tester.startGesture(const Offset(300, 300));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-40, 70));
      await gesture.up();
      await settle(tester);
      expect(title(tester), 'Feminino Iniciante');
      expect(stage(tester).selectedPlace, 2);
    });

    testWidgets('palcos de alturas diferentes trocam sem salto', (
      tester,
    ) async {
      await open(tester, reduceMotion: false);
      final from = stageHeight(tester);
      final to = PodiumStage.expandedHeightOf(rainhaCategory);
      final item = find.text('Rainha da Praia');
      await tester.ensureVisible(item);
      await tester.pump();
      await tester.tap(item);
      await tester.pump();
      expect(stageHeight(tester), closeTo(from, 1));

      await tester.pump(const Duration(milliseconds: 60));
      expect(stageHeight(tester), inExclusiveRange(from, to));
      expectNoSeam(tester);
      await settle(tester);
      expect(stageHeight(tester), to);
    });
  });

  group('dados que chegam depois', () {
    testWidgets('a tela se ajeita na categoria do atleta', (tester) async {
      await open(tester, view: screenView(initial: 'masc'));
      await tester.pumpWidget(app(screenView()));
      await settle(tester);

      expect(title(tester), 'Feminino Iniciante');
      expect(stage(tester).selectedPlace, 2);
      expectNoSeam(tester);
    });

    testWidgets('resultado em outra categoria não tira o espectador dali', (
      tester,
    ) async {
      final spectator = [rainhaCategory, mascCategory];
      expect(spectator.any((c) => c.isViewerHighlighted), isFalse);
      await open(
        tester,
        view: screenView(categories: spectator, initial: 'rainha'),
      );
      await tester.pumpWidget(
        app(screenView(categories: spectator, initial: 'masc')),
      );
      await settle(tester);

      expect(title(tester), 'Rainha da Praia');
      expectNoSeam(tester);
    });

    testWidgets('de uma categoria do atleta para outra dele, também fica', (
      tester,
    ) async {
      await open(tester, view: screenView(initial: 'quarteto'));
      await tester.pumpWidget(app(screenView()));
      await settle(tester);

      expect(title(tester), 'Quarteto Misto 4x4');
    });

    testWidgets('mas não tira do lugar quem já escolheu ou rolou', (
      tester,
    ) async {
      await open(tester, view: screenView(initial: 'masc'));
      await tester.tap(stepAt(2));
      await settle(tester);
      await tester.pumpWidget(app(screenView()));
      await settle(tester);
      expect(title(tester), 'Masculino Intermediário');
      expect(stage(tester).selectedPlace, 2);

      await tester.pumpWidget(const SizedBox());
      await open(tester, view: screenView(initial: 'quarteto'));
      await scrollBy(tester, 60);
      await tester.pumpWidget(app(screenView()));
      await settle(tester);
      expect(title(tester), 'Quarteto Misto 4x4');
    });

    testWidgets('categoria que some devolve à inicial', (tester) async {
      await open(tester);
      await tapCategory(tester, 'Misto Livre');
      await tester.pumpWidget(
        app(screenView(categories: [femWithStory, mascCategory])),
      );
      await settle(tester);

      expect(title(tester), 'Feminino Iniciante');
      expect(stageHeight(tester), PodiumStage.expandedHeightOf(femCategory));
    });
  });

  group('ações', () {
    for (final (name, initial, label, target) in const [
      ('pódio', 'fem', 'Compartilhar meu pódio', 'story 3V'),
      ('campanha', 'quarteto', 'Compartilhar minha campanha', 'story 3V'),
      ('chave', 'masc', 'Ver a chave da categoria', 'chave masc'),
    ]) {
      testWidgets('botão laranja: $name', (tester) async {
        await open(tester, view: screenView(initial: initial));
        await tester.tap(find.text(label));
        expect(opened, [target]);
      });
    }

    testWidgets('compartilhar sem story fica desabilitado', (tester) async {
      await open(tester, view: screenView(categories: [femCategory]));
      final button = tester.widget<PosterPillButton>(
        find.byType(PosterPillButton),
      );
      expect(button.onTap, isNull);
    });

    testWidgets('o atalho da chave some quando o botão já é a chave', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Chave da categoria'), findsOneWidget);
      await tapCategory(tester, 'Masculino Intermediário');
      expect(find.text('Chave da categoria'), findsNothing);
    });

    testWidgets('cada linha do painel leva ao seu lugar', (tester) async {
      await open(tester, height: 1400);
      await tester.tap(find.text('Placar da final'));
      await tester.tap(find.text('Quartas'));
      await tester.tap(find.text('Melhor jogadora, eleita por votação'));
      await tester.tap(find.text('Perfil da dupla'));
      await tester.tap(find.text('Chave da categoria'));
      await tester.tap(find.bySemanticsLabel('Voltar'));

      expect(opened, [
        'partida match-final',
        'partida match-quartas-2',
        'destaque fem',
        'equipe team-2',
        'chave fem',
        'voltar',
      ]);
    });

    testWidgets('voltar responde com o palco encolhido', (tester) async {
      await open(tester);
      await scrollBy(tester, 254);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(opened, ['voltar']);
    });
  });

  group('cabe sem estourar', () {
    for (final brightness in Brightness.values) {
      for (final width in const [360.0, 390.0, 430.0, 820.0]) {
        testWidgets('${width.toInt()}, ${brightness.name}', (tester) async {
          useScreen(tester, width: width, height: width > 700 ? 1180 : 780);
          for (final category in manyCategories) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              app(
                screenView(
                  categories: manyCategories,
                  initial: category.categoryId,
                ),
                brightness: brightness,
              ),
            );
            await settle(tester);
            expect(tester.takeException(), isNull, reason: category.categoryId);
            await scrollBy(tester, 400);
            expect(tester.takeException(), isNull, reason: category.categoryId);
          }
        });
      }
    }

    testWidgets('no tablet, o palco fica na coluna de leitura', (tester) async {
      await open(tester, width: 820, height: 1180);
      final rect = tester.getRect(find.byType(PodiumStage));
      expect(rect.width, 720);
      expect(rect.left, 50);
      expect(tester.getRect(find.byType(PodiumPanel)).left, 50);
    });
  });
}

/// A rolagem elástica do iOS, sem depender da plataforma do tema.
class _BouncingBehavior extends MaterialScrollBehavior {
  const _BouncingBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();
}
