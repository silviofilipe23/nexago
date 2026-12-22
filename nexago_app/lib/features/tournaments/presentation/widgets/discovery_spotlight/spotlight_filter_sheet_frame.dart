import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'spotlight_filter_chips.dart';

/// Alça, título "Filtros" e "Limpar".
class SpotlightFilterSheetHeader extends StatelessWidget {
  const SpotlightFilterSheetHeader({
    super.key,
    required this.onClose,
    required this.onClear,
  });

  final VoidCallback onClose;

  /// Nulo quando não há o que limpar.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenH, 24, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Filtros',
                    style: AppTypography.titleL.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: onClear,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  foregroundColor: colors.brandText,
                  disabledForegroundColor: spotlightFilterMuted(context),
                  textStyle: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Limpar'),
              ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Fechar filtros',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: SizedBox(
              width: 96,
              height: 48,
              child: Align(
                alignment: const Alignment(0, -0.55),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.pillAll,
                    color: colors.onSurface.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Botão fixo do rodapé: "Ver 9 resultados".
///
/// Com zero resultados ele só trava se nada mudou: quem abriu a folha para
/// tirar um filtro precisa conseguir aplicar a retirada.
class SpotlightFilterApplyButton extends StatelessWidget {
  const SpotlightFilterApplyButton({
    super.key,
    required this.count,
    required this.hasChanges,
    required this.onApply,
  });

  final int count;

  /// O rascunho é diferente do filtro que já valia ao abrir a folha.
  final bool hasChanges;
  final VoidCallback onApply;

  String get _label => switch (count) {
        <= 0 when hasChanges => 'Aplicar filtros',
        <= 0 => 'Nenhum resultado',
        1 => 'Ver 1 resultado',
        _ => 'Ver $count resultados',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.md,
        AppSpacing.screenH,
        // O indicador de início do iPhone já dá respiro.
        safeBottom > 0 ? safeBottom + AppSpacing.sm : AppSpacing.xxl,
      ),
      // O leitor de tela anuncia o número novo a cada filtro mexido.
      child: Semantics(
        liveRegion: true,
        child: FilledButton(
          onPressed: count > 0 || hasChanges ? onApply : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: const StadiumBorder(),
            backgroundColor: AppColors.brand,
            foregroundColor: AppColors.black,
            disabledBackgroundColor: colors.onSurface.withValues(alpha: 0.10),
            disabledForegroundColor: spotlightFilterMuted(context),
            textStyle: AppTypography.soraRegular(fontSize: 16),
          ),
          child: Text(_label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
