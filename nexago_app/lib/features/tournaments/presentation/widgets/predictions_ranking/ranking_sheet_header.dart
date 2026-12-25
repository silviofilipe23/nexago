import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tournament_enrolled/album_pressable.dart';
import '../tournament_poster/poster_atoms.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_row_parts.dart';

/// Cabeçalho preso da folha: alça, "Classificação" (alterna a folha em cima e
/// embaixo), a regra de desempate e a pílula "Como pontuar".
///
/// Opaco e de alto reto: as linhas passam por baixo e o arredondado vem do
/// recorte do palco.
class RankingSheetHeader extends StatelessWidget {
  const RankingSheetHeader({
    super.key,
    required this.raised,
    required this.onToggle,
    required this.onOpenRules,
  });

  static const double height = RankingMetrics.sheetHeader;
  static const double _bottomGap = 8;
  static const double _gap = 8;
  static const double _hairline = 1;
  static const double _minTarget = 44;
  static const double _titleLine = 26;
  static const double _ruleLine = 18;
  static const String _rule = 'Empate: mais palpites na frente';

  static TextStyle get _ruleStyle => rankingRowText(
    size: 13,
    line: _ruleLine,
    weight: FontWeight.w500,
    color: RankingPalette.softInk,
  );

  /// A folha está em cima (palco encolhido).
  final bool raised;
  final VoidCallback onToggle;
  final VoidCallback onOpenRules;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ColoredBox(
      color: RankingPalette.sheet,
      child: Stack(
        children: [
          const Align(
            alignment: Alignment.topCenter,
            child: RankingRowHandle(),
          ),
          RankingRowWidth(child: _controls()),
          if (raised)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _hairline,
              child: ColoredBox(color: RankingPalette.hairline),
            ),
        ],
      ),
    ),
  );

  /// A regra de desempate nunca sai cortada: se não cabe ao lado da pílula
  /// (tela estreita, letra grande), a pílula sobe para a linha do título e a
  /// regra corre na largura toda.
  Widget _controls() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: RankingMetrics.gutter),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final needed =
            _textWidth(context, _rule, _ruleStyle) +
            _gap +
            _textWidth(context, _RulesPill.label, _RulesPill.style) +
            _RulesPill.padding * 2;
        return needed <= constraints.maxWidth
            ? _sideBySide(context)
            : _stacked(context);
      },
    ),
  );

  Widget _sideBySide(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final lines = scaler.scale(_titleLine) + scaler.scale(_ruleLine);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_titleRow(context), _ruleText()],
          ),
        ),
        const SizedBox(width: _gap),
        _RulesPill(
          onTap: onOpenRules,
          height: _RulesPill.fullHeight,
          bottomGap: _bottomGap + (lines - _RulesPill.fullHeight) / 2,
        ),
      ],
    );
  }

  Widget _stacked(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _titleRow(
        context,
        trailing: _RulesPill(
          onTap: onOpenRules,
          height: _RulesPill.compactHeight,
        ),
      ),
      _ruleText(),
    ],
  );

  /// O título encostado na regra, com o alvo de toque indo até o alto.
  Widget _titleRow(BuildContext context, {Widget? trailing}) {
    final ruleHeight = MediaQuery.textScalerOf(context).scale(_ruleLine);
    return SizedBox(
      height: math.max(_minTarget, height - _bottomGap - ruleHeight),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _ToggleTitle(raised: raised, onTap: onToggle),
          ),
          if (trailing != null) ...[const SizedBox(width: _gap), trailing],
        ],
      ),
    );
  }

  /// O toque aqui também alterna; na leitura de tela é só texto.
  Widget _ruleText() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onToggle,
    child: Text(
      _rule,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _ruleStyle,
    ),
  );

  /// Largura de uma linha como o [Text] a desenha: escala e negrito do sistema.
  static double _textWidth(BuildContext context, String text, TextStyle style) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: MediaQuery.boldTextOf(context)
            ? base.copyWith(fontWeight: FontWeight.bold)
            : base,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

class _ToggleTitle extends StatelessWidget {
  const _ToggleTitle({required this.raised, required this.onTap});

  static const double _iconGap = 6;
  static const double _iconSize = 22;
  static const double _halfTurn = 0.5;
  static const Duration _turn = Duration(milliseconds: 240);

  final bool raised;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    header: true,
    label: raised
        ? 'Classificação. Mostrar o pódio'
        : 'Classificação. Subir a lista',
    onTap: onTap,
    excludeSemantics: true,
    child: PosterPressable(
      onTap: onTap,
      // Em tela estreita o título encolhe um pouco, sem reticências.
      child: Align(
        alignment: Alignment.bottomLeft,
        child: FittedBox(fit: BoxFit.scaleDown, child: _title(context)),
      ),
    ),
  );

  Widget _title(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Classificação',
        maxLines: 1,
        style: rankingRowText(
          size: 20,
          line: RankingSheetHeader._titleLine,
          weight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      const SizedBox(width: _iconGap),
      AnimatedRotation(
        turns: raised ? _halfTurn : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _turn,
        curve: Curves.easeOut,
        child: const Icon(
          Icons.keyboard_arrow_up_rounded,
          size: _iconSize,
          color: RankingPalette.mutedInk,
        ),
      ),
    ],
  );
}

class _RulesPill extends StatelessWidget {
  const _RulesPill({
    required this.onTap,
    required this.height,
    this.bottomGap = 0,
  });

  static const String label = 'Como pontuar';
  static const double padding = 14;
  static const double fullHeight = 36;

  /// Na linha do título: mais alta que isto, subiria na alça da folha.
  static const double compactHeight = 28;

  static TextStyle get style =>
      rankingRowText(size: 13, line: 20, weight: FontWeight.w700);

  final VoidCallback onTap;
  final double height;

  /// Da base do alvo de toque até a pílula.
  final double bottomGap;

  @override
  Widget build(BuildContext context) => AlbumPressable(
    semanticLabel: label,
    onTap: onTap,
    child: Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      child: Container(
        height: height,
        margin: EdgeInsets.only(bottom: bottomGap),
        padding: const EdgeInsets.symmetric(horizontal: padding),
        decoration: const ShapeDecoration(
          color: RankingPalette.pill,
          shape: StadiumBorder(),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, maxLines: 1, style: style),
        ),
      ),
    ),
  );
}
