import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../data/tournament_inscriptions_repository.dart';
import '../../data/tournament_spot_pass_repository.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_providers.dart';
import '../tournament_enrolled_athletes_logic.dart';
import '../tournament_enrolled_athletes_providers.dart';
import '../tournament_poster_models.dart';
import 'enrolled_album_logic.dart';
import 'enrolled_album_view.dart';

/// Fonte do "agora" da tela, injetável para teste.
final enrolledAlbumClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// A tela "Equipes inscritas" de um torneio. `null` = torneio não encontrado.
///
/// Fica carregando até o torneio, as inscrições E a contagem de vagas
/// chegarem: antes disso "Nenhuma dupla confirmada" ou "3 vagas livres" seria
/// mentira. O resto (perfil, inscrição e fila de quem olha, vaga liberada)
/// entra quando chega, e falhar não derruba a tela.
final tournamentEnrolledAlbumViewProvider = Provider.autoDispose
    .family<AsyncValue<EnrolledAlbumView?>, String>((ref, tournamentId) {
      final tournamentAsync = ref.watch(tournamentDetailProvider(tournamentId));
      if (!tournamentAsync.hasValue) return _pendingFrom(tournamentAsync);
      final tournament = tournamentAsync.value;
      if (tournament == null) return const AsyncData(null);
      if (!tournament.enrolledTeamsVisible) {
        return AsyncData(_buildView(ref, tournament, teams: const []));
      }

      final teamsAsync = ref.watch(
        tournamentEnrolledTeamsProvider(tournamentId),
      );
      final countsAsync = ref.watch(
        tournamentCategoryEnrollmentCountsProvider(tournamentId),
      );
      if (!teamsAsync.hasValue) return _pendingFrom(teamsAsync);
      // Contagem que falhou não segura quem já está dentro: a lógica só deixa
      // de falar em vaga.
      if (!countsAsync.hasValue && !countsAsync.hasError) {
        return const AsyncLoading();
      }
      return AsyncData(
        _buildView(
          ref,
          tournament,
          teams: teamsAsync.requireValue,
          counts: countsAsync.valueOrNull,
        ),
      );
    });

/// Os mesmos providers do detalhe do torneio, menos as partidas: elas não
/// mudam quem pode se inscrever e são a leitura cara de lá.
EnrolledAlbumView _buildView(
  Ref ref,
  TournamentDetail tournament, {
  required List<TournamentEnrolledTeam> teams,
  Map<String, int>? counts,
}) {
  final id = tournament.id;
  final auth = ref.watch(authProvider);
  final registrations = ref.watch(
    tournamentUserRegistrationsByCategoryProvider(id),
  );
  final waitlist = ref.watch(tournamentUserWaitlistByCategoryProvider(id));
  final profile = ref.watch(athleteProfileProvider);
  // Uma sem a outra mente: quem está na fila pareceria com a inscrição
  // incompleta.
  final isResolved =
      auth.hasValue && registrations.hasValue && waitlist.hasValue;
  return buildEnrolledAlbumView(
    EnrolledAlbumInput(
      viewerUid: auth.valueOrNull?.uid ?? '',
      teams: teams,
      poster: TournamentPosterInput(
        tournament: tournament,
        now: ref.watch(enrolledAlbumClockProvider)(),
        enrollmentByCategoryId: counts ?? const {},
        enrollmentCountsResolved: counts != null,
        registrationsByCategoryId: isResolved
            ? registrations.requireValue
            : const {},
        waitlistByCategoryId: isResolved ? waitlist.requireValue : const {},
        registrationResolved: isResolved,
        spotPassCategoryIds:
            ref.watch(tournamentSpotPassCategoryIdsProvider(id)).valueOrNull ??
            const {},
        profile: profile.valueOrNull,
        profileResolved: profile.hasValue,
      ),
    ),
  );
}

/// Carregando ou erro da fonte que ainda não tem valor.
AsyncValue<EnrolledAlbumView?> _pendingFrom(AsyncValue<Object?> source) =>
    source.hasError && !source.isLoading
    ? AsyncError(source.error!, source.stackTrace ?? StackTrace.empty)
    : const AsyncLoading();
