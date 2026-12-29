import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_spot/registration_spot_athlete.dart';
import 'spot_atoms.dart';
import 'spot_disc.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';
import 'spot_photo.dart';
import 'spot_recess.dart';

/// Um lugar por preencher, aceso com a luz da capa.
///
/// [isHeld] mostra como ele fica guardado: apagado, com a borda tracejada.
class SpotWell extends StatelessWidget {
  const SpotWell({
    super.key,
    required this.cover,
    required this.size,
    this.occupant,
    this.isHeld = false,
    this.isBusy = false,
    this.isSmall = false,
    this.order = 0,
  });

  final SpotCover cover;
  final double size;

  /// No convite, quem vai sentar aqui.
  final RegistrationSpotAthlete? occupant;
  final bool isHeld;
  final bool isBusy;

  /// Um de vários no mesmo encaixe.
  final bool isSmall;

  /// Vez de acender, da esquerda para a direita.
  final int order;

  static const Duration _wait = Duration(milliseconds: 200);
  static const Duration _step = Duration(milliseconds: 90);
  static const Duration _light = Duration(milliseconds: 420);
  static const double _dim = 0.15;
  static const double _spinnerStroke = 3.5;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        _Fade(
          isShown: !isHeld,
          child: SpotEntrance(
            duration: _light,
            delay: _wait + _step * order,
            builder: (_, t, child) =>
                Opacity(opacity: _dim + (1 - _dim) * t, child: child),
            child: SpotLitHole(cover: cover, size: size, isSmall: isSmall),
          ),
        ),
        _Fade(
          isShown: isHeld,
          child: CustomPaint(
            size: Size.square(size),
            painter: _HeldPainter(SpotPalette.of(context).pending),
          ),
        ),
        if (isBusy)
          SpotSpinner(
            size: size,
            stroke: _spinnerStroke,
            color: AppColors.white,
            sweep: 0.21,
          ),
        ..._content(context),
      ],
    ),
  );

  List<Widget> _content(BuildContext context) {
    final guest = occupant;
    if (guest != null) return [_Occupant(guest: guest, size: size)];
    final mark = size * (isSmall ? 0.42 : 0.35);
    return [
      _Fade(
        isShown: !isHeld,
        child: SpotIcon(
          SpotGlyph.plus,
          size: mark,
          color: AppColors.white,
          stroke: isSmall ? 2.6 : 2.2,
        ),
      ),
      _Fade(
        isShown: isHeld,
        child: SpotIcon(
          SpotGlyph.bookmark,
          size: size * 0.3,
          color: SpotPalette.of(context).pending,
          stroke: 2,
        ),
      ),
    ];
  }
}

/// A foto do atleta que ainda não sentou fica na luz do lugar; sem foto, as
/// iniciais.
class _Occupant extends StatelessWidget {
  const _Occupant({required this.guest, required this.size});

  final RegistrationSpotAthlete guest;
  final double size;

  static const double _inset = 5;
  static const double _presence = 0.82;

  @override
  Widget build(BuildContext context) {
    final initials = SpotInitials(
      guest.initials,
      discSize: size,
      color: AppColors.white,
    );
    final photoUrl = guest.photoUrl;
    if (photoUrl == null) return initials;
    return Opacity(
      opacity: _presence,
      child: SpotPortrait(
        url: photoUrl,
        size: size - _inset * 2,
        fallback: initials,
      ),
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({required this.isShown, required this.child});

  final bool isShown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: isShown ? 1 : 0,
    duration: SpotLook.motion(context, SpotLook.light),
    curve: SpotLook.curve,
    child: child,
  );
}

/// O buraco aceso: a luz da capa, o fundo que escurece para as marcas brancas
/// e a borda laranja.
class SpotLitHole extends StatelessWidget {
  const SpotLitHole({
    super.key,
    required this.cover,
    required this.size,
    this.isSmall = false,
  });

  final SpotCover cover;
  final double size;
  final bool isSmall;

  static const Color ring = Color(0xFFFF8A4A);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFF7A2A00),
      boxShadow: [
        BoxShadow(
          color: AppColors.brand.withValues(alpha: isSmall ? 0.50 : 0.55),
          blurRadius: isSmall ? 18 : 30,
        ),
      ],
    ),
    child: CustomPaint(
      foregroundPainter: _HolePainter(isSmall: isSmall),
      child: SpotLight(cover: cover, size: size),
    ),
  );
}

class _HolePainter extends CustomPainter {
  const _HolePainter({required this.isSmall});

  final bool isSmall;

  static const _shade = RadialGradient(
    stops: [0, 0.5, 1],
    colors: [Color(0x759A2F00), Color(0x528A2800), Color(0x4D3C0E00)],
  );
  static const _smallShade = RadialGradient(
    stops: [0, 1],
    colors: [Color(0x998C2400), Color(0x595A1600)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final width = isSmall ? 2.0 : 2.5;
    canvas.drawOval(
      rect,
      Paint()..shader = (isSmall ? _smallShade : _shade).createShader(rect),
    );
    paintInnerShade(
      canvas,
      Path()..addOval(rect),
      color: AppColors.black.withValues(alpha: 0.5),
      offset: Offset(0, isSmall ? 6 : 10),
      blur: isSmall ? 10 : 18,
    );
    canvas.drawOval(
      rect.deflate(width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = SpotLitHole.ring,
    );
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.isSmall != isSmall;
}

class _HeldPainter extends CustomPainter {
  const _HeldPainter(this.color);

  final Color color;

  static const double _width = 2.5;

  @override
  void paint(Canvas canvas, Size size) => paintDashedCircle(
    canvas,
    size.center(Offset.zero),
    size.width / 2 - _width,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round,
    dash: 8.2,
    gap: 5,
  );

  @override
  bool shouldRepaint(_HeldPainter old) => old.color != color;
}
