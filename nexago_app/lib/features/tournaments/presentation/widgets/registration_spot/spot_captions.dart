import 'package:flutter/material.dart';

import '../../../domain/registration_spot/registration_spot.dart';
import 'spot_look.dart';
import 'spot_text.dart';

/// O que se escreve debaixo de cada lugar. O leitor de tela já ouviu isso no
/// próprio lugar.
class SpotCaptions extends StatelessWidget {
  const SpotCaptions({super.key, required this.spot, required this.scale});

  final RegistrationSpot spot;
  final double scale;

  static const double _column = 160;

  /// Quanto a legenda passa da borda do encaixe, de cada lado, para continuar
  /// no centro do lugar dela.
  static const double bleed = 7;

  @override
  Widget build(BuildContext context) {
    final seat = spot.seated;
    final opening = spot.opening;
    return ExcludeSemantics(
      child: opening == null
          ? _Caption(
              title: seat.name,
              note: seat.note,
              isMatch: seat.isMatch,
              isLarge: true,
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _column * scale,
                  child: _Caption(
                    title: seat.name,
                    note: seat.note,
                    isMatch: seat.isMatch,
                  ),
                ),
                SizedBox(
                  width: _column * scale,
                  child: _Caption(
                    title: opening.title,
                    note: opening.note,
                    isMatch: opening.isMatch,
                  ),
                ),
              ],
            ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({
    required this.title,
    required this.note,
    required this.isMatch,
    this.isLarge = false,
  });

  final String title;
  final String? note;
  final bool isMatch;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final note = this.note;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: isLarge
              ? SpotText.sora(
                  18,
                  weight: FontWeight.w800,
                  color: palette.text,
                  spacing: -0.5,
                  line: 24,
                )
              : SpotText.sora(15, color: palette.text, spacing: -0.4, line: 20),
        ),
        if (note != null)
          SpotNote(note, isMatch: isMatch, px: isLarge ? 12.5 : 12),
      ],
    );
  }
}
