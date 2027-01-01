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
import 'onboarding_credential_plastic.dart';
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

  late final OnboardingCredentialPlastic _plastic =
      OnboardingCredentialPlastic(tones);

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
    final outline = _outlineFor(motion, shape);
    _plastic.paintBody(
      canvas,
      outline: outline,
      height: shape.height,
      slot: _slotAt(shape, dy: 1.5),
      slotOpen: shape.slot,
      film: Rect.fromLTWH(78, 148 - 128 * shape.reveal, 328, 328),
      turn: motion.tilt.y,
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
    _plastic.paintLight(
      canvas,
      outline: outline,
      tilt: motion.tilt,
      light: motion.light,
    );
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
}
