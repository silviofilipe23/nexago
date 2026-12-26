import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../tournament_enrolled/album_pressable.dart';
import '../tournament_poster/poster_atoms.dart';
import 'duel_results_geometry.dart';

/// Cabeçalho preso da folha: alça, "Resultados" (abre e fecha), o resumo em
/// uma linha e a pílula que leva ao Ranking.
class DuelResultsHeader extends StatelessWidget {
  const DuelResultsHeader({
    super.key,
    required this.results,
    required this.raised,
    required this.onToggle,
    required this.onOpenRanking,
  });

  static const double _gap = 8;
  static const double _hairline = 1;

  /// Folga que o título e o subtítulo têm ao se centrarem no cabeçalho.
  static const double _compactLift = 4;

  static TextStyle get _titleStyle => rankingRowText(
    size: 20,
    line: DuelResultsMetrics.titleLine,
    weight: FontWeight.w800,
    letterSpacing: -0.6,
  );
  static TextStyle get _subtitleStyle => rankingRowText(
    size: 13,
    line: DuelResultsMetrics.subtitleLine,
    weight: FontWeight.w500,
    color: RankingPalette.softInk,
  );

  final PredictionDuelResults results;
  final bool raised;
  final VoidCallback onToggle;
  final VoidCallback onOpenRanking;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: RankingPalette.sheet,
    child: Stack(
      children: [
        const Align(alignment: Alignment.topCenter, child: RankingRowHandle()),
        RankingRowWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: RankingMetrics.gutter,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _controls(context, constraints.maxWidth),
            ),
          ),
        ),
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
  );

  /// Nada aqui sai cortado. Se a pílula não cabe ao lado do título, quebra em
  /// duas linhas ("125 pontos" sobre "107º de 1.038"); se é o subtítulo que não
  /// cabe, ela sobe para a linha do título e ele corre na largura toda.
  Widget _controls(BuildContext context, double width) {
    final title =
        _textWidth(context, _ToggleTitle.text, _titleStyle) +
        _ToggleTitle.iconRoom;
    final pillMax = math.max(width - title - _gap, (width - _gap) / 2);
    final label = results.rankLabel;
    final fits = _pillWidth(context, [label]) <= pillMax;
    final lines = fits ? [label] : label.split(_RankPill.lineBreak);
    final pill = math.min(_pillWidth(context, lines), pillMax);

    final subtitle = _textWidth(context, results.subtitle, _subtitleStyle);
    final compact = lines.length == 1 && subtitle + _gap + pill > width;
    final titleRoom = width - pill - _gap;
    return Stack(
      fit: StackFit.expand,
      children: [
        _ToggleTitle(
          subtitle: results.subtitle,
          raised: raised,
          titleRoom: titleRoom,
          subtitleRoom: compact ? width : titleRoom,
          onTap: onToggle,
        ),
        Positioned(
          top: 0,
          right: 0,
          bottom: compact ? _subtitleRoom(context) : 0,
          child: _RankPill(
            lines: lines,
            semanticLabel: results.rankSemanticLabel,
            maxWidth: pillMax,
            compact: compact,
            onTap: onOpenRanking,
          ),
        ),
      ],
    );
  }

  static double _pillWidth(BuildContext context, List<String> lines) {
    final style = _RankPill.styleFor(lines);
    final widths = lines.map((line) => _textWidth(context, line, style));
    return _RankPill.chrome + widths.reduce(math.max);
  }

  /// Do pé do cabeçalho até o alto do subtítulo.
  double _subtitleRoom(BuildContext context) =>
      DuelResultsMetrics.headerBottomGap +
      _compactLift +
      MediaQuery.textScalerOf(context).scale(DuelResultsMetrics.subtitleLine);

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

/// Título e subtítulo: o alvo é o cabeçalho inteiro, menos a pílula.
class _ToggleTitle extends StatelessWidget {
  const _ToggleTitle({
    required this.subtitle,
    required this.raised,
    required this.titleRoom,
    required this.subtitleRoom,
    required this.onTap,
  });

  static const String text = 'Resultados';
  static const double _iconGap = 4;
  static const double _iconSize = 22;
  static const double iconRoom = _iconGap + _iconSize;
  static const Duration _turn = Duration(milliseconds: 240);

  final String subtitle;
  final bool raised;

  /// Largura livre à esquerda da pílula: o título encolhe antes de encostar.
  final double titleRoom;
  final double subtitleRoom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    header: true,
    expanded: raised,
    label: '$text. $subtitle',
    onTap: onTap,
    excludeSemantics: true,
    child: PosterPressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(
          top: DuelResultsMetrics.handleArea,
          bottom: DuelResultsMetrics.headerBottomGap,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _fitted(titleRoom, _title(context)),
            _fitted(
              subtitleRoom,
              Text(
                subtitle,
                maxLines: 1,
                style: DuelResultsHeader._subtitleStyle,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _fitted(double width, Widget child) => SizedBox(
    width: width,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: child,
    ),
  );

  Widget _title(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(text, maxLines: 1, style: DuelResultsHeader._titleStyle),
      const SizedBox(width: _iconGap),
      AnimatedRotation(
        turns: raised ? 0.5 : 0,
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

/// "9 pontos, 7º de 38 ›".
class _RankPill extends StatelessWidget {
  const _RankPill({
    required this.lines,
    required this.semanticLabel,
    required this.maxWidth,
    required this.compact,
    required this.onTap,
  });

  static const double _left = 14;
  static const double _right = 8;
  static const double _iconGap = 4;
  static const double _iconSize = 18;

  /// Tudo na pílula que não é o texto.
  static const double chrome = _left + _iconGap + _iconSize + _right;
  static const double _height = 36;

  /// Na linha do título: mais alta que isto, encostaria no subtítulo.
  static const double _compactHeight = 30;

  static const double _linesPadding = 4;

  /// Onde "9 pontos, 7º de 38" se parte em duas linhas.
  static const String lineBreak = ', ';

  static TextStyle styleFor(List<String> lines) => rankingRowText(
    size: 13,
    line: lines.length == 1 ? 22 : 16,
    weight: FontWeight.w700,
  );

  /// Uma linha, ou duas quando não cabe ao lado do título.
  final List<String> lines;
  final String semanticLabel;
  final double maxWidth;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AlbumPressable(
    semanticLabel: semanticLabel,
    onTap: onTap,
    child: Padding(
      padding: compact
          ? EdgeInsets.zero
          : const EdgeInsets.only(
              top: DuelResultsMetrics.handleArea,
              bottom: DuelResultsMetrics.headerBottomGap,
            ),
      child: Align(
        alignment: compact ? Alignment.bottomRight : Alignment.centerRight,
        widthFactor: 1,
        child: Container(
          constraints: BoxConstraints(
            minHeight: compact ? _compactHeight : _height,
            maxWidth: maxWidth,
          ),
          padding: EdgeInsets.fromLTRB(
            _left,
            lines.length > 1 ? _linesPadding : 0,
            _right,
            lines.length > 1 ? _linesPadding : 0,
          ),
          decoration: const ShapeDecoration(
            color: RankingPalette.pill,
            shape: StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    lines.join('\n'),
                    textAlign: TextAlign.center,
                    style: styleFor(lines),
                  ),
                ),
              ),
              const SizedBox(width: _iconGap),
              const Icon(
                Icons.chevron_right_rounded,
                size: _iconSize,
                color: RankingPalette.softInk,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
