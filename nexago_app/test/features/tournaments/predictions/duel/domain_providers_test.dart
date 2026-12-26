import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_providers.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_source.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'duel_domain_fixtures.dart';

ProviderContainer _container({
  Stream<List<TournamentMatchCardViewModel>>? cards,
  Future<List<TournamentPredictionEntry>> Function()? entries,
  Future<Map<String, AppUserProfile>> Function()? profiles,
  Stream<TournamentDetail?>? tournament,
  bool signedIn = true,
}) {
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(
        MockFirebaseAuth(
          signedIn: signedIn,
          mockUser: MockUser(uid: kDuelViewer),
        ),
      ),
      tournamentMatchCardsProvider.overrideWith(
        (ref, id) => cards ?? Stream.value(duelCards),
      ),
      tournamentPredictionLeaderboardProvider.overrideWith(
        (ref, id) => entries?.call() ?? Future.value(duelEntries()),
      ),
      tournamentPredictionLeaderboardProfilesProvider.overrideWith(
        (ref, id) => profiles?.call() ?? Future.value(const {}),
      ),
      myTournamentPredictionEntryProvider.overrideWith((ref, id) async => null),
      tournamentDetailProvider.overrideWith(
        (ref, id) => tournament ?? Stream.value(duelTournament()),
      ),
      appUserPublicProfileProvider.overrideWith((ref, uid) async => null),
    ],
  );
  addTearDown(container.dispose);
  container.listen(predictionDuelSourceProvider('t1'), (_, _) {});
  return container;
}

Future<AsyncValue<PredictionDuelSource>> _settled(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(predictionDuelSourceProvider('t1'));
}

void main() {
  test('carrega até as partidas chegarem', () async {
    final value = await _settled(
      _container(cards: StreamController<Never>().stream),
    );

    expect(value.isLoading, isTrue);
    expect(value.hasValue, isFalse);
  });

  test('não espera ranking, perfis nem torneio', () async {
    final value = await _settled(
      _container(
        entries: () => Completer<Never>().future,
        profiles: () => Completer<Never>().future,
        tournament: StreamController<Never>().stream,
      ),
    );

    expect(value.requireValue.cards, hasLength(20));
    expect(value.requireValue.board, isNull);
    expect(value.requireValue.tournament, isNull);
  });

  test('falha em ranking, perfis e torneio não derruba', () async {
    final value = await _settled(
      _container(
        entries: () => Future.error('falhou'),
        profiles: () => Future.error('falhou'),
        tournament: Stream.error('falhou'),
      ),
    );

    final view = duelView(value.requireValue, biaPicks);
    expect(view.results.rankLabel, 'Ver ranking');
    expect(view.header.title, 'Faltam 2 palpites');
  });

  test('erro das partidas é erro, mas só antes do primeiro valor', () async {
    final failed = await _settled(_container(cards: Stream.error('falhou')));
    expect(failed.hasError, isTrue);
    expect(failed.isLoading, isFalse);

    final stream = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(stream.close);
    final container = _container(cards: stream.stream);
    stream.add(duelCards);
    await _settled(container);
    stream.addError('caiu a rede');

    expect((await _settled(container)).requireValue.cards, hasLength(20));
  });

  test('pronto: junta tudo, com a posição', () async {
    final source = (await _settled(_container())).requireValue;

    expect(source.viewerId, kDuelViewer);
    expect(duelView(source, biaPicks).results.rankLabel, '9 pontos, 7º de 38');
  });

  test('reler o ranking não volta a carregar nem perde a posição', () async {
    var reads = 0;
    final container = _container(
      entries: () => reads++ == 0
          ? Future.value(duelEntries())
          : Completer<Never>().future,
    );
    await _settled(container);

    container.invalidate(tournamentPredictionLeaderboardProvider('t1'));
    final value = await _settled(container);

    expect(reads, 2);
    expect(value.isLoading, isFalse);
    expect(value.requireValue.board?.viewer?.rank, 7);
  });

  test('sem login: vê os jogos, sem posição', () async {
    final source = (await _settled(_container(signedIn: false))).requireValue;

    expect(source.viewerId, isEmpty);
    final view = duelView(source);
    expect(view.games, hasLength(4));
    expect(view.results.rankLabel, 'Ver ranking');
  });
}
