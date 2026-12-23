import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_dock_rail.dart';

import 'podium_panel_test_support.dart';

void main() {
  setUpAll(loadPodiumFonts);

  Widget dock({
    List<PodiumCategoryView>? categories,
    String selected = 'fem',
    ValueChanged<String>? onSelect,
    PodiumActionView action = sharePodium,
    VoidCallback? onAction,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
  }) => podiumApp(
    Align(
      alignment: Alignment.bottomCenter,
      child: PodiumDock(
        categories: categories ?? sampleCategories,
        selectedCategoryId: selected,
        onSelectCategory: onSelect ?? (_) {},
        action: action,
        onAction: onAction,
      ),
    ),
    brightness: brightness,
    reduceMotion: reduceMotion,
  );

  testWidgets('tocar numa categoria avisa qual foi', (tester) async {
    useScreen(tester);
    final picked = <String>[];
    await tester.pumpWidget(dock(onSelect: picked.add));

    await tester.tap(find.text('Masculino Intermediário'));

    expect(picked, ['masc']);
  });

  testWidgets('sem segunda linha, o nome fica no meio da pílula', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    useScreen(tester);
    await tester.pumpWidget(
      dock(
        categories: [
          const PodiumCategoryView(
            categoryId: 'fem',
            categoryName: 'Feminino Iniciante',
            stage: PodiumCategoryStage.open,
            railStatus: '',
            action: openBracket,
          ),
          mascCategory,
        ],
      ),
    );

    final name = find.text('Feminino Iniciante');
    final pill = find.ancestor(of: name, matching: find.byType(Container));
    expect(
      tester.getCenter(name).dy,
      moreOrLessEquals(tester.getCenter(pill.first).dy, epsilon: 0.5),
    );
    expect(find.text(''), findsNothing);
    expect(find.bySemanticsLabel('Feminino Iniciante'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('cada categoria é botão; só a ativa anuncia seleção', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Feminino Iniciante, Você, 2º lugar'),
      ),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Masculino Intermediário, 14 duplas'),
      ),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
  });

  testWidgets('com uma categoria só, fica apenas o botão', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock(categories: [femCategory]));

    expect(find.byType(PodiumDockRail), findsNothing);
    expect(find.text('Feminino Iniciante'), findsNothing);
    expect(find.text('Compartilhar meu pódio'), findsOneWidget);
  });

  testWidgets('o botão escreve a ação, com o ícone dela', (tester) async {
    useScreen(tester);
    var taps = 0;
    await tester.pumpWidget(dock(onAction: () => taps++));
    expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    await tester.tap(find.text('Compartilhar meu pódio'));
    expect(taps, 1);

    await tester.pumpWidget(dock(action: openBracket, onAction: () {}));
    expect(find.text('Ver a chave da categoria'), findsOneWidget);
    expect(find.byIcon(Icons.account_tree_outlined), findsOneWidget);
  });

  testWidgets('sem ação o botão fica desabilitado', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    expect(
      tester.getSemantics(find.bySemanticsLabel('Compartilhar meu pódio')),
      isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
    );
  });

  group('a categoria ativa vai para o centro do trilho', () {
    double centerOf(WidgetTester tester, String name) => tester
        .getCenter(
          find
              .ancestor(of: find.text(name), matching: find.byType(Container))
              .first,
        )
        .dx;

    testWidgets('ao abrir', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(
        dock(categories: manyCategories, selected: 'quarteto'),
      );
      await tester.pump();

      expect(centerOf(tester, 'Quarteto Misto 4x4'), closeTo(195, 1));
    });

    testWidgets('ao trocar por fora, com rolagem animada', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(dock(categories: manyCategories));
      await tester.pumpWidget(
        dock(categories: manyCategories, selected: 'misto'),
      );
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();

      expect(centerOf(tester, 'Misto Livre'), closeTo(195, 1));
    });

    testWidgets('sem animação com menos movimento', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(
        dock(categories: manyCategories, reduceMotion: true),
      );
      await tester.pumpWidget(
        dock(categories: manyCategories, selected: 'misto', reduceMotion: true),
      );
      await tester.pump();

      expect(centerOf(tester, 'Misto Livre'), closeTo(195, 1));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a altura anunciada é a desenhada, com a área segura', (
    tester,
  ) async {
    for (final inset in [0.0, 34.0]) {
      for (final categories in [
        sampleCategories,
        [femCategory],
      ]) {
        useScreen(tester);
        tester.view.viewPadding = FakeViewPadding(bottom: inset);
        await tester.pumpWidget(dock(categories: categories));

        final context = tester.element(find.byType(PodiumDock));
        final drawn = tester.getSize(find.byType(PodiumDock)).height;
        expect(
          PodiumDock.heightOf(context, hasRail: categories.length > 1),
          drawn,
        );
        final button = tester.getBottomLeft(
          find.bySemanticsLabel('Compartilhar meu pódio'),
        );
        expect(button.dy, lessThanOrEqualTo(844 - inset));
      }
    }
  });

  group('nada estoura', () {
    for (final width in [360.0, 430.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('${width.toInt()}, ${brightness.name}', (tester) async {
          useScreen(tester, width: width);
          tester.platformDispatcher.textScaleFactorTestValue = 1.6;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          for (final category in manyCategories) {
            await tester.pumpWidget(
              dock(
                categories: manyCategories,
                selected: category.categoryId,
                action: shareCampaign,
                onAction: () {},
                brightness: brightness,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  });
}
