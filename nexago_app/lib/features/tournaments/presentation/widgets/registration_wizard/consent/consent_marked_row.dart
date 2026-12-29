import 'package:flutter/material.dart';

import '../../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'consent_look.dart';

/// O texto de um consentimento e a marca dele, com o estado por escrito
/// embaixo. Lado a lado; com fonte grande a marca desce para baixo do texto,
/// que ao lado dela partiria palavras no meio.
class ConsentMarkedRow extends StatelessWidget {
  const ConsentMarkedRow({
    super.key,
    required this.padding,
    required this.text,
    required this.mark,
    required this.caption,
    required this.captionColor,
    this.captionGap = 6,
  });

  final EdgeInsets padding;
  final Widget text;
  final Widget mark;
  final String caption;
  final Color captionColor;
  final double captionGap;

  /// Menor coluna de texto, na fonte normal, antes de a marca descer.
  static const double _textRoom = 128;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room =
          constraints.maxWidth - padding.horizontal - ConsentLook.markWidth - 8;
      final needed = MediaQuery.textScalerOf(context).scale(_textRoom);
      final captionText = Text(
        caption,
        maxLines: 1,
        style: SumulaType.mono(10, line: 14, spacing: 0.4, color: captionColor),
      );
      return Padding(
        padding: padding,
        child: room >= needed
            ? Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: ConsentLook.markWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        mark,
                        SizedBox(height: captionGap),
                        FittedBox(fit: BoxFit.scaleDown, child: captionText),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      mark,
                      const SizedBox(width: 12),
                      Flexible(child: captionText),
                    ],
                  ),
                ],
              ),
      );
    },
  );
}
