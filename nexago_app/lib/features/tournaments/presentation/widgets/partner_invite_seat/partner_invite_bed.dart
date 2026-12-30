import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import 'partner_invite_look.dart';

/// O encaixe cavado no tampo: o disco de quem convidou, o prato do lugar, a
/// calha e a doca, numa forma só. No aceite ele vira um lugar para os dois.
class PartnerInviteBed extends StatelessWidget {
  const PartnerInviteBed({
    super.key,
    required this.plan,
    required this.tone,
    required this.plate,
    required this.isPlateLit,
    required this.hasLane,
    required this.isJoined,
  });

  final PartnerInvitePlan plan;
  final PartnerInviteTone tone;

  /// O tempo que resta; `null` sem a plaquinha.
  final String? plate;

  /// Com pouco tempo a plaquinha acende inteira.
  final bool isPlateLit;

  /// A calha até o disco de quem foi convidado.
  final bool hasLane;
  final bool isJoined;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final duration = SpotLook.motion(context, PartnerInviteLook.move);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: hasLane ? 1 : 0),
      duration: duration,
      curve: SpotLook.curve,
      builder: (_, lane, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: isJoined ? 1 : 0),
        duration: duration,
        curve: SpotLook.curve,
        builder: (_, joined, _) => CustomPaint(
          size: Size(PartnerInvitePlan.width, plan.height),
          painter: _BedPainter(
            palette: palette,
            plan: plan,
            light: tone.dish(palette),
            plate: plate,
            plateColor: isPlateLit ? PartnerSeatLook.amber : null,
            lane: lane,
            joined: joined,
          ),
        ),
      ),
    );
  }
}

class _BedPainter extends CustomPainter {
  const _BedPainter({
    required this.palette,
    required this.plan,
    required this.light,
    required this.plate,
    required this.plateColor,
    required this.lane,
    required this.joined,
  });

  final SpotPalette palette;
  final PartnerInvitePlan plan;
  final Color light;
  final String? plate;
  final Color? plateColor;
  final double lane;
  final double joined;

  static const double _drop = 1.5;
  static const double _dishFrom = 36;

  @override
  void paint(Canvas canvas, Size size) {
    if (joined < 1) _layer(canvas, size, 1 - joined, _paintOpen);
    if (joined > 0) {
      _layer(canvas, size, joined, (canvas) => _carve(canvas, _joinedPath()));
    }
  }

  void _layer(
    Canvas canvas,
    Size size,
    double opacity,
    void Function(Canvas) draw,
  ) {
    if (opacity >= 1) return draw(canvas);
    canvas.saveLayer(
      (Offset.zero & size).inflate(40),
      Paint()..color = AppColors.black.withValues(alpha: opacity),
    );
    draw(canvas);
    canvas.restore();
  }

  void _paintOpen(Canvas canvas) {
    final label = plate;
    _carve(canvas, _openPath(label));
    final dish = _circle(PartnerInvitePlan.seat, PartnerInvitePlan.dishSize);
    canvas.drawOval(
      dish,
      Paint()
        ..shader = RadialGradient(
          stops: [_dishFrom / (dish.width / 2), 1],
          colors: [light, light.withValues(alpha: 0)],
        ).createShader(dish),
    );
    final color = plateColor;
    if (label == null || color == null) return;
    canvas.drawRRect(
      _pill(PartnerInvitePlan.plate(label)),
      Paint()..color = color,
    );
  }

  /// O buraco: um fio de luz embaixo, o fundo e a sombra da borda de cima.
  void _carve(Canvas canvas, Path path) {
    canvas
      ..drawPath(
        path.shift(const Offset(0, _drop)),
        Paint()..color = palette.recessLight,
      )
      ..drawPath(path, Paint()..color = palette.recess);
    paintInnerShade(
      canvas,
      path,
      color: palette.recessShade,
      offset: const Offset(0, 3),
      blur: 8,
    );
  }

  Path _openPath(String? label) {
    var path = _union(
      Path()..addOval(
        _circle(PartnerInvitePlan.inviter, PartnerInvitePlan.inviterBed),
      ),
      Path()
        ..addOval(_circle(PartnerInvitePlan.seat, PartnerInvitePlan.dishSize)),
    );
    if (label != null) {
      path = _union(
        path,
        Path()..addRRect(_pill(PartnerInvitePlan.plate(label))),
      );
    }
    if (lane <= 0) return path;
    const top = PartnerInvitePlan.laneTop;
    final channel = Rect.fromLTWH(
      PartnerInvitePlan.seat.dx - PartnerInvitePlan.laneWidth / 2,
      top,
      PartnerInvitePlan.laneWidth,
      (plan.dock.dy - top) * lane,
    );
    return _union(
      _union(path, Path()..addRect(channel)),
      Path()..addOval(_circle(plan.dock, PartnerInvitePlan.dockBed * lane)),
    );
  }

  Path _joinedPath() {
    final rect = PartnerInvitePlan.joinedBed;
    final turn = Matrix4.identity()
      ..translateByDouble(rect.center.dx, rect.center.dy, 0, 1)
      ..rotateZ(PartnerInvitePlan.joinedTurn)
      ..translateByDouble(-rect.center.dx, -rect.center.dy, 0, 1);
    return (Path()..addRRect(_pill(rect))).transform(turn.storage);
  }

  static Path _union(Path a, Path b) => Path.combine(PathOperation.union, a, b);
  static Rect _circle(Offset center, double size) =>
      Rect.fromCenter(center: center, width: size, height: size);
  static RRect _pill(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.palette.isDark != palette.isDark ||
      old.plan != plan ||
      old.light != light ||
      old.plate != plate ||
      old.plateColor != plateColor ||
      old.lane != lane ||
      old.joined != joined;
}

/// As setas que sobem a calha; paradas para quem pediu menos movimento.
class PartnerInviteChevrons extends StatefulWidget {
  const PartnerInviteChevrons({super.key, required this.count});

  final int count;

  static const double step = 27;

  @override
  State<PartnerInviteChevrons> createState() => _PartnerInviteChevronsState();
}

class _PartnerInviteChevronsState extends State<PartnerInviteChevrons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beckon = AnimationController(
    vsync: this,
    duration: PartnerInviteLook.beckon,
  );
  bool _isStill = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    if (_isStill) {
      _beckon.stop();
    } else if (!_beckon.isAnimating) {
      _beckon.repeat();
    }
  }

  @override
  void dispose() {
    _beckon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size(
        PartnerInvitePlan.laneWidth,
        PartnerInviteChevrons.step * widget.count,
      ),
      painter: _ChevronPainter(
        beckon: _beckon,
        isStill: _isStill,
        count: widget.count,
        color: PartnerInviteLook.chevron(SpotPalette.of(context)),
      ),
    ),
  );
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({
    required this.beckon,
    required this.isStill,
    required this.count,
    required this.color,
  }) : super(repaint: beckon);

  final Animation<double> beckon;
  final bool isStill;
  final int count;
  final Color color;

  static const double _lag = 0.1;
  static const double _peak = 0.3;
  static const double _rest = 0.4;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < count; i++) {
      final y = size.height - PartnerInviteChevrons.step * (i + 0.5);
      canvas.drawPath(
        Path()
          ..moveTo(size.width / 2 - 11, y + 5.5)
          ..lineTo(size.width / 2, y - 5.5)
          ..lineTo(size.width / 2 + 11, y + 5.5),
        Paint()
          ..color = color.withValues(alpha: _strength(i))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  /// A de baixo acende primeiro.
  double _strength(int index) {
    if (isStill) return (_rest + 0.3 * (index + 3 - count)).clamp(_rest, 1);
    final t = (beckon.value - _lag * index) % 1;
    final wave = t < _peak ? t / _peak : 1 - (t - _peak) / (1 - _peak);
    return _rest + (1 - _rest) * wave;
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.isStill != isStill || old.count != count || old.color != color;
}

/// A trava na calha enquanto o perfil não está completo.
class PartnerInviteLock extends StatelessWidget {
  const PartnerInviteLock({super.key});

  static const Size size = Size(80, 48);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Container(
      width: size.width,
      height: size.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: SpotPalette.down(palette.plate),
        border: Border.all(color: palette.plateEdge),
        boxShadow: [
          BoxShadow(
            color: palette.plateShadow,
            offset: const Offset(0, 8),
            blurRadius: 14,
          ),
        ],
      ),
      child: SpotIcon(
        SpotGlyph.lock,
        size: 24,
        color: palette.text,
        stroke: 2.2,
      ),
    );
  }
}
