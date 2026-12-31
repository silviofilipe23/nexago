import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_models.dart';
import '../registration_spot/spot_photo.dart';
import 'credential_look.dart';

/// Encolhe de leve sob o dedo.
class CredentialPressable extends StatefulWidget {
  const CredentialPressable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.isSelected,
  });

  /// Lido no lugar do que está dentro.
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  /// Só para opções de uma escolha.
  final bool? isSelected;

  @override
  State<CredentialPressable> createState() => _CredentialPressableState();
}

class _CredentialPressableState extends State<CredentialPressable> {
  static const double _pressed = 0.96;
  static const Duration _time = Duration(milliseconds: 160);

  bool _isDown = false;

  void _set(bool isDown) {
    if (widget.onTap != null) setState(() => _isDown = isDown);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onTap != null,
    selected: widget.isSelected,
    label: widget.label,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: _isDown ? _pressed : 1,
        duration: CredentialLook.motion(context, _time),
        curve: CredentialLook.curve,
        child: widget.child,
      ),
    ),
  );
}

/// A pessoa num disco: a foto ou, sem ela, as iniciais.
class CredentialAvatar extends StatelessWidget {
  const CredentialAvatar({
    super.key,
    required this.person,
    required this.size,
    this.fill = CredentialLook.disc,
    this.ink = CredentialLook.ink,
    this.border,
    this.showsPhoto = true,
  });

  /// Nulo no lugar aberto.
  final CredentialPerson? person;
  final double size;
  final List<Color> fill;
  final Color ink;
  final BoxBorder? border;
  final bool showsPhoto;

  static const double _initialsPart = 0.325;
  static const double _minInitials = 11;

  @override
  Widget build(BuildContext context) {
    final photo = person?.photoUrl?.trim() ?? '';
    final initials = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fill.length > 1 ? fill : [fill.first, fill.first],
        ),
      ),
      child: Text(
        person == null ? '?' : person!.initials,
        textScaler: TextScaler.noScaling,
        style: CredentialLook.sora(
          (size * _initialsPart).clamp(_minInitials, double.infinity),
          weight: FontWeight.w800,
          color: ink,
          line: size * _initialsPart * 1.2,
        ),
      ),
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: border,
        ),
        child: photo.isEmpty || !showsPhoto
            ? initials
            : SpotPortrait(url: photo, size: size, fallback: initials),
      ),
    );
  }
}

/// O reflexo que atravessa o plástico: [position] diz onde ele está.
class CredentialGlare extends StatelessWidget {
  const CredentialGlare({
    super.key,
    required this.position,
    required this.colors,
    required this.stops,
    this.direction = 1,
  });

  final ValueListenable<double> position;
  final List<Color> colors;
  final List<double> stops;

  /// -1 no verso, onde a luz corre ao contrário.
  final double direction;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _GlarePainter(this), size: Size.infinite),
  );
}

class _GlarePainter extends CustomPainter {
  _GlarePainter(this.glare) : super(repaint: glare.position);

  final CredentialGlare glare;

  static const double _bleed = 250;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTRB(
      -_bleed,
      -60,
      size.width + _bleed,
      size.height + 60,
    );
    final shift = Offset(glare.position.value * glare.direction, 0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-1, -0.62),
          end: const Alignment(1, 0.62),
          colors: glare.colors,
          stops: glare.stops,
        ).createShader(area.shift(shift)),
    );
  }

  @override
  bool shouldRepaint(_GlarePainter old) => old.glare != glare;
}
