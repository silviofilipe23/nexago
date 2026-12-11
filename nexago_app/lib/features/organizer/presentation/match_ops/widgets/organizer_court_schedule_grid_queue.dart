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
import '../../../domain/match_ops/schedule_grid_related_logic.dart';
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
    this.onCourtChange,
    this.busy = false,
    this.onUnschedule,
    this.related = const [],
    this.onFocusTeam,
    this.filtered = false,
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

  /// Escolher (ou tirar, com nulo) só a quadra da partida selecionada.
  final ValueChanged<String?>? onCourtChange;

  /// Gravando a quadra ou removendo o horário: as ações ficam travadas.
  final bool busy;

  /// Remover o horário da partida selecionada.
  final VoidCallback? onUnschedule;

  /// "Também jogam": outros jogos de quem joga a partida selecionada.
  final List<ScheduleGridRelatedMatch> related;

  /// "Ver jogos" de uma equipe da partida selecionada.
  final ValueChanged<String>? onFocusTeam;

  /// A fila está recortada (por "Ver jogos"): o vazio diz "neste filtro".
  final bool filtered;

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

  ScheduleGridRelatedRow _relatedRow(ScheduleGridRelatedMatch item) {
    final entry = _entry(item.match);
    return ScheduleGridRelatedRow(
      matchId: item.match.id,
      when: ScheduleGridQueueLogic.scheduleLabel(item.match, courts),
      title: ScheduleGridRelatedLogic.title(
        item.match,
        labelA: entry.sideA.label,
        labelB: entry.sideB.label,
      ),
      meta: ScheduleGridRelatedLogic.meta(
        sharedNames: item.sharedNames,
        numberLabel: matchNumberLabelForCard(item.match),
        phaseLabel: entry.phaseLabel,
        categoryName: entry.categoryName,
      ),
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
                    courts: courts,
                    onCourtChange: onCourtChange,
                    busy: busy,
                    onUnschedule: onUnschedule,
                    related: [for (final item in related) _relatedRow(item)],
                    onFocusTeam: onFocusTeam,
                  ),
                  const SizedBox(height: 10),
                ],
                if (matches.isEmpty)
                  Text(
                    ScheduleGridQueueLogic.emptyLabel(
                      onlyReady: onlyReady || filtered,
                    ),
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
    this.courts = const [],
    this.onCourtChange,
    this.busy = false,
    this.onUnschedule,
    this.related = const [],
    this.onFocusTeam,
  });

  final ScheduleGridQueueEntry entry;
  final String scheduleLabel;
  final VoidCallback onDismiss;

  /// Quadras do torneio, para escolher só a quadra (`.quadras` do portal).
  final List<TournamentCourt> courts;
  final ValueChanged<String?>? onCourtChange;

  /// Gravando a quadra ou removendo o horário: as ações ficam travadas.
  final bool busy;

  /// "Remover horário" (só aparece em partida marcada que ainda não começou).
  final VoidCallback? onUnschedule;

  /// "Também jogam" (`.rel` do portal); vazio esconde a seção.
  final List<ScheduleGridRelatedRow> related;

  /// "Ver jogos" de uma equipe: filtra a grade e a fila por ela.
  final ValueChanged<String>? onFocusTeam;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasSchedule = scheduleLabel.isNotEmpty;
    final courtChange = onCourtChange;
    // Rodada KOTC não tem lados: no portal ela também fica sem "Ver jogos".
    final canFocus = onFocusTeam != null && !entry.match.isKingOfCourt;
    final unschedule = onUnschedule;
    final showUnschedule =
        unschedule != null && ScheduleGridQueueLogic.canUnschedule(entry.match);
    final showCourts = courtChange != null &&
        courts.isNotEmpty &&
        ScheduleGridQueueLogic.canAssignCourtOnly(entry.match);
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
          _SelectedSide(
            side: entry.sideA,
            teamId: entry.match.teamAId,
            showFocus: canFocus,
            onFocusTeam: onFocusTeam,
          ),
          const SizedBox(height: 10),
          _SelectedSide(
            side: entry.sideB,
            teamId: entry.match.teamBId,
            showFocus: canFocus,
            onFocusTeam: onFocusTeam,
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
          if (showCourts) ...[
            const SizedBox(height: 10),
            _CourtOnlyPicker(
              courts: courts,
              courtId: entry.match.courtId.trim(),
              busy: busy,
              onChanged: courtChange,
            ),
          ],
          if (related.isNotEmpty) ...[
            const SizedBox(height: 10),
            _RelatedMatches(rows: related),
          ],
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
          if (unschedule != null && showUnschedule) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: _UnscheduleButton(
                enabled: !busy,
                onPressed: unschedule,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Remover horário" (`og-ghost-btn` das ações do portal): botão sem fundo,
/// texto apagado; 44 de altura como no portal em tela de toque.
class _UnscheduleButton extends StatelessWidget {
  const _UnscheduleButton({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TextButton.icon(
      key: const ValueKey('schedule-grid-queue-unschedule'),
      onPressed: enabled ? onPressed : null,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        foregroundColor: colors.onSurfaceMuted,
        disabledForegroundColor: colors.onSurfaceMuted.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: AppTypography.soraRegular(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: const Icon(Icons.event_busy_rounded, size: 15),
      label: const Text('Remover horário'),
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

/// Quadra sem horário (`.quadras` do portal): tocar no chip define a quadra,
/// tocar de novo na escolhida tira.
class _CourtOnlyPicker extends StatelessWidget {
  const _CourtOnlyPicker({
    required this.courts,
    required this.courtId,
    required this.busy,
    required this.onChanged,
  });

  final List<TournamentCourt> courts;
  final String courtId;
  final bool busy;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: const ValueKey('schedule-grid-queue-court-picker'),
      padding: const EdgeInsets.only(top: 10, right: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _brandTint(0.22))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUADRA',
            style: AppTypography.soraRegular(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            container: true,
            label: 'Quadra da partida',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final court in courts)
                  _CourtChip(
                    court: court,
                    active: court.id == courtId,
                    enabled: !busy,
                    onTap: () =>
                        onChanged(court.id == courtId ? null : court.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ScheduleGridQueueLogic.courtOnlyHint(hasCourt: courtId.isNotEmpty),
            style: AppTypography.soraRegular(
              fontSize: 11,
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

/// Chip de quadra (`og-chip quadra`): 28 de altura no portal; aqui 36 para o
/// toque, com o mesmo pill e o laranja quando escolhida.
class _CourtChip extends StatelessWidget {
  const _CourtChip({
    required this.court,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final TournamentCourt court;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Material(
          key: ValueKey('schedule-grid-queue-court-${court.id}'),
          color: active ? AppColors.brand : colors.surfaceCard,
          shape: StadiumBorder(
            side: BorderSide(
              color: active
                  ? AppColors.brand
                  : colors.onSurface.withValues(alpha: 0.08),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: Text(
                court.name,
                style: AppTypography.soraRegular(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color:
                      active ? const Color(0xFF0A0A0A) : colors.onSurfaceMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de "Também jogam", já pronta para a tela.
class ScheduleGridRelatedRow {
  const ScheduleGridRelatedRow({
    required this.matchId,
    required this.when,
    required this.title,
    required this.meta,
  });

  final String matchId;

  /// `16/06 · 09:30 · Quadra 1`; vazio sem horário.
  final String when;
  final String title;
  final String meta;

  bool get scheduled => when.isNotEmpty;
}

/// "Também jogam" (`.rel` do portal): onde quem joga a partida selecionada já
/// está — com horário primeiro, em ordem de relógio.
class _RelatedMatches extends StatelessWidget {
  const _RelatedMatches({required this.rows});

  final List<ScheduleGridRelatedRow> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final small = AppTypography.soraRegular(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      color: colors.onSurfaceMuted,
      height: 1.4,
    );
    return Container(
      key: const ValueKey('schedule-grid-queue-related'),
      padding: const EdgeInsets.only(top: 10, right: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _brandTint(0.22))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'TAMBÉM JOGAM',
            style: AppTypography.soraRegular(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: colors.onSurfaceMuted,
              letterSpacing: 0.6,
            ),
          ),
          for (final row in rows) ...[
            const SizedBox(height: 7),
            Column(
              key: ValueKey('schedule-grid-queue-related-${row.matchId}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.scheduled ? row.when : 'Sem horário',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: row.scheduled
                        ? colors.onSurface
                        : colors.onSurfaceMuted,
                  ),
                ),
                Text(
                  row.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  row.meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Elenco (uid + nome) de cada equipe, tirado dos cards enriquecidos — é o
/// que deixa "Também jogam" achar o mesmo atleta em outra categoria.
Map<String, List<ScheduleGridRosterMember>> scheduleGridRosterByTeamId(
  Map<String, TournamentMatchCardViewModel> enrichedByMatchId,
) {
  final out = <String, List<ScheduleGridRosterMember>>{};
  void add(String rawTeamId, TournamentMatchCardTeamViewModel team) {
    final teamId = rawTeamId.trim();
    if (teamId.isEmpty || team.rosterUids.isEmpty) return;
    if (out.containsKey(teamId)) return;
    out[teamId] = [
      for (var i = 0; i < team.rosterUids.length; i++)
        ScheduleGridRosterMember(
          uid: team.rosterUids[i],
          name: i < team.rosterNames.length ? team.rosterNames[i] : '',
        ),
    ];
  }

  for (final card in enrichedByMatchId.values) {
    add(card.match.teamAId, card.teamA);
    add(card.match.teamBId, card.teamB);
  }
  return out;
}

/// Nome de cada equipe nos cards enriquecidos, para "Também jogam" dizer quem
/// está nas duas partidas quando o elenco não é conhecido.
Map<String, String> scheduleGridTeamLabelById(
  Map<String, TournamentMatchCardViewModel> enrichedByMatchId,
) {
  final out = <String, String>{};
  void add(String rawTeamId, TournamentMatchCardTeamViewModel team) {
    final teamId = rawTeamId.trim();
    final label = team.displayName.trim();
    if (teamId.isEmpty || label.isEmpty || label == teamId) return;
    out.putIfAbsent(teamId, () => label);
  }

  for (final card in enrichedByMatchId.values) {
    add(card.match.teamAId, card.teamA);
    add(card.match.teamBId, card.teamB);
  }
  return out;
}

/// Nome da equipe numa partida: o dos cards, senão a descrição gravada.
String scheduleGridTeamLabel(
  TournamentMatch match,
  String teamId,
  Map<String, String> labelById,
) {
  final known = labelById[teamId];
  if (known != null) return known;
  final description = teamId == match.teamAId.trim()
      ? match.teamADescription
      : teamId == match.teamBId.trim()
          ? match.teamBDescription
          : null;
  final text = description?.trim() ?? '';
  return text.isNotEmpty ? text : 'Equipe';
}

/// Um lado da partida selecionada: a equipe e, embaixo, o "Ver jogos"
/// (`.lado` / `.foco` do portal).
class _SelectedSide extends StatelessWidget {
  const _SelectedSide({
    required this.side,
    required this.teamId,
    required this.showFocus,
    required this.onFocusTeam,
  });

  final ScheduleGridCardSide side;
  final String teamId;
  final bool showFocus;
  final ValueChanged<String>? onFocusTeam;

  @override
  Widget build(BuildContext context) {
    final row = ScheduleGridTeamRow(
      side: side,
      faceSize: 34,
      fontSize: 13,
      maxLines: 2,
    );
    final id = teamId.trim();
    final focus = onFocusTeam;
    if (!showFocus || focus == null || side.pending || id.isEmpty) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          // Alinha com o nome, depois dos rostos.
          padding: const EdgeInsets.only(left: 41),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _FocusTeamButton(
              teamId: id,
              teamLabel: side.label,
              onPressed: () => focus(id),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Ver jogos" (`.foco` do portal): texto laranja com a lupa.
class _FocusTeamButton extends StatelessWidget {
  const _FocusTeamButton({
    required this.teamId,
    required this.teamLabel,
    required this.onPressed,
  });

  final String teamId;
  final String teamLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: 'Ver os jogos de $teamLabel',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('schedule-grid-queue-focus-$teamId'),
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.search_rounded, size: 12, color: colors.brandText),
                const SizedBox(width: 4),
                Text(
                  'Ver jogos',
                  style: AppTypography.soraRegular(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.brandText,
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

/// Chip do filtro por equipe (`.foco` da barra de filtros do portal):
/// `Jogos de Ana / Bia ×` — tocar tira o filtro.
class ScheduleGridTeamFilterChip extends StatelessWidget {
  const ScheduleGridTeamFilterChip({
    super.key,
    required this.teamLabel,
    required this.onClear,
  });

  final String teamLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final text = ScheduleGridRelatedLogic.teamFilterLabel(teamLabel);
    return Semantics(
      button: true,
      label: 'Tirar o foco de ${teamLabel.trim()}',
      excludeSemantics: true,
      child: Material(
        key: const ValueKey('schedule-grid-team-filter'),
        color: _brandTint(),
        shape: StadiumBorder(side: BorderSide(color: _brandTint(0.45))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onClear,
          child: Container(
            height: 36,
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.close_rounded,
                  size: 14,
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
