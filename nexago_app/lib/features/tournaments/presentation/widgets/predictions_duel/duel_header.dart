import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import '../tournament_poster/poster_atoms.dart';
import 'duel_metrics.dart';

/// Largura de uma linha de [text], já na escala de texto da tela.
double duelTextWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A linha do título: o que falta, a pílula que abre a lista e o "?".
class DuelHeader extends StatelessWidget {
  const DuelHeader({
    super.key,
    required this.header,
    required this.onOpenQueue,
    required this.onOpenRules,
    this.showTitle = true,
    this.showScope = true,
  });

  static const double _gap = 8;

  /// Até onde o título encolhe antes de a pílula ceder espaço.
  static const double _titleShrink = 0.8;

  /// A pílula nunca fica com menos que isto do espaço dividido com o título.
  static const double _scopeShare = 0.5;

  static final TextStyle _titleStyle = rankingRowText(
    size: 22,
    line: 28,
    weight: FontWeight.w800,
    letterSpacing: -0.7,
  );

  final PredictionDuelHeader header;
  final VoidCallback onOpenQueue;
  final VoidCallback onOpenRules;
  final bool showTitle;
  final bool showScope;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: DuelStageMetrics.tapTarget,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth - DuelStageMetrics.tapTarget - _gap;
        final title = duelTextWidth(context, header.title, _titleStyle);
        final full = _ScopePill.widthOf(context, header.scopeLabel);
        final withIcon = title + full <= room;
        final wanted = withIcon ? full : full - _ScopePill.iconExtent;
        final scope = math.min(
          wanted,
          math.max(room - title * _titleShrink, room * _scopeShare),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: showTitle ? _title() : const SizedBox.shrink()),
            const SizedBox(width: _gap),
            if (showScope)
              SizedBox(
                width: scope,
                child: _ScopePill(
                  label: header.scopeLabel,
                  semanticLabel: header.scopeSemanticLabel,
                  withIcon: withIcon,
                  onTap: onOpenQueue,
                ),
              ),
            _HelpButton(onTap: onOpenRules),
          ],
        );
      },
    ),
  );

  /// Sem receber toque: o alvo dos segmentos passa por baixo do título.
  Widget _title() => IgnorePointer(
    child: Semantics(
      header: true,
      liveRegion: true,
      child: _HeaderRow(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(header.title, maxLines: 1, style: _titleStyle),
        ),
      ),
    ),
  );
}

/// Põe o conteúdo no alto do alvo de toque, que sobra para baixo.
class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.child, this.alignment = Alignment.center});

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(
      height: DuelStageMetrics.headerRow,
      child: Align(alignment: alignment, child: child),
    ),
  );
}

class _ScopePill extends StatelessWidget {
  const _ScopePill({
    required this.label,
    required this.semanticLabel,
    required this.withIcon,
    required this.onTap,
  });

  static const double _height = 34;
  static const double _padding = 13;
  static const double _iconSize = 17;
  static const double _iconGap = 5;
  static const double iconExtent = _iconSize + _iconGap;

  static final TextStyle _style = rankingRowText(
    size: 13,
    line: 20,
    weight: FontWeight.w600,
  );

  final String label;
  final String semanticLabel;
  final bool withIcon;
  final VoidCallback onTap;

  static double widthOf(BuildContext context, String label) =>
      (duelTextWidth(context, label, _style) + iconExtent + _padding * 2)
          .ceilToDouble();

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: semanticLabel,
    onTap: onTap,
    child: _HeaderRow(
      child: Container(
        constraints: const BoxConstraints(minHeight: _height),
        padding: const EdgeInsets.symmetric(horizontal: _padding),
        decoration: const BoxDecoration(
          color: RankingPalette.pill,
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (withIcon) ...[
              const Icon(
                Icons.notes_rounded,
                size: _iconSize,
                color: RankingPalette.ink,
              ),
              const SizedBox(width: _iconGap),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.onTap});

  static const double _glyph = 17;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: 'Como pontuar',
    onTap: onTap,
    child: const SizedBox.square(
      dimension: DuelStageMetrics.tapTarget,
      child: Align(
        alignment: Alignment.topRight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: RankingPalette.pill,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: DuelStageMetrics.headerRow,
            child: Icon(
              Icons.question_mark_rounded,
              size: _glyph,
              color: RankingPalette.ink,
            ),
          ),
        ),
      ),
    ),
  );
}
