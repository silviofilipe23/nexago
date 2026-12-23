import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/prize_draw/application/prize_draw_providers.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_entry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_match_live_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_prize_draw_row.dart';

import 'during_poster_support.dart';

const _tournamentId = 't1';

Prize _prize(
  int i, {
  bool published = true,
  PrizeEligibility eligibility = PrizeEligibility.all,
}) => Prize(
  id: 'p$i',
  name: 'Brinde $i',
  quantity: 1,
  eligibility: eligibility,
  published: published,
);

/// Entrada do atleta nos brindes [prizeIds].
PrizeDrawEntry _entry(List<String> prizeIds) =>
    PrizeDrawEntry(uid: 'u1', luckyNumber: 47, prizeIds: prizeIds);

PrizeDraw _draw({
  PrizeDrawStatus status = PrizeDrawStatus.open,
  DateTime? drawAt,
  int prizes = 3,
  bool published = true,
  List<PrizeEligibility>? eligibilities,
}) => PrizeDraw(
  tournamentId: _tournamentId,
  status: status,
  drawAt: drawAt,
  prizes: [
    if (eligibilities != null)
      for (final (i, eligibility) in eligibilities.indexed)
        _prize(i, eligibility: eligibility)
    else
      for (var i = 0; i < prizes; i++) _prize(i, published: published),
  ],
);

DateTime _todayAt18() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 18);
}

Future<void> _pump(
  WidgetTester tester,
  PrizeDraw? draw, {
  PrizeDrawEntry? entry,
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
        prizeDrawEntryProvider.overrideWith((ref, id) => Stream.value(entry)),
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
    for (final label in ['Participar', 'Sorteio de brindes']) {
      await _pump(tester, _draw());
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:$_tournamentId'), findsOneWidget);
    }
  });

  testWidgets('o botão diz o que o toque faz em cada estado', (tester) async {
    await _pump(tester, _draw());
    expect(find.text('Participar'), findsOneWidget);
    expect(find.byType(TournamentMatchCardLiveDot), findsNothing);

    await _pump(tester, _draw(status: PrizeDrawStatus.live));
    expect(find.text('Acompanhar'), findsOneWidget);
    expect(find.byType(TournamentMatchCardLiveDot), findsOneWidget);

    await _pump(tester, _draw(status: PrizeDrawStatus.closed));
    expect(find.text('Ver resultado'), findsOneWidget);
    expect(find.byType(TournamentMatchCardLiveDot), findsNothing);
  });

  testWidgets('o apoio diz quem pode entrar', (tester) async {
    const all = PrizeEligibility.all;
    const registered = PrizeEligibility.registered;

    await _pump(tester, _draw(eligibilities: [all, all]));
    expect(find.text('Aberto a todos'), findsOneWidget);

    await _pump(tester, _draw(eligibilities: [registered, registered]));
    expect(find.text('Só inscritos'), findsOneWidget);

    await _pump(tester, _draw(eligibilities: [all, all, registered]));
    expect(find.text('2 abertos a todos · 1 só inscritos'), findsOneWidget);

    await _pump(
      tester,
      _draw(status: PrizeDrawStatus.live, eligibilities: [registered]),
    );
    expect(find.text('Só inscritos'), findsOneWidget);
  });

  testWidgets('sorteio encerrado não fala mais em quem pode entrar', (
    tester,
  ) async {
    await _pump(
      tester,
      _draw(status: PrizeDrawStatus.closed),
      entry: _entry(['p0']),
    );
    expect(find.text('Veja quem levou cada brinde'), findsOneWidget);
    expect(find.text('Aberto a todos'), findsNothing);
    expect(find.text('Você está na lista'), findsNothing);
  });

  testWidgets('quem já entrou vê "Você está na lista"', (tester) async {
    await _pump(tester, _draw(), entry: _entry(['p1']));
    expect(find.text('Você está na lista'), findsOneWidget);
    expect(find.text('Aberto a todos'), findsNothing);
    expect(find.text('Participar'), findsNothing);
    expect(find.text('Ver sorteio'), findsOneWidget);

    await _pump(
      tester,
      _draw(status: PrizeDrawStatus.live),
      entry: _entry(['p1']),
    );
    expect(find.text('Você está na lista'), findsOneWidget);
    expect(find.text('Acompanhar'), findsOneWidget);
  });

  testWidgets('sem entrada, ou só em brinde que saiu do ar, segue o convite', (
    tester,
  ) async {
    for (final entry in [
      null,
      _entry([]),
      _entry(['apagado']),
    ]) {
      await _pump(tester, _draw(), entry: entry);
      expect(find.text('Você está na lista'), findsNothing);
      expect(find.text('Participar'), findsOneWidget);
    }
  });

  testWidgets('leitor de tela ouve o título, o apoio e a situação', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _draw(drawAt: _todayAt18()), entry: _entry(['p0']));
    expect(
      find.bySemanticsLabel(
        'Sorteio às 18:00. Hoje, com 3 brindes. Você está na lista',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  for (final c in layoutCases) {
    testWidgets('nada transborda: ${c.name}', (tester) async {
      const registered = PrizeEligibility.registered;
      for (final (draw, entry) in [
        (_draw(drawAt: DateTime(2020, 12, 5, 18)), null),
        (
          _draw(
            drawAt: DateTime(2020, 12, 5, 18),
            eligibilities: [PrizeEligibility.all, registered, registered],
          ),
          null,
        ),
        (_draw(drawAt: DateTime(2020, 12, 5, 18)), _entry(['p0'])),
        (_draw(status: PrizeDrawStatus.live), _entry(['p0'])),
        (_draw(status: PrizeDrawStatus.live), null),
        (_draw(status: PrizeDrawStatus.closed), null),
      ]) {
        await _pump(
          tester,
          draw,
          entry: entry,
          size: c.size,
          scale: c.scale,
          theme: c.theme,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
}
