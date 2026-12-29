import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/layout/nexa_content_width.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../domain/registration_consent.dart';
import 'consent_glyph.dart';
import 'consent_look.dart';
import 'consent_pressable.dart';

const String _confirmLabel = 'Concordar e continuar';

/// A doca do pé da tela. Enquanto falta aceite ela diz qual, enche a cada um
/// e, tocada, chama [onMissing]; completa, vira o botão que confirma.
class ConsentDock extends StatelessWidget {
  const ConsentDock({
    super.key,
    required this.buttonKey,
    required this.missing,
    required this.calling,
    required this.saving,
    required this.onMissing,
    required this.onConfirm,
    required this.onCancel,
  });

  /// Acha o botão na tela: é nele que a faísca chega.
  final Key buttonKey;
  final List<ConsentTerm> missing;

  /// O atleta tocou com aceite faltando.
  final bool calling;
  final bool saving;
  final VoidCallback onMissing;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// Faixa acima do botão em que o conteúdo se desfaz.
  static const double fade = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final base = colors.isDark ? JogarLook.ground : colors.canvas;
    final bottom = math.max(MediaQuery.viewPaddingOf(context).bottom, 8.0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ConsentLook.maxFixedTextScale,
      child: CustomPaint(
        painter: _FadePainter(base, fade),
        child: NexaContentWidth(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              ConsentLook.gutter,
              fade,
              ConsentLook.gutter,
              bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DockButton(
                  key: buttonKey,
                  missing: missing,
                  calling: calling,
                  saving: saving,
                  onTap: missing.isEmpty ? onConfirm : onMissing,
                ),
                Center(
                  child: ConsentPressable(
                    key: const Key('consent-cancel'),
                    label: 'Cancelar inscrição',
                    enabled: !saving,
                    onTap: onCancel,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      alignment: Alignment.center,
                      child: Opacity(
                        opacity: saving ? 0.6 : 1,
                        child: Text(
                          'Cancelar inscrição',
                          style: SumulaType.sora(
                            13,
                            line: 18,
                            weight: FontWeight.w600,
                            color: ConsentLook.quiet(colors),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O conteúdo some no fundo antes de chegar à doca.
class _FadePainter extends CustomPainter {
  const _FadePainter(this.base, this.fade);

  final Color base;
  final double fade;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base.withValues(alpha: 0), base],
          stops: [0, fade / size.height],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FadePainter old) => old.base != base || old.fade != fade;
}

class _DockButton extends StatefulWidget {
  const _DockButton({
    super.key,
    required this.missing,
    required this.calling,
    required this.saving,
    required this.onTap,
  });

  final List<ConsentTerm> missing;
  final bool calling;
  final bool saving;
  final VoidCallback onTap;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton>
    with TickerProviderStateMixin {
  static const double _minHeight = 64;

  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: _target,
  );
  late final AnimationController _celebrate = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final Listenable _motion = Listenable.merge([_progress, _celebrate]);

  static final _pulse = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(1), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.035), weight: 26),
    TweenSequenceItem(tween: Tween(begin: 1.035, end: 1), weight: 32),
    TweenSequenceItem(tween: ConstantTween(1), weight: 12),
  ]);
  static const _shine = Interval(0.42, 1, curve: Curves.easeOut);

  bool get _ready => widget.missing.isEmpty;

  double get _target => 1 - widget.missing.length / ConsentTerm.values.length;

  @override
  void didUpdateWidget(_DockButton old) {
    super.didUpdateWidget(old);
    if (old.missing.length == widget.missing.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = _target;
      return;
    }
    // Espera a faísca chegar para encher.
    _progress.animateTo(
      _target,
      duration: _progress.duration,
      curve: const Interval(0.26, 1, curve: ConsentLook.curve),
    );
    if (_ready) _celebrate.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    _celebrate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = ConsentDockTone.of(context.themeColors);
    final prompt = _ready
        ? null
        : consentPrompt(widget.missing, calling: widget.calling);
    return ConsentPressable(
      key: const Key('consent-dock'),
      label: widget.saving
          ? 'Enviando'
          : prompt == null
          ? _confirmLabel
          : '${prompt.title}. ${prompt.subtitle}. Mostrar o que falta',
      liveRegion: true,
      enabled: !widget.saving,
      radius: ConsentLook.dockRadius,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, child) => Transform.scale(
          scale: _celebrate.isAnimating
              ? _pulse.transform(_celebrate.value)
              : 1,
          child: CustomPaint(
            painter: _DockPainter(
              tone: tone,
              progress: _progress.value,
              shine: _celebrate.isAnimating
                  ? _shine.transform(_celebrate.value)
                  : 0,
            ),
            child: child,
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _minHeight),
          child: AnimatedSwitcher(
            duration: ConsentLook.motion(context, ConsentLook.swap),
            child: prompt == null
                ? _Confirm(
                    key: const ValueKey('confirm'),
                    saving: widget.saving,
                  )
                : _Missing(
                    key: const ValueKey('missing'),
                    prompt: prompt,
                    tone: tone,
                    given: ConsentTerm.values.length - widget.missing.length,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({
    super.key,
    required this.prompt,
    required this.tone,
    required this.given,
  });

  final ({String title, String subtitle}) prompt;
  final ConsentDockTone tone;
  final int given;

  @override
  Widget build(BuildContext context) {
    final ink = context.themeColors.onSurface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prompt.title,
                  style: SumulaType.sora(
                    16,
                    line: 21,
                    weight: FontWeight.w700,
                    spacing: -0.4,
                    color: ink,
                  ),
                ),
                Text(
                  prompt.subtitle,
                  style: SumulaType.sora(12, line: 16, color: tone.subtitle),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox.square(
            dimension: 44,
            child: CustomPaint(
              painter: _RingPainter(
                track: tone.track,
                lit: ConsentTileTone.of(context.themeColors).ring,
                given: given,
              ),
              child: Center(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: ConsentIcon(
                    ConsentGlyph.forward,
                    size: 24,
                    stroke: 2.4,
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Confirm extends StatelessWidget {
  const _Confirm({super.key, required this.saving});

  final bool saving;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Center(
      heightFactor: 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _confirmLabel,
              style: SumulaType.sora(
                17,
                line: 22,
                weight: FontWeight.w800,
                spacing: -0.4,
                color: ConsentLook.onBrand,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox.square(
              dimension: 20,
              child: saving
                  ? const Padding(
                      padding: EdgeInsets.all(1),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: ConsentLook.onBrand,
                        backgroundColor: Color(0x40000000),
                      ),
                    )
                  : const ConsentIcon(
                      ConsentGlyph.forward,
                      size: 20,
                      stroke: 2.6,
                      color: ConsentLook.onBrand,
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Fundo da doca: neutro, enchendo de laranja da esquerda até [progress]; em
/// 1 é o botão cheio, com halo.
class _DockPainter extends CustomPainter {
  const _DockPainter({
    required this.tone,
    required this.progress,
    required this.shine,
  });

  final ConsentDockTone tone;
  final double progress;
  final double shine;

  static const double _tip = 12;
  static const double _shineWidth = 120;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const radius = Radius.circular(ConsentLook.dockRadius);
    final shape = RRect.fromRectAndRadius(rect, radius);
    // Da metade em diante o recheio translúcido vira o laranja cheio.
    final ready = ((progress - 0.5) * 2).clamp(0.0, 1.0);

    canvas
      ..drawRRect(
        shape.shift(const Offset(0, 10)).deflate(6),
        Paint()
          ..color = Color.lerp(tone.shadow, const Color(0x99FF6A1A), ready)!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawRRect(
        shape,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, 0.6],
            colors: tone.fill,
          ).createShader(rect),
      )
      ..save()
      ..clipRRect(shape);

    if (progress > 0) {
      final fill = Rect.fromLTWH(0, 0, size.width * progress, size.height);
      canvas.drawRect(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: ready > 0 ? Alignment.topCenter : Alignment.centerLeft,
            end: ready > 0 ? Alignment.bottomCenter : Alignment.centerRight,
            stops: [0, ready > 0 ? 0.6 : 1],
            colors: [
              for (var i = 0; i < 2; i++)
                Color.lerp(tone.progress[i], ConsentDockTone.ready[i], ready)!,
            ],
          ).createShader(fill),
      );
      if (ready < 1) {
        final tip = Rect.fromLTRB(
          math.max(0, fill.right - _tip),
          0,
          fill.right,
          size.height,
        );
        canvas.drawRect(
          tip,
          Paint()
            ..shader = LinearGradient(
              colors: [
                tone.progressTip.withValues(alpha: 0),
                tone.progressTip.withValues(alpha: 1 - ready),
              ],
            ).createShader(tip),
        );
      }
    }
    if (shine > 0 && shine < 1) {
      final left = -_shineWidth + (size.width + _shineWidth) * shine;
      final band = Rect.fromLTWH(left, 0, _shineWidth, size.height);
      canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0x73FFFFFF), Color(0x00FFFFFF)],
          ).createShader(band),
      );
    }
    canvas.restore();
    JogarEdgeLight(
      radius: const BorderRadius.all(radius),
      top: Color.lerp(tone.edgeTop, const Color(0xFFFFB48C), ready)!,
      bottom: Color.lerp(tone.edge, const Color(0x00FFB48C), ready)!,
      reach: 24,
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_DockPainter old) =>
      old.progress != progress || old.shine != shine || old.tone != tone;
}

/// Um arco por aceite, aceso da esquerda para a direita.
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.track,
    required this.lit,
    required this.given,
  });

  final Color track;
  final Color lit;
  final int given;

  static const double _stroke = 3;
  static const double _gap = 0.36;

  @override
  void paint(Canvas canvas, Size size) {
    final arcs = ConsentTerm.values.length;
    final sweep = 2 * math.pi / arcs;
    final rect = (Offset.zero & size).deflate(2 + _stroke / 2);
    for (var i = 0; i < arcs; i++) {
      canvas.drawArc(
        rect,
        math.pi / 2 + i * sweep + _gap / 2,
        sweep - _gap,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..color = i < given ? lit : track,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.track != track || old.lit != lit || old.given != given;
}
