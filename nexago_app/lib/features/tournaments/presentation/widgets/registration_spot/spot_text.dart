import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'spot_glyph.dart';
import 'spot_look.dart';

/// Os textos do desenho "Vaga", nas medidas da tela.
abstract final class SpotText {
  SpotText._();

  static TextStyle sora(
    double px, {
    FontWeight weight = FontWeight.w700,
    required Color color,
    double spacing = 0,
    required double line,
  }) => ClassTicketText.sora(
    px,
    weight: weight,
    color: color,
    spacing: spacing,
    line: line,
  );

  /// Linha de apoio.
  static TextStyle support(SpotPalette palette, {double px = 12}) => sora(
    px,
    weight: FontWeight.w500,
    color: palette.support,
    spacing: -0.1,
    line: px + 4,
  );

  /// O rótulo pequeno em caixa alta da calha e do prazo.
  static TextStyle label(Color color) =>
      ClassTicketText.mono(10, color: color, line: 14);

  /// "CONDIÇÕES · DUPLA".
  static TextStyle eyebrow(Color color) =>
      ClassTicketText.mono(11, color: color, line: 16);
}

/// Uma linha que encolhe em vez de cortar.
class SpotFit extends StatelessWidget {
  const SpotFit(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: style),
  );
}

/// A linha do nível: com a marca verde quando ele cabe na categoria.
class SpotNote extends StatelessWidget {
  const SpotNote(this.text, {super.key, required this.isMatch, this.px = 12});

  final String text;
  final bool isMatch;
  final double px;

  static const double _mark = 13;
  static const double _gap = 4;

  /// Número não fica sozinho na linha de baixo ("Intermediário 1").
  static final _beforeNumber = RegExp(r' (?=\d)');
  static const _joined = '\u00A0';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final color = isMatch ? palette.match : palette.support;
    return Text.rich(
      TextSpan(
        children: [
          if (isMatch)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: _gap),
                child: SpotIcon(
                  SpotGlyph.check,
                  size: _mark,
                  color: color,
                  stroke: 3,
                ),
              ),
            ),
          TextSpan(text: text.replaceAll(_beforeNumber, _joined)),
        ],
      ),
      textAlign: TextAlign.center,
      style: SpotText.sora(
        px,
        weight: FontWeight.w600,
        color: color,
        spacing: -0.1,
        line: px + 4,
      ),
    );
  }
}
