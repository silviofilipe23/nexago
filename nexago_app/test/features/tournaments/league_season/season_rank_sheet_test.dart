import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_pinned_sliver.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_sheet.dart';

import 'season_rank_fixtures.dart';

const _screen = Size(390, 844);
const _topGap = 68.0;
const _stripTop = 844 - seasonRankStripHeight;

void main() {
  setUpAll(loadSeasonRankFonts);

  late SeasonRankSheetController controller;
  late List<int> openedStages;
  late List<String> openedProfiles;
  late int behindTaps;
  late int rulesTaps;

  setUp(() {
    controller = SeasonRankSheetController();
    openedStages = [];
    openedProfiles = [];
    behindTaps = 0;
    rulesTaps = 0;
  });
  tearDown(() => controller.dispose());

  Future<void> pumpSheet(
    WidgetTester tester, {
    LeagueSeasonView? view,
    Size size = _screen,
    Brightness brightness = Brightness.dark,
    double textScale = 1,
    bool disableAnimations = false,
    double bottomInset = 0,
  }) => pumpSeason(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(padding: EdgeInsets.only(bottom: bottomInset)),
        child: Stack(
          children: [
            Positioned.fill(
              child: TextButton(
                onPressed: () => behindTaps++,
                child: const Text('Carrossel'),
              ),
            ),
            Positioned.fill(
              child: SeasonRankSheet(
                view: view ?? seasonView(),
                controller: controller,
                topGap: _topGap,
                onOpenRules: () => rulesTaps++,
                onOpenProfile: (row) => openedProfiles.add(row.id),
                onOpenStage: openedStages.add,
              ),
            ),
          ],
        ),
      ),
    ),
    size: size,
    brightness: brightness,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );

  Future<void> expand(WidgetTester tester) async {
    controller.expand();
    await tester.pumpAndSettle();
  }

  Finder strip() => find.bySemanticsLabel(viewerStrip.semanticLabel);

  testWidgets('recolhida mostra a faixa e deixa o toque passar', (
    tester,
  ) async {
    await pumpSheet(tester);

    expect(find.text('9º'), findsOneWidget);
    expect(find.text('Ranking · Feminino Intermediário'), findsOneWidget);
    expect(
      find.textContaining('Você, 560 pts · fora da final', findRichText: true),
      findsOneWidget,
    );
    expect(tester.getTopLeft(strip()).dy, _stripTop);
    expect(find.text('Marina Prado'), findsNothing);

    await tester.tap(find.text('Carrossel'));
    await tester.tapAt(const Offset(195, _stripTop - 4));
    expect(behindTaps, 2);
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('a faixa soma a área segura de baixo', (tester) async {
    await pumpSheet(tester, bottomInset: 34);

    expect(tester.getTopLeft(strip()).dy, _stripTop - 34);
    expect(tester.getSize(strip()).height, seasonRankStripHeight + 34);
  });

  testWidgets('tocar na faixa abre até logo abaixo da barra do alto', (
    tester,
  ) async {
    await pumpSheet(tester);
    await tester.tap(strip());
    await tester.pumpAndSettle();

    expect(controller.isExpanded, isTrue);
    expect(find.text('Marina Prado').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('Ranking')).dy, greaterThan(_topGap));
    await tester.tapAt(const Offset(195, 700));
    await tester.pumpAndSettle();
    expect(behindTaps, 0);
  });

  testWidgets('a folha acompanha o dedo e decide pela distância', (
    tester,
  ) async {
    await pumpSheet(tester);
    final gesture = await tester.startGesture(const Offset(195, 800));
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 500));
    final risen = tester.getTopLeft(find.text('Ranking')).dy;
    expect(risen, lessThan(_stripTop + 24));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse, reason: 'menos de 100 volta');
    expect(tester.getTopLeft(strip()).dy, _stripTop);
    expect(find.text('Marina Prado'), findsNothing);

    await tester.timedDragFrom(
      const Offset(195, 800),
      const Offset(0, -200),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
  });

  testWidgets('empurrão curto e rápido na faixa abre', (tester) async {
    await pumpSheet(tester);
    await tester.flingFrom(const Offset(195, 800), const Offset(0, -70), 1200);
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
  });

  testWidgets('empurrão curto e rápido no cabeçalho recolhe', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.flingFrom(const Offset(80, 110), const Offset(0, 70), 1200);
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('arrastar quadro a quadro até o alto e de volta', (tester) async {
    await pumpSheet(tester);
    for (final (start, dy, open) in [
      (const Offset(195, 800), -760.0, true),
      (const Offset(80, 110), 720.0, false),
    ]) {
      await tester.timedDragFrom(
        start,
        Offset(0, dy),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(controller.isExpanded, open);
    }
  });

  testWidgets('arrastar até o fim do curso ainda termina o gesto', (
    tester,
  ) async {
    await pumpSheet(tester);
    await tester.dragFrom(const Offset(195, 800), const Offset(0, -780));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);

    await tester.dragFrom(const Offset(80, 110), const Offset(0, 720));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
    expect(tester.getTopLeft(strip()).dy, _stripTop);
    expect(find.text('Marina Prado'), findsNothing);
  });

  testWidgets('com a lista no topo, puxar para baixo recolhe', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.drag(find.text('Carol Dias'), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('com a lista rolada, puxar para baixo só rola', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.drag(find.byType(SeasonRankScrollView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SeasonRankScrollView), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
  });

  testWidgets('puxar a lista e devolver deixa a folha aberta', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    final top = tester.getTopLeft(find.text('Ranking'));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Carol Dias')),
    );
    await gesture.moveBy(const Offset(0, 80));
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Ranking')).dy, greaterThan(top.dy));
    await gesture.moveBy(const Offset(0, -170));
    await gesture.moveBy(const Offset(0, -40));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
    expect(tester.getTopLeft(find.text('Ranking')), top);
  });

  testWidgets('tocar no véu ou na alça recolhe', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.tapAt(const Offset(195, 30));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
    expect(behindTaps, 0);

    await expand(tester);
    await tester.tapAt(const Offset(195, _topGap + 18));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('o voltar do sistema recolhe antes de sair da tela', (
    tester,
  ) async {
    await pumpSheet(tester);
    await expand(tester);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
    expect(find.byType(SeasonRankSheet), findsOneWidget);
  });

  testWidgets('o controller abre e fecha de fora', (tester) async {
    await pumpSheet(tester);
    controller.toggle();
    await tester.pumpAndSettle();
    expect(find.text('Marina Prado'), findsOneWidget);
    controller.collapse();
    await tester.pumpAndSettle();
    expect(find.text('Marina Prado'), findsNothing);
  });

  testWidgets('sem animação, abre no mesmo quadro', (tester) async {
    await pumpSheet(tester, disableAnimations: true);
    controller.expand();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('Marina Prado').hitTestable(), findsOneWidget);
  });

  testWidgets('trocar de categoria ou modo fecha a linha e volta ao topo', (
    tester,
  ) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.tap(find.text('Aline Souza'));
    await tester.pumpAndSettle();
    expect(find.text('Resumo da dupla 8.'), findsOneWidget);

    await tester.tap(find.text('Atletas'));
    await tester.pumpAndSettle();
    expect(find.text('com Jú Sampaio').hitTestable(), findsOneWidget);
    expect(find.text('Até aqui, Grande Final'), findsNothing);

    await tester.tap(find.text('Duplas'));
    await tester.pumpAndSettle();
    expect(find.text('Resumo da dupla 8.'), findsNothing);
    expect(find.text('Marina Prado').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Masculino Open'));
    await tester.pumpAndSettle();
    expect(find.text(emptyMessage), findsOneWidget);
  });

  testWidgets('a célula da campanha leva à etapa e recolhe a folha', (
    tester,
  ) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.tap(find.text('Marina Prado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil da dupla'));
    expect(openedProfiles, ['fi-1']);
    await tester.tap(find.text('nov'));
    await tester.pumpAndSettle();
    expect(openedStages, [3]);
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('"Como pontua" avisa quem monta a tela', (tester) async {
    await pumpSheet(tester);
    await expand(tester);
    await tester.tap(find.text('Como pontua'));
    expect(rulesTaps, 1);
  });

  testWidgets('liga sem categorias: só o título e a mensagem', (tester) async {
    await pumpSheet(
      tester,
      view: seasonView(categories: const [], viewerCategoryId: ''),
    );
    await expand(tester);
    expect(find.text('Ranking'), findsOneWidget);
    expect(find.text('Atletas'), findsNothing);
    expect(find.textContaining('quando a liga tiver'), findsOneWidget);
  });

  testWidgets('aberta, esconde do leitor de tela o que está atrás', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpSheet(tester);
    expect(find.semantics.byLabel('Carrossel'), findsOne);
    await expand(tester);
    expect(find.semantics.byLabel('Carrossel'), findsNothing);
    expect(find.semantics.byLabel(viewerStrip.semanticLabel), findsNothing);
    expect(find.semantics.byLabel('Baixar o ranking'), findsWidgets);
    semantics.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('360×640 com letra 1.3 sem estouro (${brightness.name})', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        size: const Size(360, 640),
        textScale: 1.3,
        brightness: brightness,
      );
      expect(tester.takeException(), isNull);
      await expand(tester);
      await tester.tap(find.text('Marina Prado'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Atletas'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('os alvos de toque têm 44 ou mais', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpSheet(tester);
    await expand(tester);
    await tester.tap(find.text('Marina Prado'));
    await tester.pumpAndSettle();
    for (final label in [
      'Como pontua',
      'Baixar o ranking',
      'Feminino Intermediário, sua categoria',
      'Ver por duplas',
      'Ver por atletas',
      'Perfil da dupla',
      'Etapa 4. Ir para a etapa',
    ]) {
      final size = tester.getSize(find.bySemanticsLabel(label).last);
      expect(size.shortestSide, greaterThanOrEqualTo(44), reason: label);
    }
    semantics.dispose();
  });
}
