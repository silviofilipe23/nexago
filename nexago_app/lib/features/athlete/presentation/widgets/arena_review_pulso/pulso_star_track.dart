import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_glass.dart';
import 'pulso_look.dart';
import 'pulso_star_painter.dart';

/// A trilha de cinco estrelas: tocar ou arrastar o polegar dá a nota. Cada estrela
/// cruzada avisa por [onCross]; soltar o dedo firma a nota em [onSettle].
class PulsoStarTrack extends StatefulWidget {
  const PulsoStarTrack({
    super.key,
    required this.rating,
    required this.stage,
    required this.enabled,
    required this.invite,
    required this.onCross,
    required this.onSettle,
  });

  final int? rating;
  final ArenaPulsoStage stage;
  final bool enabled;

  /// Tempo do convite da abertura, em ms.
  final Animation<double> invite;
  final ValueChanged<int> onCross;
  final ValueChanged<int> onSettle;

  @override
  State<PulsoStarTrack> createState() => _PulsoStarTrackState();
}

class _PulsoStarTrackState extends State<PulsoStarTrack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: PulsoMotion.wave, value: 1);

  /// Ponteiro que segura a trilha e onde ele está.
  int? _pointer;
  double? _fingerX;
  int? _under;

  bool get _sent => widget.stage == ArenaPulsoStage.sent;

  @override
  void didUpdateWidget(PulsoStarTrack old) {
    super.didUpdateWidget(old);
    final changed = old.rating != widget.rating && widget.rating != null;
    if (changed && !PulsoMotion.still(context)) _wave.forward(from: 0);
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event, double width) {
    if (!widget.enabled || _pointer != null) return;
    _pointer = event.pointer;
    _under = widget.rating;
    _follow(event.localPosition.dx, width);
  }

  void _follow(double dx, double width) {
    final star = arenaPulsoRatingAt(dx, width);
    setState(() => _fingerX = arenaPulsoLensX(dx, width));
    if (star == _under) return;
    _under = star;
    HapticFeedback.selectionClick();
    widget.onCross(star);
  }

  void _release(PointerEvent event) {
    // A tela pode ter saído com o dedo ainda na trilha.
    if (!mounted || event.pointer != _pointer) return;
    final star = _under;
    setState(() {
      _pointer = null;
      _fingerX = null;
    });
    if (star != null) widget.onSettle(star);
  }

  /// Leitor de tela e teclado: mesma nota, sem o dedo.
  void _choose(int star) {
    HapticFeedback.selectionClick();
    widget.onCross(star);
    widget.onSettle(star);
  }

  PulsoTrackLook _look(double width) {
    final rating = widget.rating;
    final asking = rating == null;
    final mood = arenaPulsoMoodOf(rating);
    final settled = widget.stage == ArenaPulsoStage.rate;
    final dragging = _fingerX != null;
    return PulsoTrackLook(
      fills: [
        for (var star = 1; star <= arenaPulsoStars; star++)
          star <= (rating ?? 0) ? 1.0 : 0.0,
      ],
      star: PulsoLook.star(mood),
      idleFill: asking ? const Color(0x29FF7A30) : PulsoLook.white(0.08),
      idleStroke: asking
          ? const Color(0xFFFFA873)
          : PulsoLook.white(_sent ? 0.45 : 0.62),
      lensX: _fingerX ?? arenaPulsoStarCenter(rating ?? 1, width),
      lensOpacity: asking || _sent ? 0 : 1,
      pressed: dragging ? 1 : 0,
      inset: _sent ? width * _sentInset : 0,
      scale: settled ? 0.86 : 1,
      bump: dragging ? 0.5 : 0.14,
      glow: mood == ArenaPulsoMood.good && !_sent ? 1 : 0,
      shadow: _sent ? 1 : 0,
    );
  }

  /// Folga lateral das estrelas no fim, na proporção do desenho.
  static const double _sentInset = 54 / 358;

  @override
  Widget build(BuildContext context) {
    final asking = widget.stage == ArenaPulsoStage.ask ||
        widget.stage == ArenaPulsoStage.preview;
    return AnimatedContainer(
      duration: PulsoMotion.of(context, PulsoMotion.stage),
      curve: PulsoMotion.ease,
      height: asking
          ? ArenaPulsoMetrics.trackAskHeight
          : ArenaPulsoMetrics.trackHeight,
      child: LayoutBuilder(
        builder: (context, box) => _track(context, box.maxWidth),
      ),
    );
  }

  Widget _track(BuildContext context, double width) {
    final dragging = _fingerX != null;
    final stars = TweenAnimationBuilder<PulsoTrackLook>(
      tween: PulsoTrackTween(end: _look(width)),
      duration: PulsoMotion.of(
        context,
        dragging ? PulsoMotion.follow : PulsoMotion.lens,
      ),
      curve: dragging ? Curves.linear : PulsoMotion.spring,
      builder: (_, look, _) => CustomPaint(
        painter: PulsoTrackPainter(
          look: look,
          invite: widget.rating == null ? widget.invite : null,
        ),
        child: const SizedBox.expand(),
      ),
    );
    return CustomPaint(
      painter: _WavePainter(
        progress: _wave,
        x: arenaPulsoStarCenter(widget.rating ?? 1, width),
        color: PulsoLook.star(arenaPulsoMoodOf(widget.rating)),
        wide: arenaPulsoMoodOf(widget.rating) == ArenaPulsoMood.good,
      ),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (!_sent)
            PulsoGlass(
              color: widget.rating == null
                  ? const Color(0x9E4A3A32)
                  : const Color(0x8C282528),
              child: const SizedBox.expand(),
            ),
          stars,
          _gestures(width),
        ],
      ),
    );
  }

  /// O dedo é da trilha desde o toque: nem a rolagem nem o "voltar" da borda
  /// disputam o arrasto com ela.
  Widget _gestures(double width) {
    if (_sent) {
      return Semantics(
        label: 'Sua nota: ${widget.rating} de $arenaPulsoStars',
      );
    }
    return RawGestureDetector(
      gestures: {
        if (widget.enabled)
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
            EagerGestureRecognizer.new,
            (_) {},
          ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _down(event, width),
        onPointerMove: (event) {
          if (event.pointer == _pointer) _follow(event.localPosition.dx, width);
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        child: _semantics(),
      ),
    );
  }

  Widget _semantics() {
    final rating = widget.rating;
    final up = arenaPulsoStep(rating, 1);
    final down = arenaPulsoStep(rating, -1);
    VoidCallback? choose(int? star) =>
        star == null || !widget.enabled ? null : () => _choose(star);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      slider: true,
      enabled: widget.enabled,
      label: 'Sua nota para a arena',
      value: rating == null ? 'Sem nota' : _spoken(rating),
      increasedValue: up == null ? null : _spoken(up),
      decreasedValue: down == null ? null : _spoken(down),
      onIncrease: choose(up),
      onDecrease: choose(down),
      child: Row(
        children: [
          for (var star = 1; star <= arenaPulsoStars; star++)
            Expanded(
              child: Semantics(
                button: true,
                enabled: widget.enabled,
                selected: rating == star,
                label: '$star de $arenaPulsoStars',
                onTap: choose(star),
                child: MetaData(
                  key: ValueKey('arena-review-star-$star'),
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _spoken(int rating) =>
      '$rating de $arenaPulsoStars, ${arenaReviewMoodLabel(rating)}';
}

/// Onda que sai da estrela escolhida; na nota boa ela atravessa o palco.
class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.progress,
    required this.x,
    required this.color,
    required this.wide,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final double x;
  final Color color;
  final bool wide;

  static const double _radius = 40;
  static const double _from = 0.2;
  static const double _toWide = 9;
  static const double _toShort = 4;
  static const double _opacity = 0.75;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.isCompleted) return;
    final t = Curves.easeOutCubic.transform(progress.value);
    final scale = _from + ((wide ? _toWide : _toShort) - _from) * t;
    canvas.drawCircle(
      Offset(x, size.height / 2),
      _radius * scale,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: _opacity * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.x != x || old.color != color || old.wide != wide;
}
