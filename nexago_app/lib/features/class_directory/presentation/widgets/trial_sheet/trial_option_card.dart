import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../domain/class_directory_logic.dart'
    show directorySpotsLabel, isAthleteClassLevel;
import '../../../domain/class_trial.dart';
import '../../../domain/class_trial_sheet.dart';
import '../imersiva/class_look.dart';
import '../palco/palco_look.dart';
import '../palco/palco_text.dart';
import 'trial_card_parts.dart';
import 'trial_card_type.dart';
import 'trial_sheet_look.dart';

/// Cartão alto: a única aula do dia ou, encurtado, a sugestão depois de um
/// erro. Também é o corpo da marcada, com o selo no lugar das vagas.
class TrialTallCard extends StatelessWidget {
  const TrialTallCard({
    super.key,
    required this.option,
    required this.today,
    required this.metrics,
    required this.height,
    required this.light,
    required this.tag,
    required this.semanticLabel,
    this.place,
    this.seal,
    this.selected,
    this.onTap,
  });

  final ClassTrialOption option;
  final String today;
  final TrialTallMetrics metrics;

  /// Altura do conteúdo. O cartão pode estar menor, crescendo até ela.
  final double height;
  final TrialCardLight? light;
  final Widget tag;
  final String semanticLabel;

  /// Linha sob o professor; sem ela, a quadra.
  final String? place;

  /// Marca de confirmada ou de aguardando, no lugar das vagas.
  final Widget? seal;
  final bool? selected;

  /// `null` quando não há o que escolher.
  final VoidCallback? onTap;

  static const double _inset = 20;
  static const double _sideGap = 8;

  /// O selo desce um pouco mais que as vagas, para o meio do horário.
  static const double _sealDrop = 2;

  @override
  Widget build(BuildContext context) {
    final type = TrialCardType.of(context);
    final card = TrialCardGround(
      light: light,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: height,
          maxHeight: height,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: type.body),
            child: _content(context, type),
          ),
        ),
      ),
    );
    final tap = onTap;
    return tap == null
        ? Semantics(
            container: true,
            selected: selected,
            label: semanticLabel,
            excludeSemantics: true,
            child: card,
          )
        : SumulaPressable(
            label: semanticLabel,
            selected: selected,
            radius: TrialSheetLook.cardRadius,
            onTap: tap,
            child: card,
          );
  }

  Widget _content(BuildContext context, TrialCardType type) {
    final colors = context.themeColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _inset,
        metrics.top,
        _inset,
        metrics.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tag,
          SizedBox(height: metrics.tagGap),
          if (type.stacked) _stackedHead(colors, type) else _head(colors, type),
          const Spacer(),
          if (metrics.divided) ...[
            ColoredBox(
              color: TrialSheetLook.divider(colors),
              child: const SizedBox(height: 1, width: double.infinity),
            ),
            SizedBox(height: metrics.personGap),
          ],
          _Person(name: option.teacherName, place: place ?? option.place),
          // Marcada, o selo já está ao lado do horário.
          if (type.stacked && seal == null) ...[
            const SizedBox(height: TrialCardType.spotsGap),
            TrialSpotsLine(option.spotsLeft),
          ],
        ],
      ),
    );
  }

  Widget _head(AppThemeColors colors, TrialCardType type) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _day(colors),
                _hour(),
                SizedBox(height: metrics.nameGap),
                _name(colors, type),
              ],
            ),
          ),
          const SizedBox(width: _sideGap),
          Padding(
            padding: EdgeInsets.only(
              top: metrics.sideTop + (seal == null ? 0 : _sealDrop),
            ),
            child: seal ??
                SizedBox(
                  width: TrialSpotsColumn.width,
                  child: TrialSpotsColumn(option.spotsLeft),
                ),
          ),
        ],
      );

  Widget _stackedHead(AppThemeColors colors, TrialCardType type) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _day(colors),
          Row(
            children: [
              Expanded(child: _hour()),
              if (seal case final seal?) ...[
                const SizedBox(width: _sideGap),
                seal,
              ],
            ],
          ),
          SizedBox(height: metrics.nameGap),
          _name(colors, type),
        ],
      );

  Widget _day(AppThemeColors colors) => PalcoFitText(
        trialLongDay(option.date, today),
        style: TrialCardType.day(ClassLook.strong(colors)),
      );

  Widget _hour() => TrialHour(
        start: option.startTime,
        end: option.endTime,
        size: metrics.hour,
        endSize: 15,
        gap: 8,
      );

  Widget _name(AppThemeColors colors, TrialCardType type) {
    final style = TrialCardType.title(colors.onSurface);
    return type.nameLines == 1
        ? PalcoFitText(option.className, style: style)
        : Text(
            option.className,
            maxLines: type.nameLines,
            overflow: TextOverflow.ellipsis,
            textScaler: type.name,
            style: style,
          );
  }
}

/// Iniciais, nome do professor e onde é.
class _Person extends StatelessWidget {
  const _Person({required this.name, required this.place});

  final String name;
  final String place;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (name.isEmpty && place.isEmpty) {
      return const SizedBox(height: TrialCardType.personDisc);
    }
    return Row(
      children: [
        if (name.isNotEmpty) ...[
          TrialInitials(name, size: TrialCardType.personDisc),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name.isNotEmpty)
                PalcoFitText(
                  name,
                  style: TrialCardType.person(colors.onSurface),
                ),
              if (place.isNotEmpty)
                PalcoFitText(
                  place,
                  style: TrialCardType.place(PalcoLook.support(colors)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cartão curto: um de dois ou mais no mesmo dia, sempre tocável.
class TrialCompactCard extends StatelessWidget {
  const TrialCompactCard({
    super.key,
    required this.option,
    required this.today,
    required this.athleteLevel,
    required this.selected,
    required this.dense,
    required this.tone,
    required this.onTap,
  });

  final ClassTrialOption option;
  final String today;
  final String? athleteLevel;
  final bool selected;
  final bool dense;
  final ClassOriginTone tone;

  /// `null` enquanto salva.
  final VoidCallback? onTap;

  static const double _inset = 18;
  static const double _hourSize = TrialCardType.compactHour;
  static const double _tagGap = 12;
  static const double _hourTop = 2;

  @override
  Widget build(BuildContext context) {
    final type = TrialCardType.of(context);
    final metrics = TrialCompactMetrics.of(dense: dense);
    final label = trialOptionSemanticLabel(
      option,
      today: today,
      athleteLevel: athleteLevel,
    );
    final card = SizedBox(
      // Com fonte grande os cartões rolam: cada um tem a altura do que diz.
      height: type.stacked ? null : type.compact(dense: dense),
      child: TrialCardGround(
        light: selected ? TrialCardLight.chosen(tone.base) : null,
        radius: TrialSheetLook.compactRadius,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: type.body),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              _inset,
              metrics.top,
              _inset,
              metrics.bottom,
            ),
            child: type.stacked
                ? _stacked(context, type, metrics)
                : _sideBySide(context, metrics),
          ),
        ),
      ),
    );
    final tap = onTap;
    return tap == null
        ? Semantics(
            container: true,
            button: true,
            enabled: false,
            selected: selected,
            label: label,
            excludeSemantics: true,
            child: card,
          )
        : SumulaPressable(
            label: label,
            selected: selected,
            radius: TrialSheetLook.compactRadius,
            onTap: tap,
            child: card,
          );
  }

  bool get _mine => isAthleteClassLevel(option.level, athleteLevel);

  Widget _tag(AppThemeColors colors, String text) => TrialTag(
        text,
        fill: _mine ? tone.base : null,
        ink: _mine ? PalcoLook.onTone : PalcoLook.support(colors),
      );

  Widget _hour() => TrialHour(
        start: option.startTime,
        end: option.endTime,
        size: _hourSize,
        endSize: 13,
        gap: 6,
      );

  Widget _sideBySide(BuildContext context, TrialCompactMetrics metrics) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tag = _tagFor(context, constraints.maxWidth);
            return SizedBox(
              height: MediaQuery.textScalerOf(context).scale(_hourSize) *
                  metrics.hourLine /
                  _hourSize,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: _hourTop),
                      child:
                          Align(alignment: Alignment.topLeft, child: _hour()),
                    ),
                  ),
                  if (tag.isNotEmpty) ...[
                    const SizedBox(width: _tagGap),
                    Padding(
                      padding: EdgeInsets.only(top: metrics.sideTop),
                      child: _tag(colors, tag),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PalcoFitText(
                      option.className,
                      style: TrialCardType.compactTitle(colors.onSurface),
                    ),
                    SizedBox(height: metrics.whoGap),
                    _who(colors, 1),
                  ],
                ),
              ),
              const SizedBox(width: _tagGap),
              Padding(
                padding: EdgeInsets.only(bottom: metrics.sideBottom),
                child: _spots(colors),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Intermediário · seu nível"; sem espaço ao lado do horário, "seu nível".
  String _tagFor(BuildContext context, double width) {
    final full = trialLevelTag(option, athleteLevel);
    if (!_mine) return full;
    final scaler = MediaQuery.textScalerOf(context);
    final hour = palcoTextWidth(
      TextSpan(
        text: '${option.startTime} ',
        style: TrialCardType.hour(_hourSize, TrialTag.ink0),
        children: [
          TextSpan(
            text: 'às ${option.endTime}',
            style: TrialCardType.end(13, TrialTag.ink0),
          ),
        ],
      ),
      scaler,
    );
    final tag = TrialTag.widthOf(full, scaler, full: true);
    return hour + _tagGap + tag <= width ? full : 'Seu nível';
  }

  Widget _spots(AppThemeColors colors) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TrialSpotDots(option.spotsLeft),
          const SizedBox(height: 6),
          Text(
            directorySpotsLabel(option.spotsLeft),
            maxLines: 1,
            style: TrialCardType.spots(
              option.spotsLeft > 0 ? colors.win : colors.pending,
            ),
          ),
        ],
      );

  Widget _stacked(
    BuildContext context,
    TrialCardType type,
    TrialCompactMetrics metrics,
  ) {
    final colors = context.themeColors;
    final tag = trialLevelTag(option, athleteLevel);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tag.isNotEmpty) _tag(colors, tag),
        const SizedBox(height: 2),
        _hour(),
        Text(
          option.className,
          maxLines: type.nameLines,
          overflow: TextOverflow.ellipsis,
          textScaler: type.name,
          style: TrialCardType.compactTitle(colors.onSurface),
        ),
        SizedBox(height: metrics.whoGap),
        _who(colors, type.nameLines),
        const SizedBox(height: TrialCardType.spotsGap),
        TrialSpotsLine(option.spotsLeft),
      ],
    );
  }

  /// "Bruno Lima · Quadra 2", com o disco do professor.
  Widget _who(AppThemeColors colors, int lines) {
    final text = [option.teacherName, option.place]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    final style = TrialCardType.place(PalcoLook.support(colors));
    return Row(
      children: [
        if (option.teacherName.isNotEmpty) ...[
          TrialInitials(option.teacherName, size: TrialCardType.compactDisc),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: lines == 1
              ? PalcoFitText(text, style: style)
              : Text(
                  text,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
        ),
      ],
    );
  }
}
