import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/profiles/users_repository.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../data/tournament_inscriptions_repository.dart';
import '../../data/tournament_spot_pass_repository.dart';
import '../league_ranking_providers.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_providers.dart';
import '../tournament_poster_logic.dart';
import '../tournament_poster_models.dart';
import 'league_season_input.dart';
import 'league_season_view.dart';
import 'league_season_view_logic.dart';
import 'league_stage_offer_logic.dart';

/// Fonte do "agora", injetável para teste.
final leagueSeasonClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

// ── A tela ──────────────────────────────────────────────────────────────────

/// O detalhe de uma liga. `null` = liga não encontrada.
///
/// Fica carregando até a liga, os torneios E o ranking de equipes chegarem:
/// sem eles, "etapa prevista" e "ninguém pontuou" seriam mentira. Espera
/// também os nomes das equipes e as equipes de quem olha responderem (ou
/// falharem), para a tela não abrir como "Dupla" e de visitante e trocar em
/// seguida. O resto (ranking por atleta, nomes de atleta, perfil) entra
/// quando chega, e falhar não derruba a tela.
///
/// "Carregando" só existe na primeira carga: voltar ao esqueleto perderia a
/// página, a folha aberta e a rolagem.
final leagueSeasonViewProvider = Provider.autoDispose
    .family<AsyncValue<LeagueSeasonView?>, String>(
      (ref, leagueId) => ref.watch(_heldSeasonViewProvider(leagueId)),
    );

final _heldSeasonViewProvider = NotifierProvider.autoDispose
    .family<_HeldSeasonView, AsyncValue<LeagueSeasonView?>, String>(
      _HeldSeasonView.new,
    );

/// O notifier sobrevive às recomputações: é ele que lembra a última tela.
class _HeldSeasonView
    extends AutoDisposeFamilyNotifier<AsyncValue<LeagueSeasonView?>, String> {
  LeagueSeasonView? _lastReady;

  @override
  AsyncValue<LeagueSeasonView?> build(String arg) {
    final current = _currentView(ref, arg);
    final held = _lastReady;
    if (!current.hasValue && current.isLoading && held != null) {
      return AsyncData(held);
    }
    _lastReady = current.valueOrNull;
    return current;
  }
}

AsyncValue<LeagueSeasonView?> _currentView(Ref ref, String leagueId) {
  final leagueAsync = ref.watch(leagueDetailProvider(leagueId));
  final tournamentsAsync = ref.watch(discoveryTournamentsProvider);
  final teamsAsync = ref.watch(leagueTeamRankingsProvider(leagueId));

  if (!leagueAsync.hasValue) return _pendingFrom(leagueAsync);
  final league = leagueAsync.value;
  if (league == null) return const AsyncData(null);
  if (!tournamentsAsync.hasValue) return _pendingFrom(tournamentsAsync);
  if (!teamsAsync.hasValue) return _pendingFrom(teamsAsync);
  final teamNamesAsync = ref.watch(leagueSeasonTeamNamesProvider(leagueId));
  final viewerTeamsAsync = ref.watch(leagueViewerTeamIdsProvider);
  if (_unanswered(teamNamesAsync) || _unanswered(viewerTeamsAsync)) {
    return const AsyncLoading();
  }

  return AsyncData(
    buildLeagueSeasonView(
      LeagueSeasonInput(
        league: league,
        now: ref.watch(leagueSeasonClockProvider)(),
        tournamentsById: {
          for (final tournament in tournamentsAsync.requireValue)
            tournament.id: tournament,
        },
        teamEntries: teamsAsync.requireValue,
        athleteEntries:
            ref.watch(leagueAthleteRankingsProvider(leagueId)).valueOrNull ??
            const [],
        teamNames: teamNamesAsync.valueOrNull ?? const {},
        athleteNames:
            ref.watch(leagueSeasonAthleteNamesProvider(leagueId)).valueOrNull ??
            const {},
        viewerTeamIds: viewerTeamsAsync.valueOrNull ?? const {},
        viewerUid: ref.watch(authProvider).valueOrNull?.uid ?? '',
        viewerGender: ref.watch(athleteProfileProvider).valueOrNull?.gender,
      ),
    ),
  );
}

/// Ainda sem resposta nenhuma: nem valor, nem erro.
bool _unanswered(AsyncValue<Object?> source) =>
    !source.hasValue && !source.hasError;

/// Carregando ou erro da fonte que ainda não tem valor.
AsyncValue<LeagueSeasonView?> _pendingFrom(AsyncValue<Object?> source) =>
    source.hasError && !source.isLoading
    ? AsyncError(source.error!, source.stackTrace ?? StackTrace.empty)
    : const AsyncLoading();

// ── Nomes ───────────────────────────────────────────────────────────────────

/// Nome das equipes de todas as categorias da liga, numa leitura em lote.
final leagueSeasonTeamNamesProvider = FutureProvider.autoDispose
    .family<Map<String, String>, String>((ref, leagueId) async {
      final enrichment = ref.watch(tournamentMatchEnrichmentServiceProvider);
      final entries = await ref.watch(
        leagueTeamRankingsProvider(leagueId).future,
      );
      return enrichment.resolveTeamDisplayNames({
        for (final entry in entries) entry.teamId,
      });
    });

/// Nome dos atletas de todas as categorias da liga, numa leitura em lote e sem
/// ficar ouvindo perfil por perfil. Quem não tem perfil público fica de fora e
/// a linha segue como "Atleta".
final leagueSeasonAthleteNamesProvider = FutureProvider.autoDispose
    .family<Map<String, String>, String>((ref, leagueId) async {
      final users = ref.watch(usersRepositoryProvider);
      final entries = await ref.watch(
        leagueAthleteRankingsProvider(leagueId).future,
      );
      final profiles = await users.getUsersByIds({
        for (final entry in entries) entry.athleteId,
      });
      return {
        for (final MapEntry(key: uid, value: profile) in profiles.entries)
          uid: resolveAppUserDisplayName(profile, fallback: 'Atleta'),
      };
    });

// ── A inscrição da etapa ────────────────────────────────────────────────────

typedef LeagueStageOfferKey = ({
  String tournamentId,
  String categoryId,
  String stageLabel,
});

/// O bloco de inscrição de uma etapa aberta. Torneio que não abre (removido ou
/// com erro) vira só o botão "Ver a etapa".
///
/// Carrega até as inscrições de quem olha responderem: antes disso o botão
/// sairia "Ver a etapa" e trocaria para "Inscrever-se" na mão do atleta.
final leagueStageOfferProvider = Provider.autoDispose
    .family<AsyncValue<LeagueStageOfferView>, LeagueStageOfferKey>((ref, key) {
      final tournamentAsync = ref.watch(
        tournamentDetailProvider(key.tournamentId),
      );
      final tournament = tournamentAsync.valueOrNull;
      if (tournament != null) {
        final id = key.tournamentId;
        final registrations = ref.watch(
          tournamentUserRegistrationsByCategoryProvider(id),
        );
        final waitlist = ref.watch(
          tournamentUserWaitlistByCategoryProvider(id),
        );
        if (_unanswered(registrations) || _unanswered(waitlist)) {
          return const AsyncLoading();
        }
        return AsyncData(
          buildLeagueStageOffer(
            poster: buildTournamentPosterView(
              _watchPosterInput(ref, tournament, key),
            ),
            categoryId: key.categoryId,
            stageLabel: key.stageLabel,
          ),
        );
      }
      if (!tournamentAsync.hasValue && !tournamentAsync.hasError) {
        return const AsyncLoading();
      }
      return const AsyncData(LeagueStageOfferView(action: openStageAction));
    });

/// As mesmas leituras de `TournamentDetailPage`, sem partidas nem avaliação.
TournamentPosterInput _watchPosterInput(
  Ref ref,
  TournamentDetail tournament,
  LeagueStageOfferKey key,
) {
  final id = key.tournamentId;
  final auth = ref.watch(authProvider);
  final registrations = ref.watch(
    tournamentUserRegistrationsByCategoryProvider(id),
  );
  final waitlist = ref.watch(tournamentUserWaitlistByCategoryProvider(id));
  final counts = ref.watch(tournamentCategoryEnrollmentCountsProvider(id));
  final profile = ref.watch(athleteProfileProvider);
  return TournamentPosterInput(
    tournament: tournament,
    now: ref.watch(leagueSeasonClockProvider)(),
    enrollmentByCategoryId: counts.valueOrNull ?? const {},
    enrollmentCountsResolved: counts.hasValue,
    registrationsByCategoryId: registrations.valueOrNull ?? const {},
    waitlistByCategoryId: waitlist.valueOrNull ?? const {},
    registrationResolved:
        auth.hasValue && registrations.hasValue && waitlist.hasValue,
    spotPassCategoryIds:
        ref.watch(tournamentSpotPassCategoryIdsProvider(id)).valueOrNull ??
        const {},
    teamIdsByCategoryId:
        ref.watch(tournamentUserTeamIdsByCategoryProvider(id)).valueOrNull ??
        const {},
    profile: profile.valueOrNull,
    profileResolved: profile.hasValue,
    selectedCategoryId: key.categoryId,
  );
}
