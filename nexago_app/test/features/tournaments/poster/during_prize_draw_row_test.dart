import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/prize_draw/application/prize_draw_providers.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_prize_draw_row.dart';

import 'during_poster_support.dart';

const _tournamentId = 't1';

Prize _prize(int i, {bool published = true}) => Prize(
  id: 'p$i',
  name: 'Brinde $i',
  quantity: 1,
  eligibility: PrizeEligibility.all,
  published: published,
);

PrizeDraw _draw({
  PrizeDrawStatus status = PrizeDrawStatus.open,
  DateTime? drawAt,
  int prizes = 3,
  bool published = true,
}) => PrizeDraw(
  tournamentId: _tournamentId,
  status: status,
  drawAt: drawAt,
  prizes: [for (var i = 0; i < prizes; i++) _prize(i, published: published)],
);

DateTime _todayAt18() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 18);
}

Future<void> _pump(
  WidgetTester tester,
  PrizeDraw? draw, {
  Size size = const Size(390, 844),
  double scale = 1,
  ThemeData? theme,
}) async {
  usePhone(tester, size);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: const Scaffold(
            body: Column(
              children: [PosterPrizeDrawRow(tournamentId: _tournamentId)],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/sorteio/:tournamentId',
        name: AppRouteNames.tournamentPrizeDraw,
        builder: (_, state) => Scaffold(
          body: Text('ROTA:${state.pathParameters['tournamentId']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        prizeDrawProvider.overrideWith((ref, id) => Stream.value(draw)),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPosterFonts);

  testWidgets('some sem sorteio, em rascunho e sem brinde publicado', (
    tester,
  ) async {
    for (final draw in [
      null,
      _draw(status: PrizeDrawStatus.draft),
      _draw(published: false),
      _draw(prizes: 0),
    ]) {
      await _pump(tester, draw);
      expect(tester.getSize(find.byType(PosterPrizeDrawRow)).height, 0);
      expect(find.byType(Text), findsNothing);
    }
  });

  testWidgets('sorteio de hoje mostra a hora e quantos brindes', (
    tester,
  ) async {
    await _pump(tester, _draw(drawAt: _todayAt18()));
    expect(find.text('Sorteio às 18:00'), findsOneWidget);
    expect(find.text('Hoje, com 3 brindes'), findsOneWidget);
  });

  testWidgets('outro dia traz a data; um brinde fica no singular', (
    tester,
  ) async {
    await _pump(tester, _draw(drawAt: DateTime(2020, 12, 5, 18), prizes: 1));
    expect(find.text('Sáb, 05/12, com 1 brinde'), findsOneWidget);
  });

  testWidgets('sem hora, ao vivo e encerrado', (tester) async {
    await _pump(tester, _draw());
    expect(find.text('Sorteio de brindes'), findsOneWidget);
    expect(find.text('3 brindes esperando um dono'), findsOneWidget);

    await _pump(tester, _draw(status: PrizeDrawStatus.live));
    expect(find.text('Sorteio ao vivo'), findsOneWidget);

    await _pump(tester, _draw(status: PrizeDrawStatus.closed));
    expect(find.text('Sorteio encerrado'), findsOneWidget);
    expect(find.text('Ver resultado'), findsOneWidget);
  });

  testWidgets('botão e título abrem a tela do sorteio', (tester) async {
    for (final label in ['Ver sorteio', 'Sorteio de brindes']) {
      await _pump(tester, _draw());
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:$_tournamentId'), findsOneWidget);
    }
  });

  for (final c in layoutCases) {
    testWidgets('nada transborda: ${c.name}', (tester) async {
      for (final status in [PrizeDrawStatus.open, PrizeDrawStatus.closed]) {
        await _pump(
          tester,
          _draw(status: status, drawAt: DateTime(2020, 12, 5, 18)),
          size: c.size,
          scale: c.scale,
          theme: c.theme,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
}
