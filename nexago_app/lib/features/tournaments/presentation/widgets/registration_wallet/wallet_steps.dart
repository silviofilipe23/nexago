import 'package:flutter/material.dart';

import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_text.dart';
import 'wallet_look.dart';

/// O que falta fazer, em três passos.
class WalletSteps extends StatelessWidget {
  const WalletSteps({
    super.key,
    required this.labels,
    required this.current,
    required this.material,
  });

  final List<String> labels;
  final int current;
  final WalletMaterial material;

  static const double _disc = 32;
  static const double _gap = 9;
  static const double _line = 17;

  static double heightFor(double scale) => _disc + _gap + _line * 2 * scale;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: heightFor(walletTextScale(context)),
    child: Stack(
      children: [
        Positioned.fill(
          bottom: null,
          child: CustomPaint(
            size: const Size(double.infinity, _disc),
            painter: _RailPainter(labels.length, current, material),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(child: _step(i, label)),
          ],
        ),
      ],
    ),
  );

  Widget _step(int i, String label) {
    final isDone = i < current;
    final isOn = i <= current;
    final onDone = material.isDark ? WalletLook.ink : Colors.white;
    final phrase = label.replaceAll('\n', ' ');
    return Semantics(
      container: true,
      label:
          'Passo ${i + 1}: $phrase'
          '${isDone
              ? ', feito'
              : i == current
              ? ', agora'
              : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: _disc,
            height: _disc,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOn ? material.done : null,
              border: isOn
                  ? null
                  : Border.all(color: material.pending, width: 2),
            ),
            child: isDone
                ? SpotIcon(
                    SpotGlyph.check,
                    size: 16,
                    color: onDone,
                    stroke: 3.2,
                  )
                : SpotFit(
                    '${i + 1}',
                    style: SpotText.sora(
                      14,
                      weight: FontWeight.w800,
                      color: isOn ? onDone : material.support,
                      line: 18,
                    ),
                  ),
          ),
          const SizedBox(height: _gap),
          WalletFitLines(
            label,
            style: SpotText.sora(
              13,
              weight: i == current ? FontWeight.w700 : FontWeight.w600,
              color: isOn ? material.ink : material.support,
              spacing: -0.3,
              line: _line,
            ),
          ),
        ],
      ),
    );
  }
}

/// Duas linhas já quebradas, que encolhem juntas em vez de cortar.
class WalletFitLines extends StatelessWidget {
  const WalletFitLines(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, textAlign: TextAlign.center, style: style),
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter(this.count, this.current, this.material);

  final int count;
  final int current;
  final WalletMaterial material;

  static const double _clear = 21;

  @override
  void paint(Canvas canvas, Size size) {
    final column = size.width / count;
    for (var i = 0; i < count - 1; i++) {
      final from = column * (i + 0.5) + _clear;
      final to = column * (i + 1.5) - _clear;
      canvas.drawLine(
        Offset(from, size.height / 2),
        Offset(to, size.height / 2),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = i < current ? material.done : material.pending,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.current != current || old.material != material;
}
