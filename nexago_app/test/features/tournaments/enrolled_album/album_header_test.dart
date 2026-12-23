import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_mode_toggle.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_palette.dart';

import 'album_chrome_test_support.dart';

void main() {
  setUpAll(loadAlbumFonts);

  Widget header(
    EnrolledAlbumCategory category, {
    AlbumMode mode = AlbumMode.teams,
    ValueChanged<AlbumMode>? onModeChanged,
    VoidCallback? onOpenCategories,
    bool reduceMotion = false,
  }) => albumApp(
    Align(
      alignment: Alignment.topCenter,
      child: AlbumHeader(
        category: category,
        mode: mode,
        onModeChanged: onModeChanged ?? (_) {},
        onOpenCategories: onOpenCategories ?? () {},
      ),
    ),
    reduceMotion: reduceMotion,
  );

  testWidgets('tocar no nome ou na seta abre as categorias', (tester) async {
    useScreen(tester);
    var opened = 0;
    await tester.pumpWidget(
      header(femIniBia, onOpenCategories: () => opened++),
    );

    await tester.tap(find.text('Feminino Iniciante'));
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
    expect(opened, 2);

    final button = find.bySemanticsLabel(
      'Feminino Iniciante, trocar de categoria',
    );
    expect(
      tester.getSemantics(button),
      isSemantics(isButton: true, hasTapAction: true, isHeader: true),
    );
    expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
  });

  testWidgets('escreve a contagem e pinta as vagas no tom do contrato', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(header(mascIntEnzo));

    expect(find.text('14 de 16 duplas'), findsOneWidget);
    final spots = find.text('2 vagas livres');
    final palette = AlbumPalette.of(tester.element(spots));
    expect(tester.widget<Text>(spots).style?.color, palette.warning);

    await tester.pumpWidget(header(femIniBia));
    expect(
      tester.widget<Text>(find.text('3 vagas livres')).style?.color,
      palette.inkSoft,
    );
  });

  testWidgets('o controle some em categoria individual ou sem ninguém', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(header(femIniBia));
    expect(find.byType(AlbumModeToggle), findsOneWidget);

    for (final category in [rainhaBia, mascIniBia]) {
      await tester.pumpWidget(header(category));
      expect(find.byType(AlbumModeToggle), findsNothing);
    }
  });

  testWidgets('trocar de lado avisa; tocar no lado atual não', (tester) async {
    useScreen(tester);
    final modes = <AlbumMode>[];
    await tester.pumpWidget(header(femIniBia, onModeChanged: modes.add));

    await tester.tap(find.text('Duplas'));
    expect(modes, isEmpty);
    await tester.tap(find.text('Atletas'));
    expect(modes, [AlbumMode.people]);
  });

  testWidgets('cada lado é botão, tem 44 de altura e diz se está escolhido', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(header(quarteto, mode: AlbumMode.people));

    final teams = find.bySemanticsLabel('Equipes');
    final people = find.bySemanticsLabel('Atletas');
    expect(
      tester.getSemantics(teams),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(people),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(tester.getSize(teams).height, 44);
    expect(tester.getSize(people).height, 44);
  });

  testWidgets('o polegar desliza; com "reduzir movimento" troca seco', (
    tester,
  ) async {
    useScreen(tester);
    double thumbLeft() => tester
        .getTopLeft(
          find.descendant(
            of: find.byType(AnimatedAlign),
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .dx;

    await tester.pumpWidget(header(femIniBia));
    final start = thumbLeft();
    await tester.pumpWidget(header(femIniBia, mode: AlbumMode.people));
    await tester.pump(const Duration(milliseconds: 60));
    final middle = thumbLeft();
    await tester.pump(const Duration(milliseconds: 200));
    final end = thumbLeft();
    expect(end - start, 90);
    expect(middle, inExclusiveRange(start, end));

    await tester.pumpWidget(header(femIniBia, reduceMotion: true));
    await tester.pump();
    expect(thumbLeft(), start);
  });

  testWidgets('em 390 o controle fica ao lado da contagem', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(header(mascIntEnzo));

    expect(
      tester.getCenter(find.byType(AlbumModeToggle)).dy,
      moreOrLessEquals(
        (tester.getTopLeft(find.text('14 de 16 duplas')).dy +
                tester.getBottomLeft(find.text('2 vagas livres')).dy) /
            2,
        epsilon: 1,
      ),
    );
    expect(tester.getTopRight(find.byType(AlbumModeToggle)).dx, 370);
  });

  testWidgets('em 360 com fonte a 130% nada estoura e o controle desce', (
    tester,
  ) async {
    useScreen(tester, width: 360, textScale: 1.3);
    await tester.pumpWidget(header(longCategory()));

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.byType(AlbumModeToggle)).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.text('14 vagas livres')).dy,
      ),
    );
    // O nome inteiro cabe em duas linhas: encolhe em vez de cortar.
    final name = tester.renderObject<RenderParagraph>(
      find.text(longCategoryName),
    );
    expect(name.didExceedMaxLines, isFalse);
    final arrow = tester.getRect(
      find.byIcon(Icons.keyboard_arrow_down_rounded),
    );
    expect(arrow.right, lessThanOrEqualTo(340));
  });
}
