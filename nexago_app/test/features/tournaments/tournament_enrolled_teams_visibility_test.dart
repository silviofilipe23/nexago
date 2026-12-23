// `enrolledTeamsVisible`: o organizador decide se o atleta vê a lista de
// equipes inscritas. Ausente = VISÍVEL — a tela já existia antes da flag e
// torneio antigo não pode perdê-la.
//
// O mapper traduz o campo e a própria tela recusa o acesso por link direto
// (esconder só a entrada deixaria a rota aberta). A faixa e a linha do detalhe
// estão em `poster/tournament_detail_page_test.dart`.

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/tournament_document_mapper.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_spot_pass_repository.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_providers.dart';

import 'enrolled_album/album_chrome_test_support.dart'
    show loadAlbumFonts, useScreen;
import 'enrolled_album/enrolled_album_fixtures.dart';
import 'enrolled_album/enrolled_album_page_test_support.dart';

/// A página lendo os providers de verdade, com as fontes trocadas pela fixture.
Future<void> _openByLink(
  WidgetTester tester, {
  required bool enrolledTeamsVisible,
}) async {
  final input = albumFixtureInput();
  final poster = input.poster;
  useScreen(tester);
  await pumpAlbumPage(
    tester,
    const AsyncLoading(),
    pushed: false,
    readsRealView: true,
    overrides: [
      enrolledAlbumClockProvider.overrideWithValue(() => albumNow),
      authProvider.overrideWith(
        (ref) => Stream.value(MockUser(uid: input.viewerUid)),
      ),
      athleteProfileProvider.overrideWith(
        (ref) => Stream.value(poster.profile),
      ),
      tournamentDetailProvider.overrideWith(
        (ref, id) => Stream.value(
          albumTournament(enrolledTeamsVisible: enrolledTeamsVisible),
        ),
      ),
      tournamentEnrolledTeamsProvider.overrideWith(
        (ref, id) => Stream.value(input.teams),
      ),
      tournamentCategoryEnrollmentCountsProvider.overrideWith(
        (ref, id) => Stream.value(poster.enrollmentByCategoryId),
      ),
      tournamentUserRegistrationsByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(poster.registrationsByCategoryId),
      ),
      tournamentUserWaitlistByCategoryProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
      tournamentSpotPassCategoryIdsProvider.overrideWith(
        (ref, id) => Stream.value(const {}),
      ),
    ],
  );
}

void main() {
  setUpAll(loadAlbumFonts);

  group('mapper', () {
    test('torneio sem o campo continua exibindo as equipes inscritas', () {
      final t = TournamentDocumentMapper.detailFromMap('t1', {
        'name': 'Copa',
        'capacity': 16,
        'enrolledCount': 4,
      });

      expect(t.enrolledTeamsVisible, isTrue);
    });

    test('organizador desligou: a lista fica escondida', () {
      final t = TournamentDocumentMapper.detailFromMap('t1', {
        'name': 'Copa',
        'capacity': 16,
        'enrolledCount': 4,
        'enrolledTeamsVisible': false,
      });

      expect(t.enrolledTeamsVisible, isFalse);
    });
  });

  group('tela por link direto', () {
    testWidgets('flag desligada recusa o acesso mesmo com equipes carregadas', (
      tester,
    ) async {
      await _openByLink(tester, enrolledTeamsVisible: false);

      expect(find.text('Carol Nunes'), findsNothing);
      expect(find.text('Feminino Iniciante'), findsNothing);
      expect(
        find.text('O organizador ainda não abriu a lista'),
        findsOneWidget,
      );
    });

    testWidgets('flag ligada mostra a equipe', (tester) async {
      await _openByLink(tester, enrolledTeamsVisible: true);

      expect(find.text('Carol Nunes'), findsOneWidget);
    });
  });
}
