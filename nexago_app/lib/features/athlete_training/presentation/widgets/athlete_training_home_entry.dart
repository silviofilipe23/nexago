import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../athlete/presentation/widgets/athlete_home/athlete_home_training_hero.dart';
import '../../../professor_links/application/professor_links_providers.dart';
import '../../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../application/athlete_training_providers.dart';
import '../../domain/athlete_training.dart';

/// T1 · Próximo treino na Início, no card grande do "Agora". Sem aula marcada
/// não aparece nada — o atalho Treinos leva ao hub. O convite de CT e o
/// feedback novo do professor ficam na faixa "Pra resolver".
class AthleteTrainingHomeEntry extends ConsumerWidget {
  const AthleteTrainingHomeEntry({super.key, this.counterLabel});

  /// "1 de 3" no carrossel do "Agora".
  final String? counterLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(athleteHasTrainingsProvider)) return const SizedBox.shrink();
    final now = ref.watch(professorLinksClockProvider)();
    final next =
        nextTraining(ref.watch(athleteTrainingsProvider) ?? const [], now);
    if (next == null) return const SizedBox.shrink();
    final views =
        ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [];
    return AthleteHomeTrainingHero(
      training: next,
      now: now,
      plan: lessonPlanViewFor(views, next.planKind, next.id),
      counterLabel: counterLabel,
    );
  }
}
