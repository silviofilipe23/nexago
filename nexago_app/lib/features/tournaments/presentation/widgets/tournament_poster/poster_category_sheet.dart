import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_category_spots.dart';

/// Folha da categoria: prêmios em pódio, vagas, o caminho para grupos e jogos
/// e a inscrição (ou o motivo de não dar).
///
/// A folha se fecha antes de chamar [onOpenCategory] ou [onRegister].
Future<void> showPosterCategorySheet(
  BuildContext context, {
  required PosterCategory category,
  required VoidCallback onOpenCategory,
  VoidCallback? onRegister,
}) {
  return showPosterSheet<void>(
    context,
    title: category.name,
    builder: (sheetContext) {
      VoidCallback closeThen(VoidCallback action) => () {
        Navigator.of(sheetContext).pop();
        action();
      };
      return _CategorySheetBody(
        category: category,
        onOpenCategory: closeThen(onOpenCategory),
        onRegister: onRegister == null ? null : closeThen(onRegister),
      );
    },
  );
}

class _CategorySheetBody extends StatelessWidget {
  const _CategorySheetBody({
    required this.category,
    required this.onOpenCategory,
    required this.onRegister,
  });

  final PosterCategory category;
  final VoidCallback onOpenCategory;
  final VoidCallback? onRegister;

  String get _registerLabel => switch (category.action) {
    PosterCategoryAction.waitlist => 'Entrar na fila',
    PosterCategoryAction.viewRegistration => 'Ver minha inscrição',
    // Sem legenda o preço não é número ("Gratuita", "A confirmar").
    _ when category.priceCaption.isEmpty => 'Inscrever',
    _ => 'Inscrever por ${category.priceLabel}',
  };

  @override
  Widget build(BuildContext context) {
    final blocked = category.blockedMessage?.trim() ?? '';
    final onRegister = this.onRegister;
    final secondary = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: posterSecondary(context),
      height: 20 / 13,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (category.kindLine.isNotEmpty)
          Text(category.kindLine, style: secondary),
        if (category.prizes.isNotEmpty) ...[
          const SizedBox(height: 20),
          _PrizePodium(prizes: category.prizes),
        ],
        const SizedBox(height: 20),
        PosterCategorySpots(
          category: category,
          ink: context.themeColors.onSurface,
        ),
        const SizedBox(height: 8),
        _OpenCategoryRow(onTap: onOpenCategory),
        if (blocked.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(blocked, style: secondary),
        ] else if (onRegister != null) ...[
          const SizedBox(height: 8),
          PosterPillButton(
            label: _registerLabel,
            onTap: onRegister,
            expand: true,
          ),
        ],
      ],
    );
  }
}

class _OpenCategoryRow extends StatelessWidget {
  const _OpenCategoryRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Grupos e jogos',
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
          border: Border(top: AppBorders.baseSide(colors)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Grupos e jogos',
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                  height: 20 / 14,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: posterSecondary(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2º, 1º e 3º em degraus; do 4º em diante, linhas.
class _PrizePodium extends StatelessWidget {
  const _PrizePodium({required this.prizes});

  static const double _firstStep = 80;
  static const double _secondStep = 56;
  static const double _thirdStep = 40;
  static const int _stepCount = 3;

  final List<PosterPrizeLine> prizes;

  @override
  Widget build(BuildContext context) {
    final steps = [
      if (prizes.length > 1) (prizes[1], _secondStep),
      (prizes.first, _firstStep),
      if (prizes.length > 2) (prizes[2], _thirdStep),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            for (final (prize, height) in steps)
              Expanded(
                child: _PodiumStep(prize: prize, minHeight: height),
              ),
          ],
        ),
        for (final prize in prizes.skip(_stepCount)) _ExtraPrize(prize: prize),
      ],
    );
  }
}

class _PodiumStep extends StatelessWidget {
  const _PodiumStep({required this.prize, required this.minHeight});

  final PosterPrizeLine prize;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      label: '${prize.positionLabel} lugar, ${prize.amountLabel}',
      excludeSemantics: true,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              prize.amountLabel,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                height: 20 / 16,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              // No claro, degrau branco: sobre um cinza o "1º" laranja não
              // teria contraste.
              color: colors.isDark
                  ? colors.onSurface.withValues(alpha: 0.08)
                  : colors.surfaceCard,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.md),
              ),
            ),
            child: Text(
              prize.positionLabel,
              textAlign: TextAlign.center,
              style: AppTypography.soraRegular(
                fontSize: 13,
                color: prize.highlight
                    ? colors.brandText
                    : (colors.isDark
                          ? posterSecondary(context)
                          : colors.onSurface),
                height: 16 / 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtraPrize extends StatelessWidget {
  const _ExtraPrize({required this.prize});

  final PosterPrizeLine prize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Text(
                prize.positionLabel,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  color: posterSecondary(context),
                  height: 20 / 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              prize.amountLabel,
              style: AppTypography.mono(
                fontSize: 13,
                color: context.themeColors.onSurface,
                height: 20 / 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
