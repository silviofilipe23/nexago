import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/brand/nexa_mark.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_plastic.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import '../../../domain/login_credential_motion.dart';
import '../../../domain/login_credential_shape.dart';
import '../auth_loading_credential/credential_disc.dart';
import '../auth_loading_credential/credential_name.dart';
import '../auth_loading_credential/credential_punch_painter.dart';
import 'login_password_holes_painter.dart';

enum LoginField { email, password }

/// O que muda no desenho da peça fora do relógio dela.
typedef LoginCredentialMarks = ({
  LoginField? focus,
  bool emailFailed,
  bool passwordFailed,

  /// A senha aparece como furos, e não escrita.
  bool isPunched,
});

/// A credencial do login, em pontos dela: a frente, com as duas linhas para
/// preencher, e o verso de quem ainda vai ter a sua.
class LoginCredentialFace {
  LoginCredentialFace({
    required this.shape,
    required this.tones,
    required this.marks,
  });

  final LoginCredentialShape shape;
  final OnboardingCredentialTones tones;
  final LoginCredentialMarks marks;

  late final OnboardingCredentialPlastic _plastic =
      OnboardingCredentialPlastic(tones);
  late final TextPainter _backText = TextPainter(
    text: TextSpan(
      text: const CredentialIdentity().nameLines.join('\n'),
      style: credentialNameStyle(_backTextSize, tones.palette.text),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  Path? _outline;
  double? _outlineCut;

  void dispose() => _backText.dispose();

  static const double _backTextSize = 34;
  static const double _ringWidth = 1.6;

  static final RRect _slot = RRect.fromRectAndRadius(
    const Rect.fromLTWH(126, 16, 60, 12),
    const Radius.circular(6),
  );

  Rect get _film => Rect.fromLTWH(92, shape.height * 0.33, 328, 328);

  void paintFront(
    Canvas canvas,
    LoginCredentialMotion motion, {
    required ({double x, double y, double z}) tilt,
  }) {
    _paintBlank(canvas, motion, tilt: tilt, cut: motion.mailCut);
    _paintPunches(canvas, motion);
    _paintLines(canvas);
    if (marks.isPunched) {
      paintLoginPasswordHoles(
        canvas,
        motion,
        input: shape.passwordInput,
        tones: tones,
        hasFailed: marks.passwordFailed,
      );
    }
  }

  void paintBack(
    Canvas canvas,
    LoginCredentialMotion motion, {
    required ({double x, double y, double z}) tilt,
  }) {
    _paintBlank(canvas, motion, tilt: tilt, cut: 0);
    _backText.paint(
      canvas,
      Offset(
        LoginCredentialShape.inset,
        shape.height - _backText.height - LoginCredentialShape.inset,
      ),
    );
  }

  /// O plástico com a marca e o disco, o que os dois lados têm.
  void _paintBlank(
    Canvas canvas,
    LoginCredentialMotion motion, {
    required ({double x, double y, double z}) tilt,
    required double cut,
  }) {
    final outline = _outlineWith(cut);
    _plastic
      ..paintBody(
        canvas,
        outline: outline,
        height: shape.height,
        slot: _slot.shift(const Offset(0, 1.5)),
        film: _film,
        turn: tilt.y,
      )
      ..paintLight(canvas, outline: outline, tilt: tilt, light: motion.light);
    canvas
      ..drawPath(
        nexaMarkPath(LoginCredentialShape.mark),
        Paint()..color = AppColors.brand,
      )
      ..save()
      ..translate(LoginCredentialShape.disc.left, LoginCredentialShape.disc.top)
      ..scale(LoginCredentialShape.disc.width / CredentialStage.discSide);
    CredentialDiscPainter(palette: tones.palette, ringWidth: _ringWidth)
        .paint(canvas, const Size.square(CredentialStage.discSide));
    canvas.restore();
  }

  /// O contorno com a fenda e o picote do e-mail: furo de verdade, vê-se o
  /// fundo por ele.
  Path _outlineWith(double cut) {
    final cached = _outline;
    if (cached != null && _outlineCut == cut) return cached;
    final holes = Path()..addRRect(_slot);
    if (cut > 0) {
      holes.addOval(
        Rect.fromCircle(
          center: shape.emailPunch,
          radius: LoginCredentialShape.punchRadius * cut,
        ),
      );
    }
    _outlineCut = cut;
    return _outline = Path.combine(
      PathOperation.difference,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            shape.bounds,
            const Radius.circular(LoginCredentialShape.radius),
          ),
        ),
      holes,
    );
  }

  void _paintPunches(Canvas canvas, LoginCredentialMotion motion) {
    canvas
      ..save()
      // Os furos ficam na borda: só a metade de dentro é da peça.
      ..clipRect(shape.bounds);
    final cut = motion.mailCut;
    _punch(canvas, shape.emailPunch, CredentialPunch.pending, 1 - cut);
    if (cut > 0) {
      _punch(canvas, shape.emailPunch, CredentialPunch.done, 0, scale: cut);
    }
    final seal = motion.seal;
    _punch(canvas, shape.passwordPunch, CredentialPunch.pending, 1 - seal);
    if (seal >= 0.995) {
      _punch(
        canvas,
        shape.passwordPunch,
        CredentialPunch.active,
        1,
        glow: 0.38 * motion.breath,
      );
    } else if (seal > 0) {
      canvas.drawArc(
        Rect.fromCircle(
          center: shape.passwordPunch,
          radius: LoginCredentialShape.punchRadius - 1,
        ),
        -math.pi / 2,
        // Só a metade de dentro aparece: é ela que enche.
        -math.pi * seal,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.4
          ..color = tones.palette.active,
      );
    }
    canvas.restore();
  }

  void _punch(
    Canvas canvas,
    Offset center,
    CredentialPunch punch,
    double outline, {
    double glow = 0,
    double scale = 1,
  }) {
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      // O picote é o da credencial da abertura, menor.
      ..scale(LoginCredentialShape.punchRadius / CredentialStage.punchRadius);
    paintCredentialPunch(
      canvas,
      center: Offset.zero,
      pose: (
        punch: punch,
        outlineOpacity: outline,
        glow: glow,
        scale: scale,
      ),
      palette: tones.palette,
      opacity: 1,
    );
    canvas.restore();
  }

  void _paintLines(Canvas canvas) {
    _line(
      canvas,
      shape.emailLine,
      isFocused: marks.focus == LoginField.email,
      hasFailed: marks.emailFailed,
    );
    _line(
      canvas,
      shape.passwordLine,
      isFocused: marks.focus == LoginField.password,
      hasFailed: marks.passwordFailed,
    );
  }

  void _line(
    Canvas canvas,
    Offset at, {
    required bool isFocused,
    required bool hasFailed,
  }) {
    final color = hasFailed
        ? tones.danger
        : isFocused
            ? AppColors.brand
            : tones.palette.pending;
    canvas.drawPath(
      _stroke.shift(at),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isFocused || hasFailed ? 2 : 1.2
        ..color = color,
    );
  }

  /// Um traço de caneta, não uma régua.
  static final Path _stroke = Path()
    ..moveTo(0, 0.6)
    ..cubicTo(44, -0.5, 88, 1.2, 134, 0.3)
    ..cubicTo(178, -0.6, 222, 1, LoginCredentialShape.lineWidth, 0);
}
