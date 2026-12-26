import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/athlete_training.dart';
import '../../domain/training_agenda_month.dart';
import 'training_origin_widgets.dart';

/// Átomos da Agenda "Mês vivo": tons por origem nos dois temas, as formas que
/// marcam cada treino e os gestos (toque com escala, página que desliza).

/// Duração das transições — zero com "reduzir movimento" ligado.
Duration agendaMotion(BuildContext context, [int milliseconds = 220]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// Cor da origem para texto e forma sobre as superfícies do tema (no claro o
/// azul e o lilás crus não têm contraste).
Color agendaOriginTone(TrainingOrigin o, AppThemeColors c) => switch (o) {
  TrainingOrigin.arena => c.brandText,
  _ when c.isDark => trainingOriginColor(o),
  TrainingOrigin.private => c.invite,
  TrainingOrigin.center => c.squad,
};

/// Fundo tingido do card da origem.
Color agendaOriginSurface(TrainingOrigin o, AppThemeColors c) => c.isDark
    ? switch (o) {
        TrainingOrigin.private => const Color(0xFF101A2B),
        TrainingOrigin.arena => const Color(0xFF28150B),
        TrainingOrigin.center => const Color(0xFF1D1729),
      }
    : Color.alphaBlend(
        trainingOriginColor(o).withValues(alpha: 0.12),
        AppColors.white,
      );

/// Círculo tingido do dia que bate com o filtro.
Color agendaOriginDayFill(TrainingOrigin o, AppThemeColors c) => c.isDark
    ? switch (o) {
        TrainingOrigin.private => const Color(0xFF1A2C4A),
        TrainingOrigin.arena => const Color(0xFF4A2410),
        TrainingOrigin.center => const Color(0xFF33264C),
      }
    : Color.alphaBlend(
        trainingOriginColor(o).withValues(alpha: 0.26),
        c.canvas,
      );

/// Folha do dia e os cards neutros dentro dela.
Color agendaSheetColor(AppThemeColors c) =>
    c.isDark ? c.surfaceRaised : c.surfaceCard;
Color agendaCardColor(AppThemeColors c) =>
    c.isDark ? c.surfaceSheet : c.surfaceRaised;

/// Texto secundário (72%): o `dim` das outras telas não chega a 4,5:1.
Color agendaMute(AppThemeColors c) => c.onSurface.withValues(alpha: 0.72);

/// Vermelho de texto pequeno: o da marca não chega a 4,5:1 no fundo tingido.
Color agendaAbsentText(AppThemeColors c) =>
    c.isDark ? const Color(0xFFFF6B62) : c.live;

// ── formas ───────────────────────────────────────────────────────────────

enum AgendaGlyphShape {
  circle,
  square,
  diamond,
  hollowDiamond,
  check,
  cross,
  ring,
  clock,
}

AgendaGlyphShape agendaOriginShape(TrainingOrigin o) => switch (o) {
  TrainingOrigin.private => AgendaGlyphShape.circle,
  TrainingOrigin.arena => AgendaGlyphShape.square,
  TrainingOrigin.center => AgendaGlyphShape.diamond,
};

/// Forma e cor da marca do treino na grade. Com [filtered], o "feito" veste a
/// cor da origem (o verde some para o filtro se ler de longe).
(AgendaGlyphShape, Color) agendaMarkOf(
  TrainingSession t,
  AppThemeColors c, {
  bool filtered = false,
}) => switch (trainingAgendaMark(t)) {
  TrainingAgendaMark.done => (
    AgendaGlyphShape.check,
    filtered ? agendaOriginTone(t.origin, c) : c.win,
  ),
  TrainingAgendaMark.absent => (AgendaGlyphShape.cross, c.live),
  TrainingAgendaMark.excused => (AgendaGlyphShape.ring, c.pending),
  TrainingAgendaMark.awaiting => (
    AgendaGlyphShape.hollowDiamond,
    agendaOriginTone(t.origin, c),
  ),
  TrainingAgendaMark.ahead => (
    agendaOriginShape(t.origin),
    agendaOriginTone(t.origin, c),
  ),
};

/// Forma pequena desenhada numa caixa de 12.
class AgendaGlyph extends StatelessWidget {
  const AgendaGlyph(
    this.shape, {
    super.key,
    required this.color,
    this.size = 10,
  });

  final AgendaGlyphShape shape;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(shape, color),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.shape, this.color);

  final AgendaGlyphShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 12);
    const center = Offset(6, 6);
    final fill = Paint()..color = color;
    Paint stroke(double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path diamond(double r) => Path()
      ..moveTo(6, 6 - r)
      ..lineTo(6 + r, 6)
      ..lineTo(6, 6 + r)
      ..lineTo(6 - r, 6)
      ..close();
    switch (shape) {
      case AgendaGlyphShape.circle:
        canvas.drawCircle(center, 4.2, fill);
      case AgendaGlyphShape.square:
        canvas.drawRRect(
          RRect.fromLTRBR(2, 2, 10, 10, const Radius.circular(1.8)),
          fill,
        );
      case AgendaGlyphShape.diamond:
        canvas.drawPath(diamond(5.4), fill);
      case AgendaGlyphShape.hollowDiamond:
        canvas.drawPath(diamond(4), stroke(1.8));
      case AgendaGlyphShape.check:
        canvas.drawPath(
          Path()
            ..moveTo(1.8, 6.5)
            ..lineTo(4.6, 9.3)
            ..lineTo(10.2, 3.3),
          stroke(2.2),
        );
      case AgendaGlyphShape.cross:
        canvas
          ..drawLine(
            const Offset(2.5, 2.5),
            const Offset(9.5, 9.5),
            stroke(2.4),
          )
          ..drawLine(
            const Offset(9.5, 2.5),
            const Offset(2.5, 9.5),
            stroke(2.4),
          );
      case AgendaGlyphShape.ring:
        canvas.drawCircle(center, 4, stroke(2.2));
      case AgendaGlyphShape.clock:
        canvas
          ..drawCircle(center, 4.8, stroke(1.4))
          ..drawPath(
            Path()
              ..moveTo(6, 3.8)
              ..lineTo(6, 6.2)
              ..lineTo(7.6, 7.2),
            stroke(1.4),
          );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.shape != shape || old.color != color;
}

// ── toque e gesto ────────────────────────────────────────────────────────

/// Alvo de toque que encolhe ao pressionar. Com [label], o leitor de tela
/// ouve só ele; sem, o texto de dentro.
class AgendaTap extends StatefulWidget {
  const AgendaTap({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.expanded,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final bool? selected;
  final bool? expanded;

  @override
  State<AgendaTap> createState() => _AgendaTapState();
}

class _AgendaTapState extends State<AgendaTap> {
  bool _down = false;

  void _press(bool down) {
    if (widget.onTap != null && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      expanded: widget.expanded,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onTap,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: agendaMotion(context, 120),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Página que acompanha o dedo na horizontal: solta depois do limiar, chama
/// [onPrevious]/[onNext] e o conteúdo novo entra do outro lado; antes dele,
/// volta ao lugar. Sem callback, o gesto só resiste.
class AgendaSwipe extends StatefulWidget {
  const AgendaSwipe({
    super.key,
    required this.child,
    this.onPrevious,
    this.onNext,
  });

  final Widget child;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  State<AgendaSwipe> createState() => _AgendaSwipeState();
}

class _AgendaSwipeState extends State<AgendaSwipe>
    with SingleTickerProviderStateMixin {
  static const _distance = 56.0;
  static const _velocity = 450.0;
  static const _entry = 64.0;

  late final AnimationController _settle = AnimationController(vsync: this)
    ..addListener(() {
      final left = 1 - Curves.easeOutCubic.transform(_settle.value);
      setState(() => _dx = _from * left);
    });
  double _dx = 0;
  double _from = 0;

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _settleFrom(double from) {
    final duration = agendaMotion(context);
    if (duration == Duration.zero) {
      setState(() => _dx = 0);
      return;
    }
    _from = from;
    _settle
      ..duration = duration
      ..forward(from: 0);
  }

  void _update(DragUpdateDetails d) {
    final target = _dx + d.delta.dx;
    final blocked = (target > 0 ? widget.onPrevious : widget.onNext) == null;
    setState(() => _dx += d.delta.dx * (blocked ? 0.25 : 1));
  }

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final flung = v.abs() > _velocity && v.sign == _dx.sign;
    final go = _dx > 0 ? widget.onPrevious : widget.onNext;
    if (go == null || !(flung || _dx.abs() > _distance)) {
      _settleFrom(_dx);
      return;
    }
    final side = -_dx.sign;
    go();
    _settleFrom(side * _entry);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragStart: (_) => _settle.stop(),
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: () => _settleFrom(_dx),
      child: Opacity(
        opacity: (1 - _dx.abs() / 180).clamp(0.3, 1),
        child: Transform.translate(offset: Offset(_dx, 0), child: widget.child),
      ),
    );
  }
}

/// Entrada curta (aparece e sobe [rise]) toda vez que a `key` muda.
class AgendaFadeIn extends StatelessWidget {
  const AgendaFadeIn({super.key, required this.child, this.rise = 0});

  final Widget child;
  final double rise;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: agendaMotion(context),
      curve: Curves.easeOut,
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, rise * (1 - v)),
          child: child,
        ),
      ),
    );
  }
}

/// Botão em pílula da folha (Vou, Não vou, Agendar particular…).
class AgendaPillButton extends StatelessWidget {
  const AgendaPillButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.height = 50,
    this.loading = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;
  final double height;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return AgendaTap(
      label: label,
      onTap: loading ? null : onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: loading
            ? SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: foreground,
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: AppTypography.ui(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
      ),
    );
  }
}
