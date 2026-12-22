import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_list_cover.dart';
import 'spotlight_list_status_pill.dart';
import 'spotlight_tone.dart';

/// Card de "Seus torneios": capa escurecida com texto branco nos dois temas.
class SpotlightMyCardTile extends StatelessWidget {
  const SpotlightMyCardTile({
    super.key,
    required this.card,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final SpotlightMyCard card;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: AppRadii.lgAll,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SpotlightListCover(
                  coverUrl: card.coverUrl,
                  sport: card.sport,
                  width: width,
                  height: height,
                  alignment: const Alignment(0.6, 0),
                ),
                const _CardShade(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (card.statusLabel.isNotEmpty)
                        SpotlightListStatusPill(
                          label: card.statusLabel,
                          tone: card.statusTone,
                          onPhoto: true,
                        ),
                      const Spacer(),
                      _CardText(card: card),
                    ],
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onTap),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardShade extends StatelessWidget {
  const _CardShade();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: AppColors.white.withValues(alpha: 0.12)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.26, 0.62, 1],
          colors: [
            AppColors.canvas.withValues(alpha: 0.10),
            AppColors.canvas.withValues(alpha: 0),
            AppColors.canvas.withValues(alpha: 0.86),
            AppColors.canvas,
          ],
        ),
      ),
    );
  }
}

class _CardText extends StatelessWidget {
  const _CardText({required this.card});

  final SpotlightMyCard card;

  @override
  Widget build(BuildContext context) {
    // Duas linhas sempre reservadas: a data de um card de título curto fica
    // alinhada com a do vizinho.
    final titleHeight = MediaQuery.textScalerOf(context).scale(14) * 18 / 14;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: _date()),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: titleHeight * 2),
          child: Text(
            card.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 14,
              height: 18 / 14,
              color: AppColors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          card.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 16 / 12,
            color: spotlightToneOnPhoto(SpotlightTone.muted),
          ),
        ),
      ],
    );
  }

  Widget _date() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          card.dateBig,
          style: AppTypography.soraRegular(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            height: 26 / 22,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          card.dateMonth,
          style: AppTypography.mono(
            fontSize: 12,
            letterSpacing: 0.4,
            height: 16 / 12,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}
