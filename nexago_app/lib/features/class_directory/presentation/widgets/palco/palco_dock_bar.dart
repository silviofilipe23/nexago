import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/peladas_glass.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import 'palco_glyph.dart';
import 'palco_look.dart';
import 'palco_text.dart';

/// Doca do pé da tela: a turma escolhida e o botão que age sobre ela.
///
/// Tem 72 de altura no desenho. Como toda barra, a letra dela para em
/// [PalcoLook.maxFixedTextScale]; quando texto e botão não cabem lado a lado
/// (320 de largura, "Fale com a arena" com fonte grande), o botão perde o
/// ícone e, por fim, desce para a linha de baixo e a doca fica mais alta.
class PalcoDockBar extends StatelessWidget {
  const PalcoDockBar({
    super.key,
    required this.state,
    required this.tone,
    required this.onAction,
  });

  final PalcoDockState state;
  final ClassOriginTone tone;
  final VoidCallback? onAction;

  static const double _minHeight = 72;
  static const double _inset = 8;
  static const double _textInset = 18;
  static const double _gap = 10;

  /// O menor espaço em que o título ainda diz qual é a turma.
  static const double _titleRoom = 120;
  static const double _titleShrink = 0.85;

  @override
  Widget build(BuildContext context) => _DockGlass(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: PalcoLook.maxFixedTextScale,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final room = constraints.maxWidth - _textInset - _gap - _inset;
              final least = _leastTitle(context);
              for (final icon in [true, false]) {
                final button = _button(icon: icon);
                if (room - button.widthIn(context) >= least) {
                  return _inline(button);
                }
              }
              return _stacked();
            },
          ),
        ),
      );

  _DockButton _button({required bool icon}) => _DockButton(
        state: state,
        tone: tone,
        onTap: state.enabled ? onAction : null,
        showIcon: icon,
      );

  double _leastTitle(BuildContext context) {
    final title = TextSpan(
      text: state.title,
      style: _DockText.titleStyle(context.themeColors),
    );
    return math.min(
      sumulaTextWidth(context, title) * _titleShrink,
      MediaQuery.textScalerOf(context).scale(_titleRoom),
    );
  }

  Widget _inline(_DockButton button) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(_textInset, _inset, _inset, _inset),
          child: Row(
            children: [
              Expanded(child: _DockText(state: state)),
              const SizedBox(width: _gap),
              button,
            ],
          ),
        ),
      );

  Widget _stacked() => Padding(
        padding: const EdgeInsets.all(_inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, _inset),
              child: _DockText(state: state),
            ),
            _button(icon: true),
          ],
        ),
      );
}

/// Vidro com o fio de luz, e a sombra só por fora: por baixo ela sujaria o
/// desfoque.
class _DockGlass extends StatelessWidget {
  const _DockGlass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(PalcoLook.dockRadius);
    Color white(double alpha) =>
        AppColors.white.withValues(alpha: colors.isDark ? alpha : 0);
    return CustomPaint(
      painter: _DockShadow(
        AppColors.black.withValues(alpha: colors.isDark ? 0.55 : 0.18),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: PeladasGlass.blur(1),
          child: CustomPaint(
            foregroundPainter: PalcoLook.edge(
              colors,
              radius: PalcoLook.dockRadius,
              top: 0.28,
              bottom: 0.11,
            ),
            child: ColoredBox(
              color: PalcoLook.dock(colors),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: const Alignment(-0.6, -3),
                    end: const Alignment(0.6, 3),
                    colors: [white(0.15), white(0.05)],
                    stops: const [0, 0.55],
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockShadow extends CustomPainter {
  const _DockShadow(this.color);

  final Color color;

  static const double _drop = 18;
  static const double _blur = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final dock = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(PalcoLook.dockRadius),
    );
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(dock.outerRect.inflate(2 * _blur))
          ..addRRect(dock),
      )
      ..drawRRect(
        dock.shift(const Offset(0, _drop)),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(_blur),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_DockShadow old) => old.color != color;
}

/// "Vôlei Intermediário A" e "Seg 19:00 · Experimental grátis". Ao trocar de
/// turma o texto entra de novo, e o leitor de tela anuncia.
class _DockText extends StatefulWidget {
  const _DockText({required this.state});

  final PalcoDockState state;

  static TextStyle titleStyle(AppThemeColors colors) => SumulaType.sora(
        14.5,
        line: 20,
        weight: FontWeight.w700,
        spacing: -0.4,
        color: colors.onSurface,
      );

  @override
  State<_DockText> createState() => _DockTextState();
}

class _DockTextState extends State<_DockText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: PalcoLook.swap,
    value: 1,
  );
  late final Animation<double> _curved =
      _enter.drive(CurveTween(curve: PalcoLook.curve));

  static const double _rise = 6;
  static const double _faint = 0.1;

  static (String, String, String) _words(PalcoDockState s) =>
      (s.title, s.when, s.condition);

  @override
  void didUpdateWidget(_DockText old) {
    super.didUpdateWidget(old);
    if (_words(old.state) == _words(widget.state)) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _enter.forward(from: 0);
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        label: [
          widget.state.title,
          if (widget.state.when.isNotEmpty) widget.state.when,
          widget.state.condition,
        ].join('. '),
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _curved,
          builder: (context, child) => Opacity(
            opacity: _faint + (1 - _faint) * _curved.value,
            child: Transform.translate(
              offset: Offset(0, _rise * (1 - _curved.value)),
              child: child,
            ),
          ),
          child: _texts(context.themeColors),
        ),
      );

  Widget _texts(AppThemeColors colors) {
    final state = widget.state;
    final plain = PalcoLook.support(colors);
    final tone = switch (state.tone) {
      PalcoDockTone.open => colors.win,
      PalcoDockTone.full => colors.pending,
      PalcoDockTone.neutral => plain,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        PalcoFitText(state.title, style: _DockText.titleStyle(colors)),
        const SizedBox(height: 1),
        Text.rich(
          TextSpan(
            children: [
              if (state.when.isNotEmpty) TextSpan(text: '${state.when} · '),
              TextSpan(text: state.condition, style: TextStyle(color: tone)),
            ],
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: SumulaType.sora(
            12,
            line: 16,
            weight: FontWeight.w600,
            spacing: -0.2,
            color: plain,
          ),
        ),
      ],
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.state,
    required this.tone,
    required this.onTap,
    required this.showIcon,
  });

  final PalcoDockState state;
  final ClassOriginTone tone;

  /// `null` = desligado.
  final VoidCallback? onTap;
  final bool showIcon;

  static const Key _key = Key('class-provider-contact');
  static const double _height = 56;
  static const double _radius = 20;
  static const double _left = 16;
  static const double _right = 18;
  static const double _icon = 19;
  static const double _iconGap = 8;

  static TextStyle _style(Color? color) => SumulaType.sora(
        14,
        line: 20,
        weight: FontWeight.w800,
        spacing: -0.35,
        color: color,
      );

  double get _start => showIcon ? _left : _right;

  double widthIn(BuildContext context) =>
      _start +
      (showIcon ? _icon + _iconGap : 0) +
      sumulaTextWidth(
        context,
        TextSpan(text: state.actionLabel, style: _style(null)),
      ) +
      _right;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(_radius);
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        key: _key,
        container: true,
        button: true,
        enabled: false,
        label: state.semanticLabel,
        excludeSemantics: true,
        child: _face(
          ink: PalcoLook.quiet(colors),
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: 0.10),
            borderRadius: radius,
          ),
        ),
      );
    }
    return SumulaPressable(
      key: _key,
      label: state.semanticLabel,
      radius: _radius,
      onTap: tap,
      child: CustomPaint(
        foregroundPainter: JogarEdgeLight(
          radius: radius,
          top: AppColors.white.withValues(alpha: 0.38),
          bottom: AppColors.white.withValues(alpha: 0),
          reach: _radius,
        ),
        child: _face(
          ink: PalcoLook.onTone,
          decoration: BoxDecoration(
            color: tone.base,
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: tone.base.withValues(alpha: 0.7),
                offset: const Offset(0, 8),
                blurRadius: 20,
                spreadRadius: -8,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _face({required Color ink, required BoxDecoration decoration}) =>
      Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: EdgeInsets.only(left: _start, right: _right),
        decoration: decoration,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showIcon) ...[
              PalcoIcon(
                state.action == PalcoDockAction.bookTrial
                    ? PalcoGlyph.calendar
                    : PalcoGlyph.chat,
                size: _icon,
                stroke: 2.3,
                color: ink,
              ),
              const SizedBox(width: _iconGap),
            ],
            Flexible(
              child: Text(
                state.actionLabel,
                textAlign: TextAlign.center,
                style: _style(ink),
              ),
            ),
          ],
        ),
      );
}
