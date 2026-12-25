import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nexago_app/core/ui/app_snackbar.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_logic.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/followed_matches_providers.dart';
import 'package:nexago_app/features/tournaments/domain/match_win_probability_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/category_scoreboard_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/follow_match_button.dart';

/// A visão Partidas da categoria no visual Placar, ligada aos dados.
///
/// Junta o que a tela precisa (partidas, quem o atleta segue, chance de
/// vitória) e guarda a partida que ele pôs no palco. O filtro vem de fora,
/// para sobreviver à troca de visão. O desenho é todo do
/// [CategoryScoreboardBody].
class CategoryScoreboardSection extends ConsumerStatefulWidget {
  const CategoryScoreboardSection({
    super.key,
    required this.tournamentId,
    required this.categoryName,
    required this.categoryMeta,
    required this.cards,
    required this.athleteTeamIds,
    required this.filterId,
    required this.onFilterChanged,
    required this.tabs,
    required this.onBack,
    required this.onOpenMatch,
  });

  final String tournamentId;
  final String categoryName;
  final String categoryMeta;

  /// Só as partidas desta categoria.
  final List<TournamentMatchCardViewModel> cards;
  final Set<String> athleteTeamIds;

  /// Um dos [ScoreboardFilterIds].
  final String filterId;
  final ValueChanged<String> onFilterChanged;

  /// As visões da categoria, para a doca.
  final List<ScoreboardDockTab> tabs;
  final VoidCallback onBack;

  /// Id da partida.
  final ValueChanged<String> onOpenMatch;

  @override
  ConsumerState<CategoryScoreboardSection> createState() =>
      _CategoryScoreboardSectionState();
}

class _CategoryScoreboardSectionState
    extends ConsumerState<CategoryScoreboardSection> {
  String? _pinnedMatchId;

  TournamentMatch? _matchOf(String matchId) {
    for (final card in widget.cards) {
      if (card.match.id == matchId) return card.match;
    }
    return null;
  }

  Future<void> _toggleFollow(String matchId) async {
    final match = _matchOf(matchId);
    if (match == null) return;
    final outcome = await toggleFollowMatch(context, ref, match);
    if (!mounted) return;
    final message = followOutcomeMessage(outcome, match);
    if (message == null) return;
    showAppSnackBar(
      context,
      message,
      isError: outcome == FollowMatchOutcome.failed,
    );
  }

  Map<String, double> _watchChances() {
    final candidates = scoreboardChanceCandidates(
      cards: widget.cards,
      athleteTeamIds: widget.athleteTeamIds,
      pinnedMatchId: _pinnedMatchId,
    );
    final chances = <String, double>{};
    for (final match in candidates) {
      final chance = ref
          .watch(
            matchWinProbabilityProvider((
              tournamentId: widget.tournamentId,
              teamAId: match.teamAId,
              teamBId: match.teamBId,
            )),
          )
          .valueOrNull;
      if (chance != null) chances[match.id] = chance;
    }
    return chances;
  }

  @override
  Widget build(BuildContext context) {
    final followed = ref.watch(followedMatchesProvider).valueOrNull ?? const [];
    final view = buildCategoryScoreboardView(
      cards: widget.cards,
      athleteTeamIds: widget.athleteTeamIds,
      followedMatchIds: {for (final match in followed) match.matchId},
      winProbabilityA: _watchChances(),
      now: DateTime.now(),
      filterId: widget.filterId,
      pinnedMatchId: _pinnedMatchId,
    );
    // A página só monta esta visão quando a categoria tem partidas.
    if (view == null) return const SizedBox.shrink();

    return CategoryScoreboardBody(
      view: view,
      categoryName: widget.categoryName,
      categoryMeta: widget.categoryMeta,
      tabs: widget.tabs,
      onBack: widget.onBack,
      onOpenMatch: widget.onOpenMatch,
      onToggleFollow: _toggleFollow,
      onSelectFilter: widget.onFilterChanged,
      onPinMatch: (id) => setState(() => _pinnedMatchId = id),
      onUnpinMatch: () => setState(() => _pinnedMatchId = null),
    );
  }
}

/// O que dizer ao atleta depois de alternar o "seguir". Nulo quando não há o
/// que dizer (foi levado ao login).
String? followOutcomeMessage(
  FollowMatchOutcome outcome,
  TournamentMatch match,
) {
  final game = match.matchNumber > 0 ? 'jogo ${match.matchNumber}' : 'jogo';
  return switch (outcome) {
    FollowMatchOutcome.sentToLogin => null,
    FollowMatchOutcome.failed => 'Não deu para atualizar. Tente de novo.',
    FollowMatchOutcome.unfollowed => 'O $game saiu da sua tela bloqueada.',
    FollowMatchOutcome.followed =>
      match.isInProgress
          ? 'O placar do $game está na sua tela bloqueada.'
          : 'Quando o $game começar, o placar aparece na sua tela bloqueada.',
  };
}
