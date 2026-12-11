import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../../../../tournaments/domain/tournament_match_status.dart';
import '../../../domain/match_ops/match_ops_models.dart';
import '../../../domain/match_ops/schedule_grid_queue_logic.dart';
import 'organizer_court_schedule_grid_card.dart';
import 'organizer_court_schedule_grid_chrome.dart';
import 'organizer_schedule_pick_widgets.dart';

/// Tinta laranja do portal (`--nx-orange-tint`).
Color _brandTint([double alpha = 0.12]) =>
    AppColors.brand.withValues(alpha: alpha);

/// Fila de partidas ao lado da grade (card "Aguardando horário" do portal).
///
/// Tocar numa partida a seleciona; o próximo toque num horário livre da grade
/// agenda. Segurar a partida permite arrastá-la direto até o horário.
class ScheduleGridQueuePanel extends StatelessWidget {
  const ScheduleGridQueuePanel({
    super.key,
    required this.matches,
    required this.courts,
    required this.selectedMatch,
    required this.onlyReady,
    required this.defaultDurationMin,
    required this.onSelect,
    required this.onDismissSelection,
    required this.onOnlyReadyChanged,
    this.categoryNamesByMatchId = const {},
    this.categoryTones = const {},
    this.categoryMatchesByCategoryId = const {},
    this.enrichedByMatchId = const {},
    this.onDragStarted,
    this.onDragUpdate,
    this.onDragEnded,
  });

  final List<TournamentMatch> matches;
  final List<TournamentCourt> courts;
  final TournamentMatch? selectedMatch;
  final bool onlyReady;
  final int defaultDurationMin;
  final ValueChanged<TournamentMatch> onSelect;
  final VoidCallback onDismissSelection;
  final ValueChanged<bool> onOnlyReadyChanged;
  final Map<String, String> categoryNamesByMatchId;
  final Map<String, Color> categoryTones;
  final Map<String, List<TournamentMatch>> categoryMatchesByCategoryId;
  final Map<String, TournamentMatchCardViewModel> enrichedByMatchId;
  final ValueChanged<TournamentMatch>? onDragStarted;
  final ValueChanged<Offset>? onDragUpdate;
  final VoidCallback? onDragEnded;

  ScheduleGridQueueEntry _entry(TournamentMatch match) {
    final enriched = enrichedByMatchId[match.id];
    return ScheduleGridQueueEntry(
      match: match,
      sideA: ScheduleGridCardSide.fromTeam(
        schedulePickTeamData(match: match, sideA: true, enriched: enriched),
        match.teamAId,
      ),
      sideB: ScheduleGridCardSide.fromTeam(
        schedulePickTeamData(match: match, sideA: false, enriched: enriched),
        match.teamBId,
      ),
      phaseLabel: matchPhaseDisplayLabel(
        match,
        categoryMatches:
            categoryMatchesByCategoryId[match.categoryId] ?? const [],
      ),
      categoryName: categoryNamesByMatchId[match.id] ?? '',
      categoryTone: categoryTones[match.categoryId.trim()],
      courtName: ScheduleGridQueueLogic.courtName(match, courts),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final selected = selectedMatch;
    return ScheduleGridCard(
      key: const ValueKey('schedule-grid-queue'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AGUARDANDO HORÁRIO',
            style: AppTypography.mono(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceMuted,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            ScheduleGridQueueLogic.title(matches.length),
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
              letterSpacing: -0.15,
            ),
          ),
          const SizedBox(height: 14),
          _OnlyReadyToggle(value: onlyReady, onChanged: onOnlyReadyChanged),
          const SizedBox(height: 10),
          // A partida selecionada rola junto com a fila: no tablet em pé a
          // fila fica embaixo da grade, com pouca altura.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (selected != null) ...[
                  ScheduleGridQueueSelection(
                    entry: _entry(selected),
                    scheduleLabel: ScheduleGridQueueLogic.scheduleLabel(
                      selected,
                      courts,
                    ),
                    onDismiss: onDismissSelection,
                  ),
                  const SizedBox(height: 10),
                ],
                if (matches.isEmpty)
                  Text(
                    ScheduleGridQueueLogic.emptyLabel(onlyReady: onlyReady),
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                for (var i = 0; i < matches.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  ScheduleGridQueueItem(
                    entry: _entry(matches[i]),
                    selected: selected?.id == matches[i].id,
                    onTap: () => onSelect(matches[i]),
                    onDragStarted: onDragStarted == null
                        ? null
                        : () => onDragStarted!(matches[i]),
                    onDragUpdate: onDragUpdate,
                    onDragEnded: onDragEnded,
                  ),
                ],
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: colors.onSurface.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Text(
              ScheduleGridQueueLogic.hint(
                selected: selected,
                defaultDurationMin: defaultDurationMin,
              ),
              style: AppTypography.soraRegular(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceMuted,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dados de uma partida da fila, já resolvidos para a tela.
class ScheduleGridQueueEntry {
  const ScheduleGridQueueEntry({
    required this.match,
    required this.sideA,
    required this.sideB,
    this.phaseLabel = '',
    this.categoryName = '',
    this.categoryTone,
    this.courtName = '',
  });

  final TournamentMatch match;
  final ScheduleGridCardSide sideA;
  final ScheduleGridCardSide sideB;
  final String phaseLabel;
  final String categoryName;
  final Color? categoryTone;
  final String courtName;

  bool get isLive => TournamentMatchStatus.isInProgress(match.status);

  /// Linha de meta: `● Categoria · #7 · fase · …`.
  TextSpan metaSpan(BuildContext context) {
    final colors = context.themeColors;
    final strong = TextStyle(
      color: colors.onSurface,
      fontWeight: FontWeight.w700,
    );
    final number = matchNumberLabelForCard(match);
    final elsewhere = ScheduleGridQueueLogic.scheduledElsewhereLabel(match);
    final parts = <InlineSpan>[];
    void add(InlineSpan span) {
      if (parts.isNotEmpty) parts.add(const TextSpan(text: ' · '));
      parts.add(span);
    }

    if (categoryName.trim().isNotEmpty) {
      add(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: categoryTone ?? colors.onSurfaceMuted,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            TextSpan(
              text: categoryName,
              style: TextStyle(color: colors.onSurface),
            ),
          ],
        ),
      );
    }
    add(TextSpan(text: number.isEmpty ? '#—' : number));
    if (phaseLabel.trim().isNotEmpty) add(TextSpan(text: phaseLabel));
    if (isLive && courtName.isEmpty) {
      add(
        TextSpan(
          text: 'ao vivo, sem quadra',
          style: TextStyle(color: colors.live, fontWeight: FontWeight.w700),
        ),
      );
    }
    if (elsewhere.isNotEmpty) {
      add(TextSpan(text: elsewhere));
    } else if (courtName.isNotEmpty) {
      add(TextSpan(text: courtName, style: strong));
    }
    return TextSpan(children: parts);
  }
}

/// Item da fila (`og-agenda-fila-item`).
class ScheduleGridQueueItem extends StatelessWidget {
  const ScheduleGridQueueItem({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
    this.onDragStarted,
    this.onDragUpdate,
    this.onDragEnded,
  });

  final ScheduleGridQueueEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDragStarted;
  final ValueChanged<Offset>? onDragUpdate;
  final VoidCallback? onDragEnded;

  Widget _body(BuildContext context, {bool feedback = false}) {
    final colors = context.themeColors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: selected
            ? AppColors.brand
            : colors.onSurface.withValues(alpha: 0.08),
      ),
    );
    return Material(
      key: feedback
          ? null
          : ValueKey('schedule-grid-queue-item-${entry.match.id}'),
      color: selected
          ? Color.alphaBlend(_brandTint(), colors.surfaceRaised)
          : colors.surfaceRaised,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: feedback ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                entry.metaSpan(context),
                style: AppTypography.soraRegular(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 8),
              ScheduleGridTeamRow(
                side: entry.sideA,
                faceSize: 22,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                maxLines: 2,
              ),
              const SizedBox(height: 6),
              ScheduleGridTeamRow(
                side: entry.sideB,
                faceSize: 22,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    if (onDragStarted == null) return body;
    return LayoutBuilder(
      builder: (context, constraints) => LongPressDraggable<TournamentMatch>(
        data: entry.match,
        feedback: Material(
          color: Colors.transparent,
          child: Opacity(
            opacity: 0.92,
            child: SizedBox(
              width: constraints.maxWidth,
              child: _body(context, feedback: true),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: body),
        onDragStarted: onDragStarted,
        onDragUpdate: (details) => onDragUpdate?.call(details.globalPosition),
        onDragEnd: (_) => onDragEnded?.call(),
        onDraggableCanceled: (_, __) => onDragEnded?.call(),
        child: body,
      ),
    );
  }
}

/// "Partida selecionada" no topo da fila (`og-agenda-match-detail`).
class ScheduleGridQueueSelection extends StatelessWidget {
  const ScheduleGridQueueSelection({
    super.key,
    required this.entry,
    required this.scheduleLabel,
    required this.onDismiss,
  });

  final ScheduleGridQueueEntry entry;
  final String scheduleLabel;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasSchedule = scheduleLabel.isNotEmpty;
    return Container(
      key: const ValueKey('schedule-grid-queue-selection'),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
      decoration: BoxDecoration(
        color: _brandTint(),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _brandTint(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'PARTIDA SELECIONADA',
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.brandText,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cancelar seleção',
                onPressed: onDismiss,
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                color: colors.onSurfaceMuted,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text.rich(
              entry.metaSpan(context),
              style: AppTypography.soraRegular(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ScheduleGridTeamRow(
            side: entry.sideA,
            faceSize: 34,
            fontSize: 13,
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          ScheduleGridTeamRow(
            side: entry.sideB,
            faceSize: 34,
            fontSize: 13,
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 13,
                color: hasSchedule ? colors.onSurface : colors.onSurfaceMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  hasSchedule ? scheduleLabel : 'Sem horário',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color:
                        hasSchedule ? colors.onSurface : colors.onSurfaceMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Toque num horário livre da grade pra '
            '${hasSchedule ? 'reagendar' : 'agendar'}.',
            style: AppTypography.soraRegular(
              fontSize: 11.5,
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Só com as equipes definidas" (`og-agenda-ready`).
class _OnlyReadyToggle extends StatelessWidget {
  const _OnlyReadyToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              activeColor: AppColors.brand,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'Só com as equipes definidas',
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
