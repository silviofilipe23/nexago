import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/ladder_group.dart';
import 'ladder_sheet_frame.dart';
import 'ladder_ui.dart';

const int _maxReasonLength = 300;

/// "Contestar placar": o motivo vai para o organizador. Devolve o motivo
/// (pode ser vazio) ou `null` se desistiu.
Future<String?> showLadderContestSheet(BuildContext context) =>
    showLadderSheet<String>(context, (_) => const _ContestSheet());

class _ContestSheet extends StatefulWidget {
  const _ContestSheet();

  @override
  State<_ContestSheet> createState() => _ContestSheetState();
}

class _ContestSheetState extends State<_ContestSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LadderSheetFrame(
        title: 'Contestar placar',
        subtitle: 'O organizador confere e decide. Enquanto isso o placar '
            'fica em disputa.',
        children: [
          TextField(
            key: const Key('ladder-contest-reason'),
            controller: _reason,
            maxLength: _maxReasonLength,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'O que está errado?',
              hintText: 'Ex.: o jogo 2 foi 6×4 para nós',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('ladder-contest-submit'),
            style: FilledButton.styleFrom(
              backgroundColor: context.themeColors.live,
            ),
            onPressed: () => Navigator.pop(context, _reason.text.trim()),
            child: const Text('Contestar placar'),
          ),
        ],
      );
}

/// "Registrar desempate": a ordem combinada entre os empatados (o grupo
/// decide fora do app, num jogo extra ou no acordo). Devolve a ordem ou
/// `null`.
Future<List<String>?> showLadderTiebreakSheet(
  BuildContext context, {
  required LadderGroup group,
  required List<String> cluster,
}) =>
    showLadderSheet<List<String>>(
      context,
      (_) => _TiebreakSheet(group: group, cluster: cluster),
    );

class _TiebreakSheet extends StatefulWidget {
  const _TiebreakSheet({required this.group, required this.cluster});

  final LadderGroup group;
  final List<String> cluster;

  @override
  State<_TiebreakSheet> createState() => _TiebreakSheetState();
}

class _TiebreakSheetState extends State<_TiebreakSheet> {
  late List<String> _order = [...widget.cluster];

  void _move(int from, int to) => setState(() {
        final next = [..._order];
        final uid = next.removeAt(from);
        next.insert(to, uid);
        _order = next;
      });

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return LadderSheetFrame(
      title: 'Registrar desempate',
      subtitle: 'Empate em vitórias e saldo de games. Ordene como o grupo '
          'combinou: o primeiro fica à frente.',
      children: [
        for (var i = 0; i < _order.length; i++)
          ListTile(
            key: Key('ladder-tiebreak-${_order[i]}'),
            contentPadding: EdgeInsets.zero,
            leading: LadderAvatar(
              name: group.nameOf(_order[i]),
              photoUrl: group.athlete(_order[i]).photoUrl,
              size: 32,
            ),
            title: Text('${i + 1}º · ${group.nameOf(_order[i])}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Subir',
                  onPressed: i == 0 ? null : () => _move(i, i - 1),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
                IconButton(
                  tooltip: 'Descer',
                  onPressed:
                      i == _order.length - 1 ? null : () => _move(i, i + 1),
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('ladder-tiebreak-submit'),
          onPressed: () => Navigator.pop(context, _order),
          child: const Text('Registrar desempate'),
        ),
      ],
    );
  }
}
