import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';

/// O pé de uma carta de trás: o fundamento, quanto mudou e a nota. Tocar traz
/// a carta para a frente.
class EvolutionCardEdge extends StatelessWidget {
  const EvolutionCardEdge({
    super.key,
    required this.card,
    required this.height,
    required this.onTap,
  });

  final EvolutionCard card;
  final double height;
  final VoidCallback? onTap;

  /// Quanto o fundo sobe por trás da carta da frente.
  static const double tuck = 24;

  static const double _disc = 120;

  /// Com menos largura, a palavra sai.
  static const double _wordFrom = 300;

  @override
  Widget build(BuildContext context) {
    final material = EvolutionMaterial.of(card.tone);
    final tap = onTap;
    final row = SizedBox(height: height, child: _row(material));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: material.edge,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            bottom: -68,
            width: _disc,
            height: _disc,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: material.disc,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: tap == null
                ? ExcludeSemantics(child: row)
                : SumulaPressable(
                    inkKey: Key('evolution-edge-${card.id}'),
                    label: 'Trazer para a frente: ${evolutionCardSpoken(card)}',
                    radius: EvolutionLook.radius,
                    onTap: tap,
                    child: row,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(EvolutionMaterial material) {
    final word = evolutionEdgeWord(card);
    final delta = card.delta;
    final score = card.score;
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 14),
        child: Row(
          children: [
            if (card.isFocus) ...[
              EvolutionFlag(
                size: 14,
                fill: material.line,
                stroke: material.ink,
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                card.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ClassTicketText.sora(
                  15,
                  color: material.ink,
                  spacing: -0.5,
                ),
              ),
            ),
            if (word != null && (card.isLoose || box.maxWidth > _wordFrom)) ...[
              const SizedBox(width: 6),
              Text(
                word,
                style: ClassTicketText.sora(
                  12,
                  weight: FontWeight.w600,
                  color: material.soft,
                  spacing: -0.3,
                ),
              ),
            ],
            if (delta != null) ...[
              const SizedBox(width: 6),
              _change(material, delta),
            ],
            if (score != null) ...[
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 36),
                child: Text(
                  evolutionScoreLabel(score),
                  textAlign: TextAlign.right,
                  style: ClassTicketText.sora(
                    21,
                    weight: FontWeight.w800,
                    color: material.ink,
                    spacing: -1.2,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Quem mais subiu e quem caiu ganham pílula; o resto é só texto.
  Widget _change(EvolutionMaterial material, double delta) {
    final isPill = card.isTopRise || delta < 0;
    final color = card.isTopRise ? EvolutionLook.ink : material.change(delta);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isPill ? 8 : 0, vertical: 3),
      decoration: isPill
          ? BoxDecoration(
              color: card.isTopRise ? AppColors.win : material.downPill,
              borderRadius: BorderRadius.circular(999),
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (delta != 0) ...[
            EvolutionArrow(isUp: delta > 0, size: 10, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            evolutionDeltaLabel(delta),
            style: ClassTicketText.sora(
              13,
              weight: FontWeight.w800,
              color: color,
              line: 18,
            ),
          ),
        ],
      ),
    );
  }
}
