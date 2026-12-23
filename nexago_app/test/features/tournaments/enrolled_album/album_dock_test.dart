import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_dock_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';

import 'album_chrome_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Widget dock({
    List<EnrolledAlbumCategory>? categories,
    String selected = 'fem-ini',
    ValueChanged<String>? onSelect,
    ValueChanged<EnrolledAlbumAction>? onAction,
    bool reduceMotion = false,
  }) => albumApp(
    Align(
      alignment: Alignment.bottomCenter,
      child: AlbumDock(
        categories: categories ?? biaView.categories,
        selectedCategoryId: selected,
        onSelectCategory: onSelect ?? (_) {},
        onAction: onAction ?? (_) {},
      ),
    ),
    reduceMotion: reduceMotion,
  );

  double reservedHeight(
    WidgetTester tester,
    List<EnrolledAlbumCategory> categories,
    String selected,
  ) => AlbumDock.heightOf(
    tester.element(find.byType(AlbumDock)),
    categories: categories,
    selectedCategoryId: selected,
  );

  testWidgets('tocar numa categoria avisa qual foi', (tester) async {
    useScreen(tester);
    final picked = <String>[];
    await tester.pumpWidget(dock(onSelect: picked.add));

    await tester.tap(find.text('Quarteto Misto 4x4'));
    expect(picked, ['quarteto']);
  });

  testWidgets('duas categorias com o mesmo id não derrubam a base', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(
      dock(categories: [femIniBia, quarteto, quarteto], selected: 'quarteto'),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Quarteto Misto 4x4'), findsNWidgets(2));
  });

  testWidgets('o botão laranja devolve a ação da categoria', (tester) async {
    useScreen(tester);
    final actions = <EnrolledAlbumAction>[];
    await tester.pumpWidget(dock(selected: 'misto', onAction: actions.add));

    expect(find.byType(PosterPillButton), findsOneWidget);
    expect(tester.getSize(find.byType(PosterPillButton)).height, 56);
    await tester.tap(find.text('Entrar na fila de espera'));
    expect(actions.single.kind, EnrolledAlbumActionKind.waitlist);
    expect(actions.single.categoryId, 'misto');
    expect(
      tester.getSemantics(find.bySemanticsLabel('Entrar na fila de espera')),
      isSemantics(isButton: true, hasTapAction: true),
    );
  });

  testWidgets('sem ação, o motivo ocupa o lugar do botão', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock());
    final withButton = tester.getSize(find.byType(AlbumDock)).height;

    await tester.pumpWidget(dock(selected: 'masc-int'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Aqui só entram duplas masculinas'), findsOneWidget);
    expect(find.byType(PosterPillButton), findsNothing);
    expect(tester.getSize(find.byType(AlbumDock)).height, withButton);
  });

  testWidgets('sem ação nem motivo sobra o trilho e a base encolhe', (
    tester,
  ) async {
    useScreen(tester);
    final categories = [femIniBia, longCategory()];
    await tester.pumpWidget(dock(categories: categories));
    final full = tester.getSize(find.byType(AlbumDock)).height;

    await tester.pumpWidget(dock(categories: categories, selected: 'longa'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getSize(find.byType(AlbumDock)).height,
      inExclusiveRange(84, full),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlbumDockRail), findsOneWidget);
    expect(find.byType(PosterPillButton), findsNothing);
    expect(tester.getSize(find.byType(AlbumDock)).height, 84);
    expect(reservedHeight(tester, categories, 'longa'), 84);
  });

  testWidgets('com uma categoria só não há trilho', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock(categories: [femIniBia]));
    expect(find.byType(AlbumDockRail), findsNothing);
    expect(find.text('Ver minha inscrição'), findsOneWidget);

    await tester.pumpWidget(
      dock(categories: [longCategory()], selected: 'longa'),
    );
    expect(tester.getSize(find.byType(AlbumDock)).height, 0);
  });

  testWidgets('cada pílula é botão; só a ativa anuncia seleção', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Feminino Iniciante, Sua dupla'),
      ),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Quarteto Misto 4x4, você pode jogar, 3 vagas livres',
        ),
      ),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
  });

  testWidgets('visto só onde dá para entrar, cadeado só onde não dá', (
    tester,
  ) async {
    useScreen(tester, width: 2000);
    await tester.pumpWidget(dock());

    // Quarteto e Rainha; as duas masculinas.
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(AlbumDockRail),
        matching: find.byIcon(Icons.lock_outline_rounded),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('abre já com a ativa no centro', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock(selected: 'misto'));
    await tester.pump();

    expect(
      tester.getCenter(find.text('Misto Livre')).dx,
      moreOrLessEquals(195, epsilon: 40),
    );
  });

  testWidgets('trocar de fora leva a nova ativa ao centro, animado', (
    tester,
  ) async {
    useScreen(tester);
    double offset() => tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!
        .offset;

    await tester.pumpWidget(dock());
    await tester.pumpWidget(dock(selected: 'masc-int'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final middle = offset();
    await tester.pump(const Duration(milliseconds: 300));
    final end = offset();
    expect(middle, inExclusiveRange(0, end));

    await tester.pumpWidget(dock(selected: 'fem-ini', reduceMotion: true));
    await tester.pump();
    expect(offset(), 0);
  });

  testWidgets('a altura reservada é a real, com a área segura', (tester) async {
    useScreen(tester, safeAreas: true);
    await tester.pumpWidget(dock());

    expect(
      tester.getSize(find.byType(AlbumDock)).height,
      reservedHeight(tester, biaView.categories, 'fem-ini'),
    );
    expect(
      tester.getBottomLeft(find.byType(PosterPillButton)).dy,
      lessThanOrEqualTo(844 - safeBottom),
    );
  });

  for (final width in [360.0, 820.0]) {
    testWidgets('em ${width.toInt()} com fonte a 130% nada estoura', (
      tester,
    ) async {
      useScreen(tester, width: width, textScale: 1.3, safeAreas: true);
      final categories = [
        femIniBia,
        longCategory(blockedLine: 'Seu nível passa do teto desta categoria'),
      ];
      for (final id in ['fem-ini', 'longa']) {
        await tester.pumpWidget(dock(categories: categories, selected: id));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
      expect(
        tester.getSize(find.text(longCategoryName)).width,
        lessThanOrEqualTo(260 - 32),
      );
    });
  }
}
