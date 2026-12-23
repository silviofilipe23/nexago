import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_search_results.dart';

import 'album_grid_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Future<List<Object>> pumpResults(
    WidgetTester tester,
    EnrolledAlbumSearchResult result,
  ) async {
    final calls = <Object>[];
    await tester.pumpWidget(
      albumApp(
        AlbumSearchResults(
          result: result,
          onOpenPerson: calls.add,
          onOpenEntry: calls.add,
        ),
      ),
    );
    return calls;
  }

  testWidgets('duas seções com título e contagem', (tester) async {
    useScreen(tester);
    await pumpResults(tester, searchNina);

    expect(find.text('Atletas'), findsOneWidget);
    expect(find.text('Inscrições'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Em 3 categorias'), findsOneWidget);
    expect(find.text('Feminino Iniciante'), findsOneWidget);
    expect(find.text('Rainha da Praia'), findsOneWidget);
  });

  testWidgets('pessoa e inscrição chamam cada uma o seu', (tester) async {
    useScreen(tester);
    final calls = await pumpResults(tester, searchNina);

    await tester.tap(find.text('Em 3 categorias'));
    await tester.tap(find.text('Areia Movediça'));

    expect(calls, ['nina-costa', searchNina.entries[1]]);
  });

  testWidgets('a linha que bate fica em destaque e a outra apaga', (
    tester,
  ) async {
    useScreen(tester);
    await pumpResults(tester, searchNina);

    final palette = AlbumPalette.of(
      tester.element(find.byType(AlbumSearchResults)),
    );
    Color? colorOf(Finder text) => tester.widget<Text>(text).style?.color;
    final entry = find.ancestor(
      of: find.text('Tati Melo'),
      matching: find.byType(Column),
    );
    expect(colorOf(find.text('Tati Melo')), palette.inkSoft);
    expect(
      colorOf(
        find.descendant(of: entry.first, matching: find.text('Nina Costa')),
      ),
      palette.ink,
    );
  });

  testWidgets('a leitura da inscrição diz a categoria', (tester) async {
    final semantics = tester.ensureSemantics();
    useScreen(tester);
    await pumpResults(tester, searchNina);

    expect(
      find.bySemanticsLabel('Areia Movediça, Quarteto Misto 4x4'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('antes de digitar, só os atletas', (tester) async {
    useScreen(tester);
    await pumpResults(
      tester,
      EnrolledAlbumSearchResult(
        query: '',
        peopleTitle: 'Todos os atletas',
        people: femIniciante.people,
      ),
    );

    expect(find.text('Todos os atletas'), findsOneWidget);
    expect(find.text('Inscrições'), findsNothing);
  });

  testWidgets('sem resultado, só a frase, no centro', (tester) async {
    useScreen(tester);
    await pumpResults(tester, searchNothing);

    expect(find.text('Atletas'), findsNothing);
    final center = tester.getCenter(find.text('Nada com “zuleica”'));
    expect(center.dx, moreOrLessEquals(195, epsilon: 1));
  });

  testWidgets('arrastar a lista fecha o teclado', (tester) async {
    useScreen(tester);
    await pumpResults(tester, searchNina);

    expect(
      tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .keyboardDismissBehavior,
      ScrollViewKeyboardDismissBehavior.onDrag,
    );
  });

  for (final width in [360.0, 820.0]) {
    testWidgets('não estoura em $width com fonte 130%', (tester) async {
      useScreen(tester, width: width, height: 1600, systemTextScale: 1.3);
      await pumpResults(tester, searchNina);

      expect(tester.takeException(), isNull);
    });
  }
}
