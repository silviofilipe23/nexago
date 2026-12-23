import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'spotlight_list_cover.dart';
import 'spotlight_list_status_pill.dart';

/// Topo do modo lista: capa por baixo da barra superior, desfeita no fundo do
/// tema, com o título grande e o resumo.
class SpotlightListHero extends StatelessWidget {
  const SpotlightListHero({
    super.key,
    required this.topInset,
    required this.summaryLabel,
    required this.coverUrl,
    required this.sport,
  });

  /// Do fim da barra superior ao título.
  static const double _titleOffset = 94;

  /// A foto é decodificada para esta altura; o texto grande só estica um
  /// pouco além dela.
  static const double _bodyHeight = 170;

  final double topInset;
  final String summaryLabel;
  final String? coverUrl;
  final String sport;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) => SpotlightListCover(
                coverUrl: coverUrl,
                sport: sport,
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                alignment: const Alignment(0, -0.72),
              ),
            ),
          ),
        ),
        Positioned.fill(child: _HeroShade(colors: colors)),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: topInset + _bodyHeight),
          child: NexaContentWidth(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                topInset + _titleOffset,
                AppSpacing.screenH,
                12,
              ),
              child: _HeroText(summaryLabel: summaryLabel),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroShade extends StatelessWidget {
  const _HeroShade({required this.colors});

  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) {
    final base = colors.canvas;
    // No claro o texto é escuro: o fundo do tema precisa fechar antes do
    // título, senão ele cai sobre a parte escura da foto. No alto a foto fica
    // limpa: um véu claro ali só a deixaria cinza.
    final stops = colors.isDark
        ? const [0.0, 0.34, 0.74, 1.0]
        : const [0.0, 0.30, 0.62, 1.0];
    final alphas = colors.isDark
        ? const [0.44, 0.10, 0.82, 1.0]
        : const [0.0, 0.0, 0.90, 1.0];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: stops,
          colors: [for (final a in alphas) base.withValues(alpha: a)],
        ),
      ),
    );
  }
}

class _HeroText extends StatelessWidget {
  const _HeroText({required this.summaryLabel});

  final String summaryLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final summary = summaryLabel.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          // Uma linha só: em tela estreita com texto grande ele encolhe em
          // vez de subir para cima da foto.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Torneios e ligas',
              maxLines: 1,
              style: AppTypography.displayL.copyWith(
                height: 40 / 32,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
        if (summary.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 20 / 13,
              color: colors.isDark
                  ? spotlightListSecondary(context)
                  : colors.onSurface,
            ),
          ),
        ],
      ],
    );
  }
}
