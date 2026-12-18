import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_dashboard_logic.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_evolution_chart.dart';

const _series = AthleteEvolutionSeries(
  monthLabels: ['jan', 'fev', 'mar'],
  games: [4, 0, 6],
  wins: [3, 0, 2],
  winRatePct: [75, 0, 33],
);

Future<void> _pump(
  WidgetTester tester, {
  AthleteEvolutionSeries? series = _series,
  int? cashbackCents,
  VoidCallback? onChallengesTap,
  VoidCallback? onCashbackTap,
}) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: AthleteHomeEvolutionChart(
            series: series,
            xpCurrent: 60,
            xpGoal: 100,
            onChallengesTap: onChallengesTap ?? () {},
            cashbackCents: cashbackCents,
            onCashbackTap: onCashbackTap,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('com partidas: totais de jogos e vitórias e o recorte', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Sua evolução'), findsOneWidget);
    expect(find.text('últimos 12 meses'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('jogos'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('vitórias'), findsOneWidget);
    // Inicial do mês embaixo de cada barra.
    expect(find.text('J'), findsOneWidget);
    expect(find.text('F'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
  });

  testWidgets('sem partidas: só os Desafios, sem números nem recorte', (
    tester,
  ) async {
    await _pump(tester, series: null);

    expect(find.text('últimos 12 meses'), findsNothing);
    expect(find.text('jogos'), findsNothing);
    expect(find.byKey(const Key('athlete-home-challenges')), findsOneWidget);
  });

  testWidgets('Desafios mostra o XP e abre os Desafios', (tester) async {
    var taps = 0;
    await _pump(tester, onChallengesTap: () => taps++);

    expect(find.text('Desafios'), findsOneWidget);
    await tester.tap(find.byKey(const Key('athlete-home-challenges')));
    expect(taps, 1);
  });

  testWidgets('cashback aparece com saldo e abre a carteira', (tester) async {
    var taps = 0;
    await _pump(tester, cashbackCents: 1240, onCashbackTap: () => taps++);

    expect(find.textContaining('12,40'), findsOneWidget);
    expect(find.text('usar na próxima'), findsOneWidget);
    await tester.tap(find.byKey(const Key('athlete-home-cashback')));
    expect(taps, 1);
  });

  testWidgets('sem saldo de cashback, sem o bloco', (tester) async {
    await _pump(tester);

    expect(find.byKey(const Key('athlete-home-cashback')), findsNothing);
  });
}
