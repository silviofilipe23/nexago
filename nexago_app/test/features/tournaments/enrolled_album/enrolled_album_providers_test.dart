import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_spot_pass_repository.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_providers.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_providers.dart';

import 'enrolled_album_fixtures.dart';

Stream<T> _pending<T>() => StreamController<T>().stream;

ProviderContainer _container({
  Stream<TournamentDetail?>? tournament,
  Stream<List<TournamentEnrolledTeam>> Function()? teams,
  Stream<Map<String, int>>? counts,
  Stream<TournamentUserRegistrationsByCategory>? registrations,
  DateTime Function()? clock,
  void Function()? onRead,
}) {
  final input = albumFixtureInput();
  final poster = input.poster;
  final container = ProviderContainer(
    overrides: [
      enrolledAlbumClockProvider.overrideWithValue(clock ?? () => albumNow),
      authProvider.overrideWith(
        (ref) => Stream.value(MockUser(uid: input.viewerUid)),
      ),
      athleteProfileProvider.overrideWith(
        (ref) => Stream.value(poster.profile),
      ),
      tournamentDetailProvider.overrideWith((ref, id) {
        onRead?.call();
        return tournament ?? Stream.value(poster.tournament);
      }),
      tournamentEnrolledTeamsProvider.overrideWith((ref, id) {
        onRead?.call();
        return teams?.call() ?? Stream.value(input.teams);
      }),
      tournamentCategoryEnrollmentCountsProvider.overrideWith((ref, id) {
        onRead?.call();
        return counts ?? Stream.value(poster.enrollmentByCategoryId);
      }),
      tournamentUserRegistrationsByCategoryProvider.overrideWith(
        (ref, id) =>
            registrations ?? Stream.value(poster.registrationsByCategoryId),
      ),
      tournamentUserWaitlistByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
      tournamentSpotPassCategoryIdsProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(tournamentEnrolledAlbumViewProvider('t1'), (_, _) {});
  return container;
}

Future<AsyncValue<EnrolledAlbumView?>> _settled(
  ProviderContainer container,
) async {
  await pumpEventQueue();
  return container.read(tournamentEnrolledAlbumViewProvider('t1'));
}

void main() {
  test('carrega enquanto falta torneio, inscrições ou contagem', () async {
    for (final container in [
      _container(tournament: _pending()),
      _container(teams: _pending),
      _container(counts: _pending()),
    ]) {
      final view = await _settled(container);
      expect(view.isLoading, isTrue);
      expect(view.hasValue, isFalse);
    }
  });

  test('erro no torneio ou nas inscrições é erro, e não lista vazia', () async {
    for (final container in [
      _container(tournament: Stream.error('falhou')),
      _container(teams: () => Stream.error('falhou')),
    ]) {
      final view = await _settled(container);
      expect(view.hasError, isTrue);
      expect(view.hasValue, isFalse);
    }
  });

  test('torneio não encontrado é nulo', () async {
    final view = await _settled(_container(tournament: Stream.value(null)));

    expect(view.hasValue, isTrue);
    expect(view.value, isNull);
  });

  test('pronto: junta torneio, inscrições, contagem e quem olha', () async {
    final view = (await _settled(_container())).requireValue!;
    final fem = view.categoryById('fem-ini')!;

    expect(view.initialCategoryId, 'fem-ini');
    expect(fem.tiles.first.isMine, isTrue);
    expect(fem.spotsLine, '3 vagas livres');
    expect(view.categoryById('masc-int')!.railStatus, 'Só masculina');
    expect(
      view.categoryById('quarteto')!.action!.kind,
      EnrolledAlbumActionKind.register,
    );
  });

  test('falha na contagem mostra quem está dentro, sem afirmar vaga', () async {
    final view = await _settled(_container(counts: Stream.error('falhou')));
    final fem = view.requireValue!.categoryById('fem-ini')!;

    expect(fem.tiles, hasLength(9));
    expect(fem.spotsLine, isNull);
  });

  test('a tela não espera a inscrição do atleta, e não oferece nada', () async {
    final view = await _settled(_container(registrations: _pending()));

    expect(view.requireValue!.categoryById('quarteto')!.action, isNull);
  });

  test('invalidar refaz com o relógio novo, sem reler o Firestore', () async {
    final opensAt = albumNow.add(const Duration(hours: 1));
    var now = albumNow;
    var reads = 0;
    final container = _container(
      tournament: Stream.value(albumTournament(opensAt: opensAt)),
      clock: () => now,
      onRead: () => reads++,
    );
    Future<EnrolledAlbumView> refreshedAt(DateTime at) async {
      now = at;
      container.invalidate(tournamentEnrolledAlbumViewProvider('t1'));
      return (await _settled(container)).requireValue!;
    }

    final before = (await _settled(container)).requireValue!;
    expect(before.categoryById('quarteto')!.action, isNull);
    expect(before.refreshAt, opensAt);
    expect(reads, 3);

    final open = await refreshedAt(before.refreshAt!);
    expect(
      open.categoryById('quarteto')!.action!.kind,
      EnrolledAlbumActionKind.register,
    );
    expect(open.refreshAt, albumClosesAt);

    final closed = await refreshedAt(
      open.refreshAt!.add(const Duration(milliseconds: 1)),
    );
    expect(closed.categoryById('quarteto')!.action, isNull);
    expect(closed.refreshAt, isNull);
    expect(reads, 3);
  });

  test('lista escondida: não lê as inscrições', () async {
    var reads = 0;
    final view = await _settled(
      _container(
        tournament: Stream.value(albumTournament(enrolledTeamsVisible: false)),
        teams: () {
          reads++;
          return Stream.value(const []);
        },
      ),
    );

    expect(view.requireValue!.isRosterHidden, isTrue);
    expect(reads, 0);
  });
}
