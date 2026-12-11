import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_widget_snapshot.dart';
import '../../../domain/athlete_shell_providers.dart';
import '../../../domain/jogar/jogar_next_game_provider.dart';

const _weekdays = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];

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

/// "Seu próximo jogo" no topo da aba Jogar: o mesmo compromisso que o widget
/// da tela inicial mostra, lido da Agenda. Sem nada marcado, some. O toque
/// leva à Agenda, onde mora o detalhe.
class JogarNextGameCard extends ConsumerWidget {
  const JogarNextGameCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(jogarNextGameProvider);
    if (entry == null) return const SizedBox.shrink();
    final colors = context.themeColors;
    final start = entry.startsAt;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Material(
        color: colors.surfaceCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgAll,
          side: AppBorders.baseSide(colors),
        ),
        child: InkWell(
          key: const Key('jogar-next-game'),
          onTap: () => ref.read(athleteShellTabIndexProvider.notifier).state =
              athleteShellAgendaTabIndex,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md + 2),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: AppRadii.mdAll,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _weekdays[start.weekday - 1],
                        style: AppTypography.labelS.copyWith(
                          color: colors.brandText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${start.day}',
                        style: AppTypography.titleM.copyWith(
                          color: colors.onSurface,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SEU PRÓXIMO JOGO',
                        style: AppTypography.eyebrow.copyWith(
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleS.copyWith(
                          fontSize: 15,
                          color: colors.onSurface,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        jogarNextGameWhenLabel(entry),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyS.copyWith(
                          fontSize: 12,
                          height: 1.35,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
