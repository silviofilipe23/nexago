import 'package:flutter/material.dart';

import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_parts.dart';

/// A prateleira recolhida: uma linha com o que mais interessa agora e, à
/// direita, o que mais há lá dentro.
class HomePileShelfPeek extends StatelessWidget {
  const HomePileShelfPeek({super.key, required this.content});

  final HomePileShelfContent content;

  /// Largura que a linha precisa para o placar caber ao lado dos rótulos.
  static const double _minLineWidth = 180;
  static const double _labelsWidth = 92;

  @override
  Widget build(BuildContext context) {
    final line = homePileShelfPeekLine(content);
    final labels = homePileShelfPeekLabels(content);
    final scaler = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: HomePileShelfMetrics.peekLineHeight(scaler),
      child: LayoutBuilder(
        builder: (context, box) {
          final labelsWidth = scaler.scale(_labelsWidth);
          final fits = box.maxWidth - labelsWidth >= _minLineWidth;
          return Row(
            children: [
              Expanded(child: _PeekText(line: line)),
              if (fits && labels.isNotEmpty) _PeekLabels(labels: labels),
            ],
          );
        },
      ),
    );
  }
}

class _PeekText extends StatelessWidget {
  const _PeekText({required this.line});

  final HomePileShelfPeekLine line;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (line.tone == HomePileShelfTone.live) ...[
              const HomePileShelfLiveDot(),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                line.eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: homePileShelfText(
                  12,
                  line: 16,
                  color: tones.of(line.tone),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        if (line.isLoading)
          Container(
            width: 148,
            height: 12,
            margin: const EdgeInsets.symmetric(vertical: 3),
            decoration: BoxDecoration(
              color: tones.hairline,
              borderRadius: BorderRadius.circular(6),
            ),
          )
        else
          _PeekTitle(line: line, color: tones.ink),
      ],
    );
  }
}

class _PeekTitle extends StatelessWidget {
  const _PeekTitle({required this.line, required this.color});

  final HomePileShelfPeekLine line;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = homePileShelfText(
      15,
      weight: FontWeight.w700,
      line: 20,
      tracking: -0.03,
      color: color,
    );
    Widget text(String value) => Text(
      value,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final score = line.score;
    if (score == null) return text(line.title);
    // Os nomes cedem; o placar nunca é cortado.
    return Row(
      children: [
        Flexible(child: text(score.a)),
        text(' ${score.pointsA} × ${score.pointsB} '),
        Flexible(child: text(score.b)),
      ],
    );
  }
}

class _PeekLabels extends StatelessWidget {
  const _PeekLabels({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return Container(
      margin: const EdgeInsets.only(left: 10),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: tones.hairline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final label in labels)
            Text(
              label,
              maxLines: 1,
              style: homePileShelfText(12, line: 18, color: tones.muted),
            ),
        ],
      ),
    );
  }
}
