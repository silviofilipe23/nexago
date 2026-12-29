import 'package:flutter/material.dart';

import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import 'waiting_ring_look.dart';

/// O encaixe cavado no estojo: a calha, o prato do anel e a plaquinha, numa
/// forma só. No aceite ele se abre num lugar para os dois.
class WaitingRingBed extends StatelessWidget {
  const WaitingRingBed({
    super.key,
    required this.light,
    required this.plate,
    required this.isPlateLit,
    required this.isJoined,
  });

  /// O meio do prato.
  final Color light;

  /// Onde a plaquinha fica; `null` sem ela.
  final Rect? plate;

  /// Com pouco tempo a plaquinha acende inteira.
  final bool isPlateLit;
  final bool isJoined;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: isJoined ? 1 : 0),
      duration: SpotLook.motion(context, WaitingRingLook.move),
      curve: SpotLook.curve,
      builder: (_, t, _) => CustomPaint(
        size: WaitingRingPlan.size,
        painter: _BedPainter(
          palette: palette,
          light: light,
          plate: plate,
          plateColor: isPlateLit ? PartnerSeatLook.amber : null,
          joined: t,
        ),
      ),
    );
  }
}

class _BedPainter extends CustomPainter {
  const _BedPainter({
    required this.palette,
    required this.light,
    required this.plate,
    required this.plateColor,
    required this.joined,
  });

  final SpotPalette palette;
  final Color light;
  final Rect? plate;
  final Color? plateColor;

  /// De 0, com o prato saltando da calha, a 1, com um lugar só.
  final double joined;

  static const Rect _track = Rect.fromLTWH(16, 38, 223, 130);
  static const Rect _trackJoined = Rect.fromLTWH(18, 11, 322, 184);
  static final Rect _dish = Rect.fromCircle(
    center: WaitingRingPlan.seat,
    radius: 103,
  );
  static final Rect _dishJoined = Rect.fromCircle(
    center: const Offset(248, WaitingRingPlan.centerY),
    radius: 91.7,
  );
  static const Offset _lightDrop = Offset(0, 1.5);
  static const Offset _shadeRise = Offset(0, -1);

  @override
  void paint(Canvas canvas, Size size) {
    final track = Rect.lerp(_track, _trackJoined, joined)!;
    final dish = Rect.lerp(_dish, _dishJoined, joined)!;
    var shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(_pill(track)),
      Path()..addOval(dish),
    );
    final plate = this.plate;
    if (plate != null) {
      shape = Path.combine(
        PathOperation.union,
        shape,
        Path()..addRRect(_pill(plate)),
      );
    }
    canvas
      ..drawPath(shape.shift(_shadeRise), Paint()..color = palette.recessRing)
      ..drawPath(shape.shift(_lightDrop), Paint()..color = palette.recessLight)
      ..drawPath(shape, Paint()..color = palette.recess)
      ..drawOval(
        dish,
        Paint()
          ..shader = RadialGradient(
            colors: [light, palette.recess],
          ).createShader(dish),
      );
    if (!palette.isDark) _shade(canvas, shape);
    final lit = plateColor;
    if (plate != null) {
      canvas.drawRRect(_pill(plate), Paint()..color = lit ?? palette.recess);
    }
  }

  /// No claro o fundo bege só parece cavado com a sombra da borda.
  void _shade(Canvas canvas, Path shape) => paintInnerShade(
    canvas,
    shape,
    color: palette.recessShade,
    offset: const Offset(0, 5),
    blur: 10,
  );

  static RRect _pill(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.palette.isDark != palette.isDark ||
      old.light != light ||
      old.plate != plate ||
      old.plateColor != plateColor ||
      old.joined != joined;
}
