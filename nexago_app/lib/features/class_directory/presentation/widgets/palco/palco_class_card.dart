import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arena/domain/aulas/arena_class_logic.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../schedule_plans/domain/schedule_plan_logic.dart'
    show scheduleWeekdayLong;
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import '../imersiva/class_look.dart';
import 'palco_class_type.dart';
import 'palco_look.dart';
import 'palco_seat_ring.dart';
import 'palco_text.dart';

/// Uma turma do dia: horário grande, nome, professor e quadra, com o anel de
/// lugares à direita. A escolhida acende na cor da origem.
class PalcoClassCard extends StatelessWidget {
  const PalcoClassCard({
    super.key,
    required this.item,
    required this.weekday,
    required this.selected,
    required this.athleteLevel,
    required this.tone,
    required this.onTap,
  });

  final DirectoryClass item;
  final int weekday;
  final bool selected;

  /// A turma é do nível do atleta: "SEU NÍVEL" no lugar do nome do nível.
  final bool athleteLevel;
  final ClassOriginTone tone;
  final VoidCallback onTap;

  /// Espaço entre dois cartões.
  static const double gap = 10;

  /// Altura do cartão com a fonte do sistema em [scaler]: 146 no tamanho do
  /// desenho. Com fonte grande ele cresce e, acima de 135%, o nome passa para
  /// baixo do anel com duas linhas. O texto corrido vai até o dobro, o nome até
  /// 170%; o horário e o anel param em [PalcoLook.maxFixedTextScale].
  static double heightFor(TextScaler scaler) => PalcoClassType(scaler).height;

  static const String _noTime = 'Sem horário';

  String get _semanticLabel {
    final when = [item.startTime, item.endTime].where((s) => s.isNotEmpty);
    final level = athleteLevel
        ? 'seu nível'
        : item.level.isEmpty
            ? ''
            : 'nível ${directoryLevelLabel(item.level)}';
    final who = [item.professorName, item.place].where((s) => s.isNotEmpty);
    return [
      '${scheduleWeekdayLong(weekday)}, '
          '${when.isEmpty ? _noTime : when.join(' às ')}',
      [item.name, level].where((s) => s.isNotEmpty).join(', '),
      if (who.isNotEmpty) who.join(', '),
      '${directorySpotsLabel(item.openSpots)}${item.capacity > 0 ? ', '
          '${item.taken} de ${item.capacity} lugares ocupados' : ''}',
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    final type = PalcoClassType(MediaQuery.textScalerOf(context));
    return SumulaPressable(
      label: _semanticLabel,
      selected: selected,
      radius: PalcoLook.cardRadius,
      onTap: onTap,
      child: SizedBox(
        height: type.height,
        child: _Ground(
          selected: selected,
          tone: tone,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: type.body),
            child: type.stacked
                ? _Stacked(card: this, type: type)
                : _SideBySide(card: this, type: type),
          ),
        ),
      ),
    );
  }
}

/// Fundo: o degradê neutro e, por cima, a luz da origem quando escolhida.
class _Ground extends StatelessWidget {
  const _Ground({
    required this.selected,
    required this.tone,
    required this.child,
  });

  final bool selected;
  final ClassOriginTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(PalcoLook.cardRadius);
    final duration = PalcoLook.motion(context, PalcoLook.fade);
    Color light(double dark, double bright) =>
        tone.base.withValues(alpha: colors.isDark ? dark : bright);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: PalcoLook.card(colors),
            ),
          ),
        ),
        AnimatedOpacity(
          duration: duration,
          opacity: selected ? 0 : 1,
          child: CustomPaint(painter: PalcoLook.edge(colors)),
        ),
        AnimatedOpacity(
          duration: duration,
          opacity: selected ? 1 : 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: tone.base, width: 1.5),
              gradient: LinearGradient(
                begin: const Alignment(-0.43, -1.77),
                end: const Alignment(0.43, 1.77),
                colors: [light(0.25, 0.14), light(0.09, 0.05)],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// O arranjo do desenho: textos à esquerda, anel à direita.
class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.card, required this.type});

  final PalcoClassCard card;
  final PalcoClassType type;

  /// Abaixo desta largura o anel encolhe um pouco, para o nome caber.
  static const double _narrow = 300;
  static const double _smallRing = 76;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < _narrow;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: narrow ? 16 : 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: PalcoClassType.top),
                    child: _texts(context.themeColors),
                  ),
                ),
                SizedBox(width: narrow ? 8 : 10),
                Padding(
                  padding: const EdgeInsets.only(top: PalcoClassType.ringTop),
                  child: PalcoSeats(
                    item: card.item,
                    size: narrow ? _smallRing : PalcoSeatRing.full,
                  ),
                ),
              ],
            ),
          );
        },
      );

  Widget _texts(AppThemeColors colors) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LevelTag(card: card),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                _Hour(card: card, type: type),
                if (card.item.endTime.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    'às ${card.item.endTime}',
                    style: PalcoClassType.endStyle(PalcoLook.quiet(colors)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 7),
          PalcoFitText(
            card.item.name,
            style: PalcoClassType.nameStyle(colors.onSurface),
          ),
          const SizedBox(height: 8),
          _Who(item: card.item, lines: 1),
        ],
      );
}

/// Fonte grande: horário e anel em cima, nome e professor embaixo na largura
/// toda, com duas linhas cada.
class _Stacked extends StatelessWidget {
  const _Stacked({required this.card, required this.type});

  final PalcoClassCard card;
  final PalcoClassType type;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final item = card.item;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        18,
        PalcoClassType.top,
        18,
        PalcoClassType.stackedBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _head(colors)),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(
                  top: PalcoClassType.ringTop - PalcoClassType.top,
                ),
                child: PalcoSeats(item: item, size: PalcoSeatRing.full),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: type.name,
            style: PalcoClassType.nameStyle(colors.onSurface),
          ),
          const Spacer(),
          _Who(item: item, lines: 2),
        ],
      ),
    );
  }

  Widget _head(AppThemeColors colors) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LevelTag(card: card),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _Hour(card: card, type: type),
          ),
          if (card.item.endTime.isNotEmpty)
            PalcoFitText(
              'às ${card.item.endTime}',
              style: PalcoClassType.endStyle(PalcoLook.quiet(colors)),
            ),
        ],
      );
}

class _Hour extends StatelessWidget {
  const _Hour({required this.card, required this.type});

  final PalcoClassCard card;
  final PalcoClassType type;

  @override
  Widget build(BuildContext context) => Text(
        card.item.startTime.isEmpty
            ? PalcoClassCard._noTime
            : card.item.startTime,
        maxLines: 1,
        textScaler: type.big,
        style: PalcoClassType.hourStyle(context.themeColors.onSurface),
      );
}

/// "SEU NÍVEL" na cor cheia da origem, ou o nível (na falta, o esporte) solto.
class _LevelTag extends StatelessWidget {
  const _LevelTag({required this.card});

  final PalcoClassCard card;

  @override
  Widget build(BuildContext context) {
    final mine = card.athleteLevel;
    final level = card.item.level;
    final text = mine
        ? 'Seu nível'
        : level.isEmpty
            ? card.item.sport
            : directoryLevelLabel(level);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: mine ? 7 : 0),
      decoration: mine
          ? BoxDecoration(
              color: card.tone.base,
              borderRadius: BorderRadius.circular(6),
            )
          : null,
      child: PalcoFitText(
        text.toUpperCase(),
        style: SumulaType.mono(
          10.5,
          line: 18,
          spacing: 0.6,
          color: mine ? PalcoLook.onTone : PalcoLook.quiet(context.themeColors),
        ),
      ),
    );
  }
}

/// Iniciais do professor e "Bruno Lima · Quadra 2".
class _Who extends StatelessWidget {
  const _Who({required this.item, required this.lines});

  final DirectoryClass item;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final text =
        [item.professorName, item.place].where((s) => s.isNotEmpty).join(' · ');
    if (text.isEmpty) return const SizedBox.shrink();
    final style =
        PalcoClassType.whoStyle(PalcoLook.support(context.themeColors));
    return Row(
      children: [
        if (item.professorName.isNotEmpty) ...[
          _Initials(item.professorName),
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

class _Initials extends StatelessWidget {
  const _Initials(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      foregroundPainter: PalcoLook.edge(
        colors,
        radius: PalcoClassType.avatar / 2,
        bottom: 0,
      ),
      child: Container(
        width: PalcoClassType.avatar,
        height: PalcoClassType.avatar,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PalcoLook.avatar(colors),
          shape: BoxShape.circle,
        ),
        child: Text(
          arenaClassInitials(name),
          // O disco tem tamanho fixo.
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            10,
            line: 14,
            weight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
      ),
    );
  }
}
