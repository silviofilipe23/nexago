import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/agenda/agenda_review_island_logic.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import '../arena_review_pulso/pulso_glyph.dart';
import '../arena_review_pulso/pulso_look.dart';
import 'agenda_review_look.dart';

/// As cinco estrelas da ilha: um toque, ou pousar o dedo, deslizar e soltar.
///
/// Só o arrasto horizontal é delas. O vertical continua do puxar-para-atualizar
/// da Agenda: se ele vencer, a nota que estava acesa se apaga.
class AgendaReviewStars extends StatefulWidget {
  const AgendaReviewStars({
    super.key,
    required this.metrics,
    required this.rating,
    required this.touching,
    required this.enabled,
    required this.wink,
    required this.onPreview,
    required this.onSettle,
  });

  final AgendaReviewIslandMetrics metrics;

  /// Nota acesa: sob o dedo ou já fixada.
  final int? rating;
  final bool touching;
  final bool enabled;

  /// Um aceno, estrela por estrela, quando o convite aparece.
  final bool wink;

  /// Estrela sob o dedo; `null` quando ele saiu da faixa ou desistiu.
  final ValueChanged<int?> onPreview;
  final ValueChanged<int> onSettle;

  @override
  State<AgendaReviewStars> createState() => _AgendaReviewStarsState();
}

class _AgendaReviewStarsState extends State<AgendaReviewStars>
    with SingleTickerProviderStateMixin {
  static const double _winkDelay = 900;
  static const double _winkStep = 80;
  static const double _winkLength = 520;
  static const double _winkGrow = 0.2;
  static const double _winkTotal =
      _winkDelay + _winkStep * arenaPulsoStars + _winkLength;

  late final AnimationController _wink = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _winkTotal.round()),
  );

  /// Dedo que segura as estrelas, se o arrasto já é delas, e onde ele está.
  int? _pointer;
  bool _dragging = false;
  Offset _finger = Offset.zero;
  int? _under;

  Size get _track =>
      Size(widget.metrics.starsWidth, AgendaReviewIslandMetrics.starsHeight);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playWink();
  }

  @override
  void didUpdateWidget(AgendaReviewStars old) {
    super.didUpdateWidget(old);
    _playWink();
  }

  void _playWink() {
    if (widget.rating != null) {
      _wink.stop();
    } else if (widget.wink &&
        _wink.isDismissed &&
        !PulsoMotion.still(context)) {
      _wink.forward();
    }
  }

  /// Saindo da árvore com o dedo na tela, o cancelamento do gesto não tem mais
  /// a quem avisar.
  @override
  void deactivate() {
    _pointer = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _wink.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (!widget.enabled || _pointer != null) return;
    _pointer = event.pointer;
    _dragging = false;
    _under = null;
    _finger = event.localPosition;
    _follow(_finger);
  }

  /// O arrasto só se confirma alguns pontos depois: alcança o dedo.
  void _startDrag() {
    _dragging = true;
    if (_pointer != null) _follow(_finger);
  }

  void _follow(Offset position) {
    final star = agendaReviewRatingAt(position, _track);
    if (star == _under) return;
    _under = star;
    if (star != null) HapticFeedback.selectionClick();
    widget.onPreview(star);
  }

  void _up(PointerUpEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    final star = _under;
    _pointer = null;
    if (star == null) {
      widget.onPreview(null);
    } else {
      _settle(star);
    }
  }

  /// O gesto virou outra coisa (rolagem, chamada chegando): não vale nota.
  void _giveUp() {
    if (!mounted || _pointer == null) return;
    _pointer = null;
    widget.onPreview(null);
  }

  void _settle(int star) {
    HapticFeedback.mediumImpact();
    widget.onSettle(star);
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    // As estrelas dizem o próprio toque ao leitor de tela.
    excludeFromSemantics: true,
    gestures: {
      if (widget.enabled)
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(
              HorizontalDragGestureRecognizer.new,
              (drag) => drag
                ..onStart = ((_) => _startDrag())
                ..onCancel = _giveUp,
            ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: (event) {
        if (event.pointer != _pointer) return;
        _finger = event.localPosition;
        if (_dragging) _follow(_finger);
      },
      onPointerUp: _up,
      onPointerCancel: (_) => _giveUp(),
      child: SizedBox.fromSize(
        size: _track,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Sua nota para a arena',
          child: _row(context),
        ),
      ),
    ),
  );

  Widget _row(BuildContext context) {
    final rating = widget.rating;
    final cell = widget.metrics.cell;
    const lens = AgendaReviewIslandMetrics.starsHeight;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedPositioned(
          duration: PulsoMotion.of(context, PulsoMotion.lens),
          curve: PulsoMotion.ease,
          left: cell * ((rating ?? 1) - 0.5) - lens / 2,
          top: 0,
          width: lens,
          height: lens,
          child: AnimatedOpacity(
            opacity: rating == null ? 0 : 1,
            duration: PulsoMotion.of(context, PulsoMotion.press),
            child: const _Lens(),
          ),
        ),
        Row(
          children: [
            for (var star = 1; star <= arenaPulsoStars; star++)
              SizedBox(width: cell, child: _star(context, star)),
          ],
        ),
      ],
    );
  }

  Widget _star(BuildContext context, int star) {
    final rating = widget.rating;
    final current = star == rating;
    final mood = arenaPulsoMoodOf(rating);
    final lit = rating != null && star <= rating;
    return Semantics(
      key: ValueKey('agenda-review-star-$star'),
      container: true,
      button: true,
      enabled: widget.enabled,
      label: 'Dar nota $star de $arenaPulsoStars',
      onTap: widget.enabled ? () => _settle(star) : null,
      child: AnimatedBuilder(
        animation: _wink,
        builder: (_, child) =>
            Transform.scale(scale: 1 + _winkGrow * _winkAt(star), child: child),
        child: AnimatedSlide(
          offset: Offset(0, current && widget.touching ? -0.07 : 0),
          duration: PulsoMotion.of(context, PulsoMotion.press),
          child: AnimatedScale(
            scale: !current ? 1 : (widget.touching ? 1.23 : 1.12),
            duration: PulsoMotion.of(context, PulsoMotion.word),
            curve: PulsoMotion.spring,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                end: lit ? PulsoLook.star(mood) : AgendaReviewLook.idleStar,
              ),
              duration: PulsoMotion.of(context, PulsoMotion.press),
              builder: (_, color, _) => CustomPaint(
                size: const Size.square(AgendaReviewIslandMetrics.starsHeight),
                painter: _StarPainter(
                  color: color ?? AgendaReviewLook.idleStar,
                  lit: lit,
                  glow: lit && mood == ArenaPulsoMood.good,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 0 a 1 e de volta, uma estrela depois da outra.
  double _winkAt(int star) {
    if (!_wink.isAnimating) return 0;
    final elapsed = _wink.value * _winkTotal - _winkDelay - _winkStep * star;
    if (elapsed <= 0 || elapsed >= _winkLength) return 0;
    final t = elapsed / _winkLength;
    return Curves.easeInOut.transform(t < 0.45 ? t / 0.45 : (1 - t) / 0.55);
  }
}

/// A lente de vidro embaixo da estrela escolhida.
class _Lens extends StatelessWidget {
  const _Lens();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: PulsoLook.white(0.34)),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PulsoLook.white(0.28), PulsoLook.white(0.08)],
      ),
    ),
  );
}

class _StarPainter extends CustomPainter {
  const _StarPainter({
    required this.color,
    required this.lit,
    required this.glow,
  });

  final Color color;
  final bool lit;
  final bool glow;

  /// Lado da grade de 24 no desenho: a estrela em si fica com 28.
  static const double _box = 38.4;
  static const double _grid = 24;
  static const double _stroke = 1.9;
  static final Path _path = pulsoStarPath();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate((size.width - _box) / 2, (size.height - _box) / 2)
      ..scale(_box / _grid);
    if (glow) {
      canvas.drawPath(
        _path,
        Paint()
          ..color = color.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
      );
    }
    canvas.drawPath(_path, Paint()..color = color);
    // Apagada, a estrela é translúcida: contorno por cima marcaria a emenda.
    if (lit) {
      canvas.drawPath(
        _path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.lit != lit || old.glow != glow;
}
