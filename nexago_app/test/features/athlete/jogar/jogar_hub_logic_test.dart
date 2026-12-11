import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_badges_provider.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_logic.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

void main() {
  group('buildJogarHubLayout', () {
    test('com Bora Jogar ligado, segue o protótipo: fotos, compactos e lista',
        () {
      final layout = buildJogarHubLayout(friendlyMatchEnabled: true);

      expect(layout.featured, [
        JogarDestination.courts,
        JogarDestination.tournaments,
      ]);
      expect(layout.compact, [
        JogarDestination.clubinho,
        JogarDestination.boraJogar,
      ]);
      expect(layout.more, [
        JogarDestination.classes,
        JogarDestination.peladas,
        JogarDestination.waitlist,
        JogarDestination.schedulePlans,
      ]);
    });

    test('com Bora Jogar desligado, Aulas sobe para os compactos sem repetir',
        () {
      final layout = buildJogarHubLayout(friendlyMatchEnabled: false);

      expect(layout.compact, hasLength(2));
      expect(layout.compact, isNot(contains(JogarDestination.boraJogar)));
      expect(layout.compact, contains(JogarDestination.classes));
      expect(layout.more, isNot(contains(JogarDestination.classes)));
      expect(layout.more, isNot(contains(JogarDestination.boraJogar)));
    });

    test('nenhum destino aparece duas vezes e favoritas ficam de fora', () {
      for (final enabled in [true, false]) {
        final layout = buildJogarHubLayout(friendlyMatchEnabled: enabled);
        final all = [...layout.featured, ...layout.compact, ...layout.more];
        expect(all.toSet(), hasLength(all.length));
        // As favoritas têm faixa própria no fim do hub.
        expect(all, isNot(contains(JogarDestination.favoriteArenas)));
      }
    });
  });

  group('selo de Reservar quadra', () {
    ArenaListItem arena(String id, String? city) => ArenaListItem(
          id: id,
          name: 'Arena $id',
          locationLabel: '',
          pricePerHourReais: 80,
          city: city,
        );

    test('conta só as arenas da cidade, sem ligar para acento e caixa', () {
      final arenas = [
        arena('a', 'Goiânia'),
        arena('b', 'goiania'),
        arena('c', 'Anápolis'),
        arena('d', null),
      ];
      expect(countArenasInCity(arenas, 'GOIÂNIA'), 2);
    });

    test('sem cidade no perfil não conta nada', () {
      expect(countArenasInCity([arena('a', 'Goiânia')], ''), 0);
      expect(countArenasInCity([arena('a', 'Goiânia')], '  '), 0);
    });

    test('rótulo some no zero e flexiona', () {
      expect(courtsBadgeLabel(0), isNull);
      expect(courtsBadgeLabel(1), '1 arena');
      expect(courtsBadgeLabel(12), '12 arenas');
    });
  });

  group('selo de Torneios e ligas', () {
    final now = DateTime(2026, 12, 11, 15);
    DiscoveryTournament tournament(
      String id,
      TournamentListingStatus status,
      DateTime start,
    ) =>
        DiscoveryTournament(
          id: id,
          name: 'Torneio $id',
          location: 'Arena',
          city: 'Goiânia',
          dateLabel: '',
          startDate: start,
          categories: const [TournamentGenderCat.m],
          format: TournamentFormat.dupla,
          priceLabel: r'R$ 120',
          priceValue: 120,
          spotsLeft: 10,
          spotsTotal: 32,
          status: status,
          featured: false,
          enrolledCount: 22,
          liveMatchesNow: 0,
        );

    test('conta abertos e quase lotados de hoje em diante', () {
      final list = [
        tournament(
            'hoje', TournamentListingStatus.open, DateTime(2026, 12, 11)),
        tournament(
          'quase',
          TournamentListingStatus.almostFull,
          DateTime(2027, 1, 10),
        ),
        tournament(
            'ontem', TournamentListingStatus.open, DateTime(2026, 12, 10)),
        tournament(
            'vivo', TournamentListingStatus.live, DateTime(2026, 12, 11)),
        tournament(
          'breve',
          TournamentListingStatus.scheduled,
          DateTime(2027, 2, 1),
        ),
      ];
      expect(countOpenTournaments(list, now: now), 2);
    });

    test('rótulo some no zero e flexiona', () {
      expect(tournamentsBadgeLabel(0), isNull);
      expect(tournamentsBadgeLabel(1), '1 inscrição aberta');
      expect(tournamentsBadgeLabel(2), '2 inscrições abertas');
    });
  });

  group('selo do Clubinho', () {
    ArenaClubSession session(String id, {required int confirmed}) =>
        ArenaClubSession(
          id: id,
          clubId: 'club-1',
          arenaId: 'arena-1',
          arenaName: 'Arena Teste',
          clubName: 'Clubinho',
          date: '2026-12-12',
          startTime: '19:00',
          endTime: '22:00',
          courtIds: const ['c1'],
          courtNames: const ['Quadra 1'],
          capacity: 4,
          priceReais: 15,
          cancelWindowHours: 2,
          allowOnsitePayment: false,
          confirmedCount: confirmed,
          pendingCount: 0,
          status: 'scheduled',
          source: 'recurring',
        );

    test('conta só os que têm vaga', () {
      final sessions = [
        session('a', confirmed: 1),
        session('b', confirmed: 4),
        session('c', confirmed: 3),
      ];
      expect(countClubSessionsWithSpots(sessions), 2);
    });

    test('rótulo some no zero e flexiona', () {
      expect(clubinhoBadgeLabel(0), isNull);
      expect(clubinhoBadgeLabel(1), '1 aberto');
      expect(clubinhoBadgeLabel(3), '3 abertos');
    });
  });

  group('boraJogarBadgeLabel', () {
    test('some sem pendência', () {
      expect(boraJogarBadgeLabel(0), isNull);
      expect(boraJogarBadgeLabel(-1), isNull);
    });

    test('singular e plural', () {
      expect(boraJogarBadgeLabel(1), '1 pendente');
      expect(boraJogarBadgeLabel(3), '3 pendentes');
    });
  });

  group('openCourtBookingTab', () {
    test('abre a aba Jogar já no mapa de quadras', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(jogarTabViewProvider), JogarTabView.hub);

      openCourtBookingTab(container.read);

      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
      expect(
        container.read(athleteShellTabIndexProvider),
        athleteShellJogarTabIndex,
      );
    });
  });

  test('selos do hub somem, sem quebrar, quando as leituras falham', () async {
    final container = ProviderContainer(
      overrides: [
        athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        partnerArenasStreamProvider.overrideWith(
          (ref) => Stream.error(Exception('permission-denied')),
        ),
        discoveryTournamentsProvider.overrideWith(
          (ref) => Stream.error(Exception('permission-denied')),
        ),
        openClubSessionsProvider.overrideWith(
          (ref) => Stream.error(Exception('permission-denied')),
        ),
        friendlyMatchPendingCountProvider.overrideWithValue(0),
      ],
    );
    addTearDown(container.dispose);
    container.listen(jogarHubBadgesProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);

    final badges = container.read(jogarHubBadgesProvider);
    for (final d in JogarDestination.values) {
      expect(badges.of(d), isNull, reason: d.name);
    }
  });

  test('selo do Bora Jogar conta zero quando a leitura falha', () async {
    Stream<List<FriendlyMatch>> denied() =>
        Stream<List<FriendlyMatch>>.error(Exception('permission-denied'));
    final container = ProviderContainer(
      overrides: [
        // Atleta logado: com uid vazio o contador sai 0 antes de ler nada.
        authProvider.overrideWith((ref) => Stream.value(_FakeUser('me'))),
        friendlyMatchInvitedProvider.overrideWith((ref) => denied()),
        friendlyMatchFillingProvider
            .overrideWith((ref) => Stream.value(const [])),
        friendlyMatchActiveProvider.overrideWith((ref) => denied()),
      ],
    );
    addTearDown(container.dispose);
    // Deixa os streams entregarem o erro antes de ler.
    container.listen(friendlyMatchPendingCountProvider, (_, __) {});
    container.listen(friendlyMatchInvitedProvider, (_, __) {});
    container.listen(friendlyMatchActiveProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(friendlyMatchInboxProvider).hasError, isTrue);
    expect(container.read(friendlyMatchActiveProvider).hasError, isTrue);

    expect(
      () => container.read(friendlyMatchPendingCountProvider),
      returnsNormally,
    );
    expect(container.read(friendlyMatchPendingCountProvider), 0);
  });
}

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
