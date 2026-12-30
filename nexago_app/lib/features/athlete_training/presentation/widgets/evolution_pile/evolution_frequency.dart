import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/time/nexago_event_timezone.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../application/athlete_training_providers.dart';
import '../../../domain/athlete_training.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_glyph.dart';
import 'evolution_look.dart';
import 'evolution_metrics.dart';

/// A sequência e a presença de um mês.
typedef EvolutionFrequency = ({
  int streak,
  int best,
  EvolutionPresence? presence,
  String month,
});

/// A frequência do mês [period] (`null` = o corrente), ou `null` enquanto
/// carrega. Não espera as avaliações nem depende delas.
EvolutionFrequency? watchEvolutionFrequency(WidgetRef ref, String? period) {
  final now = ref.watch(professorLinksClockProvider)();
  final trainings = ref.watch(athleteTrainingsWithHistoryProvider);
  final isLoading = ref.watch(athleteTrainingClassHistoryProvider).isLoading;
  if (trainings == null || isLoading) return null;
  return (
    streak: trainingCurrentStreak(trainings, now),
    best: trainingBestStreak(trainings, now),
    presence: evolutionPresence(trainings, now, period: period),
    month: evolutionMonthName(period ?? nexagoEventDayKey(now).substring(0, 7)),
  );
}

String _streakTitle(int streak) =>
    streak == 1 ? 'treino seguido' : 'treinos seguidos';

String _presenceDetail(EvolutionPresence p) =>
    '${p.attended} de ${p.total} ${p.total == 1 ? 'aula' : 'aulas'}';

String _spoken(EvolutionFrequency f) {
  final p = f.presence;
  return [
    '${f.streak} ${_streakTitle(f.streak)}, recorde ${f.best}',
    p == null
        ? 'Presença sem dado no mês'
        : 'Presença de ${p.percent}%, ${_presenceDetail(p)}',
  ].join('. ');
}

/// A frequência em uma linha, no pé da pilha. Tocar abre o painel.
class EvolutionFrequencyLine extends ConsumerWidget {
  const EvolutionFrequencyLine({
    super.key,
    required this.period,
    required this.onOpen,
  });

  final String period;
  final VoidCallback onOpen;

  static const double height = 44;

  /// Sem este lugar, ou com mais aulas, os pinos saem.
  static const double _pinsFrom = 340;
  static const int _pinsMax = 9;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final data = watchEvolutionFrequency(ref, period);
    if (data == null) {
      return SizedBox(
        key: const Key('training-frequency-loading'),
        height: height,
        child: Semantics(
          label: 'Carregando frequência',
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 140,
              height: 10,
              margin: const EdgeInsets.only(left: 18),
              decoration: BoxDecoration(
                color: EvolutionLook.wash(colors),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ),
      );
    }
    final presence = data.presence;
    return SumulaPressable(
      inkKey: const Key('evolution-frequency-open'),
      label: '${_spoken(data)}. Abrir frequência',
      onTap: onOpen,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: LayoutBuilder(
            builder: (context, box) {
              final hasPins =
                  presence != null &&
                  presence.total <= _pinsMax &&
                  box.maxWidth + 36 > _pinsFrom * evolutionTextRatio(context);
              return Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _streak(colors, data),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (hasPins) ...[
                    _pins(colors, presence),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    presence == null ? '—' : '${presence.percent}%',
                    key: const Key('evolution-presence'),
                    style: _style(13, FontWeight.w700, colors.onSurface),
                  ),
                  const SizedBox(width: 8),
                  EvolutionIcon(
                    EvolutionGlyph.up,
                    size: 14,
                    stroke: 3,
                    color: EvolutionLook.support(colors),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _streak(AppThemeColors colors, EvolutionFrequency data) => Row(
    children: [
      Text(
        '${data.streak} ${_streakTitle(data.streak)}',
        style: _style(13, FontWeight.w700, colors.onSurface),
      ),
      const SizedBox(width: 8),
      Text(
        'recorde ${data.best}',
        style: _style(12, FontWeight.w500, EvolutionLook.support(colors)),
      ),
    ],
  );

  Widget _pins(AppThemeColors colors, EvolutionPresence p) => Row(
    children: [
      for (var i = 0; i < p.total; i++)
        Container(
          width: 5,
          height: 14,
          margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
          decoration: _mark(colors, isOn: i < p.attended, radius: 3),
        ),
    ],
  );
}

TextStyle _style(double px, FontWeight weight, Color color) =>
    ClassTicketText.sora(px, weight: weight, color: color, spacing: -0.3);

BoxDecoration _mark(
  AppThemeColors colors, {
  required bool isOn,
  required double radius,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  color: isOn ? colors.brand : null,
  border: isOn
      ? null
      : Border.all(width: 1.5, color: colors.onSurface.withValues(alpha: 0.42)),
);

/// A frequência aberta: a sequência até o recorde, as aulas do mês e a regra.
class EvolutionFrequencyPanel extends ConsumerWidget {
  const EvolutionFrequencyPanel({super.key, this.period});

  final String? period;

  /// Até este recorde, um segmento por treino.
  static const int _segmentsMax = 20;

  /// Com mais aulas que isto, só o número.
  static const int _dotsMax = 31;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final data = watchEvolutionFrequency(ref, period);
    return Container(
      key: const Key('evolution-frequency'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: EvolutionLook.surface(colors),
      child: data == null
          ? Semantics(
              label: 'Carregando frequência',
              child: const SizedBox(
                key: Key('training-frequency-loading'),
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          : _content(colors, data),
    );
  }

  Widget _content(AppThemeColors colors, EvolutionFrequency data) {
    final soft = EvolutionLook.support(colors);
    final presence = data.presence;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: _spoken(data),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _numbers(colors, data),
              const SizedBox(height: 20),
              _track(colors, data),
              const SizedBox(height: 6),
              Text(
                'recorde ${data.best}',
                textAlign: TextAlign.right,
                style: _style(12, FontWeight.w700, soft),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: presence == null || presence.total > _dotsMax
                        ? const SizedBox()
                        : Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (var i = 0; i < presence.total; i++)
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: _mark(
                                    colors,
                                    isOn: i < presence.attended,
                                    radius: 7,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(width: 12),
                  Text(data.month, style: _style(12, FontWeight.w700, soft)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Contam as aulas da arena e as particulares dos últimos 6 meses. '
          'Falta (avisada ou não) zera a sequência.',
          style: ClassTicketText.sora(
            12,
            weight: FontWeight.w500,
            color: soft,
            line: 18,
          ),
        ),
      ],
    );
  }

  Widget _numbers(AppThemeColors colors, EvolutionFrequency data) {
    final presence = data.presence;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '${data.streak}',
          key: const Key('evolution-streak'),
          textScaler: TextScaler.noScaling,
          style: EvolutionLook.poster(76, colors.onSurface),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _streakTitle(data.streak).replaceFirst(' ', '\n'),
            style: _style(16, FontWeight.w700, colors.onSurface),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              presence == null ? '—' : '${presence.percent}%',
              style: ClassTicketText.sora(
                32,
                weight: FontWeight.w800,
                color: colors.onSurface,
                spacing: -1.8,
                line: 40,
              ),
            ),
            Text(
              presence == null ? 'presença' : _presenceDetail(presence),
              style: _style(13, FontWeight.w600, EvolutionLook.support(colors)),
            ),
          ],
        ),
      ],
    );
  }

  /// A sequência correndo atrás do recorde.
  Widget _track(AppThemeColors colors, EvolutionFrequency data) {
    final bar = evolutionStreakBar(
      streak: data.streak,
      best: data.best,
      segmentsMax: _segmentsMax,
    );
    final segments = bar.segments;
    Widget piece(Color color, {bool isGoal = false}) => Container(
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: isGoal
            ? Border.all(width: 1.5, color: EvolutionLook.support(colors))
            : null,
      ),
    );
    if (segments == null) {
      return Stack(
        children: [
          piece(EvolutionLook.wash(colors), isGoal: true),
          FractionallySizedBox(
            key: const Key('evolution-streak-progress'),
            widthFactor: bar.fraction,
            child: piece(colors.brand),
          ),
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < segments; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: i < data.streak
                ? piece(colors.brand)
                : piece(EvolutionLook.wash(colors), isGoal: i == segments - 1),
          ),
        ],
      ],
    );
  }
}
