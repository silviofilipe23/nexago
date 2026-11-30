import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_sequence_logic.dart';

/// Lista de partidas em ordem de jogo que ABRE no ponto atual da sequência
/// ([currentMatchSequenceIndex]): com o torneio no jogo 30, o atleta chega
/// direto nele, com os jogos já disputados logo acima.
///
/// A âncora vale uma vez, na primeira montagem com partidas. Depois disso a
/// rolagem é do atleta: placar ao vivo chegando ou troca de filtro não podem
/// arrancar a lista do lugar onde ele está lendo.
///
/// Os cards são montados todos de uma vez (não é lista preguiçosa) porque
/// a âncora precisa existir na árvore para a rolagem chegar até ela — e uma
/// categoria tem dezenas de jogos, não milhares.
class TournamentMatchSequenceList extends StatefulWidget {
  const TournamentMatchSequenceList({
    super.key,
    required this.cards,
    required this.cardBuilder,
    this.header,
  });

  /// Partidas já em [compareMatchSequence].
  final List<TournamentMatchCardViewModel> cards;

  final Widget Function(TournamentMatchCardViewModel card) cardBuilder;

  /// Filtros (Todas/Minhas + chips de fase) — rolam junto com a lista.
  final Widget? header;

  @override
  State<TournamentMatchSequenceList> createState() =>
      _TournamentMatchSequenceListState();
}

class _TournamentMatchSequenceListState
    extends State<TournamentMatchSequenceList> {
  final _currentKey = GlobalKey();
  bool _anchored = false;

  void _anchorOnce(int? currentIndex) {
    if (_anchored || widget.cards.isEmpty) return;
    _anchored = true;
    // Índice 0 já é o topo: nada a rolar.
    if (currentIndex == null || currentIndex == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final header = widget.header;

    if (cards.isEmpty) {
      return ListView(
        children: [
          if (header != null) header,
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Text(
              'As partidas aparecem aqui quando o organizador publicar os '
              'jogos.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyM
                  .copyWith(color: context.themeColors.onSurfaceMuted),
            ),
          ),
        ],
      );
    }

    final currentIndex =
        currentMatchSequenceIndex([for (final c in cards) c.match]);
    _anchorOnce(currentIndex);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(
        top: AppSpacing.xs,
        bottom: AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // O filtro é uma faixa à parte: separa do primeiro card com o mesmo
          // respiro que há entre cards, senão os chips colam na lista.
          if (header != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: header,
            ),
          for (var i = 0; i < cards.length; i++)
            Padding(
              key:
                  i == currentIndex ? _currentKey : ValueKey(cards[i].match.id),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                AppSpacing.xxl,
              ),
              child: widget.cardBuilder(cards[i]),
            ),
        ],
      ),
    );
  }
}
