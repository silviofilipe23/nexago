import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import 'spot_atoms.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_recess.dart';

/// Quem já está dentro da vaga: um disco claro, igual nos dois temas, com a
/// foto ou as iniciais.
class SpotDisc extends StatelessWidget {
  const SpotDisc({
    super.key,
    required this.seat,
    required this.size,
    this.isLitFromRight = false,
    this.light = AppColors.brand,
    this.lightFrom = fromRight,
    this.hasEntrance = true,
    this.isFlat = false,
  });

  final RegistrationSpotSeat seat;
  final double size;

  /// O lugar aceso ao lado bate na borda do disco.
  final bool isLitFromRight;

  /// A cor dessa luz.
  final Color light;

  /// De onde ela bate, contado do meio do disco.
  final Alignment lightFrom;

  static const Alignment fromRight = Alignment(1.15, 0.03);

  /// O disco pousa ao aparecer. Sem isto ele já nasce no lugar.
  final bool hasEntrance;

  /// Encostado no fundo, com a sombra curta.
  final bool isFlat;

  static const double _rim = 6;
  static const double _drop = 14;
  static const double _grow = 0.09;

  @override
  Widget build(BuildContext context) {
    final faceSize = size - _rim * 2;
    final initials = SpotInitials(seat.initials, discSize: size);
    final photoUrl = seat.photoUrl;
    final disc = DecoratedBox(
      decoration: _rimDecoration(SpotPalette.of(context)),
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: _Reflection(
                isLit: isLitFromRight,
                color: light,
                from: lightFrom,
              ),
            ),
            CustomPaint(
              painter: const _FacePainter(),
              child: SizedBox.square(
                dimension: faceSize,
                child: photoUrl == null
                    ? initials
                    : SpotPortrait(
                        url: photoUrl,
                        size: faceSize,
                        fallback: initials,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!hasEntrance) return disc;
    return SpotEntrance(
      duration: SpotLook.land,
      builder: (_, t, child) => Transform.translate(
        offset: Offset(0, -_drop * (1 - t)),
        child: Transform.scale(scale: 1 + _grow * (1 - t), child: child),
      ),
      child: disc,
    );
  }

  BoxDecoration _rimDecoration(SpotPalette palette) => BoxDecoration(
    shape: BoxShape.circle,
    gradient: const LinearGradient(
      begin: Alignment(-0.42, -0.91),
      end: Alignment(0.42, 0.91),
      stops: [0, 0.56, 1],
      colors: [Color(0xFFFFFFFF), Color(0xFFC9C9D0), Color(0xFF9C9CA6)],
    ),
    boxShadow: [
      if (!isFlat)
        BoxShadow(
          color: palette.discShadow,
          offset: const Offset(0, 12),
          blurRadius: 18,
        ),
      BoxShadow(
        color: palette.discShadow,
        offset: const Offset(0, 2),
        blurRadius: 3,
      ),
    ],
  );
}

/// A luz do lugar aceso na borda do disco.
class _Reflection extends StatelessWidget {
  const _Reflection({
    required this.isLit,
    required this.color,
    required this.from,
  });

  final bool isLit;
  final Color color;
  final Alignment from;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: isLit ? 1 : 0,
    duration: SpotLook.motion(context, SpotLook.light),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: from,
          radius: 0.62,
          colors: [color.withValues(alpha: 0.95), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _FacePainter extends CustomPainter {
  const _FacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.42, -0.91),
          end: Alignment(0.42, 0.91),
          stops: [0, 0.62],
          colors: [Color(0xFFD9D9DF), Color(0xFFF4F4F7)],
        ).createShader(rect),
    );
    paintInnerShade(
      canvas,
      Path()..addOval(rect),
      color: AppColors.black.withValues(alpha: 0.20),
      offset: const Offset(0, 2),
      blur: 4,
    );
  }

  @override
  bool shouldRepaint(_FacePainter old) => false;
}

/// Iniciais gravadas no disco: acompanham o tamanho dele, e não o da fonte do
/// sistema.
class SpotInitials extends StatelessWidget {
  const SpotInitials(
    this.initials, {
    super.key,
    required this.discSize,
    this.color = const Color(0xFF141416),
  });

  final String initials;
  final double discSize;
  final Color color;

  static const double _share = 0.344;
  static const double _tracking = -0.04;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      initials,
      maxLines: 1,
      textScaler: TextScaler.noScaling,
      style: AppTypography.soraRegular(
        fontSize: discSize * _share,
        fontWeight: FontWeight.w800,
        letterSpacing: discSize * _share * _tracking,
        color: color,
        height: 1.2,
      ),
    ),
  );
}
