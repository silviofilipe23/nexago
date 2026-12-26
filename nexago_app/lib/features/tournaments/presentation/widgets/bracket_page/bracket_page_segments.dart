import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_segmented_control.dart';

enum BracketPageSegment {
  trail('Minha trilha', 'Trilha'),
  rounds('Chave completa', 'Chave');

  const BracketPageSegment(this.label, this.shortLabel);

  final String label;

  /// Para tela estreita com texto ampliado, onde o completo sairia cortado.
  final String shortLabel;
}

/// "Minha trilha | Chave completa", com rótulos curtos quando os completos não
/// cabem. O leitor de tela ouve sempre os completos.
class BracketPageSegments extends StatelessWidget {
  const BracketPageSegments({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final BracketPageSegment selected;
  final ValueChanged<BracketPageSegment> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final full = _fullLabelsFit(context, constraints.maxWidth);
        return Stack(
          children: [
            // O controle do kit só lê o texto visível, que aqui pode ser o
            // curto: a semântica vem da camada de cima, que não recebe toque.
            ExcludeSemantics(
              child: NexaSegmentedControl<BracketPageSegment>(
                segments: [
                  for (final segment in BracketPageSegment.values)
                    NexaSegment(
                      value: segment,
                      label: full ? segment.label : segment.shortLabel,
                    ),
                ],
                selected: selected,
                onChanged: onChanged,
              ),
            ),
            Positioned.fill(
              child: Row(
                children: [
                  for (final segment in BracketPageSegment.values)
                    Expanded(
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: segment == selected,
                        label: segment.label,
                        onTap: () {
                          if (segment != selected) onChanged(segment);
                        },
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Mede com o estilo que o `Text` do [NexaSegmentedControl] resolve.
  static bool _fullLabelsFit(BuildContext context, double width) {
    var style = DefaultTextStyle.of(context).style.merge(AppTypography.labelL);
    if (MediaQuery.boldTextOf(context)) {
      style = style.copyWith(fontWeight: FontWeight.bold);
    }
    // O controle tem [AppSpacing.xs] de borda; o texto ainda pede um respiro
    // para não encostar na pílula.
    final available =
        (width - AppSpacing.xs * 2) / BracketPageSegment.values.length -
            AppSpacing.xs * 2;
    return BracketPageSegment.values.every((segment) {
      final painter = TextPainter(
        text: TextSpan(text: segment.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      final fits = painter.width <= available;
      painter.dispose();
      return fits;
    });
  }
}
