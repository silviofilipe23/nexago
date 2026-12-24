import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/predictions/tournament_predictions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

/// Casca com rotas e dados falsos para os testes da seção Ranking e da página
/// de Palpites.

const String kTestTournamentId = 't1';

/// Quem abriu o perfil, para conferir a navegação.
const String kProfileMarker = 'perfil de ';

TournamentMatchCardViewModel openMatchCard(String id, {int number = 1}) =>
    TournamentMatchCardViewModel(
      match: TournamentMatch(
        id: id,
        tournamentId: kTestTournamentId,
        categoryId: 'cat',
        round: 1,
        matchType: 'WB',
        poolId: '',
        teamAId: '$id-a',
        teamBId: '$id-b',
        status: TournamentMatchStatus.scheduled,
        resultA: '',
        resultB: '',
        isGroupMatch: false,
        matchNumber: number,
      ),
      teamA: TournamentMatchCardTeamViewModel(
        displayName: '$id A',
        players: const [],
      ),
      teamB: TournamentMatchCardTeamViewModel(
        displayName: '$id B',
        players: const [],
      ),
    );

/// Dublê que guarda o que foi enviado e pode falhar.
class FakePredictionsRepository extends TournamentPredictionsRepository {
  FakePredictionsRepository({this.failure})
    : super(_UnusedFirestore(), functions: _UnusedFunctions());

  final Object? failure;
  final List<Map<String, String>> submitted = [];

  /// Leituras do meu palpite e do ranking: provam o que foi refeito.
  int entryReads = 0;
  int leaderboardReads = 0;

  @override
  Future<void> submitPrediction({
    required String tournamentId,
    required Map<String, String> picks,
    String? championPick,
  }) async {
    final failure = this.failure;
    if (failure != null) throw failure;
    submitted.add(picks);
  }

  @override
  Future<TournamentPredictionEntry?> getMyEntry({
    required String tournamentId,
    required String userId,
  }) async {
    entryReads++;
    return null;
  }

  @override
  Future<List<TournamentPredictionEntry>> loadLeaderboard(
    String tournamentId, {
    int limit = 0,
  }) async {
    leaderboardReads++;
    return const [];
  }
}

Future<void> pumpPredictions(
  WidgetTester tester,
  Widget child, {
  AsyncValue<PredictionRankingView> Function(Ref ref)? ranking,
  PredictionPersonSheet? Function(String userId)? personSheet,
  FakePredictionsRepository? repository,
  Size size = kRankingPhone,
  EdgeInsets insets = kRankingPhoneInsets,
  List<TournamentMatchCardViewModel>? cards,
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final viewPadding = FakeViewPadding(
    left: insets.left,
    top: insets.top,
    right: insets.right,
    bottom: insets.bottom,
  );
  tester.view.padding = viewPadding;
  tester.view.viewPadding = viewPadding;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => child),
      GoRoute(
        path: '/perfil',
        name: AppRouteNames.athleteProfile,
        builder: (_, state) =>
            Text('$kProfileMarker${state.uri.queryParameters['userId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: kFixtureViewerId),
          ),
        ),
        tournamentDetailProvider(
          kTestTournamentId,
        ).overrideWith((ref) => Stream.value(null)),
        tournamentMatchCardsProvider(
          kTestTournamentId,
        ).overrideWith((ref) => Stream.value(cards ?? [openMatchCard('m1')])),
        tournamentPredictionLeaderboardProfilesProvider(
          kTestTournamentId,
        ).overrideWith((ref) async => const {}),
        tournamentPredictionsRepositoryProvider.overrideWithValue(
          repository ?? FakePredictionsRepository(),
        ),
        predictionRankingViewProvider(
          kTestTournamentId,
        ).overrideWith(ranking ?? (ref) => AsyncData(fixtureStandingsView())),
        predictionPersonSheetProvider.overrideWith(
          (ref, key) => (personSheet ?? _fixtureSheet)(key.userId),
        ),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

PredictionPersonSheet? _fixtureSheet(String userId) =>
    userId == kFixtureViewerId ? fixtureViewerSheet() : fixtureOtherSheet();

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'O dublê não implementa ${invocation.memberName}.',
  );
}

class _UnusedFunctions implements FirebaseFunctions {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'O dublê não implementa ${invocation.memberName}.',
  );
}
