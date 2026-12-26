import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/predictions/tournament_predictions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_predictions_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court_touch.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_stage.dart';

import '../ranking/ranking_test_support.dart';
import 'duel_domain_fixtures.dart';

/// A página de Palpites inteira sobre o torneio do protótipo: só a rede é
/// falsa. O quadro do ranking, a fila e as vistas são os de verdade.

typedef DuelSubmission = ({Map<String, String> picks, String? championPick});

class FakeDuelRepository extends TournamentPredictionsRepository {
  FakeDuelRepository({this.saved, this.entries = const []})
    : super(_Unused(), functions: _UnusedFunctions());

  /// O palpite com que a tela abre; nulo para quem nunca palpitou.
  final Map<String, String>? saved;

  /// Nulo: o ranking não carrega.
  List<TournamentPredictionEntry>? entries;

  /// Tudo o que chegou ao servidor, recusado ou não.
  final List<DuelSubmission> submissions = [];

  /// Enquanto não nulo, a gravação espera.
  Completer<void>? gate;
  Object? failure;
  int leaderboardReads = 0;

  @override
  Future<void> submitPrediction({
    required String tournamentId,
    required Map<String, String> picks,
    String? championPick,
  }) async {
    submissions.add((picks: picks, championPick: championPick));
    await gate?.future;
    if (failure case final failure?) throw failure;
  }

  @override
  Future<TournamentPredictionEntry?> getMyEntry({
    required String tournamentId,
    required String userId,
  }) async => saved == null
      ? null
      : TournamentPredictionEntry(userId: userId, picks: saved!);

  @override
  Future<List<TournamentPredictionEntry>> loadLeaderboard(
    String tournamentId,
  ) async {
    leaderboardReads++;
    return entries ??
        (throw FirebaseException(plugin: 'firestore', code: 'unavailable'));
  }
}

/// O torneio aberto na tela, com as partidas vindo por stream.
class DuelPage {
  DuelPage(this.tester, this.repository, this._cards);

  final WidgetTester tester;
  final FakeDuelRepository repository;
  final StreamController<List<TournamentMatchCardViewModel>> _cards;

  PredictionDuelView get view =>
      tester.widget<DuelStage>(find.byType(DuelStage)).view;

  String? get current => view.current?.matchId;

  PredictionDuelSide? pickOn(String matchId) =>
      view.games.singleWhere((game) => game.matchId == matchId).pick;

  /// Só o que mudou no servidor chega: a lista de partidas inteira.
  Future<void> receive(List<TournamentMatchCardViewModel> cards) async {
    _cards.add(cards);
    await settle();
  }

  /// Toca num lado do jogo em cena, sem deixar o segundo do avanço passar.
  Future<void> tap(PredictionDuelSide side) async {
    // Fora do meio: num lado já escolhido, a bola está lá.
    final court = find.byWidgetPredicate(
      (widget) => widget is DuelCourt && widget.game.matchId == current,
    );
    final sides = find.descendant(
      of: court,
      matching: find.byType(DuelSideTouch),
    );
    final target = side == PredictionDuelSide.a ? sides.first : sides.last;
    await tester.tapAt(tester.getTopLeft(target) + const Offset(80, 24));
    await settle();
  }

  Future<void> tapText(String text) async {
    await tester.tap(find.text(text).hitTestable().first);
    await settle();
  }

  /// Menos que o avanço, e o bastante para a resposta e a animação andarem.
  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> wait(Duration time) async {
    // O quadro do toque anterior vem antes do tempo que passa.
    await tester.pump();
    await tester.pump(time);
    await settle();
  }

  /// Deixa correr o avanço e, depois dele, a animação do palco.
  Future<void> rest() async {
    await wait(const Duration(seconds: 2));
    await wait(const Duration(seconds: 1));
  }
}

Future<DuelPage> pumpDuelPage(
  WidgetTester tester, {
  FakeDuelRepository? repository,
  List<TournamentMatchCardViewModel>? cards,
  Stream<List<TournamentMatchCardViewModel>>? cardsStream,
  bool signedIn = true,
  bool embedded = false,
  double bottomPadding = 0,
  Size size = kRankingPhone,
  EdgeInsets insets = kRankingPhoneInsets,
  double textScale = 1,
  Widget Function(Widget page)? shell,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final padding = FakeViewPadding(
    left: insets.left,
    top: insets.top,
    right: insets.right,
    bottom: insets.bottom,
  );
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final repo =
      repository ?? FakeDuelRepository(saved: biaPicks, entries: duelEntries());
  final stream = StreamController<List<TournamentMatchCardViewModel>>();
  // Sem esperar: o aviso de fim só sairia com o relógio do teste andando.
  addTearDown(() => unawaited(stream.close()));
  if (cardsStream == null) stream.add(cards ?? duelCards);

  final page = TournamentPredictionsPage(
    tournamentId: 't1',
    embedded: embedded,
    bottomPadding: bottomPadding,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firebaseAuthProvider.overrideWithValue(
          MockFirebaseAuth(
            signedIn: signedIn,
            mockUser: MockUser(uid: kDuelViewer),
          ),
        ),
        tournamentDetailProvider(
          't1',
        ).overrideWith((ref) => Stream.value(duelTournament())),
        tournamentMatchCardsProvider(
          't1',
        ).overrideWith((ref) => cardsStream ?? stream.stream),
        tournamentPredictionLeaderboardProfilesProvider(
          't1',
        ).overrideWith((ref) async => const {}),
        appUserPublicProfileProvider(
          kDuelViewer,
        ).overrideWith((ref) async => const AppUserProfile(uid: kDuelViewer)),
        tournamentPredictionsRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: embedded ? (shell ?? (page) => Scaffold(body: page))(page) : page,
      ),
    ),
  );
  final duel = DuelPage(tester, repo, stream);
  await duel.settle();
  return duel;
}

class _Unused implements FirebaseFirestore {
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
