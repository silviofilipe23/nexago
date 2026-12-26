import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_photo_background.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_predictions_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court_touch.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_segments.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_section.dart';

import 'ranking_test_support.dart';
import 'section_support.dart';

/// O ranking não chega.
class _OfflineLeaderboard extends FakePredictionsRepository {
  @override
  Future<List<TournamentPredictionEntry>> loadLeaderboard(
    String tournamentId, {
    int limit = 0,
  }) async => throw FirebaseException(plugin: 'firestore', code: 'unavailable');
}

void main() {
  setUpAll(loadRankingFonts);

  const page = TournamentPredictionsPage(tournamentId: kTestTournamentId);
  const embedded = Scaffold(
    body: TournamentPredictionsPage(
      tournamentId: kTestTournamentId,
      embedded: true,
      bottomPadding: 100,
    ),
  );

  Future<void> openRanking(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Ranking'));
    await tester.pumpAndSettle();
  }

  Future<void> tapSideA(WidgetTester tester) =>
      tester.tap(find.byType(DuelSideTouch).first);

  testWidgets('começa em Meus palpites, com o palco sob a barra', (
    tester,
  ) async {
    await pumpPredictions(tester, page);

    expect(find.byType(DuelStage), findsOneWidget);
    expect(find.byType(RankingSection), findsNothing);
    final bar = tester.getRect(find.bySemanticsLabel('Ranking'));
    final segments = tester.getRect(find.byType(DuelSegments));
    expect(segments.top, greaterThanOrEqualTo(bar.bottom));
  });

  testWidgets('trocar para Ranking mostra a seção e o seletor não se mexe', (
    tester,
  ) async {
    await pumpPredictions(tester, page);
    final before = tester.getRect(find.bySemanticsLabel('Ranking'));

    await openRanking(tester);

    expect(find.byType(RankingBody), findsOneWidget);
    expect(find.byType(DuelStage), findsNothing);
    expect(tester.getRect(find.bySemanticsLabel('Ranking')), before);
  });

  testWidgets('a ação de palpitar volta a Meus palpites', (tester) async {
    await pumpPredictions(tester, page);
    await openRanking(tester);

    tester.widget<RankingDock>(find.byType(RankingDock)).onAction();
    await tester.pumpAndSettle();

    expect(find.byType(DuelStage), findsOneWidget);
    expect(find.byType(RankingSection), findsNothing);
  });

  testWidgets('o rascunho sobrevive à ida ao Ranking', (tester) async {
    final repository = FakePredictionsRepository();
    await pumpPredictions(tester, page, repository: repository);
    await tapSideA(tester);
    await tester.pumpAndSettle();

    await openRanking(tester);
    await tester.tap(find.bySemanticsLabel('Meus palpites'));
    await tester.pumpAndSettle();

    expect(repository.submitted, [
      {'m1': 'm1-a'},
    ]);
    expect(
      tester.widget<DuelStage>(find.byType(DuelStage)).view.current?.pick,
      PredictionDuelSide.a,
    );
  });

  testWidgets('entrar no Ranking só relê o meu palpite se eu salvei algum', (
    tester,
  ) async {
    final repository = FakePredictionsRepository();
    await pumpPredictions(tester, page, repository: repository);
    await openRanking(tester);
    expect(repository.entryReads, 1);

    await tester.tap(find.bySemanticsLabel('Meus palpites'));
    await tester.pumpAndSettle();
    await tapSideA(tester);
    await tester.pumpAndSettle();
    expect(repository.entryReads, 1);

    await openRanking(tester);
    expect(repository.entryReads, 2);
  });

  testWidgets('compartilhar sem ninguém no ranking avisa', (tester) async {
    await pumpPredictions(tester, page);
    await openRanking(tester);

    await tester.tap(find.bySemanticsLabel('Compartilhar o ranking'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Ainda não há ranking para compartilhar.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Compartilhar o ranking'), findsOneWidget);
  });

  testWidgets('compartilhar sem conseguir ler o ranking não diz "vazio"', (
    tester,
  ) async {
    await pumpPredictions(tester, page, repository: _OfflineLeaderboard());
    await openRanking(tester);

    await tester.tap(find.bySemanticsLabel('Compartilhar o ranking'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.textContaining('Não foi possível compartilhar. Sem conexão'),
      findsOneWidget,
    );
    expect(find.textContaining('Ainda não há ranking'), findsNothing);
  });

  for (final (name, ranking) in <(String, AsyncValue<PredictionRankingView>)>[
    ('carregando', const AsyncLoading()),
    ('em erro', AsyncError(Exception('x'), StackTrace.empty)),
  ]) {
    testWidgets('com o ranking $name, compartilhar fica desabilitado', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPredictions(tester, page, ranking: (_) => ranking);
      await tester.tap(find.bySemanticsLabel('Ranking'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final share = find.bySemanticsLabel('Compartilhar o ranking');
      expect(
        tester.getSemantics(share),
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );
      await tester.tap(share, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.text('Ainda não há ranking para compartilhar.'),
        findsNothing,
      );
      handle.dispose();
    });
  }

  testWidgets('no tema claro, o palco segue escuro sobre a foto', (
    tester,
  ) async {
    await pumpPredictions(tester, page, theme: AppTheme.light);

    final stage = tester.element(find.byType(DuelStage).first);
    expect(Theme.of(stage).brightness, Brightness.dark);
  });

  testWidgets('deitado, o conteúdo desvia do recorte e a foto sangra', (
    tester,
  ) async {
    const cutout = 59.0;
    // Estreito o bastante para a coluna de leitura não afastar o botão sozinha.
    const size = Size(640, 390);
    await pumpPredictions(
      tester,
      page,
      size: size,
      insets: const EdgeInsets.only(left: cutout, right: cutout, bottom: 21),
    );

    double left(Finder finder) => tester.getTopLeft(finder).dx;
    expect(left(find.bySemanticsLabel('Voltar')), greaterThanOrEqualTo(cutout));
    expect(left(find.byType(DuelStage)), greaterThanOrEqualTo(cutout));
    expect(
      tester.getRect(find.byType(FocusPalpitesScreenBackground)),
      Offset.zero & size,
    );

    await openRanking(tester);
    final body = tester.getRect(find.byType(RankingBody));
    expect((body.left, body.right), (cutout, size.width - cutout));
    // Nas laterais do recorte fica o chão do Ranking, não a foto sem véu.
    expect(
      tester.getRect(find.byKey(TournamentPredictionsPage.rankingSideFillKey)),
      Offset.zero & size,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('no Focus não há voltar e a doca respeita a navegação', (
    tester,
  ) async {
    await pumpPredictions(tester, embedded);
    expect(find.bySemanticsLabel('Voltar'), findsNothing);
    // Só a barra: a casca já descontou a área segura.
    expect(tester.getTopLeft(find.bySemanticsLabel('Ranking')).dy, 12);

    await openRanking(tester);

    final body = tester.widget<RankingBody>(find.byType(RankingBody));
    expect(body.topInset, 56);
    expect(body.bottomInset, 100);
  });

  testWidgets('no tema claro a seção continua escura', (tester) async {
    await pumpPredictions(tester, page, theme: AppTheme.light);
    await openRanking(tester);

    expect(
      Theme.of(tester.element(find.byType(RankingBody))).brightness,
      Brightness.dark,
    );
  });
}
