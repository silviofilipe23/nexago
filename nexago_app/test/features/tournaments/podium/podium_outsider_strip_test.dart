import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_outsider_strip.dart';

import 'podium_stage_test_support.dart';

const _label = 'Você ficou em 4º lugar com a Rede Furada';

void main() {
  setUpAll(loadPodiumFonts);

  double arrowOpacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(of: find.byType(Icon), matching: find.byType(Opacity)),
      )
      .opacity;

  testWidgets('com campanha: seta, toque e botão com rótulo', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpPodium(
      tester,
      PodiumOutsiderStrip(
        outsider: outsiderOf(),
        selected: false,
        onTap: () => taps++,
      ),
    );

    expect(arrowOpacity(tester), 1);
    expect(find.text('Você, com a Rede Furada'), findsOneWidget);
    expect(find.text('Parou na disputa de 3º lugar'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(_label)),
      matchesSemantics(
        label: _label,
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.byType(PodiumOutsiderStrip));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('aberta: anuncia seleção e apaga a seta', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPodium(
      tester,
      PodiumOutsiderStrip(outsider: outsiderOf(), selected: true, onTap: () {}),
    );

    expect(arrowOpacity(tester), 0);
    expect(
      tester.getSemantics(find.bySemanticsLabel(_label)),
      matchesSemantics(
        label: _label,
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('sem campanha não tem seta nem responde ao toque', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpPodium(
      tester,
      PodiumOutsiderStrip(
        outsider: outsiderOf(campaign: null),
        selected: false,
        onTap: () => taps++,
      ),
    );

    expect(find.byType(Icon), findsNothing);
    await tester.tap(find.byType(PodiumOutsiderStrip), warnIfMissed: false);
    expect(taps, 0);
    expect(
      tester.getSemantics(find.bySemanticsLabel(_label)),
      matchesSemantics(label: _label),
    );
    handle.dispose();
  });

  testWidgets('sem colocação certa a faixa começa pelo rosto', (tester) async {
    await pumpPodium(
      tester,
      PodiumOutsiderStrip(
        outsider: outsiderOf(placeLabel: null),
        selected: false,
      ),
    );

    expect(find.text('º'), findsNothing);
    expect(tester.getRect(find.text('EV')).left, lessThan(60));
  });

  testWidgets('nome longo e fonte ampliada não estouram', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      for (final width in [320.0, 360.0, 430.0]) {
        await pumpPodium(
          tester,
          PodiumOutsiderStrip(
            outsider: outsiderOf(
              placeLabel: '12º',
              title: 'Você, com a Associação Atlética Areia Movediça do Sul',
            ),
            selected: false,
            onTap: () {},
          ),
          width: width,
          theme: theme,
          textScale: 1.6,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(PodiumOutsiderStrip)).height,
          greaterThanOrEqualTo(PodiumOutsiderStrip.minHeight),
        );
      }
    }
  });
}
