import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'domain_fixtures.dart';

final _entries = [
  entryOf('theo', score: 2, picks: picksOf({'m': 'A'})),
  entryOf(kViewer, score: 1, picks: picksOf({'m': 'B'})),
];

ProviderContainer _container({
  Future<List<TournamentPredictionEntry>> Function()? entries,
  Stream<List<TournamentMatchCardViewModel>>? cards,
  Future<Map<String, AppUserProfile>> Function()? profiles,
  Stream<TournamentDetail?>? tournament,
  Future<TournamentPredictionEntry?> Function()? mine,
  bool signedIn = true,
}) {
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(
        MockFirebaseAuth(
          signedIn: signedIn,
          mockUser: MockUser(uid: kViewer),
        ),
      ),
      tournamentPredictionLeaderboardProvider.overrideWith(
        (ref, id) => entries?.call() ?? Future.value(_entries),
      ),
      tournamentPredictionLeaderboardProfilesProvider.overrideWith(
        (ref, id) => profiles?.call() ?? Future.value(sampleProfiles),
      ),
      myTournamentPredictionEntryProvider.overrideWith(
        (ref, id) => mine?.call() ?? Future.value(null),
      ),
      tournamentMatchCardsProvider.overrideWith(
        (ref, id) => cards ?? Stream.value([decided('m')]),
      ),
      tournamentDetailProvider.overrideWith(
        (ref, id) => tournament ?? Stream.value(sampleTournament()),
      ),
      appUserPublicProfileProvider.overrideWith(
        (ref, uid) async => profileOf(uid, 'Bia Monteiro'),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(predictionRankingViewProvider('t1'), (_, _) {});
  return container;
}

Future<AsyncValue<PredictionRankingView>> _settled(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(predictionRankingViewProvider('t1'));
}

PredictionPersonSheet? _sheet(ProviderContainer container, String userId) =>
    container.read(
      predictionPersonSheetProvider((tournamentId: 't1', userId: userId)),
    );

void main() {
  test('carrega até o ranking e as partidas chegarem', () async {
    final noEntries = _container(entries: () => Completer<Never>().future);
    final noCards = _container(cards: StreamController<Never>().stream);

    for (final container in [noEntries, noCards]) {
      final view = await _settled(container);
      expect(view.isLoading, isTrue);
      expect(view.hasValue, isFalse);
      expect(_sheet(container, 'theo'), isNull);
    }
  });

  test('erro do ranking é erro', () async {
    final view = await _settled(
      _container(entries: () => Future.error('falhou')),
    );

    expect(view.hasError, isTrue);
    expect(view.isLoading, isFalse);
    expect(view.hasValue, isFalse);
  });

  test(
    'pronto: junta ranking, partidas, perfis, torneio e quem olha',
    () async {
      final view = (await _settled(_container())).requireValue;

      expect(view.tournamentName, 'Copa Areia Dourada');
      expect(view.phase, PredictionRankingPhase.standings);
      expect(view.podium.first.person.name, 'Théo Barros');
      expect(view.viewer.title, 'Você, 2º de 2');
    },
  );

  test('perfis, torneio e palpite avulso que falham não derrubam', () async {
    final view = (await _settled(
      _container(
        profiles: () => Future.error('falhou'),
        tournament: Stream.error('falhou'),
        mine: () => Future.error('falhou'),
      ),
    )).requireValue;

    expect(view.tournamentName, isEmpty);
    expect(view.podium.first.person.name, 'Atleta');
  });

  test('partidas que falham deixam o ranking, sem folha de pessoa', () async {
    final container = _container(cards: Stream.error('falhou'));

    final view = (await _settled(container)).requireValue;

    expect(view.phase, PredictionRankingPhase.standings);
    expect(_sheet(container, 'theo'), isNull);
  });

  test('reler o ranking não volta a carregar', () async {
    var reads = 0;
    final second = Completer<List<TournamentPredictionEntry>>();
    final container = _container(
      entries: () => reads++ == 0 ? Future.value(_entries) : second.future,
    );
    await _settled(container);

    container.invalidate(tournamentPredictionLeaderboardProvider('t1'));
    final waiting = await _settled(container);
    expect(reads, 2);
    expect(waiting.requireValue.totalPlayers, 2);

    second.complete([..._entries, entryOf('rafa', score: 9)]);
    expect((await _settled(container)).requireValue.totalPlayers, 3);
  });

  test('quem olha de fora aparece com o próprio rosto', () async {
    final view = (await _settled(
      _container(entries: () async => [_entries.first]),
    )).requireValue;

    expect(view.viewer.standing, PredictionViewerStanding.outside);
    expect(view.viewer.person?.initials, 'BM');
  });

  test('deslogado está fora e sem rosto', () async {
    final view = (await _settled(_container(signedIn: false))).requireValue;

    expect(view.viewer.standing, PredictionViewerStanding.outside);
    expect(view.viewer.person, isNull);
  });

  test('a folha sai dos mesmos dados; fora do ranking é nula', () async {
    final container = _container();
    await _settled(container);

    expect(_sheet(container, 'theo')?.stats.first.value, '1');
    expect(_sheet(container, 'theo')?.tabs.first.count, 1);
    expect(_sheet(container, kViewer)?.isViewer, isTrue);
    expect(_sheet(container, 'ninguem'), isNull);
  });
}
