import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_skeleton.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';
import 'section_support.dart';

void main() {
  setUpAll(loadRankingFonts);

  var shares = 0;
  var gives = 0;
  setUp(() => shares = gives = 0);

  Widget section() => Scaffold(
    body: RankingSection(
      tournamentId: kTestTournamentId,
      topInset: 115,
      bottomInset: 34,
      sharing: false,
      onShare: () => shares++,
      onGivePicks: () => gives++,
    ),
  );

  RankingBody body(WidgetTester tester) =>
      tester.widget(find.byType(RankingBody));

  testWidgets('carregando mostra a silhueta da tela', (tester) async {
    await pumpPredictions(
      tester,
      section(),
      ranking: (_) => const AsyncLoading(),
    );

    expect(find.byType(RankingSkeleton), findsOneWidget);
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a silhueta cabe em tela pequena', (tester) async {
    await pumpPredictions(
      tester,
      section(),
      size: const Size(320, 568),
      ranking: (_) => const AsyncLoading(),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('erro explica sem código técnico e tentar de novo relê', (
    tester,
  ) async {
    final repository = FakePredictionsRepository();
    await pumpPredictions(
      tester,
      section(),
      repository: repository,
      ranking: (ref) {
        ref.watch(tournamentPredictionLeaderboardProvider(kTestTournamentId));
        return repository.leaderboardReads > 1
            ? AsyncData(fixtureStandingsView())
            : AsyncError(
                FirebaseException(plugin: 'firestore', code: 'unavailable'),
                StackTrace.empty,
              );
      },
    );
    expect(
      find.textContaining('Não foi possível carregar o ranking. Sem conexão'),
      findsOneWidget,
    );
    expect(find.textContaining('unavailable'), findsNothing);

    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();

    expect(find.byType(RankingBody), findsOneWidget);
  });

  testWidgets('erro de passagem não desmonta o ranking', (tester) async {
    final source = StateProvider<AsyncValue<PredictionRankingView>>(
      (_) => AsyncData(fixtureStandingsView()),
    );
    await pumpPredictions(
      tester,
      section(),
      ranking: (ref) => ref.watch(source),
    );

    ProviderScope.containerOf(
      tester.element(find.byType(RankingSection)),
    ).read(source.notifier).state = AsyncError(
      Exception('x'),
      StackTrace.empty,
    );
    await tester.pumpAndSettle();

    expect(find.byType(RankingBody), findsOneWidget);
  });

  testWidgets('tocar numa pessoa abre a folha e o botão leva ao perfil', (
    tester,
  ) async {
    await pumpPredictions(tester, section());

    body(tester).onOpenPerson('theo');
    await tester.pumpAndSettle();
    expect(find.text('Seus palpites e os de Théo'), findsOneWidget);

    await tester.tap(find.text('Ver perfil de Théo'));
    await tester.pumpAndSettle();
    expect(find.text('${kProfileMarker}theo'), findsOneWidget);
  });

  testWidgets('sem folha, tocar num degrau leva ao perfil', (tester) async {
    await pumpPredictions(tester, section(), personSheet: (_) => null);
    // Os degraus sobem ao entrar.
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rafa Lima'));
    await tester.pumpAndSettle();

    expect(find.textContaining(kProfileMarker), findsOneWidget);
  });

  testWidgets('sem folha, tocar numa linha também leva ao perfil', (
    tester,
  ) async {
    await pumpPredictions(tester, section(), personSheet: (_) => null);

    await tester.tap(find.text('Théo Barros'));
    await tester.pumpAndSettle();

    expect(find.textContaining(kProfileMarker), findsOneWidget);
  });

  testWidgets('na minha folha, o botão compartilha', (tester) async {
    await pumpPredictions(tester, section());

    body(tester).onOpenPerson(kFixtureViewerId);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compartilhar minha posição'));
    await tester.pumpAndSettle();

    expect(shares, 1);
  });

  testWidgets('um vizinho da minha folha abre a folha dele', (tester) async {
    await pumpPredictions(tester, section());

    body(tester).onOpenPerson(kFixtureViewerId);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pietro Nogueira, 6º'));
    await tester.pumpAndSettle();

    expect(find.text('Seus palpites e os de Théo'), findsOneWidget);
  });

  testWidgets('na largada, a pessoa abre o perfil direto', (tester) async {
    await pumpPredictions(
      tester,
      section(),
      ranking: (_) => AsyncData(fixtureLineupView()),
    );

    body(tester).onOpenPerson('caio');
    await tester.pumpAndSettle();

    expect(find.text('${kProfileMarker}caio'), findsOneWidget);
  });

  testWidgets('a ação da doca palpita ou compartilha', (tester) async {
    await pumpPredictions(tester, section());

    body(tester).onAction(PredictionRankingActionKind.givePicks);
    body(tester).onAction(PredictionRankingActionKind.sharePosition);
    body(tester).onAction(PredictionRankingActionKind.shareRanking);

    expect((gives, shares), (1, 2));
  });

  testWidgets('"Como pontuar" abre as regras', (tester) async {
    await pumpPredictions(tester, section());

    body(tester).onOpenRules();
    await tester.pumpAndSettle();

    expect(find.text('Como pontuar'), findsNWidgets(2));
  });
}
