import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../tournament_poster/poster_atoms.dart';

/// "Campeãs · 1º entre 12 duplas" à esquerda, o prêmio à direita.
class PodiumPanelHeader extends StatelessWidget {
  const PodiumPanelHeader({
    super.key,
    required this.title,
    this.subtitle = '',
    this.prizeLabel,
  });

  /// O prêmio ocupa no máximo esta parte da linha: o resto é do título.
  static const double _maxPrizeFraction = 0.45;

  final String title;
  final String subtitle;

  /// Nulo sem prêmio declarado: a coluna inteira some.
  final String? prizeLabel;

  static TextStyle _bigStyle(BuildContext context) => AppTypography.soraRegular(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: context.themeColors.onSurface,
    height: 30 / 24,
    letterSpacing: -0.6,
  );

  static TextStyle _smallStyle(BuildContext context) =>
      AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: posterSecondary(context),
        height: 20 / 14,
      );

  @override
  Widget build(BuildContext context) {
    final prize = prizeLabel;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _titleSide(context)),
          if (prize != null) ...[
            const SizedBox(width: AppSpacing.md),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * _maxPrizeFraction,
              ),
              child: _prizeSide(context, prize),
            ),
          ],
        ],
      ),
    );
  }

  Widget _titleSide(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _bigStyle(context),
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _smallStyle(context),
          ),
      ],
    );
  }

  Widget _prizeSide(BuildContext context, String prize) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(prize, maxLines: 1, style: _bigStyle(context)),
          ),
          Text('de prêmio', maxLines: 1, style: _smallStyle(context)),
        ],
      ),
    );
  }
}

/// Recado do formato no fim do painel.
class PodiumPanelNote extends StatelessWidget {
  const PodiumPanelNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Text(text, style: PodiumPanelHeader._smallStyle(context)),
    );
  }
}
