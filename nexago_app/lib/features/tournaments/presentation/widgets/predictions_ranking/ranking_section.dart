import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/router/routes.dart';
import '../../../domain/predictions/ranking/prediction_ranking_providers.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../../../domain/predictions/tournament_predictions_providers.dart';
import '../../../domain/tournament_discovery_providers.dart';
import 'ranking_body.dart';
import 'ranking_person_sheet.dart';
import 'ranking_rules_sheet.dart';
import 'ranking_section_message.dart';
import 'ranking_skeleton.dart';

/// A seção Ranking da tela de Palpites: liga os dados ao corpo e decide para
/// onde cada toque leva. Compartilhar é da página, que tem o mesmo botão na
/// barra do topo.
class RankingSection extends ConsumerStatefulWidget {
  const RankingSection({
    super.key,
    required this.tournamentId,
    required this.topInset,
    required this.bottomInset,
    required this.sharing,
    required this.onShare,
    required this.onGivePicks,
    this.fadeTop = false,
  });

  final String tournamentId;
  final double topInset;
  final double bottomInset;

  /// A imagem está sendo gerada.
  final bool sharing;
  final VoidCallback onShare;

  /// Leva a "Meus palpites".
  final VoidCallback onGivePicks;

  /// Ver [RankingBody.fadeTop].
  final bool fadeTop;

  @override
  ConsumerState<RankingSection> createState() => _RankingSectionState();
}

class _RankingSectionState extends ConsumerState<RankingSection> {
  /// Último ranking pronto. Uma recarga ou um erro de passagem não pode
  /// desmontar a tela: quem está lendo perderia a rolagem.
  PredictionRankingView? _lastReady;

  @override
  void didUpdateWidget(RankingSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournamentId != widget.tournamentId) _lastReady = null;
  }

  @override
  Widget build(BuildContext context) {
    final viewAsync = ref.watch(
      predictionRankingViewProvider(widget.tournamentId),
    );
    final ready = _lastReady = viewAsync.valueOrNull ?? _lastReady;
    if (ready != null) return _body(ready);

    final error = viewAsync.error;
    if (error == null || viewAsync.isLoading) {
      return RankingSkeleton(
        topInset: widget.topInset,
        bottomInset: widget.bottomInset,
      );
    }
    return RankingSectionMessage(
      message: friendlyErrorMessage(
        error,
        action: 'Não foi possível carregar o ranking',
        logReason: 'torneio:ranking-palpites',
      ),
      actionLabel: 'Tentar de novo',
      onAction: _retry,
      topInset: widget.topInset,
      bottomInset: widget.bottomInset,
    );
  }

  Widget _body(PredictionRankingView view) => RankingBody(
    key: ValueKey(widget.tournamentId),
    view: view,
    topInset: widget.topInset,
    bottomInset: widget.bottomInset,
    busy: widget.sharing,
    fadeTop: widget.fadeTop,
    onAction: _runAction,
    // Antes do primeiro resultado não há números para comparar.
    onOpenPerson: view.phase == PredictionRankingPhase.lineup
        ? _openProfile
        : _openPerson,
    onOpenRules: () => unawaited(showPredictionRulesSheet(context)),
  );

  /// As fontes que a tela espera: são elas que falham e recomeçam.
  void _retry() {
    final id = widget.tournamentId;
    ref.invalidate(tournamentDetailProvider(id));
    ref.invalidate(tournamentMatchCardsProvider(id));
    ref.invalidate(myTournamentPredictionEntryProvider(id));
    ref.invalidate(tournamentPredictionLeaderboardProvider(id));
  }

  void _runAction(PredictionRankingActionKind kind) {
    switch (kind) {
      case PredictionRankingActionKind.givePicks:
        widget.onGivePicks();
      case PredictionRankingActionKind.sharePosition:
      case PredictionRankingActionKind.shareRanking:
        widget.onShare();
    }
  }

  void _openPerson(String userId) {
    if (!mounted) return;
    final sheet = ref.read(
      predictionPersonSheetProvider((
        tournamentId: widget.tournamentId,
        userId: userId,
      )),
    );
    // Sem as partidas não há palpites para comparar; o toque ainda responde.
    if (sheet == null) return _openProfile(userId);
    unawaited(
      showPredictionPersonSheet(
        context,
        sheet: sheet,
        onAction: () => switch (sheet.actionKind) {
          PredictionPersonActionKind.openProfile => _openProfile(userId),
          PredictionPersonActionKind.sharePosition => widget.onShare(),
        },
        // Um vizinho de quem olha abre a folha dele, como na lista.
        onOpenPerson: _openPerson,
      ),
    );
  }

  void _openProfile(String userId) {
    if (!mounted) return;
    unawaited(
      context.pushNamed(
        AppRouteNames.athleteProfile,
        queryParameters: {'userId': userId},
      ),
    );
  }
}
