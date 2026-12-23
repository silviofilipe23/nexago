import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_poster/poster_atoms.dart';

/// Topo da tela: voltar, categoria e torneio. Sem fundo próprio (o palco passa
/// por trás) e só o botão recebe toque.
class PodiumTopBar extends StatelessWidget {
  const PodiumTopBar({
    super.key,
    required this.categoryName,
    required this.tournamentName,
    required this.onBack,
  });

  /// Altura abaixo da área segura.
  static const double contentHeight = 60;
  static const double _buttonSize = 44;

  /// A barra tem altura fixa: acima disto as duas linhas não caberiam.
  static const double _maxTextScale = 1.3;

  final String categoryName;
  final String tournamentName;
  final VoidCallback onBack;

  /// Altura total, com a área segura de cima.
  static double heightOf(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).top + contentHeight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        MediaQuery.viewPaddingOf(context).top,
        AppSpacing.screenH,
        0,
      ),
      child: SizedBox(
        height: contentHeight,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: Row(
            children: [
              SpotlightGlassButton(
                icon: Icons.arrow_back_rounded,
                semanticLabel: 'Voltar',
                onTap: onBack,
                // Vidro escuro sobre o palco escuro; no claro, o do tema.
                onPhoto: context.themeColors.isDark,
                size: _buttonSize,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: IgnorePointer(child: _titles(context))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _titles(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CategoryTitle(name: categoryName),
        const SizedBox(height: 2),
        Text(
          'Pódio do $tournamentName',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: posterSecondary(context),
            height: 17 / 13,
          ),
        ),
      ],
    );
  }
}

/// O nome troca com um fade curto quando a categoria muda.
class _CategoryTitle extends StatelessWidget {
  const _CategoryTitle({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      key: ValueKey(name),
      header: true,
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: context.themeColors.onSurface,
          height: 26 / 22,
          letterSpacing: -0.5,
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return title;
    return AnimatedSwitcher(
      duration: AppMotion.fast,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, if (current != null) current],
      ),
      child: title,
    );
  }
}
