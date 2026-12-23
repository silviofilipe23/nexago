import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/discovery_spotlight_models.dart';

/// Anima a troca de Tudo / Torneios / Ligas: o conteúdo novo chega do lado
/// para onde a seleção andou na pílula e o antigo sai pelo outro, os dois se
/// cruzando em transparência.
///
/// Só a troca de [segment] anima. Busca, filtros e dados ao vivo refazem o
/// [child] no lugar.
class SpotlightSegmentSwitcher extends StatefulWidget {
  const SpotlightSegmentSwitcher({
    super.key,
    required this.segment,
    required this.child,
  });

  static const Duration duration = Duration(milliseconds: 300);

  /// Quanto o conteúdo anda de lado enquanto entra ou sai.
  static const double travel = 28;

  final DiscoveryListSegment segment;
  final Widget child;

  @override
  State<SpotlightSegmentSwitcher> createState() =>
      _SpotlightSegmentSwitcherState();
}

class _SpotlightSegmentSwitcherState extends State<SpotlightSegmentSwitcher> {
  /// Sobe a cada troca. Identifica quem entrou por último mesmo quando o
  /// atleta vai e volta antes de a animação acabar.
  int _generation = 0;

  /// 1 quando a seleção andou para a direita na pílula, -1 para a esquerda.
  int _direction = 1;

  @override
  void didUpdateWidget(covariant SpotlightSegmentSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segment == widget.segment) return;
    _generation += 1;
    _direction = widget.segment.index > oldWidget.segment.index ? 1 : -1;
  }

  @override
  Widget build(BuildContext context) {
    final currentKey = ValueKey<int>(_generation);
    final direction = _direction;
    // O deslocamento pode passar da borda: no tablet ele não invade o menu.
    return ClipRect(
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : SpotlightSegmentSwitcher.duration,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),
        // Função nova a cada build de propósito: o AnimatedSwitcher refaz a
        // transição de quem já está saindo, que assim vai para o lado certo
        // e para de receber toque.
        transitionBuilder: (child, animation) {
          final isCurrent = child.key == currentKey;
          final side = isCurrent ? direction : -direction;
          final progress = animation.drive(CurveTween(curve: AppMotion.curve));
          return IgnorePointer(
            ignoring: !isCurrent,
            child: FadeTransition(
              opacity: progress,
              child: AnimatedBuilder(
                animation: progress,
                builder: (context, content) => Transform.translate(
                  offset: Offset(
                    side *
                        SpotlightSegmentSwitcher.travel *
                        (1 - progress.value),
                    0,
                  ),
                  child: content,
                ),
                child: child,
              ),
            ),
          );
        },
        child: KeyedSubtree(key: currentKey, child: widget.child),
      ),
    );
  }
}
