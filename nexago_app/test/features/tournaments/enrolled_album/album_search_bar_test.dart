import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_search_bar.dart';

import 'album_chrome_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  late TextEditingController controller;
  late FocusNode focusNode;
  late List<String> queries;
  late int cancels;

  setUp(() {
    controller = TextEditingController();
    focusNode = FocusNode();
    queries = [];
    cancels = 0;
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
  });

  Widget search({bool isOpen = true, bool reduceMotion = false}) => albumApp(
    Stack(
      children: [
        const Text('página'),
        AlbumSearchScaffold(
          isOpen: isOpen,
          controller: controller,
          focusNode: focusNode,
          onChanged: queries.add,
          onCancel: () => cancels++,
          child: const Text('resultados'),
        ),
      ],
    ),
    reduceMotion: reduceMotion,
  );

  // Função: o finder de semântica só existe depois do binding.
  Finder clear() => find.bySemanticsLabel('Limpar busca');

  testWidgets('abre com o foco no campo e avisa o que se digita', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search());
    await tester.pump();

    expect(focusNode.hasFocus, isTrue);
    expect(find.text('Atleta ou equipe'), findsOneWidget);
    expect(clear(), findsNothing);

    await tester.enterText(find.byType(TextField), 'nina');
    await tester.pump();
    expect(queries, ['nina']);
    expect(tester.getSize(clear()), const Size(44, 44));
  });

  testWidgets('limpar esvazia o campo, avisa e mantém o foco', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(search());
    await tester.enterText(find.byType(TextField), 'nina');
    await tester.pump();

    await tester.tap(clear());
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(queries.last, isEmpty);
    expect(focusNode.hasFocus, isTrue);
    expect(clear(), findsNothing);
  });

  testWidgets('cancelar e o voltar do aparelho chamam onCancel', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search());
    await tester.pump();

    await tester.tap(find.text('Cancelar'));
    expect(cancels, 1);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(cancels, 2);
    expect(find.text('resultados'), findsOneWidget);
  });

  testWidgets('o campo usa o tom do disco, um acima dos blocos', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search());

    final field = tester.widget<Container>(
      find
          .ancestor(
            of: find.byType(TextField),
            matching: find.byType(Container),
          )
          .first,
    );
    final palette = AlbumPalette.of(tester.element(find.byType(TextField)));
    expect((field.decoration! as BoxDecoration).color, palette.disc);
  });

  testWidgets('teclado de busca, sem correção, com maiúscula por palavra', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search());

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textInputAction, TextInputAction.search);
    expect(field.autocorrect, isFalse);
    expect(field.textCapitalization, TextCapitalization.words);
  });

  testWidgets('campo, limpar e cancelar têm rótulo; a página de trás some', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search());
    await tester.enterText(find.byType(TextField), 'nina');
    await tester.pump();

    expect(
      find.bySemanticsLabel(RegExp('Buscar por atleta ou equipe')),
      findsOneWidget,
    );
    for (final button in [clear(), find.bySemanticsLabel('Cancelar')]) {
      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, hasTapAction: true),
      );
    }
    expect(find.bySemanticsLabel('página'), findsNothing);
  });

  testWidgets('entra e sai com animação curta e não sobra nada fechada', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(search(isOpen: false));
    expect(find.text('resultados'), findsNothing);

    await tester.pumpWidget(search());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final opacity = tester.widget<Opacity>(
      find.ancestor(
        of: find.byType(AlbumSearchBar),
        matching: find.byType(Opacity),
      ),
    );
    expect(opacity.opacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.pumpWidget(search(isOpen: false));
    expect(find.text('resultados'), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('resultados'), findsNothing);
    expect(focusNode.hasFocus, isFalse);
  });

  testWidgets('com "reduzir movimento" abre e fecha seco', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(search(isOpen: false, reduceMotion: true));
    await tester.pumpWidget(search(reduceMotion: true));
    expect(
      tester
          .widget<Opacity>(
            find.ancestor(
              of: find.byType(AlbumSearchBar),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      1,
    );
    await tester.pumpWidget(search(isOpen: false, reduceMotion: true));
    expect(find.text('resultados'), findsNothing);
  });

  testWidgets('respeita a área segura e cabe em 360 com fonte a 130%', (
    tester,
  ) async {
    useScreen(tester, width: 360, textScale: 1.3, safeAreas: true);
    await tester.pumpWidget(search());
    await tester.enterText(
      find.byType(TextField),
      'Maria Eduarda Albuquerque de Vasconcelos',
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.byType(AlbumSearchBar)).dy,
      greaterThanOrEqualTo(safeTop),
    );
  });
}
