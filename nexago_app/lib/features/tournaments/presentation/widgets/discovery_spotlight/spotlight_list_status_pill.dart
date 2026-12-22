import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_tone.dart';

/// Cinza claro de apoio do protótipo (#C9C9D1) no escuro; no claro, o cinza
/// do tema.
Color spotlightListSecondary(BuildContext context) {
  final colors = context.themeColors;
  return colors.isDark
      ? spotlightToneOnPhoto(SpotlightTone.muted)
      : colors.onSurfaceMuted;
}

/// [spotlightToneColor], com o cinza de apoio no lugar do cinza de fundo.
Color spotlightListToneColor(BuildContext context, SpotlightTone tone) {
  return tone == SpotlightTone.muted
      ? spotlightListSecondary(context)
      : spotlightToneColor(context, tone);
}

/// Selo de status com ponto: "Inscrições abertas", "Em andamento".
class SpotlightListStatusPill extends StatelessWidget {
  const SpotlightListStatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.onPhoto = false,
  });

  final String label;
  final SpotlightTone tone;

  /// Sobre capa: fundo quase preto e tom do tema escuro.
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final ink = onPhoto
        ? spotlightToneOnPhoto(tone)
        : spotlightListToneColor(context, tone);
    final isPlain =
        tone == SpotlightTone.muted || tone == SpotlightTone.neutral;
    final fill = onPhoto
        ? AppColors.canvas.withValues(alpha: 0.82)
        : isPlain
            ? context.themeColors.onSurface.withValues(alpha: 0.08)
            : ink.withValues(alpha: 0.12);

    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: fill, borderRadius: AppRadii.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatusDot(color: ink, pulsing: tone == SpotlightTone.live),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 14 / 11,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ponto do selo. No "ao vivo" pulsa, a não ser que o aparelho peça menos
/// movimento.
class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.pulsing});

  final Color color;
  final bool pulsing;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  static const _halfPulse = Duration(milliseconds: 700);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _halfPulse,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(_StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulsing != widget.pulsing) _syncPulse();
  }

  void _syncPulse() {
    final shouldPulse =
        widget.pulsing && !MediaQuery.disableAnimationsOf(context);
    if (shouldPulse) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
      return;
    }
    _controller
      ..stop()
      ..value = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    if (!widget.pulsing) return dot;
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.35).animate(_curve),
      child: ScaleTransition(
        scale: Tween<double>(begin: 1, end: 0.7).animate(_curve),
        child: dot,
      ),
    );
  }
}
