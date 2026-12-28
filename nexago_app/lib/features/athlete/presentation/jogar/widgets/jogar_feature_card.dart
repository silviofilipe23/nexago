import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'jogar_badge_pill.dart';
import 'jogar_look.dart';
import 'jogar_pressable.dart';

/// Fundo sob a foto. O card fica escuro nos dois temas: lê como uma capa, não
/// como superfície do tema.
const Color _ground = Color(0xFF17130F);

/// Enquadramento da foto em pé (2:3), presa à direita: a taça inteira ao lado
/// do texto.
const double _photoWidth = 280;
const double _photoTop = -40;
const double _photoRight = -84;

/// Card com foto da superfície (Torneios e ligas): ícone e selo em cima,
/// título e descrição embaixo, foto à direita.
class JogarFeatureCard extends StatelessWidget {
  const JogarFeatureCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.imageAsset,
    required this.onTap,
    this.minHeight = 146,
    this.badge,
  });

  final String title;
  final String description;
  final IconData icon;
  final String imageAsset;
  final VoidCallback onTap;

  /// Mínima: com fonte grande o card cresce em vez de cortar o texto.
  final double minHeight;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final badge = this.badge;
    return JogarPressable(
      semanticLabel: jogarDoorSemanticLabel(
        title: title,
        description: description,
        badge: badge,
      ),
      onTap: onTap,
      edge: JogarEdgeLight(
        radius: BorderRadius.circular(JogarLook.cardRadius),
        top: AppColors.white.withValues(alpha: 0.13),
        bottom: AppColors.white.withValues(alpha: 0.05),
      ),
      background: _Photo(asset: imageAsset),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, size: 24, color: AppColors.pending),
                  if (badge != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: JogarBadgePill(
                        label: badge,
                        color: AppColors.pending,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.displayL.copyWith(
                      fontSize: 25,
                      height: 1.2,
                      color: JogarLook.onPhoto,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: AppTypography.bodyM.copyWith(
                      letterSpacing: 0,
                      height: 1.35,
                      color: JogarLook.onPhotoMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    final growth =
        (MediaQuery.textScalerOf(context).scale(10) / 10 - 1).clamp(0.0, 0.6);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(child: ColoredBox(color: _ground)),
        Positioned(
          top: _photoTop,
          right: _photoRight,
          width: _photoWidth,
          // A foto nasce do fundo pela esquerda. Com fonte grande o selo
          // entra nela, então ela demora mais a aparecer.
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_ground, _ground.withValues(alpha: 0)],
                stops: [growth, (0.36 + growth * 1.2).clamp(0, 1)],
              ),
            ),
            child: Image.asset(asset, excludeFromSemantics: true),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  _ground.withValues(alpha: 0.9),
                  _ground.withValues(alpha: 0.45),
                  _ground.withValues(alpha: 0),
                ],
                stops: const [0, 0.4, 0.7],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
