import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/prize_draw_labels.dart';
import 'prize_draw_buttons.dart';

/// Rodapé da 02b: "Confirmar e participar" só com tudo declarado e um @
/// válido; antes disso, diz o que falta.
class RequirementsConfirmBar extends StatelessWidget {
  const RequirementsConfirmBar({
    super.key,
    required this.joined,
    required this.blocked,
    required this.missing,
    required this.handleValid,
    required this.busy,
    required this.onConfirm,
  });

  final bool joined;

  /// Brinde travado (só inscritos) ou sorteio encerrado.
  final bool blocked;
  final int missing;
  final bool handleValid;
  final bool busy;
  final VoidCallback onConfirm;

  String get _pendingLabel {
    if (joined) return 'Você já está neste brinde';
    if (blocked) return 'Indisponível para você';
    if (missing > 0) return missingRequirementsLabel(missing);
    return 'Informe seu @ no Instagram';
  }

  @override
  Widget build(BuildContext context) {
    final ready = !joined && !blocked && missing == 0 && handleValid;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      decoration: BoxDecoration(
        color: context.themeColors.canvas,
        border: Border(
          top: BorderSide(
            color: context.themeColors.onSurface.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: ready
          ? PrizePrimaryButton(
              key: const Key('prize-confirm-requirements'),
              label: 'Confirmar e participar',
              busy: busy,
              onPressed: onConfirm,
            )
          : PrizeGhostButton(
              key: const Key('prize-confirm-pending'),
              label: _pendingLabel,
              onPressed: null,
            ),
    );
  }
}
