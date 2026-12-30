import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_button.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_glyph.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_avatar.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';

/// Voltar, o título e, à direita, o mês.
class EvolutionHeader extends StatelessWidget {
  const EvolutionHeader({
    super.key,
    required this.subtitle,
    required this.onBack,
    this.trailing,
  });

  final String subtitle;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final trailing = this.trailing;
    return Row(
      children: [
        ClassTicketIconButton(
          label: 'Voltar',
          glyph: ClassTicketGlyph.back,
          size: EvolutionLook.minTarget,
          radius: EvolutionLook.minTarget / 2,
          stroke: 2.2,
          onTap: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Minha evolução',
                    style: ClassTicketText.sora(
                      18,
                      weight: FontWeight.w800,
                      color: colors.onSurface,
                      spacing: -0.6,
                      line: 24,
                    ),
                  ),
                ),
                Text(
                  subtitle,
                  style: ClassTicketText.sora(
                    12,
                    weight: FontWeight.w500,
                    color: EvolutionLook.support(colors),
                    line: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing],
      ],
    );
  }
}

/// O mês da pilha, com um passo para cada lado; tocar nele abre a escolha.
/// Com uma avaliação só, é apenas o nome.
class EvolutionMonthPill extends StatelessWidget {
  const EvolutionMonthPill({
    super.key,
    required this.period,
    required this.isAlone,
    required this.isExpanded,
    required this.onBefore,
    required this.onAfter,
    required this.onPick,
  });

  final String period;
  final bool isAlone;
  final bool isExpanded;

  /// `null` na ponta.
  final VoidCallback? onBefore;
  final VoidCallback? onAfter;
  final VoidCallback onPick;

  static const double _size = 44;
  static const double _off = 0.35;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final name = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        evolutionMonthShort(period),
        key: const Key('evolution-month'),
        style: ClassTicketText.sora(
          15,
          weight: FontWeight.w800,
          color: colors.onSurface,
          spacing: -0.3,
        ),
      ),
    );
    final spoken =
        '${evolutionMonthName(period)} de ${period.split('-').first}';
    return Container(
      height: _size,
      decoration: BoxDecoration(
        color: EvolutionLook.pill(colors),
        borderRadius: BorderRadius.circular(_size / 2),
        border: Border.all(color: EvolutionLook.rim(colors)),
      ),
      child: isAlone
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: 1,
                child: Semantics(
                  label: spoken,
                  excludeSemantics: true,
                  child: name,
                ),
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _arrow(colors, isBefore: true),
                Semantics(
                  expanded: isExpanded,
                  child: SumulaPressable(
                    inkKey: const Key('evolution-month-pick'),
                    label: '$spoken. Escolher mês',
                    onTap: onPick,
                    child: SizedBox.square(
                      dimension: _size,
                      child: Center(child: name),
                    ),
                  ),
                ),
                _arrow(colors, isBefore: false),
              ],
            ),
    );
  }

  Widget _arrow(AppThemeColors colors, {required bool isBefore}) {
    final onTap = isBefore ? onBefore : onAfter;
    final label = isBefore ? 'Mês anterior' : 'Próximo mês';
    final icon = SizedBox.square(
      dimension: _size,
      child: Center(
        child: EvolutionIcon(
          isBefore ? EvolutionGlyph.left : EvolutionGlyph.right,
          size: 18,
          color: colors.onSurface.withValues(alpha: onTap == null ? _off : 1),
        ),
      ),
    );
    if (onTap == null) {
      return Semantics(button: true, enabled: false, label: label, child: icon);
    }
    return SumulaPressable(
      inkKey: Key('evolution-month-${isBefore ? 'before' : 'after'}'),
      label: label,
      onTap: onTap,
      child: icon,
    );
  }
}

/// A escolha do mês: um degrau por avaliação, com a nota geral. Mais de seis
/// rolam, a partir dos mais recentes.
class EvolutionMonthPanel extends StatelessWidget {
  const EvolutionMonthPanel({
    super.key,
    required this.group,
    required this.selected,
    required this.onSelect,
  });

  final EvolutionGroup group;
  final ProfessorEvaluation selected;
  final ValueChanged<ProfessorEvaluation> onSelect;

  static const double height = 148;
  static const double _floor = 36;
  static const double _unit = 28;
  static const double _topRoom = 28;
  static const int _visible = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final months = group.evaluations;
    final scores = [for (final e in months) e.overall];
    final low = scores.reduce((a, b) => a < b ? a : b);
    final high = scores.reduce((a, b) => a > b ? a : b);
    // Doze meses de subida não passam do alto do painel.
    final unit = high == low
        ? 0.0
        : ((height - _floor - _topRoom) / (high - low)).clamp(0.0, _unit);
    return Container(
      key: const Key('evolution-months'),
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: EvolutionLook.pill(colors),
        borderRadius: BorderRadius.circular(EvolutionLook.radius),
        border: Border.all(color: EvolutionLook.rim(colors)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(0, 20),
            blurRadius: 40,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final shown = months.length < _visible ? months.length : _visible;
          final width = box.maxWidth / shown;
          return ListView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            padding: EdgeInsets.zero,
            children: [
              for (final e in months.reversed)
                SizedBox(
                  width: width,
                  child: _month(colors, e, _floor + (e.overall - low) * unit),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _month(AppThemeColors colors, ProfessorEvaluation e, double step) {
    final isOn = e.id == selected.id;
    final score = evolutionScoreLabel(e.overall);
    return SumulaPressable(
      inkKey: Key('evolution-month-${e.period}'),
      label: '${evolutionMonthName(e.period)}, nota geral $score',
      selected: isOn,
      radius: 0,
      onTap: () => onSelect(e),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: step,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isOn ? colors.brand : EvolutionLook.wash(colors),
                border: Border(
                  top: BorderSide(
                    width: 3,
                    color: isOn ? colors.brand : EvolutionLook.support(colors),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: step + 4,
            child: _text(score, 16, colors.onSurface),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: _text(
              evolutionMonthShort(e.period),
              12,
              isOn ? EvolutionLook.ink : EvolutionLook.support(colors),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _text(String text, double px, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: ClassTicketText.sora(
        px,
        weight: FontWeight.w800,
        color: color,
        spacing: -0.3,
        line: px + 4,
      ),
    ),
  );
}

/// Uma pílula por professor e esporte. Só aparece com mais de um grupo.
class EvolutionGroupPills extends StatelessWidget {
  const EvolutionGroupPills({
    super.key,
    required this.groups,
    required this.selected,
    required this.onSelect,
  });

  final List<EvolutionGroup> groups;
  final EvolutionGroup selected;
  final ValueChanged<EvolutionGroup> onSelect;

  static const double height = 44;
  static const double _gap = 8;
  static const double _minWidth = 140;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final share =
              (box.maxWidth - _gap * (groups.length - 1)) / groups.length;
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(width: _gap),
            itemBuilder: (_, i) => SizedBox(
              width: share < _minWidth ? _minWidth : share,
              child: _pill(colors, groups[i]),
            ),
          );
        },
      ),
    );
  }

  Widget _pill(AppThemeColors colors, EvolutionGroup group) {
    final isOn = group.key == selected.key;
    final e = group.latest;
    final ink = isOn ? colors.canvas : colors.onSurface;
    final sport = evaluationSportLabel(e.sport);
    return SumulaPressable(
      inkKey: Key('evolution-group-${group.key}'),
      label: '$sport com ${e.professorName}',
      selected: isOn,
      onTap: () => onSelect(group),
      child: Container(
        padding: const EdgeInsets.only(left: 6, right: 12),
        decoration: BoxDecoration(
          color: isOn ? colors.onSurface : EvolutionLook.pill(colors),
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: EvolutionLook.rim(colors)),
        ),
        child: Row(
          children: [
            EvolutionAvatar(
              e.professorName,
              size: 32,
              fill: isOn ? colors.canvas : EvolutionLook.wash(colors),
              ink: colors.onSurface,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sport,
                      style: ClassTicketText.sora(
                        13,
                        color: ink,
                        spacing: -0.3,
                        line: 16,
                      ),
                    ),
                    Text(
                      e.professorName,
                      style: ClassTicketText.sora(
                        11,
                        weight: FontWeight.w500,
                        color: ink.withValues(alpha: 0.75),
                        line: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
