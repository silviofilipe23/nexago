import 'package:flutter/widgets.dart';

/// "68%" com o sinal menor e apagado, afastado dos algarismos.
class PublicProfilePercent extends StatelessWidget {
  const PublicProfilePercent(
    this.value, {
    super.key,
    required this.style,
    required this.signStyle,
    this.semanticsLabel,
  });

  static const double _gap = 4;

  final int value;
  final TextStyle style;
  final TextStyle signStyle;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final digits = '$value';
    final last = digits.length - 1;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: digits.substring(0, last)),
          // O aperto entre algarismos não vale para o sinal.
          TextSpan(
            text: digits.substring(last),
            style: const TextStyle(letterSpacing: _gap),
          ),
          TextSpan(text: '%', style: signStyle),
        ],
      ),
      semanticsLabel: semanticsLabel,
      maxLines: 1,
    );
  }
}

/// Número em mono com o separador colado nos algarismos ("1.840", "1,2k"): na
/// fonte de largura fixa o ponto ocupa a casa de um algarismo inteiro.
class PublicProfileNumber extends StatelessWidget {
  const PublicProfileNumber(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final tight = style.copyWith(
      letterSpacing: (style.letterSpacing ?? 0) - (style.fontSize ?? 0) * 0.16,
    );
    final separator = text.indexOf(RegExp('[.,]'));
    if (separator < 1) return Text(text, maxLines: 1, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, separator - 1)),
          TextSpan(
            text: text.substring(separator - 1, separator + 1),
            style: tight,
          ),
          TextSpan(text: text.substring(separator + 1)),
        ],
      ),
      maxLines: 1,
    );
  }
}
