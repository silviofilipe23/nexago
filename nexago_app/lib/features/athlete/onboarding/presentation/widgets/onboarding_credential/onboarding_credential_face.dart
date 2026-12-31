import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../../core/brand/nexa_mark.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../auth/domain/credential_pose.dart';
import '../../../../../auth/domain/credential_progress.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_disc.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_punch_painter.dart';
import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_motion.dart';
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

  void dispose() => text.dispose();

  static final Rect _bounds = Offset.zero & OnboardingCredentialCard.size;
  static final RRect _body = RRect.fromRectAndRadius(
    _bounds,
    const Radius.circular(28),
  );
  static const Rect _slot = Rect.fromLTWH(126, 16, 60, 12);

  /// A espessura é uma pilha de lâminas: casca, miolo, casca.
  static const int _sheets = 8;
  static const double _sheetGap = 1.9;

  static const double _punchRadius = 15;

  /// O picote é o da credencial da abertura, menor.
  static const double _punchScale = _punchRadius / CredentialStage.punchRadius;

  /// O meio de cada linha, e do picote dela.
  static const Map<OnboardingCredentialField, double> _rows = {
    OnboardingCredentialField.account: 207,
    OnboardingCredentialField.sport: 250,
    OnboardingCredentialField.level: 293,
    OnboardingCredentialField.profile: 336,
  };

  Path? _outline;
  List<double>? _outlineCuts;

  /// [identityOpacity]: nome, disco e "Conta criada" somem quando a peça vira
  /// faixa.
  void paint(
    Canvas canvas,
    OnboardingCredentialMotion motion, {
    required double identityOpacity,
  }) {
    final tilt = motion.tilt;
    final outline = _outlineFor(motion);
    _paintEdge(canvas, outline);
    canvas.drawPath(
      outline,
      Paint()
        ..shader = LinearGradient(
          colors: tones.face,
          stops: const [0, 0.42, 1],
          begin: Alignment.topLeft,
          end: const Alignment(0.4, 1),
        ).createShader(_bounds),
    );
    canvas
      ..save()
      ..clipPath(outline);
    _paintFilm(canvas, tilt.y);
    canvas
      ..drawLine(
        const Offset(28, 1.2),
        const Offset(284, 1.2),
        Paint()
          ..strokeWidth = 1.4
          ..color = tones.topLight,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          _slot.translate(0, 1.5),
          const Radius.circular(6.5),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = tones.palette.slotLip,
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
          ).createShader(_bounds),
      )
      ..drawPath(
        nexaMarkPath(const Rect.fromLTWH(24, 22, 30, 30)),
        Paint()..color = AppColors.brand,
      );
    _paintPunches(canvas, motion);
    // Embaixo do texto: no tema claro a luz por cima apagaria o nome.
    canvas
      ..save()
      ..clipPath(outline);
    _paintLight(canvas, motion);
    canvas.restore();
    _paintIdentity(canvas, identityOpacity);
    _paintRows(canvas, motion);
  }

  /// O contorno com a fenda e o que já foi picotado: furo de verdade, vê-se o
  /// fundo por ele.
  Path _outlineFor(OnboardingCredentialMotion motion) {
    final cuts = [
      for (final field in OnboardingCredentialField.values)
        _cutOf(field, motion),
    ];
    final cached = _outline;
    final cachedCuts = _outlineCuts;
    if (cached != null &&
        cachedCuts != null &&
        Iterable<int>.generate(cuts.length)
            .every((i) => cachedCuts[i] == cuts[i])) {
      return cached;
    }
    final holes = Path()
      ..addRRect(RRect.fromRectAndRadius(_slot, const Radius.circular(6)));
    for (final field in OnboardingCredentialField.values) {
      final cut = cuts[field.index];
      if (cut <= 0) continue;
      holes.addOval(
        Rect.fromCircle(center: _punchOf(field), radius: _punchRadius * cut),
      );
    }
    _outlineCuts = cuts;
    return _outline = Path.combine(
      PathOperation.difference,
      Path()..addRRect(_body),
      holes,
    );
  }

  /// Tamanho do furo: 0 com o picote inteiro.
  double _cutOf(
    OnboardingCredentialField field,
    OnboardingCredentialMotion motion,
  ) {
    if (field == OnboardingCredentialField.account) return 1;
    if (content.valueOf(field) == null) return 0;
    return 0.4 + 0.6 * (motion.cut(field) ?? 1);
  }

  static Offset _punchOf(OnboardingCredentialField field) =>
      Offset(_bounds.right, _rows[field] ?? 0);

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
  void _paintFilm(Canvas canvas, double turn) {
    const box = Rect.fromLTWH(78, 148, 328, 328);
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

  void _paintPunches(Canvas canvas, OnboardingCredentialMotion motion) {
    canvas
      ..save()
      // Os furos ficam na borda: só a metade de dentro é da peça.
      ..clipRect(_bounds);
    for (final field in OnboardingCredentialField.values) {
      final center = _punchOf(field);
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..scale(_punchScale);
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
        final lit = switch (field) {
          OnboardingCredentialField.sport => motion.lit,
          // O passo 1 acende só o picote dele.
          _ when field == content.next => motion.lit - motion.travelUnit,
          _ => 0.0,
        };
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

  void _paintIdentity(Canvas canvas, double opacity) {
    if (opacity <= 0) return;
    final fades = opacity < 1;
    if (fades) {
      canvas.saveLayer(
        _bounds,
        Paint()..color = AppColors.black.withValues(alpha: opacity),
      );
    }
    const discSide = 62.0;
    canvas
      ..save()
      ..translate(_bounds.right - 24 - discSide, 40)
      ..scale(discSide / CredentialStage.discSide);
    CredentialDiscPainter(palette: tones.palette, ringWidth: 1.1)
        .paint(canvas, const Size.square(CredentialStage.discSide));
    canvas.restore();
    text.name.paint(canvas, Offset(24, 181 - text.name.height));
    _paintCentered(canvas, text.account, 24, 207);
    if (fades) canvas.restore();
  }

  void _paintRows(Canvas canvas, OnboardingCredentialMotion motion) {
    for (final MapEntry(key: field, value: label) in text.labels.entries) {
      final y = _rows[field] ?? 0;
      final value = text.values[field];
      _paintCentered(canvas, label, 24, y - 4);
      _paintPencil(canvas, field, isFilled: value != null);
      if (value == null) continue;
      final shown =
          field == OnboardingCredentialField.sport ? motion.written : 1.0;
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTWH(98, y - 24, 4 + (value.width + 4) * shown, 34),
        );
      _paintCentered(canvas, value, 102, y - 6);
      canvas.restore();
    }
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
    OnboardingCredentialField field, {
    required bool isFilled,
  }) {
    final line = _pencil[field];
    if (line == null) return;
    final color = tones.palette.pending;
    final opacity = isFilled ? 0.3 : 0.8;
    canvas
      ..save()
      ..translate(98, (_rows[field] ?? 0) + 2)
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
