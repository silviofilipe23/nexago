import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_photo.dart';
import '../../registration_spot/spot_recess.dart';
import '../../registration_spot/spot_well.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';
import 'partner_swap_plan.dart';

/// O lugar aceso, sem ninguém. Tocar nele abre a busca.
class PartnerSwapEmptySeat extends StatelessWidget {
  const PartnerSwapEmptySeat({
    super.key,
    required this.moment,
    required this.cover,
    required this.isNear,
    required this.label,
    required this.onTap,
  });

  final PartnerSwapMoment moment;
  final SpotCover cover;

  /// Alguém está no ar, em cima do palco.
  final bool isNear;
  final String label;
  final VoidCallback? onTap;

  static const double _size = PartnerSwapPiece.base;

  @override
  Widget build(BuildContext context) {
    final spot = PartnerSwapPlan.seatAt(moment);
    return AnimatedPositioned.fromRect(
      duration: SpotLook.motion(context, PartnerSwapLook.move),
      curve: SpotLook.curve,
      rect: Rect.fromCenter(
        center: spot.center,
        width: spot.size,
        height: spot.size,
      ),
      child: SpotPressable(
        label: label,
        onTap: onTap,
        child: FittedBox(
          child: AnimatedContainer(
            duration: SpotLook.motion(context, SpotLook.light),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.brand.withValues(alpha: isNear ? 0.95 : 0),
                  blurRadius: 60,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SpotLitHole(cover: cover, size: _size),
                const SpotIcon(
                  SpotGlyph.plus,
                  size: 54,
                  color: AppColors.white,
                  stroke: 2.2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O banco de quem sai, ligado ao lugar por um pescoço.
class PartnerSwapBench extends StatelessWidget {
  const PartnerSwapBench({super.key, required this.moment});

  final PartnerSwapMoment moment;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final seat = PartnerSwapPlan.seatAt(moment).center;
    final bench = PartnerSwapPlan.leavingAt(moment, hasEntering: true).center;
    final gap = bench - seat;
    final bed = PartnerSwapPlan.benchBed(moment);
    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: seat + gap / 2,
              width: gap.distance,
              height: PartnerSwapPlan.neckWidth(moment),
            ),
            child: Transform.rotate(
              angle: math.atan2(gap.dy, gap.dx),
              child: ColoredBox(color: palette.recess),
            ),
          ),
          Positioned.fromRect(
            rect: Rect.fromCenter(center: bench, width: bed, height: bed),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.recess,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// O canal que sobe da bandeja até o lugar, com as setas acendendo uma a uma.
class PartnerSwapChannel extends StatefulWidget {
  const PartnerSwapChannel({super.key});

  @override
  State<PartnerSwapChannel> createState() => _PartnerSwapChannelState();
}

class _PartnerSwapChannelState extends State<PartnerSwapChannel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: PartnerSwapLook.beckon,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SpotRecess(
      radius: 0,
      child: CustomPaint(
        painter: _ArrowsPainter(
          beat: _beat,
          color: SpotPalette.of(context).accent,
          isStill: MediaQuery.disableAnimationsOf(context),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _ArrowsPainter extends CustomPainter {
  _ArrowsPainter({
    required this.beat,
    required this.color,
    required this.isStill,
  }) : super(repaint: beat);

  final Animation<double> beat;
  final Color color;
  final bool isStill;

  static const int _count = 3;
  static const double _top = 42;
  static const double _pitch = 28;
  static const double _half = 11;
  static const double _lag = 0.1;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    for (var i = 0; i < _count; i++) {
      final y = _top + _pitch * i;
      canvas.drawPath(
        Path()
          ..moveTo(x - _half, y + _half / 2)
          ..lineTo(x, y - _half / 2)
          ..lineTo(x + _half, y + _half / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: _light(i)),
      );
    }
  }

  /// A de baixo acende primeiro.
  double _light(int index) {
    if (isStill) return 0.85 - index * 0.2;
    final phase = (beat.value - (_count - 1 - index) * _lag) % 1;
    return 0.3 + 0.7 * math.max(0, math.sin(phase * 2 * math.pi));
  }

  @override
  bool shouldRepaint(_ArrowsPainter old) =>
      old.color != color || old.isStill != isStill;
}
