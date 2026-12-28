import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_item_navigation.dart';
import 'agenda_pass_actions_bar.dart';
import 'agenda_pass_card.dart';

const _passHeight = 320.0;

/// Compromisso do Histórico que ainda oferece alguma coisa além do detalhe
/// (lançar o placar, postar o resultado ou a aula no story).
bool agendaItemHasAfterActions(
  AthleteAgendaItem item, {
  required DateTime now,
}) {
  if (item.isCanceled) return false;
  bool isAfter(AgendaPassAction action) =>
      action.kind != AgendaPassActionKind.openDetail &&
      action.kind != AgendaPassActionKind.tournamentDetail;
  final actions = agendaPassActions(item, now: now);
  final primary = actions.primary;
  return (primary != null && isAfter(primary)) ||
      actions.secondary.any(isAfter);
}

/// O passe de um compromisso que já passou, com o que ainda dá para fazer
/// com ele. É o caminho do Histórico até o placar e o story.
Future<void> showAgendaUsedPassSheet(
  BuildContext context, {
  required AthleteAgendaItem item,
  required DateTime now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.themeColors.surfaceSheet,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _passHeight,
              child: AgendaPassCard(
                item: item,
                deck: [item],
                now: now,
                onTap: () => openAgendaItemDetail(sheetContext, item),
              ),
            ),
            const SizedBox(height: 14),
            AgendaPassActionsBar(item: item, now: now),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => openAgendaItemDetail(sheetContext, item),
              child: Text(
                'Ver detalhes',
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: sheetContext.themeColors.onSurfaceMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
