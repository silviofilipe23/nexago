import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../application/athlete_training_providers.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/training_evolution.dart';

/// Sequência de treinos sem falta e a presença do mês [period]. Carrega por
/// conta própria: não espera as avaliações nem depende delas.
class EvolutionFrequencyStrip extends ConsumerWidget {
  const EvolutionFrequencyStrip({super.key, this.period});

  /// `YYYY-MM`; `null` = mês corrente (atleta sem avaliação).
  final String? period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(professorLinksClockProvider)();
    final trainings = ref.watch(athleteTrainingsWithHistoryProvider);
    final loading = trainings == null ||
        ref.watch(athleteTrainingClassHistoryProvider).isLoading;
    if (loading) {
      // Mesmo conteúdo, invisível: a faixa já nasce do tamanho final.
      return Semantics(
        label: 'Carregando frequência',
        excludeSemantics: true,
        child: const _Strip(
          key: Key('training-frequency-loading'),
          streak: 0,
          best: 0,
          visible: false,
        ),
      );
    }
    return _Strip(
      key: const Key('training-frequency-chart'),
      streak: trainingCurrentStreak(trainings, now),
      best: trainingBestStreak(trainings, now),
      presence: evolutionPresence(trainings, now, period: period),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    super.key,
    required this.streak,
    required this.best,
    this.presence,
    this.visible = true,
  });

  final int streak;
  final int best;

  /// `null` = sem dado no mês.
  final EvolutionPresence? presence;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: ProfessorLinksStyle.line(colors)),
      ),
      child: Opacity(
        opacity: visible ? 1 : 0,
        child: Row(
          children: [
            Expanded(child: _streak(colors)),
            Container(
              width: 1,
              height: 36,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              color: ProfessorLinksStyle.line2(colors),
            ),
            _presence(colors),
          ],
        ),
      ),
    );
  }

  Widget _streak(AppThemeColors colors) {
    final title = streak == 1 ? '1 treino seguido' : '$streak treinos seguidos';
    return Semantics(
      label: '$title, recorde $best',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tela estreita ou fonte grande: o recorde desce de linha.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                title,
                style: AppTypography.titleS.copyWith(
                  height: 1.3,
                  color: colors.onSurface,
                ),
              ),
              Text(
                'recorde $best',
                style: AppTypography.bodyS.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          _bar(colors),
        ],
      ),
    );
  }

  Widget _bar(AppThemeColors colors) {
    final bar = evolutionStreakBar(streak: streak, best: best);
    final empty = ProfessorLinksStyle.line2(colors);
    Widget piece(Color color) => Container(
          height: 6,
          decoration:
              BoxDecoration(color: color, borderRadius: AppRadii.pillAll),
        );
    final segments = bar.segments;
    if (segments == null) {
      return Stack(
        children: [
          piece(empty),
          FractionallySizedBox(
            key: const Key('evolution-streak-progress'),
            widthFactor: bar.fraction,
            child: piece(AppColors.brand),
          ),
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < segments; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(child: piece(i < streak ? AppColors.brand : empty)),
        ],
      ],
    );
  }

  Widget _presence(AppThemeColors colors) {
    final p = presence;
    final percent = p == null ? '—' : '${p.percent}%';
    final detail = p == null
        ? 'presença'
        : '${p.attended} de ${p.total} ${p.total == 1 ? 'aula' : 'aulas'}';
    return Semantics(
      label: p == null
          ? 'Presença sem dado no mês'
          : 'Presença no mês: $percent, $detail',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            percent,
            key: const Key('evolution-presence'),
            style: ProfessorLinksStyle.display(18, color: colors.onSurface),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            style: AppTypography.bodyS.copyWith(
              height: 1.2,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }
}
