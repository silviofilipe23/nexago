import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_detail_agenda_labels.dart';
import '../../../domain/capacity_slots_logic.dart';
import '../dashed_rrect_painter.dart';

/// Peças da tela "Reservar horário" (a arena define a quadra), no desenho do
/// canvas R1: cabeçalho compacto, duração com preço, grade de horários e a
/// barra de baixo.

/// Voltar, "Reservar horário" e o nome da arena embaixo.
class CapacitySlotsHeader extends StatelessWidget {
  const CapacitySlotsHeader({
    super.key,
    required this.arenaName,
    required this.onBack,
  });

  final String arenaName;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Material(
            color: colors.surfaceCard,
            shape: CircleBorder(
              side: BorderSide(color: colors.outline.withValues(alpha: 0.4)),
            ),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              onPressed: onBack,
              tooltip: 'Voltar',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: colors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Reservar horário',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  arenaName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Título de seção da tela (15, w800), com algo discreto à direita.
class CapacitySlotsSectionTitle extends StatelessWidget {
  const CapacitySlotsSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final trailing = this.trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceMuted,
            ),
          ),
      ],
    );
  }
}

/// Durações em cartões, cada uma com o preço: "1h · R$ 150", "2h · R$ 300".
/// Poucas dividem a largura; muitas rolam para o lado.
class CapacityDurationCards extends StatelessWidget {
  const CapacityDurationCards({
    super.key,
    required this.durations,
    required this.selectedMinutes,
    required this.priceLabelFor,
    required this.onSelected,
  });

  static const double height = 56;
  static const double gap = 8;
  static const double minCardWidth = 76;

  final List<int> durations;
  final int selectedMinutes;

  /// Preço da duração já formatado; `null` = sem preço para mostrar.
  final String? Function(int minutes) priceLabelFor;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = durations.length;
        final fit = (constraints.maxWidth - gap * (count - 1)) / count;
        final width = fit < minCardWidth ? minCardWidth : fit;
        return SingleChildScrollView(
          key: const Key('capacity-durations'),
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, minutes) in durations.indexed) ...[
                if (i > 0) const SizedBox(width: gap),
                SizedBox(
                  width: width,
                  height: height,
                  child: _DurationCard(
                    label: agendaDurationLabel(minutes),
                    priceLabel: priceLabelFor(minutes),
                    selected: minutes == selectedMinutes,
                    onTap: () => onSelected(minutes),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DurationCard extends StatelessWidget {
  const _DurationCard({
    required this.label,
    required this.priceLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? priceLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = selected ? AppColors.black : colors.onSurface;
    final price = priceLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: [label, if (price != null) price].join(', '),
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.brand : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? BorderSide.none
              : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  if (price != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      price,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? ink : colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horários do dia em quatro colunas. Livre: início e "até HH:MM" (laranja
/// quando escolhido; "2 livres" em destaque com poucas quadras). Lotado:
/// borda tracejada, que fica laranja no horário do aviso de vaga.
class CapacityTimesGrid extends StatelessWidget {
  const CapacityTimesGrid({
    super.key,
    required this.times,
    required this.selectedStart,
    required this.watchedStart,
    required this.alertedStarts,
    required this.onTimeTapped,
  });

  static const int columns = 4;
  static const double gap = 8;

  final List<CapacityTime> times;
  final String? selectedStart;

  /// Horário lotado tocado (o do "Avise-me se abrir vaga às HH:MM").
  final String? watchedStart;
  final Set<String> alertedStarts;
  final ValueChanged<CapacityTime> onTimeTapped;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in times)
              SizedBox(
                width: width,
                child: _capacityChip(t),
              ),
          ],
        );
      },
    );
  }

  Widget _capacityChip(CapacityTime t) {
    final selected = t.startTime == (t.isFull ? watchedStart : selectedStart);
    return SlotTimeChip(
      startTime: t.startTime,
      subtitle: capacityTimeChipSubtitle(t, selected: selected),
      full: t.isFull,
      selected: selected,
      highlighted: t.isLastSpots,
      alerted: t.isFull && alertedStarts.contains(t.startTime),
      onTap: () => onTimeTapped(t),
    );
  }
}

/// Um horário da grade: o início em cima e uma linha curta embaixo. Livre:
/// cartão (laranja quando escolhido). Lotado: riscado, com borda tracejada
/// (laranja quando é o horário em foco).
class SlotTimeChip extends StatelessWidget {
  const SlotTimeChip({
    super.key,
    required this.startTime,
    required this.subtitle,
    required this.full,
    required this.selected,
    required this.onTap,
    this.highlighted = false,
    this.alerted = false,
  });

  static const double height = 56;
  static const double radius = 14;
  static const double bellSize = 11;

  final String startTime;
  final String subtitle;

  /// Sem vaga: riscado e tracejado.
  final bool full;
  final bool selected;

  /// Linha de baixo em destaque (poucas vagas, mínimo do horário de pico).
  final bool highlighted;

  /// Aviso de vaga ativado: sino ao lado da linha de baixo.
  final bool alerted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = full
        ? colors.onSurfaceMuted
        : (selected ? AppColors.black : colors.onSurface);
    final lastSpots = highlighted && !selected;
    final subtitleText = Text(
      subtitle,
      maxLines: 1,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: full
            ? colors.onSurfaceMuted
            : (selected
                ? AppColors.black
                : (lastSpots ? colors.pending : colors.onSurfaceMuted)),
      ),
    );

    final content = SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                startTime,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  decoration: full ? TextDecoration.lineThrough : null,
                  decorationColor: ink,
                ),
              ),
              const SizedBox(height: 2),
              if (alerted)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_active_rounded,
                      size: bellSize,
                      color: colors.brandText,
                    ),
                    const SizedBox(width: 3),
                    subtitleText,
                  ],
                )
              else
                subtitleText,
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: [
        startTime,
        subtitle,
        if (alerted) 'aviso ativado',
      ].join(', '),
      excludeSemantics: true,
      child: full
          ? CustomPaint(
              painter: DashedRRectPainter(
                color: selected
                    ? AppColors.brand
                    : colors.outline.withValues(alpha: 0.6),
                radius: radius,
                strokeWidth: selected ? 1.5 : 1,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(radius),
                  child: content,
                ),
              ),
            )
          : Material(
              color: selected ? AppColors.brand : colors.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
                side: selected
                    ? BorderSide.none
                    : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }
}

/// Aviso discreto: quem escolhe a quadra é a arena.
class CapacitySlotsNote extends StatelessWidget {
  const CapacitySlotsNote({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: colors.onSurfaceMuted,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Você reserva o horário. A equipe da arena indica a quadra '
            'quando você chegar.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: colors.onSurfaceMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Barra de baixo: o que está escolhido (ou "Escolha um horário") e o resumo
/// (esporte, duração, preço) à esquerda; "Continuar" à direita, apagado sem
/// horário.
class CapacitySlotsBottomBar extends StatelessWidget {
  const CapacitySlotsBottomBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onContinue,
  });

  final String title;
  final String subtitle;

  /// `null` = botão apagado (nenhum horário escolhido).
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.canvas,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colors.outline.withValues(alpha: 0.25)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: onContinue,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.black,
                    disabledBackgroundColor: colors.surfaceRaised,
                    disabledForegroundColor: colors.onSurfaceMuted,
                    elevation: 0,
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Continuar',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
