import 'package:flutter/material.dart';

import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import 'substitution_turn_look.dart';

/// O encaixe da dupla, cavado no tampo.
class SubstitutionTurnBed extends StatelessWidget {
  const SubstitutionTurnBed({super.key});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BedPainter(SpotPalette.of(context)));
}

class _BedPainter extends CustomPainter {
  const _BedPainter(this.palette);

  final SpotPalette palette;

  @override
  void paint(Canvas canvas, Size size) => _carve(
    canvas,
    palette,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        SubstitutionTurnPlan.bed,
        Radius.circular(SubstitutionTurnPlan.bed.height / 2),
      ),
    ),
  );

  @override
  bool shouldRepaint(_BedPainter old) => old.palette.isDark != palette.isDark;
}

/// O encaixe de baixo: o que se sabe da resposta e o anel, numa forma só.
class SubstitutionTurnRecess extends StatelessWidget {
  const SubstitutionTurnRecess({
    super.key,
    required this.isLit,
    required this.extra,
  });

  /// O anel aceso ilumina o fundo.
  final bool isLit;

  /// Quanto cresce com a fonte do aparelho.
  final double extra;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RecessPainter(
      SpotPalette.of(context),
      isLit: isLit,
      extra: extra,
    ),
  );
}

class _RecessPainter extends CustomPainter {
  const _RecessPainter(
    this.palette, {
    required this.isLit,
    required this.extra,
  });

  final SpotPalette palette;
  final bool isLit;
  final double extra;

  @override
  void paint(Canvas canvas, Size size) {
    const tongue = SubstitutionTurnPlan.tongue;
    final seat = Rect.fromCircle(
      center: SubstitutionTurnPlan.seat,
      radius: SubstitutionTurnPlan.seatRadius,
    );
    _carve(
      canvas,
      palette,
      Path.combine(
        PathOperation.union,
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              tongue.left,
              tongue.top,
              tongue.right,
              tongue.bottom + extra,
            ),
            const Radius.circular(SubstitutionTurnPlan.tongueRadius),
          ),
        ),
        Path()..addOval(seat),
      ),
    );
    if (!isLit) return;
    final light = SubstitutionTurnLook.ringBed(palette);
    canvas.drawOval(
      seat,
      Paint()
        ..shader = RadialGradient(
          stops: const [0.56, 1],
          colors: [light, light.withValues(alpha: 0)],
        ).createShader(seat),
    );
  }

  @override
  bool shouldRepaint(_RecessPainter old) =>
      old.palette.isDark != palette.isDark ||
      old.isLit != isLit ||
      old.extra != extra;
}

/// O buraco: um fio de luz embaixo, o fundo e a sombra da borda de cima.
void _carve(Canvas canvas, SpotPalette palette, Path path) {
  canvas
    ..drawPath(
      path.shift(const Offset(0, 1.5)),
      Paint()..color = palette.recessLight,
    )
    ..drawPath(path, Paint()..color = palette.recess);
  paintInnerShade(
    canvas,
    path,
    color: palette.recessShade,
    offset: const Offset(0, 3),
    blur: 8,
  );
}
