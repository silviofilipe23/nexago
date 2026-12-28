import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_trial_sheet.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Um dia da régua: cápsula tocável com as vagas ou, sem aula com vaga, só o
/// número e um traço.
class TrialDayCell extends StatelessWidget {
  const TrialDayCell({
    super.key,
    required this.day,
    required this.width,
    required this.selected,
    required this.tone,
    required this.onTap,
  });

  final TrialDay day;
  final double width;
  final bool selected;
  final ClassOriginTone tone;
  final VoidCallback onTap;

  /// Quanto o toque passa da cápsula de cada lado: metade do vão entre dois
  /// dias. A peça ocupa a largura do desenho mais estas duas metades.
  static const double reach = 3;

  /// Largura do dia sem aula com vaga.
  static const double closedWidth = 28;

  static const double _radius = 18;
  static const double _vertical = 7;
  static const double _textHeight = 52;

  /// Cápsula estreita: o ponto do nível encosta no canto, longe do nome.
  static const double _narrow = 58;

  static double heightOf(TextScaler scaler) =>
      2 * _vertical + scaler.scale(1) * _textHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (!day.hasClass) {
      return Semantics(
        container: true,
        label: day.semanticLabel,
        excludeSemantics: true,
        child: SizedBox(width: width + 2 * reach, child: _closed(colors)),
      );
    }
    return SumulaPressable(
      label: day.semanticLabel,
      selected: selected,
      radius: _radius,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: reach),
        child: _open(context, colors),
      ),
    );
  }

  Widget _open(BuildContext context, AppThemeColors colors) {
    final dot = width < _narrow ? 5.0 : 8.0;
    final ink = selected ? PalcoLook.onThumb(colors) : colors.onSurface;
    return CustomPaint(
      foregroundPainter: selected
          ? null
          : PalcoLook.edge(colors, radius: _radius, top: 0.14, bottom: 0.05),
      child: AnimatedContainer(
        duration: PalcoLook.motion(context, PalcoLook.fade),
        width: width,
        padding: const EdgeInsets.symmetric(vertical: _vertical),
        decoration: BoxDecoration(
          color: selected
              ? PalcoLook.thumb(colors)
              : TrialSheetLook.control(colors),
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: [
            if (selected)
              BoxShadow(
                color: AppColors.black
                    .withValues(alpha: colors.isDark ? 0.7 : 0.3),
                offset: const Offset(0, 8),
                blurRadius: 20,
                spreadRadius: -8,
              ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            _texts(
              day.label,
              SumulaType.sora(
                11.5,
                line: 14,
                weight: FontWeight.w600,
                spacing: -0.3,
                color: selected
                    ? ink.withValues(alpha: 0.78)
                    : PalcoLook.support(colors),
              ),
              SumulaType.sora(
                19,
                line: 23,
                weight: FontWeight.w800,
                spacing: -0.6,
                color: ink,
              ),
              foot: _Line(
                day.signal,
                SumulaType.sora(
                  10.5,
                  line: 14,
                  weight: FontWeight.w700,
                  spacing: -0.3,
                  color: selected ? PalcoLook.winOnThumb(colors) : colors.win,
                ),
              ),
            ),
            if (day.hasAthleteLevel)
              Positioned(
                right: dot,
                top: dot - _vertical,
                child: TrialLevelDot(tone.base),
              ),
          ],
        ),
      ),
    );
  }

  Widget _closed(AppThemeColors colors) {
    final ink = PalcoLook.soft(colors);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _vertical),
      child: _texts(
        day.label,
        SumulaType.sora(10.5, line: 14, spacing: -0.3, color: ink),
        SumulaType.sora(14, line: 23, spacing: -0.4, color: ink),
        foot: const Padding(
          padding: EdgeInsets.only(top: 6),
          child: TrialNoClassMark(),
        ),
      ),
    );
  }

  Widget _texts(
    String label,
    TextStyle labelStyle,
    TextStyle numberStyle, {
    required Widget foot,
  }) =>
      Column(
        children: [
          _Line(label, labelStyle),
          _Line(day.number, numberStyle),
          foot,
        ],
      );
}

/// Uma linha que encolhe para caber na cápsula.
class _Line extends StatelessWidget {
  const _Line(this.text, this.style);

  final String text;
  final TextStyle style;

  static const double _inset = 2;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.textScalerOf(context).scale(1) *
            style.fontSize! *
            style.height!,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _inset),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, maxLines: 1, style: style),
          ),
        ),
      );
}

/// Ponto na cor da origem: tem aula do nível do atleta.
class TrialLevelDot extends StatelessWidget {
  const TrialLevelDot(this.color, {super.key});

  final Color color;

  static const double _size = 7;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: _size),
      );
}

/// Traço do dia sem aula com vaga.
class TrialNoClassMark extends StatelessWidget {
  const TrialNoClassMark({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: PalcoLook.soft(context.themeColors),
          borderRadius: BorderRadius.circular(2),
        ),
        child: const SizedBox(width: 10, height: 2),
      );
}
