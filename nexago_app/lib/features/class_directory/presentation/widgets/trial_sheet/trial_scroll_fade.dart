import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';

/// Esmaece o pé da área que rola enquanto há conteúdo escondido embaixo, para o
/// corte não parecer defeito.
class TrialScrollFade extends StatefulWidget {
  const TrialScrollFade({super.key, required this.child});

  /// Um rolável vertical.
  final Widget child;

  @override
  State<TrialScrollFade> createState() => _TrialScrollFadeState();
}

class _TrialScrollFadeState extends State<TrialScrollFade> {
  static const double _height = 16;

  /// Sobra de arredondamento não conta como conteúdo.
  static const double _least = 1;

  /// Guarda a rolagem quando a máscara entra ou sai de cima dela.
  final GlobalKey _content = GlobalKey();
  bool _hidden = false;

  bool _onMetrics(ScrollMetrics metrics, int depth) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    final hidden = metrics.extentAfter > _least;
    if (hidden != _hidden) setState(() => _hidden = hidden);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _content, child: widget.child);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onMetrics(n.metrics, n.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _onMetrics(n.metrics, n.depth),
        child: _hidden
            ? ShaderMask(
                key: const Key('class-trial-scroll-fade'),
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.black,
                    AppColors.black,
                    AppColors.black.withValues(alpha: 0),
                  ],
                  stops: [
                    0,
                    (1 - _height / bounds.height).clamp(0.0, 1.0),
                    1,
                  ],
                ).createShader(bounds),
                child: content,
              )
            : content,
      ),
    );
  }
}
