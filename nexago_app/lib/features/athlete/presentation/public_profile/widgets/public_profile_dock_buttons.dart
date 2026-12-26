import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';

/// Seguir (laranja, texto preto) / Seguindo (vidro com o visto verde).
class PublicProfileFollowButton extends StatelessWidget {
  const PublicProfileFollowButton({
    super.key,
    required this.isFollowing,
    required this.isLoading,
    required this.onTap,
  });

  final bool isFollowing;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _DockButton(
        label: isFollowing ? 'Seguindo' : 'Seguir',
        semanticLabel: isFollowing
            ? 'Seguindo. Tocar para deixar de seguir'
            : 'Seguir',
        toggled: isFollowing,
        isFilled: !isFollowing,
        isLoading: isLoading,
        onTap: onTap,
      );
}

/// A ação do dono do perfil, no lugar de Seguir.
class PublicProfileEditButton extends StatelessWidget {
  const PublicProfileEditButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _DockButton(
        label: 'Editar perfil',
        semanticLabel: 'Editar perfil',
        isFilled: true,
        onTap: onTap,
      );
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.label,
    required this.semanticLabel,
    required this.isFilled,
    required this.onTap,
    this.toggled,
    this.isLoading = false,
  });

  final String label;
  final String semanticLabel;
  final bool isFilled;
  final bool? toggled;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ink = isFilled ? AppColors.canvas : palette.ink;
    return Semantics(
      container: true,
      button: true,
      enabled: !isLoading,
      toggled: toggled,
      label: isLoading ? '$semanticLabel, carregando' : semanticLabel,
      onTap: isLoading ? null : onTap,
      excludeSemantics: true,
      child: PosterPressable(
        onTap: isLoading ? null : onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : AppMotion.base,
          curve: AppMotion.curve,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isFilled
                ? AppColors.brand
                : AppColors.brand.withValues(alpha: 0),
            borderRadius: AppRadii.pillAll,
          ),
          child: isLoading
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: ink),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (toggled ?? false) ...[
                        _FollowingCheck(
                          color: palette.win,
                          animate: !reduceMotion,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        label,
                        style: AppTypography.soraRegular(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// O visto que salta ao seguir.
class _FollowingCheck extends StatelessWidget {
  const _FollowingCheck({required this.color, required this.animate});

  final Color color;
  final bool animate;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: animate ? 0.4 : 1, end: 1),
        duration: AppMotion.slow,
        curve: const Cubic(0.2, 1.5, 0.4, 1),
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Icon(Icons.check_rounded, size: 22, color: color),
      );
}

/// "Seguindo" na barra do alto, enquanto a doca está guardada.
class PublicProfileFollowingChip extends StatelessWidget {
  const PublicProfileFollowingChip({
    super.key,
    required this.visible,
    required this.isLoading,
    required this.onTap,
  });

  static const double width = 94;

  final bool visible;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.base;
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: duration,
          child: AnimatedScale(
            scale: visible ? 1 : 0.6,
            duration: duration,
            curve: AppMotion.curve,
            child: PosterPressable(
              semanticLabel: 'Seguindo. Tocar para deixar de seguir',
              onTap: isLoading ? null : onTap,
              child: SizedBox(
                width: width,
                height: PublicProfileMetrics.barHeight,
                child: Center(
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.only(left: 8, right: 11),
                    decoration: const ShapeDecoration(
                      color: PublicProfileStageColors.chip,
                      shape: StadiumBorder(),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.win,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Seguindo',
                            style: AppTypography.soraRegular(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: PublicProfileStageColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
