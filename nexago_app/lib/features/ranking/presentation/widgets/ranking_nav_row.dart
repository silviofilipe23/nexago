import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../tournaments/presentation/widgets/discovery_spotlight/spotlight_tone.dart';

/// A linha flutuante da tela: voltar, título, busca e "mais". Sem fundo
/// próprio: o palco passa por trás e a folha encaixa logo abaixo.
class RankingNavRow extends StatelessWidget {
  const RankingNavRow({
    super.key,
    required this.eyebrow,
    required this.searchOpen,
    required this.searchController,
    required this.onSearchToggle,
    required this.onHelp,
    required this.onShareRanking,
  });

  static const height = 44.0;

  /// A linha tem altura fixa: acima disto as duas linhas do título não cabem.
  static const _maxTextScale = 1.1;

  /// Esporte e temporada.
  final String eyebrow;
  final bool searchOpen;
  final TextEditingController searchController;
  final VoidCallback onSearchToggle;
  final VoidCallback onHelp;
  final VoidCallback onShareRanking;

  @override
  Widget build(BuildContext context) {
    // Aberta como primeira tela não há para onde voltar.
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final onStage = context.themeColors.isDark;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (canPop) ...[
              SpotlightGlassButton(
                icon: Icons.arrow_back_ios_new_rounded,
                semanticLabel: 'Voltar',
                onTap: () => Navigator.of(context).maybePop(),
                onPhoto: onStage,
                size: height,
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: searchOpen
                  ? _SearchField(controller: searchController)
                  : IgnorePointer(child: _title(context)),
            ),
            const SizedBox(width: AppSpacing.sm),
            SpotlightGlassButton(
              icon: searchOpen ? Icons.close_rounded : Icons.search_rounded,
              semanticLabel: searchOpen ? 'Fechar busca' : 'Buscar no ranking',
              onTap: onSearchToggle,
              onPhoto: onStage,
              size: height,
            ),
            if (!searchOpen) ...[
              const SizedBox(width: AppSpacing.sm),
              _MoreMenu(onHelp: onHelp, onShareRanking: onShareRanking),
            ],
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.eyebrow.copyWith(
            color: colors.onSurfaceMuted,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        Semantics(
          header: true,
          child: Text(
            'Ranking',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleL.copyWith(
              color: colors.onSurface,
              height: 26 / 22,
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      height: RankingNavRow.height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: AppRadii.pillAll,
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.1)),
      ),
      child: TextField(
        controller: controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        style: AppTypography.bodyM.copyWith(color: colors.onSurface),
        decoration: InputDecoration(
          hintText: 'Buscar no ranking…',
          hintStyle: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          isCollapsed: true,
        ),
      ),
    );
  }
}

/// "Como funciona" e "Compartilhar ranking", que antes eram ícones na barra.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.onHelp, required this.onShareRanking});

  static const _width = 248.0;

  final VoidCallback onHelp;
  final VoidCallback onShareRanking;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MenuAnchor(
      // O menu abre alinhado à direita do botão.
      alignmentOffset: const Offset(
        RankingNavRow.height - _width,
        AppSpacing.sm,
      ),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surfaceSheet),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(
          AppShadows.floating(colors).first.color,
        ),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: AppSpacing.xs),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: AppRadii.lgAll,
            side: BorderSide(color: colors.onSurface.withValues(alpha: 0.1)),
          ),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(_width, 0)),
        maximumSize: const WidgetStatePropertyAll(Size(_width, 400)),
      ),
      menuChildren: [
        _item(
          colors,
          icon: Icons.help_outline_rounded,
          label: 'Como funciona',
          onTap: onHelp,
        ),
        _item(
          colors,
          icon: Icons.ios_share_rounded,
          label: 'Compartilhar ranking',
          onTap: onShareRanking,
        ),
      ],
      builder: (context, menu, _) => SpotlightGlassButton(
        icon: Icons.more_horiz_rounded,
        semanticLabel: 'Mais opções',
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        onPhoto: colors.isDark,
        size: RankingNavRow.height,
      ),
    );
  }

  Widget _item(
    AppThemeColors colors, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return MenuItemButton(
      onPressed: onTap,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(_width, 48)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        ),
        overlayColor: WidgetStatePropertyAll(
          colors.onSurface.withValues(alpha: 0.06),
        ),
      ),
      leadingIcon: Icon(icon, size: 20, color: colors.onSurface),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.titleS.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
    );
  }
}
