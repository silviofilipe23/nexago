import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_pass_palette.dart';

/// O passe encolhido: com a agenda inteira aberta, o próximo compromisso
/// continua no topo, numa tira. Tocar fecha a folha e volta ao passe.
class AgendaPassStrip extends StatelessWidget {
  const AgendaPassStrip({
    super.key,
    required this.item,
    required this.now,
    required this.onTap,
  });

  final AthleteAgendaItem item;
  final DateTime now;
  final VoidCallback onTap;

  static const double height = 58;
  static final _hm = DateFormat('HH:mm', 'pt_BR');

  @override
  Widget build(BuildContext context) {
    final moment = agendaPassMoment(item, now: now);
    final palette = agendaPassPalette(
      agendaPassKindColor(item.kind),
      style: moment == AgendaPassMoment.done
          ? AgendaPassStyle.used
          : AgendaPassStyle.issued,
      isDark: context.themeColors.isDark,
    );
    final hero = agendaPassHero(item, now: now);
    final when = item.kind == AthleteAgendaItemKind.tournament
        ? agendaPassWhenLabel(item, now: now)
        : '${_hm.format(item.startsAt)} · ${item.subtitle}';

    return Semantics(
      button: true,
      label:
          'Voltar ao passe: ${agendaPassKindLabel(item)}, ${item.title}, '
          '${hero.spoken}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: palette.background,
        borderRadius: BorderRadius.circular(height / 2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Icon(
                    agendaPassKindIcon(item.kind),
                    size: 22,
                    color: palette.ink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          when,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.secondary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StripHero(hero: hero, color: palette.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StripHero extends StatelessWidget {
  const _StripHero({required this.hero, required this.color});

  final AgendaPassHero hero;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final value = hero.isWord
        ? AppTypography.soraRegular(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          )
        : AppTypography.mono(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: -0.6,
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 130),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(hero.value, style: value),
            if (hero.unit.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(
                hero.unit,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
