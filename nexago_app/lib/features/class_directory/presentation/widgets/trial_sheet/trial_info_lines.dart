import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Endereço e a observação da experimental, sob os cartões.
class TrialInfoLines extends StatelessWidget {
  const TrialInfoLines({super.key, required this.place, required this.note});

  final String place;

  /// Vazia quando o local não escreveu nada.
  final String note;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TrialSheetLook.textInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (place.isNotEmpty) _Line(PalcoGlyph.pin, place),
            if (note.isNotEmpty) _Line(PalcoGlyph.clock, note),
          ],
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.glyph, this.text);

  final PalcoGlyph glyph;
  final String text;

  static const double _icon = 16;
  static const double _lineHeight = 20;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(1) * _lineHeight,
          child: Center(
            child: PalcoIcon(
              glyph,
              size: _icon,
              stroke: 2.2,
              color: PalcoLook.soft(colors),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: SumulaType.sora(
              12,
              line: _lineHeight,
              spacing: -0.15,
              color: PalcoLook.support(colors),
            ),
          ),
        ),
      ],
    );
  }
}
