import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/predictions/tournament_predictions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_predictions_page.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';
import 'section_support.dart';

/// Já abre com um palpite gravado, como quem volta à tela.
class _SeededRepository extends FakePredictionsRepository {
  _SeededRepository(this.picks);

  final Map<String, String> picks;

  @override
  Future<TournamentPredictionEntry?> getMyEntry({
    required String tournamentId,
    required String userId,
  }) async => TournamentPredictionEntry(userId: kFixtureViewerId, picks: picks);
}

void main() {
  setUpAll(loadRankingFonts);

  const page = TournamentPredictionsPage(tournamentId: kTestTournamentId);

  Future<void> tapTeam(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> pumpFailing(WidgetTester tester, Object failure) =>
      pumpPredictions(
        tester,
        page,
        repository: FakePredictionsRepository(failure: failure),
      );

  testWidgets('voltar ao palpite de antes grava de novo', (tester) async {
    final repository = _SeededRepository({'m1': 'm1-a'});
    await pumpPredictions(tester, page, repository: repository);

    await tapTeam(tester, 'm1 B');
    await tapTeam(tester, 'm1 A');

    expect(repository.submitted, [
      {'m1': 'm1-b'},
      {'m1': 'm1-a'},
    ]);
  });

  testWidgets('tocar no palpite que já está marcado não grava', (tester) async {
    final repository = _SeededRepository({'m1': 'm1-a'});
    await pumpPredictions(tester, page, repository: repository);

    await tapTeam(tester, 'm1 A');

    expect(repository.submitted, isEmpty);
  });

  testWidgets('recusa do servidor chega à tela com o motivo', (tester) async {
    await pumpFailing(
      tester,
      TournamentPredictionsRepositoryException(
        'Palpite só é permitido enquanto a partida está agendada',
        code: 'failed-precondition',
      ),
    );

    await tapTeam(tester, 'm1 A');

    expect(
      find.text(
        'Não foi possível salvar o palpite. '
        'Palpite só é permitido enquanto a partida está agendada.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sem internet, diz que é a conexão', (tester) async {
    await pumpFailing(
      tester,
      TournamentPredictionsRepositoryException(
        'UNAVAILABLE',
        code: 'unavailable',
      ),
    );

    await tapTeam(tester, 'm1 A');

    expect(
      find.textContaining('Não foi possível salvar o palpite. Sem conexão'),
      findsOneWidget,
    );
  });

  testWidgets('erro interno não mostra texto técnico', (tester) async {
    await pumpFailing(
      tester,
      TournamentPredictionsRepositoryException('INTERNAL', code: 'internal'),
    );

    await tapTeam(tester, 'm1 A');

    expect(
      find.text(
        'Não foi possível salvar o palpite. Tente de novo em instantes.',
      ),
      findsOneWidget,
    );
  });
}
