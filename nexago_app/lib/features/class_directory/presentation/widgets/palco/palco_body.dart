import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../schedule_plans/domain/schedule_plan_logic.dart'
    show scheduleWeekdayLong;
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import '../../../domain/class_provider_palco.dart';
import '../imersiva/class_look.dart';
import 'palco_about.dart';
import 'palco_class_card.dart';
import 'palco_day_pager.dart';
import 'palco_places.dart';
import 'palco_plans.dart';
import 'palco_staff.dart';
import 'palco_trial_card.dart';

/// O que rola na folha, abaixo da régua: as turmas do dia, os planos, a
/// experimental, quem dá aula, onde fica e a descrição. Só compõe as peças e
/// as margens; o que falta no local não deixa buraco.
class PalcoBody extends StatelessWidget {
  const PalcoBody({
    super.key,
    required this.detail,
    required this.classes,
    required this.plans,
    required this.days,
    required this.day,
    required this.selected,
    required this.athleteLevel,
    required this.tone,
    required this.margins,
    required this.plansKey,
    required this.onDay,
    required this.onClass,
    required this.onTrial,
    required this.onProfessor,
    required this.onContact,
  });

  final ClassProviderDetail detail;

  /// Turmas e planos do programa escolhido.
  final List<DirectoryClass> classes;
  final List<DirectoryPlan> plans;

  /// Dias com turma e o escolhido.
  final List<int> days;
  final int day;
  final DirectoryClass? selected;
  final String? athleteLevel;
  final ClassOriginTone tone;

  /// Até a coluna de leitura.
  final EdgeInsets margins;

  /// Marca os planos, para o "A partir de" rolar até eles.
  final GlobalKey plansKey;
  final ValueChanged<int> onDay;
  final ValueChanged<DirectoryClass> onClass;
  final VoidCallback onTrial;
  final ValueChanged<String> onProfessor;
  final VoidCallback? onContact;

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final trial = d.trial;
    final gutters =
        margins + const EdgeInsets.symmetric(horizontal: ClassLook.gutter);
    final text =
        margins + const EdgeInsets.symmetric(horizontal: ClassLook.textInset);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (days.isEmpty) _empty(context, text) else _pager(context),
        if (plans.isNotEmpty) ...[
          const SizedBox(height: 14),
          PalcoPlans(
            key: plansKey,
            plans: plans,
            note: palcoPlansNote(d),
            tone: tone,
            padding: gutters,
          ),
        ],
        if (trial != null)
          Padding(
            padding: gutters.copyWith(top: 20),
            child: PalcoTrialCard(
              key: const Key('class-provider-trial'),
              trial: trial,
              onTap: onTrial,
            ),
          ),
        if (d.professors.isNotEmpty)
          Padding(
            padding: gutters.copyWith(top: 12),
            child: PalcoStaff(
              people: d.professors,
              tone: tone,
              onOpenProfile: onProfessor,
            ),
          ),
        if (d.places.isNotEmpty || onContact != null)
          Padding(
            padding: gutters.copyWith(top: 12),
            child: PalcoPlaces(detail: d, tone: tone, onContact: onContact),
          ),
        if (d.description.isNotEmpty || classes.isNotEmpty)
          Padding(
            padding: text.copyWith(top: 16),
            child: PalcoAbout(
              description: d.description,
              countLine: classes.isEmpty ? '' : palcoCountLine(classes),
            ),
          ),
      ],
    );
  }

  Widget _empty(BuildContext context, EdgeInsets padding) => Padding(
        padding: padding.copyWith(top: 14, bottom: 6),
        child: Text(
          'Nenhuma turma aberta no momento.',
          style: SumulaType.sora(
            13.5,
            line: 20,
            color: ClassLook.quiet(context.themeColors),
          ),
        ),
      );

  Widget _pager(BuildContext context) {
    final card = PalcoClassCard.heightFor(MediaQuery.textScalerOf(context));
    return PalcoDayPager(
      days: days,
      selected: day,
      onChanged: onDay,
      margins: margins,
      labelOf: scheduleWeekdayLong,
      heightOf: (day) {
        final count = directoryClassesOn(classes, day).length;
        return count * card + (count - 1) * PalcoClassCard.gap;
      },
      pageBuilder: (context, day) => _dayCards(day, card),
    );
  }

  Widget _dayCards(int weekday, double height) {
    final items = directoryClassesOn(classes, weekday);
    final onTop = weekday == day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in items.indexed) ...[
          if (i > 0) const SizedBox(height: PalcoClassCard.gap),
          SizedBox(
            height: height,
            child: PalcoClassCard(
              // A mesma turma aparece em vários dias; a chave é da que está à
              // vista.
              key: onTop ? Key('class-row-${c.classId}') : null,
              item: c,
              weekday: weekday,
              selected: onTop && c.classId == selected?.classId,
              athleteLevel: palcoIsAthleteLevel(c, athleteLevel),
              tone: tone,
              onTap: () => onClass(c),
            ),
          ),
        ],
      ],
    );
  }
}
