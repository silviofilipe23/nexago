import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_primary_action.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_glyph.dart';

void main() {
  test('cada seção tem rótulo, slug e ícone próprios', () {
    const all = FocusSection.values;
    expect({for (final s in all) s.slug}, hasLength(all.length));
    expect({for (final s in all) s.label}, hasLength(all.length));
    expect({for (final s in all) focusSectionGlyph(s)}, hasLength(all.length));
  });

  testWidgets('dock: botão com nome e seleção, alvo de 48 em 320 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final actions = FocusPrimaryActionController();
    addTearDown(actions.dispose);
    FocusSection? chosen;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            bottomNavigationBar: FocusDock(
              sections: const [
                FocusSection.agora,
                FocusSection.grupo,
                FocusSection.chave,
                FocusSection.arena,
                FocusSection.palpites,
              ],
              current: FocusSection.agora,
              onSelect: (s) => chosen = s,
              actions: actions,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final agora = find.byKey(const ValueKey('focus-dock-agora'));
    final palpites = find.byKey(const ValueKey('focus-dock-palpites'));
    expect(
      tester.getSemantics(agora),
      isSemantics(label: 'Agora', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(palpites),
      isSemantics(label: 'Palpites', isButton: true, isSelected: false),
    );
    expect(tester.getSize(palpites).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(palpites).width, greaterThanOrEqualTo(48));
    expect(find.byType(FocusGlyphIcon), findsNWidgets(5));

    await tester.tap(palpites);
    expect(chosen, FocusSection.palpites);
    semantics.dispose();
  });
}
