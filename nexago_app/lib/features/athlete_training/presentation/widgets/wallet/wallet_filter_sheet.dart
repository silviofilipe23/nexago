import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/domain/agenda/class_story.dart'
    show classStoryInitials;
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/athlete_training.dart';
import 'wallet_look.dart';

/// O nome inteiro de quem tem este primeiro nome; com dois xarás, só o
/// primeiro nome, porque o filtro junta as aulas dos dois.
String walletProfessorName(Iterable<TrainingSession> all, String firstName) {
  final names = {
    for (final t in all)
      if (trainingMatchesProfessor(t, firstName)) t.professorName.trim(),
  };
  return names.length == 1 ? names.first : firstName;
}

/// "Aulas com": escolhe o professor. Devolve `(name: null)` para "Todos" e
/// `null` se fechou sem escolher.
Future<({String? name})?> showWalletFilterSheet(
  BuildContext context, {
  required List<TrainingSession> all,
  required List<TrainingSession> counted,
  required String? selected,
}) => showModalBottomSheet<({String? name})>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 480),
  backgroundColor: WalletLook.control(context.themeColors),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (_) => _FilterSheet(all: all, counted: counted, selected: selected),
);

class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.all,
    required this.counted,
    required this.selected,
  });

  final List<TrainingSession> all;

  /// As aulas da aba aberta, que dão os números.
  final List<TrainingSession> counted;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.onSurface.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                'Aulas com',
                style: ClassTicketText.sora(
                  20,
                  color: colors.onSurface,
                  spacing: -0.4,
                  line: 26,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final name in [null, ...trainingProfessorFirstNames(all)]) ...[
              _option(context, name),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }

  Widget _option(BuildContext context, String? name) {
    final colors = context.themeColors;
    final isOn = name == selected;
    final ink = isOn ? WalletLook.onSelected(colors) : colors.onSurface;
    final fullName = name == null ? 'Todos' : walletProfessorName(all, name);
    final n = counted.where((t) => trainingMatchesProfessor(t, name)).length;
    final count = '$n ${n == 1 ? 'aula' : 'aulas'}';
    return SumulaPressable(
      inkKey: Key('training-filter-${name ?? 'all'}'),
      label: '$fullName, $count',
      selected: isOn,
      radius: 18,
      onTap: () => Navigator.of(context).pop((name: name)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isOn
              ? WalletLook.selected(colors)
              : colors.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ink.withValues(alpha: 0.16),
              ),
              child: Text(
                name == null ? 'T' : classStoryInitials(fullName),
                textScaler: TextScaler.noScaling,
                style: ClassTicketText.sora(
                  13,
                  color: ink,
                ).copyWith(fontSize: 13),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fullName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ClassTicketText.sora(15, color: ink, line: 20),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              count,
              style: ClassTicketText.sora(
                13,
                weight: FontWeight.w500,
                color: ink.withValues(alpha: 0.78),
                line: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
