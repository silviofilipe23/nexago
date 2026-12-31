import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../../../../../../core/brand/nexa_mark.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../auth/domain/credential_motion.dart';
import '../../../../../auth/domain/credential_pose.dart';
import '../../../../../auth/domain/credential_progress.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_punch_painter.dart';
import '../../../domain/onboarding_credential_motion.dart';
import '../../../domain/onboarding_credential_shape.dart';
import 'onboarding_credential_identity.dart';
import 'onboarding_credential_text.dart';
import 'onboarding_credential_tones.dart';

/// A peça de frente, em pontos dela mesma: espessura, face com luz, picotes e
/// o que está escrito.
class OnboardingCredentialFace {
  OnboardingCredentialFace({required this.content, required this.tones})
      : text = OnboardingCredentialText(content, tones);

  final OnboardingCredentialContent content;
  final OnboardingCredentialTones tones;
  final OnboardingCredentialText text;

  late final OnboardingCredentialIdentity _identity =
      OnboardingCredentialIdentity(
    text: text,
    tones: tones,
    photo: content.photo,
    isComplete: content.isComplete,
  );

  void dispose() => text.dispose();

  static final Rect _bounds = Offset.zero & OnboardingCredentialCard.size;
  static const Rect _slot = Rect.fromLTWH(126, 16, 60, 12);

  /// A espessura é uma pilha de lâminas: casca, miolo, casca.
  static const int _sheets = 8;
  static const double _sheetGap = 1.9;

  Path? _outline;
  List<double>? _outlineKey;

  /// [identityOpacity]: nome, disco e "Conta criada" somem quando a peça vira
  /// faixa. [badge]: o convite para trocar a foto na peça inteira.
  void paint(
    Canvas canvas,
    OnboardingCredentialMotion motion, {
    required OnboardingCredentialShape shape,
    required double identityOpacity,
    required double badge,
  }) {
    final tilt = motion.tilt;
    final body = Rect.fromLTWH(0, 0, _bounds.width, shape.height);
    final outline = _outlineFor(motion, shape);
    _paintEdge(canvas, outline);
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          colors: tones.face,
          stops: const [0, 0.42, 1],
          begin: Alignment.topLeft,
          end: const Alignment(0.4, 1),
        ).createShader(body),
    );
    canvas
      ..save()
      ..clipPath(outline);
    _paintFilm(canvas, tilt.y, shape.reveal);
    canvas
      ..drawLine(
        const Offset(28, 1.2),
        const Offset(284, 1.2),
        Paint()
          ..strokeWidth = 1.4
          ..color = tones.topLight,
      )
      ..drawRRect(
        _slotAt(shape, dy: 1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * shape.slot
          ..color = tones.palette.slotLip.withValues(
            alpha: tones.palette.slotLip.a * shape.slot,
          ),
      )
      ..restore()
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            colors: tones.rim,
            stops: const [0, 0.35, 1],
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
          ).createShader(body),
      );
    if (shape.mark > 0) {
      canvas.drawPath(
        nexaMarkPath(
          Rect.fromLTWH(
            24,
            credentialLerp(22, 13, credentialUnit(shape.reveal)),
            30 * shape.mark,
            30 * shape.mark,
          ),
        ),
        Paint()..color = AppColors.brand,
      );
    }
    _paintPunches(canvas, motion, shape);
    // Embaixo do texto: no tema claro a luz por cima apagaria o nome.
    canvas
      ..save()
      ..clipPath(outline);
    _paintLight(canvas, motion);
    canvas.restore();
    _identity
      ..paintFull(
        canvas,
        opacity: identityOpacity,
        photoIn: motion.photo,
        badge: badge,
      )
      ..paintProfile(
        canvas,
        shape,
        // Só com a peça quase no lugar: antes o nome cruzaria as linhas.
        opacity: credentialUnit(shape.reveal * 2 - 1),
        photoIn: motion.photo,
      );
    _paintRows(canvas, motion, shape);
  }

  static RRect _slotAt(OnboardingCredentialShape shape, {double dy = 0}) =>
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: _slot.center.translate(0, dy),
          width: _slot.width * shape.slot,
          height: _slot.height * shape.slot,
        ),
        const Radius.circular(6),
      );

  /// O contorno com a fenda e o que já foi picotado: furo de verdade, vê-se o
  /// fundo por ele.
  Path _outlineFor(
    OnboardingCredentialMotion motion,
    OnboardingCredentialShape shape,
  ) {
    final key = [
      shape.reveal,
      shape.tuck,
      for (final field in OnboardingCredentialField.values)
        _cutOf(field, motion),
    ];
    final cached = _outline;
    if (cached != null && listEquals(_outlineKey, key)) return cached;
    final holes = Path();
    if (shape.slot > 0) holes.addRRect(_slotAt(shape));
    for (final field in OnboardingCredentialField.values) {
      final cut = _cutOf(field, motion);
      if (cut <= 0) continue;
      holes.addOval(
        Rect.fromCircle(
          center: shape.punchOf(field),
          radius: shape.punchRadius * cut,
        ),
      );
    }
    _outlineKey = key;
    return _outline = Path.combine(
      PathOperation.difference,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, _bounds.width, shape.height),
            Radius.circular(shape.radius),
          ),
        ),
      holes,
    );
  }

  /// Tamanho do furo: 0 com o picote inteiro.
  double _cutOf(
    OnboardingCredentialField field,
    OnboardingCredentialMotion motion,
  ) {
    if (field == OnboardingCredentialField.account) return 1;
    if (!content.isFilled(field)) return 0;
    return 0.4 + 0.6 * (motion.cut(field) ?? 1);
  }

  void _paintEdge(Canvas canvas, Path outline) {
    for (var sheet = _sheets; sheet > 0; sheet--) {
      final isShell = sheet == 1 || sheet == _sheets;
      canvas
        ..save()
        ..transform(
          Matrix4.translationValues(0, 0, -_sheetGap * sheet).storage,
        )
        ..drawPath(
          outline,
          Paint()..color = isShell ? tones.palette.shell : AppColors.brand,
        )
        ..restore();
    }
  }

  /// O N vazado de película, que acende conforme a peça vira.
  void _paintFilm(Canvas canvas, double turn, double reveal) {
    final box = Rect.fromLTWH(78, 148 - 128 * reveal, 328, 328);
    final mark = nexaMarkPath(box);
    final slide = (-(turn + 17) * 11 - 60) * box.width / 400;
    Shader shader(List<Color> colors, List<double> stops) => LinearGradient(
          colors: colors,
          stops: stops,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(box.translate(slide, slide));
    canvas
      ..drawPath(
        mark,
        Paint()..shader = shader(tones.film, const [0, 0.4, 0.5, 0.6, 1]),
      )
      ..drawPath(
        mark,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..shader = shader(tones.filmLine, const [0, 0.38, 0.5, 0.62, 1]),
      );
  }

  void _paintPunches(
    Canvas canvas,
    OnboardingCredentialMotion motion,
    OnboardingCredentialShape shape,
  ) {
    canvas
      ..save()
      // Os furos ficam na borda: só a metade de dentro é da peça.
      ..clipRect(_bounds);
    for (final field in OnboardingCredentialField.values) {
      final center = shape.punchOf(field);
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        // O picote é o da credencial da abertura, menor.
        ..scale(shape.punchRadius / CredentialStage.punchRadius);
      void paint(
        CredentialPunch punch, {
        double outline = 0,
        double glow = 0,
        double scale = 1,
      }) =>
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
      final cut = _cutOf(field, motion);
      if (cut > 0) {
        paint(CredentialPunch.done, scale: cut);
      } else {
        final lit = motion.litOf(field, next: content.next);
        paint(CredentialPunch.pending, outline: 1 - lit);
        paint(
          CredentialPunch.active,
          outline: lit,
          glow: 0.38 * motion.breath,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintRows(
    Canvas canvas,
    OnboardingCredentialMotion motion,
    OnboardingCredentialShape shape,
  ) {
    for (final MapEntry(key: field, value: label) in text.labels.entries) {
      // No passo 3 a linha do perfil é a própria foto com o nome.
      final opacity = field == OnboardingCredentialField.profile
          ? credentialUnit(1 - shape.reveal * 3)
          : credentialUnit(1 - shape.tuck * shape.reveal * 2.4);
      if (opacity <= 0) continue;
      final fades = opacity < 1;
      if (fades) {
        canvas.saveLayer(
          _bounds,
          Paint()..color = AppColors.black.withValues(alpha: opacity),
        );
      }
      _paintRow(canvas, motion, shape.rowOf(field), field, label);
      if (fades) canvas.restore();
    }
  }

  void _paintRow(
    Canvas canvas,
    OnboardingCredentialMotion motion,
    OnboardingCredentialRow row,
    OnboardingCredentialField field,
    TextPainter label,
  ) {
    final value = text.values[field];
    canvas
      ..save()
      ..translate(row.label, row.middle)
      ..scale(row.scale);
    _paintCentered(canvas, label, 0, -4);
    canvas
      ..restore()
      ..save()
      ..translate(row.value - 4 * row.scale, row.middle)
      ..scale(row.scale);
    _paintPencil(canvas, field, row.scale, isFilled: value != null);
    if (value != null) {
      final shown =
          motion.cut(field) == null ? 1.0 : motion.writtenOf(field);
      canvas.clipRect(
        Rect.fromLTWH(
          0,
          -24,
          4 + (value.width + 4) * shown,
          34,
        ),
      );
      _paintCentered(canvas, value, 4, -6);
    }
    canvas.restore();
  }

  static void _paintCentered(
    Canvas canvas,
    TextPainter painter,
    double left,
    double middle,
  ) =>
      painter.paint(canvas, Offset(left, middle - painter.height / 2));

  /// A linha a lápis onde o campo vai ser escrito.
  void _paintPencil(
    Canvas canvas,
    OnboardingCredentialField field,
    double scale, {
    required bool isFilled,
  }) {
    final line = _pencil[field];
    if (line == null) return;
    final color = tones.palette.pending;
    final opacity = isFilled ? 0.3 : 0.8;
    canvas
      ..save()
      // Na peça do passo 3 a linha é mais curta: há menos lugar.
      ..clipRect(
        Rect.fromLTWH(-4, -8, credentialLerp(0, 190, scale * 0.95 + 0.05), 24),
      )
      ..translate(0, 2)
      ..drawPath(line, _stroke(color.withValues(alpha: opacity), 1.2))
      ..translate(1.5, 0.9)
      ..drawPath(line, _stroke(color.withValues(alpha: opacity * 0.45), 0.7))
      ..restore();
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width
    ..color = color;

  static final Map<OnboardingCredentialField, Path> _pencil = {
    OnboardingCredentialField.sport: Path()
      ..moveTo(1, 4.2)
      ..cubicTo(24, 3.1, 47, 4.9, 78, 3.8)
      ..cubicTo(109, 2.7, 139, 4.6, 181, 3.4),
    OnboardingCredentialField.level: Path()
      ..moveTo(1, 3.6)
      ..cubicTo(31, 4.7, 62, 3.2, 96, 4.1)
      ..cubicTo(130, 5, 151, 3.3, 180, 4.3),
    OnboardingCredentialField.profile: Path()
      ..moveTo(1.5, 4)
      ..cubicTo(38, 3.2, 71, 4.8, 104, 3.7)
      ..cubicTo(137, 2.6, 158, 4.5, 181, 3.8),
  };

  /// A luz que anda pela peça quando ela vira ou o dedo passa.
  void _paintLight(Canvas canvas, OnboardingCredentialMotion motion) {
    final tilt = motion.tilt;
    final light = motion.light;
    final center = Offset(
      156 - tilt.y * 9 - 246 + light.x,
      120 + tilt.x * 8 - 90 + light.y,
    );
    final spot = Rect.fromCircle(center: center, radius: 300);
    canvas.drawRect(
      _bounds,
      Paint()
        ..shader = RadialGradient(
          colors: tones.sheen,
          stops: const [0, 0.45, 1],
        ).createShader(spot),
    );
    const band = Rect.fromLTWH(-37, -380, 74, 760);
    canvas
      ..save()
      ..translate(77 - (tilt.y + 17) * 11 + 60, 220)
      ..rotate(24 * math.pi / 180)
      ..drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: tones.band,
            stops: const [0, 0.45, 0.7, 1],
          ).createShader(band),
      )
      ..restore();
  }
}
