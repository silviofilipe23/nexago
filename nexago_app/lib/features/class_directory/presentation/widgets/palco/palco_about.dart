import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import 'palco_look.dart';

/// Fecho da folha: a descrição do local (quando há) e "6 turmas · 8 aulas por
/// semana".
class PalcoAbout extends StatelessWidget {
  const PalcoAbout({
    super.key,
    required this.description,
    required this.countLine,
  });

  final String description;
  final String countLine;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    TextStyle style(Color color) =>
        SumulaType.sora(12.5, line: 19, color: color);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (description.isNotEmpty)
          Text(description, style: style(PalcoLook.soft(colors))),
        if (description.isNotEmpty && countLine.isNotEmpty)
          const SizedBox(height: 6),
        if (countLine.isNotEmpty)
          Text(countLine, style: style(PalcoLook.support(colors))),
      ],
    );
  }
}
