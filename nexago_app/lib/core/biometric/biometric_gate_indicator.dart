import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../brand/nexa_mark.dart';
import '../theme/app_colors.dart';

/// O "carregando" do portão de biometria: a credencial do app em miniatura,
/// com o picote da borda respirando.
///
/// Vive ACIMA do `MaterialApp`: sem `Theme`, só com o que o aparelho informa.
class BiometricGateIndicator extends StatefulWidget {
  const BiometricGateIndicator({super.key});

  @override
  State<BiometricGateIndicator> createState() => _BiometricGateIndicatorState();
}

class _BiometricGateIndicatorState extends State<BiometricGateIndicator>
    with SingleTickerProviderStateMixin {
  static const Size _size = Size(56, 72);
  static const Duration _breath = Duration(milliseconds: 1600);

  /// Parado, no meio da respiração.
  static const double _restingBreath = 0.25;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _breath,
    value: _restingBreath,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller
        ..stop()
        ..value = _restingBreath;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando',
        child: RepaintBoundary(
          child: CustomPaint(size: _size, painter: _GatePainter(_controller)),
        ),
      );
}

class _GatePainter extends CustomPainter {
  _GatePainter(this.breath) : super(repaint: breath);

  final Animation<double> breath;

  static const Color _surface = Color(0xFF17171A);
  static const Color _rim = Color(0x24FFFFFF);
  static const Radius _corner = Radius.circular(12);
  static const double _markSide = 26;
  static const double _punchRadius = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndRadius(Offset.zero & size, _corner);
    final punch = Offset(size.width, size.height * 0.3);
    final glow = 0.5 + 0.5 * math.sin(breath.value * 2 * math.pi);
    canvas
      ..drawRRect(card, Paint()..color = _surface)
      ..drawRRect(
        card.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _rim,
      )
      ..drawPath(
        nexaMarkPath(
          Rect.fromCenter(
            center: size.center(Offset.zero),
            width: _markSide,
            height: _markSide,
          ),
        ),
        Paint()..color = AppColors.brand,
      )
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawCircle(
        punch,
        _punchRadius,
        Paint()..color = AppColors.brand.withValues(alpha: 0.12 + 0.5 * glow),
      )
      ..drawCircle(
        punch,
        _punchRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = AppColors.brand,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GatePainter old) => old.breath != breath;
}
