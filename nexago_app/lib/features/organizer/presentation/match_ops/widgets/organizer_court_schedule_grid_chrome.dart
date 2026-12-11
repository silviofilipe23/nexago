import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/match_ops/schedule_grid_logic.dart';

/// Cabeçalho da tela (`og-page-header` do portal): título, nome do torneio em
/// caixa alta e as ações à direita. Abaixo de 600 de largura as ações descem
/// para a linha de baixo, como o portal faz no estreito.
class ScheduleGridHeader extends StatelessWidget {
  const ScheduleGridHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.subtitle = '',
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final heading = Row(
      children: [
        ScheduleGridRoundIconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: wide ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                  letterSpacing: -0.42,
                  height: 1.2,
                ),
              ),
              if (subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurfaceMuted,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.onSurface.withValues(alpha: 0.08)),
        ),
      ),
      child: Padding(
        padding: wide
            ? const EdgeInsets.symmetric(horizontal: 32, vertical: 20)
            : const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: wide
            ? Row(
                children: [
                  Expanded(child: heading),
                  for (final action in actions) ...[
                    const SizedBox(width: 8),
                    action,
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading,
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: actions),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Botão de ação do cabeçalho (`og-mini-btn`): 44 de altura no toque, fundo
/// elevado e borda forte.
class ScheduleGridMiniButton extends StatelessWidget {
  const ScheduleGridMiniButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: colors.onSurface.withValues(alpha: 0.16)),
    );
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: colors.surfaceRaised,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: colors.onSurface),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: AppTypography.soraRegular(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                      letterSpacing: -0.06,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dias do torneio como chips (`og-chip og-agenda-day`) com o número de
/// partidas agendadas em cada um. Com um dia só, o rótulo fica parado.
class ScheduleGridDayChips extends StatelessWidget {
  const ScheduleGridDayChips({
    super.key,
    required this.dayKeys,
    required this.selectedDayKey,
    required this.onDaySelected,
    this.scheduledCountByDay = const {},
  });

  final List<String> dayKeys;
  final String selectedDayKey;
  final ValueChanged<String> onDaySelected;
  final Map<String, int> scheduledCountByDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (dayKeys.isEmpty) return const SizedBox.shrink();
    if (dayKeys.length == 1) {
      return Text(
        ScheduleGridLogic.dayNumericLabel(dayKeys.first),
        style: AppTypography.soraRegular(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: colors.onSurfaceMuted,
        ),
      );
    }
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dayKeys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final dayKey = dayKeys[index];
          return _DayChip(
            label: ScheduleGridLogic.dayNumericLabel(dayKey),
            count: scheduledCountByDay[dayKey] ?? 0,
            selected: dayKey == selectedDayKey,
            onTap: () => onDaySelected(dayKey),
          );
        },
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  /// `--nx-text-on-orange` do portal.
  static const Color _onBrand = Color(0xFF0A0A0A);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final foreground = selected ? _onBrand : colors.onSurfaceMuted;
    return Material(
      color: selected ? AppColors.brand : colors.surfaceCard,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? AppColors.brand
              : colors.onSurface.withValues(alpha: 0.08),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.soraRegular(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: ShapeDecoration(
                    color: selected
                        ? _onBrand.withValues(alpha: 0.16)
                        : colors.surfaceSheet,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    '$count',
                    semanticsLabel: '$count partidas agendadas',
                    style: AppTypography.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Moldura da grade (`og-card`): fundo do card, borda fina e canto de 18.
class ScheduleGridCard extends StatelessWidget {
  const ScheduleGridCard({super.key, required this.child, this.padding = 20});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Padding(padding: EdgeInsets.all(padding), child: child),
      ),
    );
  }
}

/// Estado vazio no card (`og-agenda-empty`).
class ScheduleGridEmptyCard extends StatelessWidget {
  const ScheduleGridEmptyCard({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Align(
      alignment: Alignment.topCenter,
      child: ScheduleGridCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTypography.soraRegular(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceMuted,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botão redondo de 40 (voltar, calendário).
class ScheduleGridRoundIconButton extends StatelessWidget {
  const ScheduleGridRoundIconButton(
      {super.key, required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.themeColors.surfaceRaised,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: context.themeColors.onSurface),
        ),
      ),
    );
  }
}
