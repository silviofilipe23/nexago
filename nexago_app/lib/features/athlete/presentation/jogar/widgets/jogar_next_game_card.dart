import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_widget_snapshot.dart';
import '../../../domain/athlete_shell_providers.dart';
import '../../../domain/jogar/jogar_next_game_countdown.dart';
import '../../../domain/jogar/jogar_next_game_provider.dart';
import 'jogar_glass.dart';
import 'jogar_look.dart';

const _weekdays = [
  ('SEG', 'Segunda'),
  ('TER', 'Terça'),
  ('QUA', 'Quarta'),
  ('QUI', 'Quinta'),
  ('SEX', 'Sexta'),
  ('SÁB', 'Sábado'),
  ('DOM', 'Domingo'),
];

/// O palco desconta isto da área de Reservar quadra.
const double jogarNextGameMinHeight = 68;
const double _radius = 26;
const double _daySize = 48;

/// "9h", "9h30".
String _hourLabel(DateTime d) => d.minute == 0
    ? '${d.hour}h'
    : '${d.hour}h${d.minute.toString().padLeft(2, '0')}';

/// "Reserva · 9h às 10h" ou "Torneio · dia todo".
String jogarNextGameWhenLabel(AgendaWidgetEntry entry) {
  if (entry.allDay) return '${entry.label} · dia todo';
  return '${entry.label} · ${_hourLabel(entry.startsAt)} às '
      '${_hourLabel(entry.endsAt)}';
}

/// "Seu próximo jogo" em vidro sobre a foto do palco: o mesmo compromisso que
/// o widget da tela inicial mostra, lido da Agenda, com quanto falta à
/// direita. Sem nada marcado, some. O toque leva à Agenda, onde mora o
/// detalhe.
///
/// Quanto falta vale para o momento em que a tela constrói; não há relógio
/// correndo aqui.
class JogarNextGameCard extends ConsumerWidget {
  const JogarNextGameCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(jogarNextGameProvider);
    if (entry == null) return const SizedBox.shrink();
    final countdown = jogarNextGameCountdown(
      startsAt: entry.startsAt,
      endsAt: entry.endsAt,
      allDay: entry.allDay,
      now: ref.watch(jogarClockProvider)(),
    );
    final (_, weekday) = _weekdays[entry.startsAt.weekday - 1];
    final when = jogarNextGameWhenLabel(entry);
    void openAgenda() => ref.read(athleteShellTabIndexProvider.notifier).state =
        athleteShellAgendaTabIndex;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Semantics(
        button: true,
        label: '${[
          'Seu próximo jogo',
          if (countdown != null) countdown.label,
        ].join(', ')}. '
            '$weekday ${entry.startsAt.day}, ${entry.title}. $when',
        excludeSemantics: true,
        onTap: openAgenda,
        child: JogarGlass(
          radius: _radius,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('jogar-next-game'),
              onTap: openAgenda,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: jogarNextGameMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                  child: Row(
                    children: [
                      _DayBlock(date: entry.startsAt),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: _Game(title: entry.title, when: when)),
                      if (countdown != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        _Countdown(countdown: countdown),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayBlock extends StatelessWidget {
  const _DayBlock({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final (weekday, _) = _weekdays[date.weekday - 1];
    return Container(
      constraints: const BoxConstraints(
        minWidth: _daySize,
        minHeight: _daySize,
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.1),
        borderRadius: AppRadii.lgAll,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            weekday,
            style: AppTypography.labelS.copyWith(
              height: 1.27,
              fontWeight: FontWeight.w700,
              color: AppColors.brandHover,
            ),
          ),
          Text(
            '${date.day}',
            style: AppTypography.titleL.copyWith(
              fontSize: 19,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: JogarLook.onPhoto,
            ),
          ),
        ],
      ),
    );
  }
}

class _Game extends StatelessWidget {
  const _Game({required this.title, required this.when});

  final String title;
  final String when;

  @override
  Widget build(BuildContext context) {
    final support = AppTypography.bodyS.copyWith(
      letterSpacing: 0,
      height: 1.25,
      color: JogarLook.onPhotoMuted,
    );
    // Com fonte grande, quebra em vez de cortar o nome.
    final maxLines = MediaQuery.textScalerOf(context).scale(1) > 1 ? 2 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seu próximo jogo',
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: support,
        ),
        const SizedBox(height: 1),
        Text(
          title,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.titleM.copyWith(
            height: 1.25,
            color: JogarLook.onPhoto,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          when,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: support,
        ),
      ],
    );
  }
}

/// "em" pequeno sobre "2h20" grande; "agora" e "amanhã" vão sozinhos.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.countdown});

  final JogarCountdown countdown;

  /// O número é destaque, não leitura: grande já nasce, então cresce menos.
  static const double _maxTextScale = 1.15;

  @override
  Widget build(BuildContext context) {
    final lead = countdown.lead;
    if (lead == null) {
      return Text(
        countdown.value,
        style: AppTypography.titleM.copyWith(color: JogarLook.onPhoto),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          lead,
          style: AppTypography.bodyS.copyWith(
            letterSpacing: 0,
            height: 1.25,
            color: JogarLook.onPhotoMuted,
          ),
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: Text(
            countdown.value,
            style: AppTypography.mono(
              // "40 min" e "3 dias" são mais largos que "2h20".
              fontSize: countdown.value.length > 5 ? 19 : 24,
              letterSpacing: -1.2,
              height: 1.12,
              color: JogarLook.onPhoto,
            ),
          ),
        ),
      ],
    );
  }
}
