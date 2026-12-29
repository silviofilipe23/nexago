import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';

enum TriageMenuChoice {
  open('Abrir', Icons.arrow_outward_rounded),
  defer('Deixar para depois', Icons.arrow_forward_rounded),
  markRead('Marcar como lida', Icons.check_rounded),
  dismiss('Dispensar', Icons.close_rounded);

  const TriageMenuChoice(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// A folha de uma notificação: o "..." do cartão e o segurar da novidade. Só
/// devolve a escolha (`null` se fechou sem escolher); quem age é quem abriu.
///
/// [canDefer] só vale no baralho.
Future<TriageMenuChoice?> showTriageMenu(
  BuildContext context,
  TriageItem item, {
  bool canDefer = false,
}) {
  final colors = context.themeColors;
  final choices = [
    if (item.hasDestination) TriageMenuChoice.open,
    if (canDefer) TriageMenuChoice.defer,
    if (item.isUnread) TriageMenuChoice.markRead,
    TriageMenuChoice.dismiss,
  ];
  return showModalBottomSheet<TriageMenuChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: colors.isDark ? colors.surfaceSheet : colors.surfaceCard,
    barrierColor: AppColors.black.withValues(alpha: 0.6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => _Menu(item: item, choices: choices),
  );
}

class _Menu extends StatelessWidget {
  const _Menu({required this.item, required this.choices});

  final TriageItem item;
  final List<TriageMenuChoice> choices;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      item.title,
                      style: AppTypography.soraRegular(
                        fontSize: 20,
                        letterSpacing: -0.3,
                        height: 1.25,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (item.body.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.body,
                      style: AppTypography.ui(
                        height: 1.4,
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final choice in choices) _option(context, choice, colors),
          ],
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context,
    TriageMenuChoice choice,
    AppThemeColors colors,
  ) => Semantics(
    button: true,
    child: InkWell(
      onTap: () => Navigator.of(context).pop(choice),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Row(
            children: [
              Icon(choice.icon, size: 22, color: colors.onSurfaceMuted),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  choice.label,
                  style: AppTypography.ui(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
