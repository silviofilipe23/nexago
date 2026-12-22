import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/private_profile/athlete_profile_stats_strip.dart';

const _stats = AthleteProfileStats(
  games: 48,
  wins: 31,
  streak: 5,
  rankingLabel: '#12',
);

Future<void> _pump(
  WidgetTester tester, {
  FutureOr<AthleteProfileStats> Function()? load,
  ThemeData? theme,
  double width = 350,
  double textScale = 1,
  bool appTextScale = false,
}) async {
  const strip = AthleteProfileStatsStrip();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        athleteProfileStatsProvider.overrideWith(
          (ref) async => load == null ? _stats : await load(),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: appTextScale ? const AppTextScale(child: strip) : strip,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Color? _colorOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

AppThemeColors _colors(WidgetTester tester) =>
    tester.element(find.byType(AthleteProfileStatsStrip)).themeColors;

void main() {
  for (final (name, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ]) {
    testWidgets('mostra os quatro números no tema $name', (tester) async {
      await _pump(tester, theme: theme);

      for (final text in [
        '48',
        'JOGOS',
        '31',
        'VITÓRIAS',
        '5',
        'SEQUÊNCIA',
        '#12',
        'RANKING',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(_colorOf(tester, '5'), _colors(tester).brandText);
      expect(_colorOf(tester, '48'), _colors(tester).onSurface);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sequência zerada fica na cor normal', (tester) async {
    await _pump(
      tester,
      load: () => const AthleteProfileStats(
        games: 3,
        wins: 1,
        streak: 0,
        rankingLabel: '—',
      ),
    );

    expect(_colorOf(tester, '0'), _colors(tester).onSurface);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('carregando mostra esqueleto com a mesma altura', (tester) async {
    await _pump(tester);
    final loaded = tester.getSize(find.byType(AthleteProfileStatsStrip));

    await _pump(tester, load: () => Completer<AthleteProfileStats>().future);

    expect(find.byType(NexaSkeleton), findsNWidgets(4));
    expect(find.text('48'), findsNothing);
    expect(tester.getSize(find.byType(AthleteProfileStatsStrip)), loaded);
  });

  for (final textScale in [1.0, 1.3]) {
    testWidgets('na escala de texto do app o FittedBox não encolhe nada '
        '(sistema a ${textScale}x)', (tester) async {
      await _pump(tester, width: 600, textScale: textScale, appTextScale: true);

      for (final text in ['JOGOS', 'VITÓRIAS', 'SEQUÊNCIA', 'RANKING', '48']) {
        final target = find.text(text);
        final painted = tester.getRect(target).size;
        final laidOut = tester.getSize(target);
        expect(painted.height, closeTo(laidOut.height, 0.01), reason: text);
        expect(painted.width, closeTo(laidOut.width, 0.01), reason: text);
      }
    });
  }

  testWidgets('erro mostra a faixa vazia', (tester) async {
    await _pump(tester, load: () => throw StateError('falhou'));

    expect(find.text('0'), findsNWidgets(3));
    expect(find.text('—'), findsOneWidget);
    expect(find.byType(NexaSkeleton), findsNothing);
  });

  testWidgets('leitor de tela ouve cada coluna inteira', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    for (final label in [
      '48 jogos',
      '31 vitórias',
      'Sequência de 5',
      'Ranking #12',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }

    await _pump(
      tester,
      load: () => const AthleteProfileStats(
        games: 1,
        wins: 1,
        streak: 0,
        rankingLabel: '—',
      ),
    );
    for (final label in ['1 jogo', '1 vitória', 'Sem posição no ranking']) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    handle.dispose();
  });

  testWidgets('não estoura em 320 pt com texto a 1,3x', (tester) async {
    await _pump(
      tester,
      width: 280,
      textScale: 1.3,
      load: () => const AthleteProfileStats(
        games: 12345,
        wins: 10234,
        streak: 1234,
        rankingLabel: '#12345',
      ),
    );

    expect(tester.takeException(), isNull);
    final numbers = ['12345', '10234', '1234', '#12345'];
    for (final text in numbers) {
      expect(tester.getRect(find.text(text)).width, lessThanOrEqualTo(70));
    }
  });
}
