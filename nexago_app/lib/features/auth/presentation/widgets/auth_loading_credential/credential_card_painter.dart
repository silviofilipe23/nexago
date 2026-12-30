import 'package:flutter/widgets.dart';

import '../../../../../core/brand/nexa_mark.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_palette.dart';
import 'credential_perspective.dart';
import 'credential_punch_painter.dart';

/// A peça: corpo, espessura com o miolo laranja, marca, fenda e picotes.
class CredentialCardPainter extends CustomPainter {
  const CredentialCardPainter({required this.pose, required this.palette});

  final CredentialPose pose;
  final CredentialPalette palette;

  /// A espessura é uma pilha de lâminas: casca, miolo, casca.
  static const int _sheets = 8;
  static const double _sheetGap = 1.75;

  static const double _watermarkSide = 372;
  static const Offset _watermarkOverhang = Offset(118, 92);

  static const Size _slot = Size(60, 12);
  static const double _slotTop = 16;

  @override
  void paint(Canvas canvas, Size size) {
    if (pose.cardOpacity <= 0) return;
    final body = RRect.fromRectAndRadius(
      pose.card,
      Radius.circular(pose.cardRadius),
    );
    final fades = pose.cardOpacity < 1;
    if (fades) {
      canvas.saveLayer(null, _alpha(AppColors.black, pose.cardOpacity));
    }
    canvas
      ..save()
      ..transform(credentialMatrixOf(pose).storage)
      ..save();
    _clipCuts(canvas);
    _paintEdge(canvas, body);
    _paintBody(canvas, body);
    canvas.restore();

    _paintSlot(canvas);
    _paintPunches(canvas);
    canvas
      ..drawPath(
        nexaMarkPath(pose.mark),
        _alpha(AppColors.brand, pose.markOpacity),
      )
      ..restore();
    if (fades) canvas.restore();
  }

  /// O que já foi picotado é furo de verdade: vê-se o fundo por ele.
  void _clipCuts(Canvas canvas) {
    final cuts = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(pose.card.inflate(_eachSide));
    for (final (index, punch) in pose.punches.indexed) {
      if (punch.punch != CredentialPunch.done) continue;
      cuts.addOval(
        Rect.fromCircle(
          center: credentialPunchCenter(pose.card, index),
          radius: CredentialStage.punchRadius * punch.scale,
        ),
      );
    }
    canvas.clipPath(cuts);
  }

  static const double _eachSide = 80;

  void _paintEdge(Canvas canvas, RRect body) {
    if (pose.edge <= 0 || pose.isFlat) return;
    for (var sheet = _sheets; sheet > 0; sheet--) {
      final isShell = sheet == 1 || sheet >= _sheets - 1;
      canvas
        ..save()
        ..transform(
          Matrix4.translationValues(0, 0, -_sheetGap * sheet).storage,
        )
        ..drawRRect(
          body,
          _alpha(isShell ? palette.shell : AppColors.brand, pose.edge),
        )
        ..restore();
    }
  }

  void _paintBody(Canvas canvas, RRect body) {
    canvas
      ..drawRRect(
        body,
        Paint()
          ..color = Color.lerp(palette.canvas, palette.surface, pose.surface) ??
              palette.surface,
      )
      ..save()
      ..clipRRect(body);
    _paintWatermark(canvas);
    final light = Path.combine(
      PathOperation.difference,
      Path()..addRRect(body),
      Path()..addRRect(body.shift(const Offset(0, 1.5))),
    );
    canvas
      ..drawPath(light, _alpha(palette.rimLight, pose.surface))
      ..restore()
      ..drawRRect(
        body.deflate(0.5),
        _alpha(palette.rim, pose.surface)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  void _paintWatermark(Canvas canvas) {
    if (pose.content <= 0) return;
    final corner = pose.card.bottomRight + _watermarkOverhang;
    final mark = nexaMarkPath(
      Rect.fromLTWH(
        corner.dx - _watermarkSide,
        corner.dy - _watermarkSide,
        _watermarkSide,
        _watermarkSide,
      ),
    );
    canvas
      ..drawPath(mark, _alpha(palette.watermark, pose.content))
      ..drawPath(
        mark,
        _alpha(palette.watermarkLine, pose.content)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
  }

  /// A fenda do cordão.
  void _paintSlot(Canvas canvas) {
    if (pose.slotOpacity <= 0) return;
    final slot = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        pose.card.center.dx - _slot.width / 2,
        pose.card.top + _slotTop,
        _slot.width,
        _slot.height,
      ),
      Radius.circular(_slot.height / 2),
    );
    canvas
      ..drawRRect(
        slot.shift(const Offset(0, 1)),
        _alpha(palette.slotLip, pose.slotOpacity),
      )
      ..drawRRect(slot, _alpha(palette.canvas, pose.slotOpacity));
  }

  void _paintPunches(Canvas canvas) {
    if (pose.content <= 0) return;
    canvas
      ..save()
      // Os furos ficam na borda: só a metade de dentro é da peça.
      ..clipRect(pose.card);
    for (final (index, punch) in pose.punches.indexed) {
      paintCredentialPunch(
        canvas,
        center: credentialPunchCenter(pose.card, index),
        pose: punch,
        palette: palette,
        opacity: pose.content,
      );
    }
    canvas.restore();
  }

  static Paint _alpha(Color color, double opacity) =>
      Paint()..color = color.withValues(alpha: color.a * opacity.clamp(0, 1));

  @override
  bool shouldRepaint(CredentialCardPainter old) =>
      old.pose != pose || old.palette != palette;
}
