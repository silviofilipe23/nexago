import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage_session.dart';
import 'triage_control.dart';
import 'triage_control_pop.dart';
import 'triage_news_style.dart';

/// "Dispensada · Desfazer": fica à vista enquanto ainda dá para voltar atrás.
/// Sem [undo] não ocupa lugar.
class TriageUndoBar extends StatelessWidget {
  const TriageUndoBar({super.key, required this.undo, required this.onUndo});

  final TriageUndo? undo;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => TriageControlPop(
    child: switch (undo) {
      null => null,
      final undo => _UndoPill(
        // Outra dispensa em seguida é outro aviso, mesmo com o mesmo texto.
        key: ValueKey(Object.hashAllUnordered(undo.ids)),
        label: undo.label,
        onUndo: onUndo,
      ),
    },
  );
}

class _UndoPill extends StatefulWidget {
  const _UndoPill({super.key, required this.label, required this.onUndo});

  final String label;
  final VoidCallback onUndo;

  @override
  State<_UndoPill> createState() => _UndoPillState();
}

class _UndoPillState extends State<_UndoPill> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          '${widget.label}. Toque em Desfazer para voltar.',
          Directionality.of(context),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = TriageNewsStyle.of(context);
    final colors = style.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kTriageControlHeight / 2),
          boxShadow: style.floatingShadow,
        ),
        child: Material(
          color: colors.onSurface,
          borderRadius: BorderRadius.circular(kTriageControlHeight / 2),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kTriageControlHeight),
            child: Padding(
              padding: const EdgeInsets.only(left: 22, right: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      widget.label,
                      style: AppTypography.ui(
                        fontWeight: FontWeight.w500,
                        color: colors.canvas,
                      ),
                    ),
                  ),
                  _undoButton(colors.canvas),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _undoButton(Color ink) => Semantics(
    button: true,
    child: InkWell(
      key: const Key('triage-undo-button'),
      borderRadius: BorderRadius.circular(22),
      onTap: widget.onUndo,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            'Desfazer',
            style: AppTypography.ui(fontWeight: FontWeight.w700, color: ink)
                .copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: ink,
                ),
          ),
        ),
      ),
    ),
  );
}
