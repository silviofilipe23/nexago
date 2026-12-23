import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_categories_sheet.dart';

import 'album_chrome_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  /// Abre a folha e devolve onde o resultado vai cair.
  Future<List<String?>> openSheet(
    WidgetTester tester, {
    EnrolledAlbumView? view,
    String current = 'fem-ini',
  }) async {
    final results = <String?>[];
    await tester.pumpWidget(
      albumApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await showAlbumCategoriesSheet(
                context,
                view: view ?? biaView,
                currentCategoryId: current,
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('separa as categorias pelos grupos, na ordem', (tester) async {
    useScreen(tester);
    await openSheet(tester);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final tops = [
      'Você está dentro',
      'Feminino Iniciante',
      'Você pode jogar',
      'Quarteto Misto 4x4',
      'Rainha da Praia',
      'Misto Livre',
      'Para acompanhar',
      'Masculino Intermediário',
      'Masculino Iniciante',
    ].map(top).toList();
    expect(tops, [...tops]..sort());
    expect(find.text('9 de 12'), findsOneWidget);
    expect(find.text('Lotada, com fila'), findsOneWidget);
  });

  testWidgets('tocar numa linha fecha e devolve o id dela', (tester) async {
    useScreen(tester);
    final results = await openSheet(tester);

    await tester.tap(find.text('Misto Livre'));
    await tester.pumpAndSettle();
    expect(results, ['misto']);
    expect(find.text('Você pode jogar'), findsNothing);
  });

  testWidgets('fechar tocando fora devolve nulo', (tester) async {
    useScreen(tester);
    final results = await openSheet(tester);

    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('cada linha é botão e a atual anuncia seleção', (tester) async {
    useScreen(tester);
    await openSheet(tester, view: enzoView, current: 'masc-int');

    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Masculino Intermediário, 2 vagas livres, 14 de 16',
        ),
      ),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Masculino Iniciante, Fora do seu nível, 0 de 12',
        ),
      ),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
  });

  testWidgets('em tela curta com fonte a 130% rola até a última', (
    tester,
  ) async {
    useScreen(tester, width: 360, height: 640, textScale: 1.3, safeAreas: true);
    final results = await openSheet(tester);
    expect(tester.takeException(), isNull);

    final last = find.text('Masculino Iniciante');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    expect(tester.getRect(last).bottom, lessThan(640 - safeBottom));
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(results, ['masc-ini']);
  });

  testWidgets('nome comprido não estoura a linha', (tester) async {
    useScreen(tester, width: 360, textScale: 1.3);
    await openSheet(
      tester,
      current: 'longa',
      view: EnrolledAlbumView(
        tournamentName: tournamentName,
        initialCategoryId: 'longa',
        categories: [longCategory()],
        groups: const [
          EnrolledAlbumCategoryGroup(
            title: 'Para acompanhar',
            categoryIds: ['longa'],
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('114 de 128'), findsOneWidget);
  });
}
