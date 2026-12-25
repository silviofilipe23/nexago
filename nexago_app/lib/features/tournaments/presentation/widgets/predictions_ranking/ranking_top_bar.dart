import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';

/// As duas seções da tela de Palpites.
enum PredictionsSection {
  picks('Meus palpites'),
  ranking('Ranking');

  const PredictionsSection(this.label);

  final String label;
}

/// Barra do topo da tela de Palpites: voltar, o seletor de seção e
/// compartilhar. Uma só para as duas seções, para o seletor não pular ao
/// trocar. Sem fundo próprio: flutua sobre o palco ou sobre os cartões.
class RankingTopBar extends StatelessWidget {
  const RankingTopBar({
    super.key,
    required this.section,
    required this.onSection,
    this.onBack,
    this.onShare,
    this.canShare = true,
    this.sharing = false,
    this.safeTop = 0,
  });

  static const double _gap = 12;
  static const double _maxTextScale = 1.3;
  static const double _disabledOpacity = 0.4;
  static const String _shareLabel = 'Compartilhar o ranking';

  final PredictionsSection section;
  final ValueChanged<PredictionsSection> onSection;

  /// Nulo dentro do Focus, que tem a própria saída: o seletor cresce.
  final VoidCallback? onBack;

  /// Nulo quando não há o que compartilhar: fica o vão, do mesmo tamanho.
  final VoidCallback? onShare;

  /// Falso enquanto o ranking não carregou: o botão fica, apagado.
  final bool canShare;

  /// A imagem está sendo gerada.
  final bool sharing;

  /// Área segura de cima.
  final double safeTop;

  /// Do alto da tela até a base da barra.
  static double heightFor(double safeTop) =>
      safeTop + RankingMetrics.barTopGap + RankingMetrics.barHeight;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        RankingMetrics.gutter,
        safeTop + RankingMetrics.barTopGap,
        RankingMetrics.gutter,
        0,
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: Row(
          children: [
            if (onBack != null) ...[
              SpotlightGlassButton(
                icon: Icons.arrow_back_rounded,
                semanticLabel: 'Voltar',
                onTap: onBack,
                size: RankingMetrics.barHeight,
              ),
              const SizedBox(width: _gap),
            ],
            Expanded(
              child: _SectionSelector(section: section, onSection: onSection),
            ),
            const SizedBox(width: _gap),
            SizedBox.square(
              dimension: RankingMetrics.barHeight,
              child: _share(),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _share() {
    final onShare = this.onShare;
    if (section != PredictionsSection.ranking || onShare == null) return null;
    if (sharing) return const _SharingDisc();
    final button = SpotlightGlassButton(
      icon: Icons.ios_share_rounded,
      semanticLabel: _shareLabel,
      onTap: canShare ? onShare : null,
      size: RankingMetrics.barHeight,
    );
    if (canShare) return button;
    // O botão de vidro não sabe se dizer desabilitado.
    return Semantics(
      container: true,
      button: true,
      enabled: false,
      label: _shareLabel,
      excludeSemantics: true,
      child: Opacity(opacity: _disabledOpacity, child: button),
    );
  }
}

/// No lugar do compartilhar enquanto a imagem sai.
class _SharingDisc extends StatelessWidget {
  const _SharingDisc();

  static const double _spinner = 18;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Gerando a imagem',
      child: const DecoratedBox(
        decoration: ShapeDecoration(
          color: RankingPalette.glass,
          shape: CircleBorder(
            side: BorderSide(color: RankingPalette.glassOutline),
          ),
        ),
        child: Center(
          child: SizedBox.square(
            dimension: _spinner,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: RankingPalette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionSelector extends StatelessWidget {
  const _SectionSelector({required this.section, required this.onSection});

  static const double _inset = 3;
  static const double _blur = 14;

  final PredictionsSection section;
  final ValueChanged<PredictionsSection> onSection;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Seções de Palpites',
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: _blur, sigmaY: _blur),
          child: Container(
            height: RankingMetrics.barHeight,
            color: RankingPalette.glass,
            // Por cima, para não tirar altura do alvo de toque.
            foregroundDecoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              border: Border.all(color: RankingPalette.glassOutline),
            ),
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  for (final (item, flex) in _shares(context, constraints))
                    Expanded(flex: flex, child: _item(item)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(PredictionsSection item) => _SectionItem(
    label: item.label,
    selected: item == section,
    onTap: () => onSection(item),
  );

  /// Metades iguais; em tela estreita, cada rótulo leva a largura que o texto
  /// dele pede (o de duas palavras não cabe na metade).
  List<(PredictionsSection, int)> _shares(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final widths = [
      for (final item in PredictionsSection.values)
        _SectionItem.widthOf(context, item.label),
    ];
    final half = constraints.maxWidth / widths.length;
    final even = widths.every((width) => width <= half);
    return [
      for (final (index, item) in PredictionsSection.values.indexed)
        (item, even ? 1 : widths[index].ceil()),
    ];
  }
}

class _SectionItem extends StatelessWidget {
  const _SectionItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const double _pillInset = 3;
  static const double _labelPadding = 3;

  final String label;
  final bool selected;
  final VoidCallback onTap;

  static TextStyle _style({required bool selected}) =>
      AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
        color: selected ? RankingPalette.onContrast : RankingPalette.ink,
        height: 20 / 14,
        letterSpacing: -0.3,
      );

  /// Largura que o rótulo pede. Mede sempre no peso do selecionado: o
  /// seletor não pode mudar de proporção ao trocar.
  static double widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _style(selected: true)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width + _labelPadding * 2;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: _pillInset),
          padding: const EdgeInsets.symmetric(horizontal: _labelPadding),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? RankingPalette.contrast : null,
            borderRadius: AppRadii.pillAll,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: _style(selected: selected),
            ),
          ),
        ),
      ),
    );
  }
}
