import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

const String _title = 'Hub';

/// Medidas do cabeçalho, contadas a partir da área segura do topo.
abstract final class HubMosaicHeaderMetrics {
  static const double largeTitleTop = 5;
  static const double largeTitleHeight = 40;

  /// Onde a primeira peça começa.
  static const double contentTop = 53;

  /// Altura da faixa com o título pequeno.
  static const double barHeight = 53;

  /// Trecho da rolagem em que a faixa aparece.
  static const double fadeStart = 6;
  static const double fadeLength = 28;

  /// O título não cresce além disto com a fonte do sistema: a faixa é fixa.
  static const double maxTextScale = 1.2;

  /// Quanto da faixa aparece com a lista rolada em [offset].
  static double barOpacity(double offset) =>
      ((offset - fadeStart) / fadeLength).clamp(0.0, 1.0);
}

/// Título grande no começo da lista: rola com ela.
class HubMosaicLargeTitle extends StatelessWidget {
  const HubMosaicLargeTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height:
          MediaQuery.paddingOf(context).top + HubMosaicHeaderMetrics.contentTop,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.only(
            left: 4,
            bottom: HubMosaicHeaderMetrics.contentTop -
                HubMosaicHeaderMetrics.largeTitleTop -
                HubMosaicHeaderMetrics.largeTitleHeight,
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: HubMosaicHeaderMetrics.maxTextScale,
            child: Semantics(
              header: true,
              child: Text(
                _title,
                style: AppTypography.soraRegular(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.4,
                  height: HubMosaicHeaderMetrics.largeTitleHeight / 34,
                  color: HubMosaicPalette.of(context).ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa fixa do topo: transparente com a lista no começo, vira o título
/// pequeno centralizado ao rolar.
///
/// Mora por cima da rolagem, nunca dentro dela, pelo motivo do
/// `NexaPageHeader`: em sliver, o atalho da arena ficaria sem toque enquanto a
/// lista desliza.
class HubMosaicHeaderBar extends StatelessWidget {
  const HubMosaicHeaderBar({
    super.key,
    required this.offset,
    required this.sideInset,
    this.onOpenArenaPanel,
  });

  /// Rolagem da lista.
  final ValueListenable<double> offset;
  final double sideInset;

  /// Atalho de quem tem o papel de arena; `null` esconde.
  final VoidCallback? onOpenArenaPanel;

  @override
  Widget build(BuildContext context) {
    final openArenaPanel = onOpenArenaPanel;
    final safeTop = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: safeTop + HubMosaicHeaderMetrics.barHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder<double>(
            valueListenable: offset,
            child: _CompactTitle(safeTop: safeTop),
            builder: (context, value, child) {
              final opacity = HubMosaicHeaderMetrics.barOpacity(value);
              // À vista, segura o toque: a peça que passa por baixo não pode
              // abrir sem querer.
              return IgnorePointer(
                ignoring: opacity < 0.5,
                child: Opacity(opacity: opacity, child: child),
              );
            },
          ),
          if (openArenaPanel != null)
            Positioned(
              right: HubMosaicMetrics.screenH + sideInset,
              bottom: 4,
              child: _ArenaPanelButton(onTap: openArenaPanel),
            ),
        ],
      ),
    );
  }
}

class _CompactTitle extends StatelessWidget {
  const _CompactTitle({required this.safeTop});

  final double safeTop;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        key: const Key('hub-mosaic-compact-title'),
        decoration: BoxDecoration(
          // Opaca: o laranja do Ranking vazaria por qualquer transparência.
          color: context.themeColors.canvas,
          border: Border(
            bottom: BorderSide(color: HubMosaicPalette.of(context).hairline),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(top: safeTop),
          child: Center(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: HubMosaicHeaderMetrics.maxTextScale,
              child: Text(
                _title,
                style: AppTypography.soraRegular(
                  fontSize: 17,
                  letterSpacing: -0.3,
                  color: HubMosaicPalette.of(context).ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArenaPanelButton extends StatelessWidget {
  const _ArenaPanelButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return IconButton(
      onPressed: onTap,
      tooltip: 'Painel da arena',
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        padding: EdgeInsets.zero,
        backgroundColor: palette.glass,
        foregroundColor: palette.ink,
        side: BorderSide(color: palette.hairline),
      ),
      icon: const Icon(Icons.admin_panel_settings_outlined, size: 22),
    );
  }
}
