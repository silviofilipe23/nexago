import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/agenda/agenda_list_logic.dart';
import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_sheet_labels.dart';
import 'agenda_sheet_row.dart';
import 'agenda_sheet_tone.dart';

/// Um bloco da lista: o título gruda no topo enquanto as linhas dele passam.
///
/// As linhas vão num só `SliverToBoxAdapter`: a lista é montada inteira, para
/// "ir para data" saber onde fica cada bloco.
class AgendaSheetSection extends StatelessWidget {
  const AgendaSheetSection({
    super.key,
    required this.section,
    required this.tab,
    required this.now,
    required this.onTapItem,
    required this.onRowAction,
  });

  final AgendaListSection section;
  final AthleteAgendaTimeTab tab;
  final DateTime now;
  final ValueChanged<AthleteAgendaItem> onTapItem;
  final void Function(AthleteAgendaItem, AgendaPassActionKind) onRowAction;

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      PinnedHeaderSliver(
        child: _SectionTitle(agendaSheetHeading(section, tab: tab, now: now)),
      ),
      SliverToBoxAdapter(
        child: Column(
          children: [
            for (final item in section.items)
              AgendaSheetRow(
                key: ValueKey('agenda-sheet-row-${item.id}'),
                item: item,
                tab: tab,
                now: now,
                onTap: () => onTapItem(item),
                onAction: (kind) => onRowAction(item, kind),
              ),
          ],
        ),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.heading);

  final AgendaSheetHeading heading;

  @override
  Widget build(BuildContext context) {
    final tones = AgendaSheetTones.of(context);
    return Semantics(
      header: true,
      container: true,
      child: Container(
        color: tones.background,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 5),
        width: double.infinity,
        child: Text.rich(
          TextSpan(
            text: heading.title,
            style: AppTypography.soraRegular(
              fontSize: 15,
              letterSpacing: -0.35,
              height: 20 / 15,
              color: tones.ink,
            ),
            children: [
              TextSpan(
                text: '  ${heading.date}',
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  color: tones.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
