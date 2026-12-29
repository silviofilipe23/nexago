import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../domain/registration_consent.dart';
import 'consent_look.dart';
import 'consent_marked_row.dart';
import 'consent_pressable.dart';

/// Um aceite obrigatório. O cartão inteiro alterna: autorizar acende o cartão
/// a partir de onde o dedo encostou, enche a marca redonda e troca
/// "OBRIGATÓRIO" por "AUTORIZADO"; tocar de novo desfaz.
///
/// [calling] contorna de âmbar o que falta quando a doca chama.
class ConsentAcceptTile extends StatefulWidget {
  const ConsentAcceptTile({
    super.key,
    required this.term,
    required this.accepted,
    required this.calling,
    required this.enabled,
    required this.onChanged,
    required this.markKey,
  });

  final ConsentTerm term;
  final bool accepted;
  final bool calling;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  /// Onde está a marca: é de lá que a faísca sai para a doca.
  final Key markKey;

  static const double _minHeight = 112;

  @override
  State<ConsentAcceptTile> createState() => _ConsentAcceptTileState();
}

class _ConsentAcceptTileState extends State<ConsentAcceptTile>
    with TickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: ConsentLook.light,
    value: widget.accepted ? 1 : 0,
  );
  late final AnimationController _call = AnimationController(
    vsync: this,
    duration: ConsentLook.light,
  );
  late final Listenable _motion = Listenable.merge([_light, _call]);

  static final _spread = CurveTween(curve: const Cubic(0.3, 0.7, 0.2, 1));
  static final _disc = CurveTween(
    curve: const Interval(0, 0.6, curve: ConsentLook.curve),
  );
  static final _tick = CurveTween(
    curve: const Interval(0.28, 0.86, curve: ConsentLook.curve),
  );
  static final _bounce = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.97, end: 1.015), weight: 50),
    TweenSequenceItem(tween: Tween(begin: 1.015, end: 1), weight: 50),
  ]);
  static final _pulse = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.025), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.025, end: 1), weight: 65),
  ]);

  /// De onde a luz nasce; nulo (teclado, leitor de tela) = da marca.
  Offset? _touch;

  @override
  void didUpdateWidget(ConsentAcceptTile old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    if (old.accepted != widget.accepted) {
      if (still) {
        _light.value = widget.accepted ? 1 : 0;
      } else if (widget.accepted) {
        _light.forward();
      } else {
        _light.reverse();
      }
    }
    if (!old.calling && widget.calling && !still) _call.forward(from: 0);
  }

  @override
  void dispose() {
    _light.dispose();
    _call.dispose();
    super.dispose();
  }

  BorderRadius get _radius {
    const card = Radius.circular(ConsentLook.cardRadius);
    const seam = Radius.circular(ConsentLook.seamRadius);
    return widget.term == ConsentTerm.values.first
        ? const BorderRadius.vertical(top: card, bottom: seam)
        : const BorderRadius.vertical(top: seam, bottom: card);
  }

  double get _scale {
    if (_light.status == AnimationStatus.forward) {
      return _bounce.transform(_light.value);
    }
    return _call.isAnimating ? _pulse.transform(_call.value) : 1;
  }

  /// Sobe e desce uma vez, só ao autorizar.
  double get _flash => _light.status == AnimationStatus.forward
      ? 0.34 * math.sin(math.pi * math.sqrt(_light.value))
      : 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = ConsentTileTone.of(colors);
    final term = widget.term;
    final accepted = widget.accepted;
    final missing = widget.calling && !accepted;

    return ConsentPressable(
      label: '${term.title}. ${term.body} Obrigatório',
      checked: accepted,
      enabled: widget.enabled,
      radius: ConsentLook.cardRadius,
      onTapDown: (at) => _touch = at,
      onTap: () => widget.onChanged(!accepted),
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final t = _light.value;
          return Transform.scale(
            scale: _scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _radius,
                gradient: LinearGradient(
                  begin: const Alignment(-0.4, -1),
                  end: const Alignment(0.4, 1),
                  stops: const [0, 0.75],
                  colors: tone.fill,
                ),
              ),
              child: CustomPaint(
                painter: _TilePainter(
                  tone: tone,
                  radius: _radius,
                  spread: _spread.transform(t),
                  flash: _flash,
                  origin: _touch,
                  missing: missing,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: ConsentAcceptTile._minHeight,
                  ),
                  child: ConsentMarkedRow(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                    text: _text(colors, tone, t),
                    mark: SizedBox.square(
                      key: widget.markKey,
                      dimension: ConsentLook.markSize,
                      child: CustomPaint(
                        painter: _MarkPainter(
                          ring: missing ? tone.call : tone.ring,
                          fill: tone.ring.withValues(alpha: 0.1),
                          disc: _disc.transform(t),
                          tick: _tick.transform(t),
                        ),
                      ),
                    ),
                    caption: accepted ? 'AUTORIZADO' : 'OBRIGATÓRIO',
                    captionColor: accepted ? tone.litBadge : tone.badge,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _text(AppThemeColors colors, ConsentTileTone tone, double t) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.term.title,
        style: SumulaType.sora(
          16,
          line: 21,
          weight: FontWeight.w700,
          spacing: -0.45,
          color: colors.onSurface,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        widget.term.body,
        style: SumulaType.sora(
          12.5,
          line: 17,
          spacing: -0.1,
          color: Color.lerp(tone.body, tone.litBody, t),
        ),
      ),
    ],
  );
}

/// A luz que se espalha, o contorno de cada estado e o lampejo do aceite.
class _TilePainter extends CustomPainter {
  const _TilePainter({
    required this.tone,
    required this.radius,
    required this.spread,
    required this.flash,
    required this.origin,
    required this.missing,
  });

  final ConsentTileTone tone;
  final BorderRadius radius;
  final double spread;
  final double flash;
  final Offset? origin;
  final bool missing;

  static const double _markInset = 46;
  static const Size _glow = Size(230, 190);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = radius.toRRect(rect);
    final mark = Offset(size.width - _markInset, size.height / 2);

    JogarEdgeLight(
      radius: radius,
      top: tone.edgeTop,
      bottom: tone.edge,
      reach: 24,
    ).paint(canvas, size);

    canvas
      ..save()
      ..clipRRect(shape);
    if (spread > 0) {
      final from = origin ?? mark;
      final reach = math.sqrt(
        math.pow(math.max(from.dx, size.width - from.dx), 2) +
            math.pow(math.max(from.dy, size.height - from.dy), 2),
      );
      canvas
        ..save()
        ..clipPath(
          Path()
            ..addOval(Rect.fromCircle(center: from, radius: reach * spread)),
        )
        ..drawRRect(
          shape,
          Paint()
            ..shader = LinearGradient(
              begin: const Alignment(-0.4, -1),
              end: const Alignment(0.4, 1),
              stops: const [0, 0.8],
              colors: tone.lit,
            ).createShader(rect),
        )
        ..save()
        ..translate(mark.dx, mark.dy)
        ..scale(1, _glow.height / _glow.width)
        ..drawCircle(
          Offset.zero,
          _glow.width,
          Paint()
            ..shader =
                RadialGradient(
                  colors: tone.glow,
                  stops: const [0, 0.62, 1],
                ).createShader(
                  Rect.fromCircle(center: Offset.zero, radius: _glow.width),
                ),
        )
        ..restore();
      canvas.drawRRect(
        shape.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.2],
            colors: [tone.litEdgeTop, tone.litEdge],
          ).createShader(rect),
      );
      canvas.restore();
    }
    if (missing) {
      canvas
        ..drawRRect(shape, Paint()..color = tone.call.withValues(alpha: 0.10))
        ..drawRRect(
          shape.deflate(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = tone.call,
        );
    }
    if (flash > 0) {
      canvas.drawRRect(
        shape,
        Paint()..color = tone.flash.withValues(alpha: flash),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TilePainter old) =>
      old.tone.fill != tone.fill ||
      old.spread != spread ||
      old.flash != flash ||
      old.missing != missing ||
      old.radius != radius;
}

/// A marca redonda: anel, disco laranja que cresce e o tique que se risca.
class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.ring,
    required this.fill,
    required this.disc,
    required this.tick,
  });

  final Color ring;
  final Color fill;
  final double disc;
  final double tick;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas
      ..drawCircle(center, radius, Paint()..color = fill)
      ..drawCircle(
        center,
        radius - 1.25,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = ring,
      );
    if (disc <= 0) return;
    final grown = radius * (0.5 + 0.5 * disc);
    final rect = Rect.fromCircle(center: center, radius: grown);
    canvas
      ..drawCircle(
        center + Offset(0, 6 * disc),
        grown - 3,
        Paint()
          ..color = const Color(0xFFFF6A1A).withValues(alpha: 0.7 * disc)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawCircle(
        center,
        grown,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.7],
            colors: [
              const Color(0xFFFF8A4A).withValues(alpha: disc),
              const Color(0xFFFF6A1A).withValues(alpha: disc),
            ],
          ).createShader(rect),
      );
    if (tick <= 0) return;
    final path = Path()
      ..moveTo(17, 27)
      ..lineTo(23.5, 33.5)
      ..lineTo(36, 20);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * tick),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = ConsentLook.onBrand,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.ring != ring || old.disc != disc || old.tick != tick;
}
