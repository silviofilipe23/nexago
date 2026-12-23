import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_avatars.dart';
import 'album_palette.dart';
import 'album_pressable.dart';
import 'album_tile_surface.dart';

/// Uma vaga: contorno tracejado e discos vazios. Só é botão quando
/// [EnrolledAlbumSlot.tap] diz que há o que fazer.
class AlbumSlotTile extends StatelessWidget {
  const AlbumSlotTile({
    super.key,
    required this.slot,
    required this.teamSize,
    required this.onTap,
  });

  static const double _emptyMinHeight = 300;

  final EnrolledAlbumSlot slot;

  /// Quantos discos vazios desenhar.
  final int teamSize;
  final ValueChanged<EnrolledAlbumSlot> onTap;

  bool get _isEmptyCategory => slot.kind == EnrolledAlbumSlotKind.empty;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return AlbumTileSurface(
      color: null,
      radius: AppRadii.lg,
      child: AlbumPressable(
        semanticLabel: slot.semanticLabel,
        onTap: slot.tap == EnrolledAlbumSlotTap.none ? null : () => onTap(slot),
        child: CustomPaint(
          painter: _DashedBorderPainter(palette.slotBorder),
          child: Container(
            constraints: BoxConstraints(
              minHeight: _isEmptyCategory ? _emptyMinHeight : 0,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: _content(palette),
          ),
        ),
      ),
    );
  }

  Widget _content(AlbumPalette palette) {
    final hint = slot.hint;
    return Column(
      mainAxisSize: _isEmptyCategory ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: _isEmptyCategory
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        AlbumCrowd.empty(teamSize: teamSize, ringColor: palette.canvas),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: Text(
            slot.title,
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: _isEmptyCategory ? 18 : 15,
              fontWeight: FontWeight.w600,
              color: _isEmptyCategory ? palette.ink : palette.inkSoft,
              height: _isEmptyCategory ? 22 / 18 : 20 / 15,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (hint != null)
          Text(
            hint,
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: palette.inkMuted,
              height: 18 / 13,
            ),
          ),
      ],
    );
  }
}

/// Contorno tracejado que fecha certo: o traço se ajusta para caber um número
/// inteiro de vezes na volta.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.color);

  static const double _stroke = 1.5;
  static const double _dash = 4;
  static const double _gap = 3;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(_stroke / 2),
          const Radius.circular(AppRadii.lg - _stroke / 2),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;

    final dashes = Path();
    for (final metric in outline.computeMetrics()) {
      final count = math.max(1, (metric.length / (_dash + _gap)).round());
      final step = metric.length / count;
      for (var i = 0; i < count; i++) {
        dashes.addPath(
          metric.extractPath(
            i * step,
            i * step + step * _dash / (_dash + _gap),
          ),
          Offset.zero,
        );
      }
    }
    canvas.drawPath(dashes, paint);
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      color != oldDelegate.color;
}
