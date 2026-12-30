import 'package:flutter/material.dart';

import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import 'wallet_glyphs.dart';
import 'wallet_look.dart';

/// A peça do cartão, sem nada escrito: o material, o relevo e a luz da fenda.
class WalletCardBody extends StatelessWidget {
  const WalletCardBody({
    super.key,
    required this.material,
    required this.glow,
    required this.child,
  });

  final WalletMaterial material;

  /// A luz da fenda; transparente com a tela apagada.
  final Color glow;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: glow),
    duration: SpotLook.motion(context, WalletLook.slide),
    builder: (_, glow, child) => CustomPaint(
      painter: _BodyPainter(material, glow ?? this.glow),
      child: child,
    ),
    child: child,
  );
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter(this.material, this.glow);

  final WalletMaterial material;
  final Color glow;

  static const int _waves = 17;
  static const double _waveStep = 29;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      bounds,
      const Radius.circular(WalletLook.cardRadius),
    );
    canvas
      ..drawRRect(
        shape.shift(const Offset(0, -10)),
        Paint()
          ..color = const Color(0x73000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..save()
      ..clipRRect(shape)
      ..drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-0.34, -1),
            end: const Alignment(0.34, 1),
            colors: material.face,
            stops: WalletMaterial.stops,
          ).createShader(bounds),
      );
    _shine(canvas, bounds);
    _waveLines(canvas, size);
    _reflection(canvas, size);
    canvas
      ..restore()
      ..drawRRect(
        shape.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = material.ring,
      )
      ..drawRRect(
        shape.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [material.edge, material.edge.withValues(alpha: 0)],
            stops: const [0, 0.08],
          ).createShader(bounds),
      );
  }

  void _shine(Canvas canvas, Rect bounds) => canvas.drawRect(
    bounds,
    Paint()
      ..shader = LinearGradient(
        begin: const Alignment(-1, -0.5),
        end: const Alignment(1, 0.5),
        colors: [
          material.shine.withValues(alpha: 0),
          material.shine,
          material.shine.withValues(alpha: 0),
        ],
        stops: const [0.30, 0.44, 0.58],
      ).createShader(bounds),
  );

  void _waveLines(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < _waves; i++) {
      final y = 14 + i * _waveStep;
      final a = 9.0 + (i % 3) * 5;
      path
        ..moveTo(-10, y)
        ..cubicTo(50, y - a, 100, y + a, 170, y)
        ..cubicTo(240, y - a, 290, y - a, 370, y + a / 2)
        ..cubicTo(410, y + a, 450, y, size.width + 10, y - a / 2);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = material.engraving,
    );
  }

  void _reflection(Canvas canvas, Size size) {
    if (material.reflection == 0 || glow.a == 0) return;
    final tone = glow.withValues(alpha: material.reflection);
    const rx = 260.0;
    const ry = 90.0;
    canvas
      ..save()
      ..translate(size.width / 2, 0)
      ..scale(1, ry / rx)
      ..drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(
            colors: [tone, tone.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.material != material || old.glow != glow;
}

/// O ícone do meio, no canto do cartão.
class WalletCardMark extends StatelessWidget {
  const WalletCardMark(
    this.card, {
    super.key,
    required this.color,
    this.size = 25,
  });

  final WalletCard card;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => switch (card) {
    WalletCard.pix => WalletPixMark(size: size),
    WalletCard.card => WalletIcon(
      WalletGlyph.card,
      size: size - 2,
      color: color,
    ),
    WalletCard.free => WalletIcon(WalletGlyph.star, size: size, color: color),
  };
}

/// A marca verde de quem já pagou.
class WalletCheckBadge extends StatelessWidget {
  const WalletCheckBadge({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: WalletLook.green,
    ),
    child: SpotIcon(
      SpotGlyph.check,
      size: size * 0.6,
      color: WalletLook.onGreen,
      stroke: 3.4,
    ),
  );
}
