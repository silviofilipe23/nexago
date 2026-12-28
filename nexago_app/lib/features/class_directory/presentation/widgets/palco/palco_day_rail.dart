import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import 'palco_look.dart';
import 'palco_text.dart';

/// Régua de dias: células iguais na largura recebida, a vaga escrita em cada
/// dia e um polegar que desliza até o escolhido.
///
/// Fica presa no topo da folha, então a altura é sempre [height]: a letra
/// cresce até [PalcoLook.maxFixedTextScale] e cede quando a célula é estreita.
/// O selo "HOJE" passa 8 acima da régua.
class PalcoDayRail extends StatelessWidget {
  const PalcoDayRail({
    super.key,
    required this.days,
    required this.selected,
    required this.onChanged,
    required this.tone,
  });

  final List<PalcoDay> days;

  /// Dia escolhido, em ISO.
  final int selected;
  final ValueChanged<int> onChanged;
  final ClassOriginTone tone;

  static const double height = 56;
  static const double _gap = 6;
  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final colors = context.themeColors;
    final index = days.indexWhere((d) => d.weekday == selected);
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: PalcoLook.maxFixedTextScale);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Dia da semana',
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cell =
                (constraints.maxWidth - _gap * (days.length - 1)) / days.length;
            final type = _RailType.fit(days, cell, scaler);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (index >= 0)
                  AnimatedPositioned(
                    duration: PalcoLook.motion(context, PalcoLook.slide),
                    curve: PalcoLook.curve,
                    left: index * (cell + _gap),
                    width: cell,
                    top: 0,
                    bottom: 0,
                    child: _Thumb(color: PalcoLook.thumb(colors)),
                  ),
                for (final (i, day) in days.indexed)
                  _slot(i, day, cell, type, scaler),
              ],
            );
          },
        ),
      ),
    );
  }

  /// O alvo de toque leva metade do vão de cada lado.
  Widget _slot(
    int i,
    PalcoDay day,
    double cell,
    _RailType type,
    TextScaler scaler,
  ) {
    final before = i == 0 ? 0.0 : _gap / 2;
    final after = i == days.length - 1 ? 0.0 : _gap / 2;
    return Positioned(
      left: i * (cell + _gap) - before,
      width: before + cell + after,
      top: 0,
      bottom: 0,
      child: _DayButton(
        key: Key('class-day-${day.weekday}'),
        day: day,
        selected: day.weekday == selected,
        onTap: () {
          if (day.weekday != selected) onChanged(day.weekday);
        },
        child: Padding(
          padding: EdgeInsets.only(left: before, right: after),
          child: _DayFace(
            day: day,
            selected: day.weekday == selected,
            tone: tone,
            type: type,
            scaler: scaler,
          ),
        ),
      ),
    );
  }
}

/// Letra da régua, igual em todas as células: encolhe junto quando a mais
/// larga não cabe e, se ficaria miúda, quebra "3 vagas" em duas linhas.
@immutable
class _RailType {
  const _RailType(this.label, this.signal, {required this.broken});

  factory _RailType.fit(List<PalcoDay> days, double cell, TextScaler scaler) {
    final room = cell - 2 * _inset;
    double factor(double room, Iterable<String> texts, TextStyle style) {
      final widest = [
        for (final t in texts)
          palcoTextWidth(TextSpan(text: t, style: style), scaler),
      ].reduce(math.max);
      return math.min(1, room / widest);
    }

    final label = palcoShrunk(
      _labelStyle,
      factor(room - dotSize - dotGap, days.map((d) => d.label), _labelStyle),
    );
    final signals = [for (final d in days) d.signal];
    final size = _signalStyle.fontSize!;
    final oneLine = factor(room, signals, _signalStyle);
    if (scaler.scale(size) * oneLine >= _smallest) {
      return _RailType(
        label,
        palcoShrunk(_signalStyle, oneLine),
        broken: false,
      );
    }
    // Duas linhas só cabem na altura no tamanho do desenho.
    final words = [for (final s in signals) ...s.split(' ')];
    final shrink =
        math.min(size / scaler.scale(size), factor(room, words, _signalStyle));
    return _RailType(
      label,
      palcoShrunk(_signalStyle, shrink)
          .copyWith(height: _brokenLine / scaler.scale(size * shrink)),
      broken: true,
    );
  }

  final TextStyle label;
  final TextStyle signal;
  final bool broken;

  static const double _inset = 1.5;
  static const double dotSize = 6;
  static const double dotGap = 4;

  /// Abaixo disto o sinal numa linha só não se lê.
  static const double _smallest = 9.2;
  static const double _brokenLine = 12;

  static final TextStyle _labelStyle = SumulaType.sora(
    14,
    line: 20,
    weight: FontWeight.w700,
    spacing: -0.3,
  );
  static final TextStyle _signalStyle = SumulaType.sora(
    10.5,
    line: 16,
    weight: FontWeight.w600,
    spacing: -0.3,
  );
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(PalcoDayRail._radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0xB3000000),
              offset: Offset(0, 8),
              blurRadius: 20,
              spreadRadius: -8,
            ),
          ],
        ),
      );
}

/// Dia com turma é botão; sem turma, só se lê.
class _DayButton extends StatelessWidget {
  const _DayButton({
    super.key,
    required this.day,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final PalcoDay day;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => day.hasClass
      ? SumulaPressable(
          label: day.semanticLabel,
          selected: selected,
          radius: PalcoDayRail._radius,
          onTap: onTap,
          child: child,
        )
      : Semantics(
          container: true,
          button: true,
          enabled: false,
          label: day.semanticLabel,
          excludeSemantics: true,
          child: child,
        );
}

class _DayFace extends StatelessWidget {
  const _DayFace({
    required this.day,
    required this.selected,
    required this.tone,
    required this.type,
    required this.scaler,
  });

  final PalcoDay day;
  final bool selected;
  final ClassOriginTone tone;
  final _RailType type;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final filled = day.hasClass && !selected;
    return CustomPaint(
      foregroundPainter: filled
          ? PalcoLook.edge(
              colors,
              radius: PalcoDayRail._radius,
              top: 0.12,
              bottom: 0.05,
            )
          : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: filled ? PalcoLook.control(colors) : null,
          borderRadius: BorderRadius.circular(PalcoDayRail._radius),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _texts(context, colors),
            if (day.isToday)
              Positioned(top: -8, child: _TodayBadge(color: tone.base)),
          ],
        ),
      ),
    );
  }

  Widget _texts(BuildContext context, AppThemeColors colors) {
    final duration = PalcoLook.motion(context, PalcoLook.fade);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: duration,
              style: type.label.copyWith(color: _labelColor(colors)),
              child: Text(day.label, maxLines: 1, textScaler: scaler),
            ),
            if (day.hasAthleteLevel) ...[
              const SizedBox(width: _RailType.dotGap),
              Container(
                width: _RailType.dotSize,
                height: _RailType.dotSize,
                decoration: BoxDecoration(
                  color: tone.base,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
        AnimatedDefaultTextStyle(
          duration: duration,
          style: type.signal.copyWith(color: _signalColor(colors)),
          child: Text(
            type.broken ? day.signal.replaceFirst(' ', '\n') : day.signal,
            maxLines: type.broken ? 2 : 1,
            softWrap: false,
            textAlign: TextAlign.center,
            textScaler: scaler,
          ),
        ),
      ],
    );
  }

  Color _labelColor(AppThemeColors colors) {
    if (!day.hasClass) return PalcoLook.soft(colors);
    return selected ? PalcoLook.onThumb(colors) : colors.onSurface;
  }

  Color _signalColor(AppThemeColors colors) {
    if (!day.hasClass) return PalcoLook.soft(colors);
    if (day.openSpots > 0) {
      return selected ? PalcoLook.winOnThumb(colors) : colors.win;
    }
    return selected ? PalcoLook.pendingOnThumb(colors) : colors.pending;
  }
}

class _TodayBadge extends StatelessWidget {
  const _TodayBadge({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadii.pillAll,
        ),
        child: Text(
          'HOJE',
          // Selo de tamanho fixo na borda da célula; o leitor de tela já diz.
          textScaler: TextScaler.noScaling,
          style: SumulaType.mono(
            10,
            line: 16,
            spacing: 0.4,
            color: PalcoLook.onTone,
          ),
        ),
      );
}
