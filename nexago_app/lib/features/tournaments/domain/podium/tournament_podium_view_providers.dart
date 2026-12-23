import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../tournament_voting/application/tournament_voting_providers.dart';
import '../../data/tournament_inscriptions_repository.dart';
import '../tournament_discovery_providers.dart';
import '../tournament_match.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_match_status.dart';
import 'podium_award.dart';
import 'tournament_podium_view.dart';
import 'tournament_podium_view_logic.dart';

const _idSeparator = '|';

/// A tela de pódio de um torneio. `null` = torneio não encontrado.
///
/// Fica carregando até o torneio E as partidas chegarem: antes das partidas,
/// "sem pódio" seria mentira em categoria já decidida. O resto (equipe do
/// atleta, contagem de inscritos, destaque votado) entra quando chega, e
/// falhar não derruba a tela.
///
/// "Carregando" só existe na primeira carga. Depois, enquanto falta algo (a
/// final King of the Court encerrou e os nomes de quem subiu ainda não
/// chegaram), vale a última tela montada: voltar ao esqueleto perderia a
/// categoria, o degrau e a rolagem.
final tournamentPodiumViewProvider = Provider.autoDispose
    .family<AsyncValue<PodiumScreenView?>, String>(
      (ref, tournamentId) => ref.watch(_heldPodiumViewProvider(tournamentId)),
    );

final _heldPodiumViewProvider = NotifierProvider.autoDispose
    .family<_HeldPodiumView, AsyncValue<PodiumScreenView?>, String>(
      _HeldPodiumView.new,
    );

/// O notifier sobrevive às recomputações: é ele que lembra a última tela.
class _HeldPodiumView
    extends AutoDisposeFamilyNotifier<AsyncValue<PodiumScreenView?>, String> {
  PodiumScreenView? _lastReady;

  @override
  AsyncValue<PodiumScreenView?> build(String arg) {
    final current = _currentView(ref, arg);
    final held = _lastReady;
    if (!current.hasValue && current.isLoading && held != null) {
      return AsyncData(held);
    }
    _lastReady = current.valueOrNull;
    return current;
  }
}

AsyncValue<PodiumScreenView?> _currentView(Ref ref, String tournamentId) {
  final tournamentAsync = ref.watch(tournamentDetailProvider(tournamentId));
  final cardsAsync = ref.watch(tournamentMatchCardsProvider(tournamentId));

  if (!tournamentAsync.hasValue) return _pendingFrom(tournamentAsync);
  final tournament = tournamentAsync.value;
  if (tournament == null) return const AsyncData(null);
  if (!cardsAsync.hasValue) return _pendingFrom(cardsAsync);

  final cards = cardsAsync.requireValue;
  final viewerTeamIds =
      ref
          .watch(tournamentUserTeamIdsByCategoryProvider(tournamentId))
          .valueOrNull ??
      const <String, String>{};

  final climbers = podiumKingOfCourtTeamIds(cards: cards);
  final viewerOnly = podiumKingOfCourtTeamIds(
    cards: cards,
    viewerTeamIds: viewerTeamIds.values,
  ).difference(climbers);
  final climbersAsync = ref.watch(_podiumTeamsProvider(_keyOf(climbers)));
  // A equipe do atleta chega depois e não segura a tela já montada.
  final viewerAsync = ref.watch(_podiumTeamsProvider(_keyOf(viewerOnly)));
  if (climbersAsync.isLoading && !climbersAsync.hasValue) {
    return const AsyncLoading();
  }

  return AsyncData(
    buildPodiumScreenView(
      tournament: tournament,
      cards: cards,
      viewerTeamIdsByCategoryId: viewerTeamIds,
      enrollmentCountByCategoryId:
          ref
              .watch(tournamentCategoryEnrollmentCountsProvider(tournamentId))
              .valueOrNull ??
          const {},
      awardByCategoryId: podiumAwardsFrom(
        config: ref.watch(votingConfigProvider(tournamentId)).valueOrNull,
        standings:
            ref
                .watch(votingStandingsByCategoryProvider(tournamentId))
                .valueOrNull ??
            const {},
      ),
      viewerUid: ref.watch(authProvider).valueOrNull?.uid ?? '',
      extraTeamsById: {
        ...?climbersAsync.valueOrNull,
        ...?viewerAsync.valueOrNull,
      },
    ),
  );
}

/// Carregando ou erro da fonte que ainda não tem valor.
AsyncValue<PodiumScreenView?> _pendingFrom(AsyncValue<Object?> source) =>
    source.hasError && !source.isLoading
    ? AsyncError(source.error!, source.stackTrace ?? StackTrace.empty)
    : const AsyncLoading();

/// Ids ordenados num texto só: chave por lista criaria um provider novo a cada
/// leitura.
String _keyOf(Set<String> ids) => (ids.toList()..sort()).join(_idSeparator);

/// Nome e elenco de equipes pelo id ([_keyOf]); chave vazia não lê nada.
///
/// Só o King of the Court precisa: a rodada grava o elenco sem os dois lados,
/// e os cards chegam sem nome nenhum.
final _podiumTeamsProvider = Provider.autoDispose
    .family<AsyncValue<Map<String, TournamentMatchCardTeamViewModel>>, String>(
      (ref, key) => key.isEmpty
          ? const AsyncData({})
          : ref.watch(_podiumTeamsReadProvider(key)),
    );

final _podiumTeamsReadProvider = FutureProvider.autoDispose
    .family<Map<String, TournamentMatchCardTeamViewModel>, String>((
      ref,
      key,
    ) async {
      final cards = await ref
          .watch(tournamentMatchEnrichmentServiceProvider)
          .enrichMatches([
            for (final id in key.split(_idSeparator)) _carrierMatchFor(id),
          ]);
      return {for (final card in cards) card.match.teamAId: card.teamA};
    });

/// Partida só para levar o id ao enriquecimento, como
/// `TournamentMatchEnrichmentService.teamDisplayName`.
TournamentMatch _carrierMatchFor(String teamId) => TournamentMatch(
  id: '',
  tournamentId: '',
  categoryId: '',
  round: 0,
  matchType: '',
  poolId: '',
  teamAId: teamId,
  teamBId: '',
  status: TournamentMatchStatus.scheduled,
  resultA: '',
  resultB: '',
  isGroupMatch: false,
  matchNumber: 0,
);
