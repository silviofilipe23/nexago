import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_messages.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_top_bar.dart';

import 'album_chrome_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Widget bar({
    double collapse = 0,
    EnrolledAlbumCategory? category,
    VoidCallback? onBack,
    VoidCallback? onSearch,
  }) => albumApp(
    Align(
      alignment: Alignment.topCenter,
      child: AlbumTopBar(
        category: category ?? femIniBia,
        deadlineLine: deadlineLine,
        collapse: collapse,
        onBack: onBack ?? () {},
        onSearch: onSearch,
      ),
    ),
  );

  testWidgets('em repouso mostra o nome da tela e o prazo, sem desfoque', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(bar());

    expect(find.text('Equipes inscritas'), findsOneWidget);
    expect(find.text('Inscrições até 10 jan'), findsOneWidget);
    expect(find.text('Feminino Iniciante'), findsNothing);
    // Só o desfoque do próprio disco de voltar.
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('rolada mostra a categoria e a contagem, com fundo', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(bar(collapse: 1));

    expect(find.text('Feminino Iniciante'), findsOneWidget);
    expect(find.text('9 de 12 duplas'), findsOneWidget);
    expect(find.text('Equipes inscritas'), findsNothing);
    expect(find.byType(BackdropFilter), findsNWidgets(2));
  });

  testWidgets('no meio do caminho os dois textos não se embaralham', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(bar(collapse: 0.5));

    expect(find.text('Equipes inscritas'), findsNothing);
    expect(find.text('Feminino Iniciante'), findsNothing);
  });

  testWidgets('voltar e buscar são botões e avisam o toque', (tester) async {
    useScreen(tester);
    final taps = <String>[];
    await tester.pumpWidget(
      bar(onBack: () => taps.add('voltar'), onSearch: () => taps.add('buscar')),
    );

    final back = find.bySemanticsLabel('Voltar');
    final search = find.bySemanticsLabel('Buscar atleta ou equipe');
    for (final button in [back, search]) {
      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(tester.getSize(button), const Size(44, 44));
    }
    await tester.tap(back);
    await tester.tap(search);
    expect(taps, ['voltar', 'buscar']);
  });

  testWidgets('sem busca o título continua no centro da tela', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(bar());

    expect(find.bySemanticsLabel('Buscar atleta ou equipe'), findsNothing);
    expect(
      tester.getCenter(find.text('Equipes inscritas')).dx,
      moreOrLessEquals(195, epsilon: 0.5),
    );
  });

  testWidgets('desce com a área segura e soma na altura', (tester) async {
    useScreen(tester, safeAreas: true);
    await tester.pumpWidget(bar());

    expect(
      tester.getSize(find.byType(AlbumTopBar)).height,
      safeTop + AlbumTopBar.contentHeight,
    );
    expect(
      tester.getTopLeft(find.bySemanticsLabel('Voltar')).dy,
      greaterThanOrEqualTo(safeTop),
    );
  });

  testWidgets('nome comprido em 360 com fonte a 130% corta com reticências', (
    tester,
  ) async {
    useScreen(tester, width: 360, textScale: 1.3);
    await tester.pumpWidget(
      bar(collapse: 1, category: longCategory(), onSearch: () {}),
    );

    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.text(longCategoryName));
    expect(title.left, greaterThanOrEqualTo(76));
    expect(title.right, lessThanOrEqualTo(360 - 76));
  });

  group('esqueleto', () {
    testWidgets('o voltar já funciona e a tela se anuncia carregando', (
      tester,
    ) async {
      useScreen(tester, safeAreas: true);
      var backs = 0;
      await tester.pumpWidget(albumApp(AlbumSkeleton(onBack: () => backs++)));

      expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(backs, 1);
    });

    for (final width in [360.0, 390.0, 820.0]) {
      testWidgets('cabe em ${width.toInt()} de largura', (tester) async {
        useScreen(tester, width: width, textScale: 1.3);
        await tester.pumpWidget(albumApp(AlbumSkeleton(onBack: () {})));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('com "reduzir movimento" nada pulsa', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(
        albumApp(AlbumSkeleton(onBack: () {}), reduceMotion: true),
      );
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('recados cabem em tela baixa com fonte a 200%', (tester) async {
    useScreen(tester, width: 360, height: 420, textScale: 2);
    await tester.pumpWidget(albumApp(const AlbumRosterHiddenMessage()));
    expect(find.text('O organizador ainda não abriu a lista'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(albumApp(const AlbumNoCategoriesMessage()));
    expect(find.text('Ainda não há categorias'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
