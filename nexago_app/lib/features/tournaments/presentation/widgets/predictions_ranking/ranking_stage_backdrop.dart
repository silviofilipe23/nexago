import 'package:flutter/material.dart';

import 'ranking_metrics.dart';
import 'ranking_palette.dart';

/// Guarda o que [builder] desenhou enquanto [cacheKey] não muda. O palco é
/// refeito a cada quadro da rolagem; os textos dele, não.
class RankingStageMemo extends StatefulWidget {
  const RankingStageMemo({
    super.key,
    required this.cacheKey,
    required this.builder,
  });

  final Object cacheKey;
  final WidgetBuilder builder;

  @override
  State<RankingStageMemo> createState() => _RankingStageMemoState();
}

class _RankingStageMemoState extends State<RankingStageMemo> {
  Object? _key;
  Widget _child = const SizedBox.shrink();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _key = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_key != widget.cacheKey) {
      _key = widget.cacheKey;
      _child = widget.builder(context);
    }
    return _child;
  }
}

/// Some por transparência e, no zero, sai da pintura e da leitura de tela sem
/// perder o estado (a contagem dos pontos não recomeça ao voltar).
class RankingStageFade extends StatelessWidget {
  const RankingStageFade({
    super.key,
    required this.opacity,
    required this.child,
  });

  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: opacity > 0,
    maintainState: true,
    child: Opacity(opacity: opacity, child: child),
  );
}

/// Escurece a foto da tela, que é pintada atrás do palco, e fecha em fundo
/// sólido conforme ele encolhe.
class RankingStageScrim extends StatelessWidget {
  const RankingStageScrim({
    super.key,
    required this.height,
    required this.closing,
    this.lineup = false,
  });

  /// Altura do gradiente em repouso; o palco encolhido só corta.
  final double height;
  final double closing;
  final bool lineup;

  static const List<double> _stops = [0, 0.34, 0.78];
  static const List<double> _standings = [0.72, 0.40, 0.86];
  static const List<double> _lineup = [0.72, 0.50, 0.90];

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: _stops,
              colors: [
                for (final alpha in lineup ? _lineup : _standings)
                  RankingPalette.ground.withValues(alpha: alpha),
              ],
            ),
          ),
        ),
      ),
      if (closing > 0)
        ColoredBox(color: RankingPalette.ground.withValues(alpha: closing)),
    ],
  );
}

/// Facho de luz que desce até o degrau do meio. Pintado uma vez, no tamanho
/// de repouso: no colapso ele só anda e apaga.
class RankingStageBeam extends StatelessWidget {
  const RankingStageBeam({
    super.key,
    required this.bottom,
    required this.height,
    required this.opacity,
    this.color = RankingPalette.beam,
  });

  /// Onde a luz termina, a partir do alto do palco.
  final double bottom;
  final double height;
  final double opacity;
  final Color color;

  static const double _width = 260;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: bottom - height,
    height: height,
    child: IgnorePointer(
      child: Center(
        child: RankingStageFade(
          opacity: opacity,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(_width, height),
              painter: _BeamPainter(color),
            ),
          ),
        ),
      ),
    ),
  );
}

class _BeamPainter extends CustomPainter {
  const _BeamPainter(this.color);

  final Color color;

  static const double _blur = 12;
  static const double _fadeStart = 0.1;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.42, 0)
      ..lineTo(size.width * 0.58, 0)
      ..lineTo(size.width * 0.86, size.height)
      ..lineTo(size.width * 0.14, size.height)
      ..close();
    final light = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const [_fadeStart, 1],
      colors: [color.withValues(alpha: 0), color],
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = light.createShader(Offset.zero & size)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _blur),
    );
  }

  @override
  bool shouldRepaint(_BeamPainter oldDelegate) => oldDelegate.color != color;
}

/// Altura do gradiente do fundo: passa da folha, como no protótipo.
double rankingScrimHeight({required double topInset, required double body}) =>
    topInset + body + RankingMetrics.sheetCorner * 2;
