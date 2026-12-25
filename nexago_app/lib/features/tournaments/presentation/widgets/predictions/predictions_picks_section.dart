import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../data/predictions/tournament_predictions_repository.dart';
import '../../../domain/predictions/tournament_prediction_entry.dart';
import '../../../domain/predictions/tournament_predictions_logic.dart';
import '../../../domain/predictions/tournament_predictions_providers.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_match.dart';
import 'prediction_match_pick_card.dart';

/// "Meus palpites": as partidas do torneio, com o palpite de cada uma.
///
/// O palpite grava ao tocar na equipe — sem CTA "Salvar". O rascunho mora
/// aqui: a página mantém a seção montada enquanto o Ranking está à vista.
class PredictionsPicksSection extends ConsumerStatefulWidget {
  const PredictionsPicksSection({
    super.key,
    required this.tournamentId,
    required this.topPadding,
    required this.bottomPadding,
    required this.onSaved,
  });

  final String tournamentId;

  /// Do alto da tela até o primeiro rótulo: a lista rola por baixo da barra.
  final double topPadding;
  final double bottomPadding;

  /// Um palpite acabou de ser gravado.
  final VoidCallback onSaved;

  @override
  ConsumerState<PredictionsPicksSection> createState() =>
      _PredictionsPicksSectionState();
}

class _PredictionsPicksSectionState
    extends ConsumerState<PredictionsPicksSection> {
  final Map<String, String> _draftPicks = {};
  bool _draftInitialized = false;

  /// Serializa gravações: toques rápidos em várias partidas não correm em
  /// paralelo e o último draft sempre vence.
  Future<void> _persistChain = Future<void>.value();

  void _seedDraftIfNeeded(TournamentPredictionEntry? entry) {
    if (_draftInitialized) return;
    _draftInitialized = true;
    if (entry != null) {
      _draftPicks.addAll(entry.picks);
    }
  }

  void _onSelectTeam({
    required String matchId,
    required String teamId,
    required List<TournamentMatch> matches,
  }) {
    // Tocar no lado que já está marcado não grava de novo.
    if (_draftPicks[matchId] == teamId) return;

    setState(() => _draftPicks[matchId] = teamId);

    // Toda troca grava, mesmo a que volta ao palpite com que a tela abriu: o
    // servidor ficou com a troca do meio, e é ele quem pontua.
    _persistChain = _persistChain
        .catchError((_) {})
        .then((_) => _persist(matches));
  }

  Future<void> _persist(List<TournamentMatch> matches) async {
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
    if (uid == null || uid.trim().isEmpty) {
      if (mounted) _showSnack('Faça login para enviar seus palpites.');
      return;
    }

    final picks = openMatchPicksToSubmit(_draftPicks, matches);
    final championPick = deriveChampionPickFromDraft(_draftPicks, matches);
    if (picks.isEmpty && championPick == null) return;

    try {
      await ref
          .read(tournamentPredictionsRepositoryProvider)
          .submitPrediction(
            tournamentId: widget.tournamentId,
            picks: picks,
            championPick: championPick,
          );
      // Só o ranking precisa refrescar — invalidar o meu entry aqui faz a
      // lista de palpites voltar a `isLoading` e a tela pisca a cada toque.
      // O draft local já é a fonte de verdade nesta sessão.
      if (!mounted) return;
      ref.invalidate(
        tournamentPredictionLeaderboardProvider(widget.tournamentId),
      );
      widget.onSaved();
    } catch (error) {
      if (!mounted) return;
      _showSnack(_saveFailureMessage(error));
    }
  }

  /// A recusa do servidor chega embrulhada pelo repositório: ele guarda o
  /// código e a frase escrita para o atleta, que nem sempre tem ponto final.
  String _saveFailureMessage(Object error) {
    const action = 'Não foi possível salvar o palpite';
    if (error is TournamentPredictionsRepositoryException) {
      final reason = friendlyFirebaseErrorReason(
        code: error.code ?? '',
        message: _asSentence(error.message),
      );
      if (reason != null) return '$action. $reason';
    }
    return friendlyErrorMessage(
      error,
      action: action,
      logReason: 'torneio:salvar-palpite',
    );
  }

  static String _asSentence(String text) {
    final trimmed = text.trim();
    return RegExp(r'[.!?]$').hasMatch(trimmed) ? trimmed : '$trimmed.';
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: widget.topPadding)),
        for (final sliver in _buildPicksSlivers())
          SliverNexaContentWidth(sliver: sliver),
        if (widget.bottomPadding > 0)
          SliverToBoxAdapter(child: SizedBox(height: widget.bottomPadding)),
      ],
    );
  }

  List<Widget> _buildPicksSlivers() {
    final cardsAsync = ref.watch(
      tournamentMatchCardsProvider(widget.tournamentId),
    );
    final entryAsync = ref.watch(
      myTournamentPredictionEntryProvider(widget.tournamentId),
    );

    // Só o 1º carregamento: um refresh/invalidate não pode trocar a lista
    // inteira por um spinner (era o "pisca" a cada palpite).
    if ((cardsAsync.isLoading && !cardsAsync.hasValue) ||
        (entryAsync.isLoading && !entryAsync.hasValue)) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 60),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.brand),
            ),
          ),
        ),
      ];
    }
    if (cardsAsync.hasError) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Text('Não foi possível carregar as partidas do torneio.'),
          ),
        ),
      ];
    }

    final cards = predictableMatchCards(cardsAsync.value ?? const []);
    final entry = entryAsync.value;
    _seedDraftIfNeeded(entry);

    if (cards.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Text(
              'A chave ainda não tem partidas com os dois lados definidos.',
            ),
          ),
        ),
      ];
    }

    final matches = cards.map((c) => c.match).toList();
    final sections = predictionCardSections(cards);
    final unpickedOpen = unpickedOpenPredictionCount(
      cards: cards,
      draftPicks: _draftPicks,
    );
    // O rótulo do bloco aberto sempre aparece: carrega quantas ainda faltam.
    // O do bloco travado só quando há fronteira (os dois blocos na lista).
    final showLockedLabel = sections.length > 1;

    return [
      for (var i = 0; i < sections.length; i++) ...[
        if (sections[i].kind == PredictionSectionKind.open || showLockedLabel)
          SliverToBoxAdapter(
            child: _PicksSectionLabel(
              kind: sections[i].kind,
              isFirst: i == 0,
              unpickedCount: unpickedOpen,
            ),
          ),
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final card = sections[i].cards[index];
            final match = card.match;
            final locked = isPredictionLockedForMatch(match);
            return PredictionMatchPickCard(
              viewModel: card,
              selectedTeamId: _draftPicks[match.id],
              locked: locked,
              wasCorrect: predictionWasCorrectForMatch(match, entry),
              onSelect: locked
                  ? null
                  : (teamId) => _onSelectTeam(
                      matchId: match.id,
                      teamId: teamId,
                      matches: matches,
                    ),
            );
          }, childCount: sections[i].cards.length),
        ),
      ],
    ];
  }
}

/// Rótulo que separa as partidas ainda palpitáveis das já travadas.
///
/// Sem ele a única pista da fronteira é o card ficar apagado — pouco pra
/// explicar por que o card de cima aceita toque e o de baixo não.
class _PicksSectionLabel extends StatelessWidget {
  const _PicksSectionLabel({
    required this.kind,
    required this.isFirst,
    this.unpickedCount = 0,
  });

  final PredictionSectionKind kind;

  /// O primeiro rótulo já vem colado na folga do seletor de seção; os
  /// seguintes precisam da própria respiração depois do último card.
  final bool isFirst;

  /// Partidas abertas ainda sem escolha no draft — só entra no rótulo aberto.
  final int unpickedCount;

  @override
  Widget build(BuildContext context) {
    final label = switch (kind) {
      PredictionSectionKind.open =>
        unpickedCount <= 0
            ? 'ABERTAS PARA PALPITE'
            : unpickedCount == 1
            ? 'ABERTAS PARA PALPITE · 1 SEM PALPITE'
            : 'ABERTAS PARA PALPITE · $unpickedCount SEM PALPITE',
      PredictionSectionKind.locked => 'PALPITES ENCERRADOS',
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        isFirst ? 0 : AppSpacing.lg,
        AppSpacing.screenH,
        AppSpacing.sm,
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: context.themeColors.onSurfaceMuted,
        ).copyWith(letterSpacing: 1.4),
      ),
    );
  }
}
