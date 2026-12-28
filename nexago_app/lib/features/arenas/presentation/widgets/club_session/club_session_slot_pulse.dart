import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';

/// O anel que se abre em volta de "Sua vaga", respira e volta.
///
/// Entre um pulso e outro nenhum quadro é pedido: a tela fica aberta por
/// bastante tempo e um `repeat` manteria a GPU acordada à toa.
class ClubSessionSlotPulse extends StatefulWidget {
  const ClubSessionSlotPulse({super.key});

  @override
  State<ClubSessionSlotPulse> createState() => _ClubSessionSlotPulseState();
}

class _ClubSessionSlotPulseState extends State<ClubSessionSlotPulse>
    with SingleTickerProviderStateMixin {
  static const _pulse = Duration(milliseconds: 1540);
  static const _rest = Duration(milliseconds: 660);

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _pulse)
        ..addStatusListener(_onStatus);
  late final Animation<double> _spread = CurvedAnimation(
    parent: _controller,
    curve: const Cubic(0.2, 0.6, 0.3, 1),
  );
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _timer?.cancel();
    _timer = Timer(_rest, () => _controller.forward(from: 0));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _PulsePainter(_spread)),
      );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.spread) : super(repaint: spread);

  final Animation<double> spread;

  @override
  void paint(Canvas canvas, Size size) {
    final t = spread.value;
    if (t >= 1) return;
    final scale = 1 + 0.32 * t;
    canvas.drawCircle(
      size.center(Offset.zero),
      (size.width / 2 + 1) * scale,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scale
        ..color = AppColors.brand.withValues(alpha: 0.75 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.spread != spread;
}
