import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_match_enrichment_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_spot_pass_repository.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';

import '../poster/tournament_poster_test_support.dart';
import 'league_season_logic_fixtures.dart';

/// Perfis em lote; o de `fi-01-b` não existe.
class _FakeUsers extends Fake implements UsersRepository {
  @override
  Future<Map<String, AppUserProfile>> getUsersByIds(
    Iterable<String> uids,
  ) async => {
    for (final uid in uids)
      if (uid != 'fi-01-b')
        uid: AppUserProfile(uid: uid, fullName: fiAthleteNames[uid]),
  };
}

class _FakeEnrichment implements TournamentMatchEnrichmentService {
  _FakeEnrichment({this.fails = false});

  final bool fails;

  @override
  Future<Map<String, String>> resolveTeamDisplayNames(
    Set<String> teamIds, {
    Map<String, String> descriptionsByTeamId = const {},
  }) async {
    if (fails) throw StateError('sem rede');
    return {
      for (final id in teamIds)
        if (fiTeamNames[id] case final name?) id: name,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AthleteProfile _athlete(String id, String name) => AthleteProfile(
  id: id,
  name: name,
  sport: '',
  level: '',
  city: '',
  gender: 'Feminino',
);

ProviderContainer _container({
  Stream<DiscoveryLeague?>? league,
  Stream<List<DiscoveryTournament>>? tournaments,
  Stream<List<LeagueTeamRankingEntry>>? teams,
  Stream<List<LeagueAthleteRankingEntry>>? athletes,
  Future<Set<String>> Function()? viewerTeams,
  _FakeEnrichment? enrichment,
}) {
  final container = ProviderContainer(
    overrides: [
      leagueSeasonClockProvider.overrideWithValue(() => seasonNow),
      authProvider.overrideWith(
        (ref) => Stream.value(MockUser(uid: 'fi-09-a')),
      ),
      leagueDetailProvider.overrideWith(
        (ref, id) => league ?? Stream.value(leagueOf()),
      ),
      discoveryTournamentsProvider.overrideWith(
        (ref) =>
            tournaments ?? Stream.value(seasonTournaments().values.toList()),
      ),
      leagueTeamRankingsProvider.overrideWith(
        (ref, id) => teams ?? Stream.value(fiEntries()),
      ),
      leagueAthleteRankingsProvider.overrideWith(
        (ref, id) => athletes ?? Stream.value(fiAthleteEntries()),
      ),
      leagueViewerTeamIdsProvider.overrideWith(
        (ref) => viewerTeams?.call() ?? Future.value({biaTeamId}),
      ),
      athleteProfileProvider.overrideWith(
        (ref) => Stream.value(_athlete('fi-09-a', 'Bia Rezende')),
      ),
      usersRepositoryProvider.overrideWithValue(_FakeUsers()),
      tournamentMatchEnrichmentServiceProvider.overrideWithValue(
        enrichment ?? _FakeEnrichment(),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(leagueSeasonViewProvider('l'), (_, _) {});
  return container;
}

Future<AsyncValue<LeagueSeasonView?>> _settled(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(leagueSeasonViewProvider('l'));
}

const _offerKey = (
  tournamentId: 't1',
  categoryId: 'fem',
  stageLabel: 'Etapa 6',
);

ProviderContainer _offerContainer({
  Stream<TournamentDetail?>? tournament,
  Stream<Map<String, UserCategoryRegistration>>? registrations,
}) {
  final container = ProviderContainer(
    overrides: [
      leagueSeasonClockProvider.overrideWithValue(() => posterNow),
      authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'u-me'))),
      tournamentDetailProvider.overrideWith(
        (ref, id) => tournament ?? Stream.value(posterTournament()),
      ),
      tournamentUserRegistrationsByCategoryProvider.overrideWith(
        (ref, id) => registrations ?? Stream.value(const {}),
      ),
      tournamentUserWaitlistByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
      tournamentCategoryEnrollmentCountsProvider.overrideWith(
        (ref, id) => Stream.value(const {'fem': 13}),
      ),
      tournamentSpotPassCategoryIdsProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
      tournamentUserTeamIdsByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
      athleteProfileProvider.overrideWith(
        (ref) => Stream.value(posterProfile(level: 'iniciante')),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(leagueStageOfferProvider(_offerKey), (_, _) {});
  return container;
}

Future<AsyncValue<LeagueStageOfferView>> _offerOf(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(leagueStageOfferProvider(_offerKey));
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('leagueSeasonViewProvider', () {
    test('pronto: junta liga, torneios, ranking, nomes e quem olha', () async {
      final view = (await _settled(_container())).requireValue!;

      expect(view.viewerCategoryId, fiCategoryId);
      expect(view.strip.title, 'Você, ${pts('560')}');
      final board = view.categories.first;
      expect(board.teams.rows.first.nameLines, ['Marina Prado', 'Jú Sampaio']);
      // Um atleta sem perfil público não apaga o nome dos outros.
      final names = {
        for (final row in board.athletes.rows) row.id: row.nameLines.single,
      };
      expect(names['fi-01-a'], 'Marina Prado');
      expect(names['fi-01-b'], 'Atleta');
    });

    test('carrega enquanto liga, torneios ou ranking não chegaram', () async {
      final waiting = [
        _container(league: StreamController<DiscoveryLeague?>().stream),
        _container(
          tournaments: StreamController<List<DiscoveryTournament>>().stream,
        ),
        _container(
          teams: StreamController<List<LeagueTeamRankingEntry>>().stream,
        ),
      ];
      for (final container in waiting) {
        final view = await _settled(container);
        expect(view.isLoading, isTrue);
        expect(view.hasValue, isFalse);
      }
    });

    test('espera os nomes e as equipes de quem olha responderem', () async {
      final pending = Completer<Set<String>>();
      final container = _container(viewerTeams: () => pending.future);

      final before = await _settled(container);
      expect(before.isLoading, isTrue);
      expect(before.hasValue, isFalse);

      pending.complete({biaTeamId});
      final after = (await _settled(container)).requireValue!;
      expect(after.strip.title, startsWith('Você'));
    });

    test('liga não encontrada é nula', () async {
      final view = await _settled(_container(league: Stream.value(null)));
      expect(view.hasValue, isTrue);
      expect(view.value, isNull);
    });

    test('erro no que é essencial é erro', () async {
      final view = await _settled(_container(teams: Stream.error('falhou')));
      expect(view.hasError, isTrue);
      expect(view.hasValue, isFalse);
    });

    test('falha no resto não derruba a tela', () async {
      final view = (await _settled(
        _container(
          athletes: Stream.error('falhou'),
          viewerTeams: () => Future.error('falhou'),
          enrichment: _FakeEnrichment(fails: true),
        ),
      )).requireValue!;

      expect(view.viewerCategoryId, fiCategoryId);
      expect(view.categories.first.teams.rows.first.nameLines, ['Dupla']);
      expect(view.categories.first.athletes.rows, isEmpty);
    });

    test('depois de pronta, não volta ao esqueleto', () async {
      var reads = 0;
      final container = ProviderContainer(
        overrides: [
          leagueSeasonClockProvider.overrideWithValue(() => seasonNow),
          authProvider.overrideWith((ref) => Stream.value(null)),
          leagueDetailProvider.overrideWith(
            (ref, id) => Stream.value(leagueOf()),
          ),
          discoveryTournamentsProvider.overrideWith((ref) {
            ref.watch(_gateProvider);
            reads++;
            return reads == 1
                ? Stream.value(seasonTournaments().values.toList())
                : StreamController<List<DiscoveryTournament>>().stream;
          }),
          leagueTeamRankingsProvider.overrideWith(
            (ref, id) => Stream.value(fiEntries()),
          ),
          leagueAthleteRankingsProvider.overrideWith(
            (ref, id) => Stream.value(const []),
          ),
          leagueViewerTeamIdsProvider.overrideWith(
            (ref) => Future.value(const {}),
          ),
          athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
          tournamentMatchEnrichmentServiceProvider.overrideWithValue(
            _FakeEnrichment(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final seen = <AsyncValue<LeagueSeasonView?>>[];
      container.listen(
        leagueSeasonViewProvider('l'),
        (_, next) => seen.add(next),
      );
      expect((await _settled(container)).hasValue, isTrue);
      seen.clear();

      container.read(_gateProvider.notifier).state++;
      final after = await _settled(container);

      expect(reads, 2);
      expect(after.requireValue!.pages, hasLength(7));
      expect(seen.where((v) => !v.hasValue), isEmpty);
    });

    test('o relógio de verdade é o do aparelho', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final now = container.read(leagueSeasonClockProvider)();
      expect(DateTime.now().difference(now).inMinutes, 0);
    });
  });

  group('leagueStageOfferProvider', () {
    test('monta a oferta com a contagem viva', () async {
      final offer = (await _offerOf(_offerContainer())).requireValue;
      expect(offer.category!.spotsCounter, '13/16 duplas');
      expect(offer.action.kind, LeagueStageActionKind.register);
      expect(offer.action.label, 'Inscrever-se na Etapa 6');
    });

    test('carrega enquanto o torneio não chega', () async {
      final offer = await _offerOf(
        _offerContainer(
          tournament: StreamController<TournamentDetail?>().stream,
        ),
      );
      expect(offer.isLoading, isTrue);
      expect(offer.hasValue, isFalse);
    });

    test('carrega enquanto a inscrição do atleta não responde', () async {
      final offer = await _offerOf(
        _offerContainer(
          registrations:
              StreamController<Map<String, UserCategoryRegistration>>().stream,
        ),
      );
      expect(offer.isLoading, isTrue);
      expect(offer.hasValue, isFalse);
    });

    test('inscrição do atleta com erro não oferece inscrição', () async {
      final offer = (await _offerOf(
        _offerContainer(
          registrations: Stream<Map<String, UserCategoryRegistration>>.error(
            'falhou',
          ),
        ),
      )).requireValue;
      expect(offer.action.kind, LeagueStageActionKind.openTournament);
      expect(offer.category, isNotNull);
    });

    test('torneio nulo ou com erro abre a etapa', () async {
      for (final stream in [
        Stream<TournamentDetail?>.value(null),
        Stream<TournamentDetail?>.error('falhou'),
      ]) {
        final offer = (await _offerOf(
          _offerContainer(tournament: stream),
        )).requireValue;
        expect(offer.category, isNull);
        expect(offer.action.kind, LeagueStageActionKind.openTournament);
      }
    });
  });
}

final _gateProvider = StateProvider<int>((ref) => 0);
