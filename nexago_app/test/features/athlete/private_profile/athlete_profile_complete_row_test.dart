import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_complete_row.dart';

Future<void> _pump(
  WidgetTester tester, {
  int stepsDone = 3,
  int stepsTotal = 5,
  int xpBonus = 120,
  VoidCallback? onTap,
  ThemeData? theme,
  double width = 350,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.dark,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: AthleteProfileCompleteRow(
              stepsDone: stepsDone,
              stepsTotal: stepsTotal,
              xpBonus: xpBonus,
              onTap: onTap ?? () {},
            ),
          ),
        ),
      ),
    ),
  ),
);

double _progress(WidgetTester tester) => tester
    .widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator))
    .value!;

double _contrast(Color fg, Color bg) {
  final a = fg.computeLuminance();
  final b = bg.computeLuminance();
  final (hi, lo) = a > b ? (a, b) : (b, a);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('mostra progresso, passos e XP legíveis no tema $name', (
      tester,
    ) async {
      await _pump(tester, theme: theme);

      expect(find.text('3/5'), findsOneWidget);
      expect(find.text('Complete seu perfil'), findsOneWidget);
      expect(find.text('Faltam 2 passos · ganhe +120 XP'), findsOneWidget);
      expect(_progress(tester), closeTo(0.6, 0.001));

      final row = find.byType(AthleteProfileCompleteRow);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(64));
      final background = tester
          .widget<Material>(
            find.descendant(of: row, matching: find.byType(Material)),
          )
          .color!;
      for (final text in tester.widgetList<Text>(
        find.descendant(of: row, matching: find.byType(Text)),
      )) {
        expect(
          _contrast(text.style!.color!, background),
          greaterThanOrEqualTo(4.5),
          reason: text.data,
        );
      }
      final chevron = tester.widget<Icon>(
        find.byIcon(Icons.chevron_right_rounded),
      );
      expect(chevron.color, tester.element(row).themeColors.brandText);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('um passo só fica no singular', (tester) async {
    await _pump(tester, stepsDone: 4, xpBonus: 50);

    expect(find.text('Falta 1 passo · ganhe +50 XP'), findsOneWidget);
  });

  testWidgets('sem bônus não fala de XP', (tester) async {
    await _pump(tester, xpBonus: 0);

    expect(find.text('Faltam 2 passos'), findsOneWidget);
    expect(find.textContaining('XP'), findsNothing);
  });

  testWidgets('total zerado não divide por zero', (tester) async {
    await _pump(tester, stepsDone: 0, stepsTotal: 0);

    expect(_progress(tester), 0);
    expect(find.textContaining('Falta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toque dispara o callback', (tester) async {
    var taps = 0;
    await _pump(tester, onTap: () => taps++);

    await tester.tap(find.byType(AthleteProfileCompleteRow));

    expect(taps, 1);
  });

  testWidgets('não estoura em 320 pt com texto a 1,3x', (tester) async {
    await _pump(tester, width: 280, textScale: 1.3);

    expect(tester.takeException(), isNull);
  });
}
