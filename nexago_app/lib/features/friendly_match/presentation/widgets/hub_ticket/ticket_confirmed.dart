import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';
import 'ticket_shape.dart';

/// Abre ou fecha a altura de [child] junto com a animação. Fechado, tira o
/// filho da árvore: botão dobrado não pode receber toque nem ser lido.
class TicketFold extends StatelessWidget {
  const TicketFold({super.key, this.opening, this.closing, required this.child})
      : assert((opening == null) != (closing == null));

  /// Some no começo e aparece no fim da animação.
  final Animation<double>? opening;

  /// Aparece no começo e some no fim.
  final Animation<double>? closing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = opening ?? closing ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final shown = closing == null ? animation.value : 1 - animation.value;
        if (shown <= 0) return const SizedBox.shrink();
        return ClipRect(
          // Aberto não corta: a sombra do botão passa da caixa.
          clipBehavior: shown < 1 ? Clip.hardEdge : Clip.none,
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: shown,
            child: Opacity(opacity: shown, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// Painel verde que entra no lugar dos botões depois de aceitar.
class TicketConfirmedPanel extends StatelessWidget {
  const TicketConfirmedPanel({
    super.key,
    required this.accepted,
    required this.stamp,
  });

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(20));

  final InviteTicketAccepted accepted;
  final Animation<double> stamp;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      liveRegion: true,
      label: '${accepted.title} ${accepted.body}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.ticketConfirmPanel,
          borderRadius: _radius,
        ),
        child: Row(
          children: [
            ScaleTransition(scale: stamp, child: const _Stamp()),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    accepted.title,
                    style: ticketSora(
                      17,
                      22,
                      FontWeight.w700,
                      colors.ticketInk,
                      spacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    accepted.body,
                    style: ticketSora(
                      14,
                      19,
                      FontWeight.w400,
                      colors.ticketConfirmBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp();

  static const double _size = 46;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: TicketEdgePainter(
          color: TicketSolid.confirmEdge,
          radius: AppRadii.pill,
        ),
        child: Container(
          width: _size,
          height: _size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: TicketSolid.confirm,
              stops: [0, 0.6],
            ),
          ),
          child: const Icon(
            Icons.check_rounded,
            size: 28,
            color: TicketSolid.onConfirm,
          ),
        ),
      );
}

/// Faixa de luz que atravessa o bilhete uma vez, da esquerda para a direita.
class TicketSweep extends StatelessWidget {
  const TicketSweep({super.key, required this.progress});

  /// Largura da faixa sobre a do bilhete, e de onde a onde ela vai (em
  /// larguras da própria faixa).
  static const double _bandShare = 0.34;
  static const double _from = -1.6;
  static const double _to = 4.2;
  static const double _skew = -0.244;

  /// Dali em diante a faixa se apaga.
  static const double _fadeFrom = 0.8;

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: progress,
            builder: (context, band) {
              final t = progress.value;
              if (t <= 0 || t >= 1) return const SizedBox.shrink();
              final width = constraints.maxWidth * _bandShare;
              final fade = ((1 - t) / (1 - _fadeFrom)).clamp(0.0, 1.0);
              return Align(
                alignment: Alignment.centerLeft,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.translationValues(
                    width * (_from + (_to - _from) * t),
                    0,
                    0,
                  )..multiply(Matrix4.skewX(_skew)),
                  child: Opacity(
                    opacity: fade,
                    child: SizedBox(width: width, child: band),
                  ),
                ),
              );
            },
            child: _band(context),
          ),
        ),
      );

  Widget _band(BuildContext context) {
    final light = context.themeColors.ticketSweep;
    final clear = light.withValues(alpha: 0);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [clear, light, clear]),
      ),
      child: const SizedBox.expand(),
    );
  }
}
