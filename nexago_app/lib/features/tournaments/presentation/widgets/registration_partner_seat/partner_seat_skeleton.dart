import 'package:flutter/material.dart';

import '../registration_spot/spot_look.dart';

/// O lugar de algo que ainda não chegou.
class PartnerSeatBone extends StatelessWidget {
  const PartnerSeatBone({super.key, required this.width, required this.height});

  const PartnerSeatBone.disc(double size, {super.key})
    : width = size,
      height = size;

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      color: SpotPalette.of(context).text.withValues(alpha: 0.16),
    ),
  );
}

/// O que pulsa enquanto carrega; parado para quem pediu menos movimento.
class PartnerSeatPulse extends StatefulWidget {
  const PartnerSeatPulse({super.key, required this.child, this.order = 0});

  final Widget child;

  /// Cada um começa um pouco depois do anterior.
  final int order;

  @override
  State<PartnerSeatPulse> createState() => _PartnerSeatPulseState();
}

class _PartnerSeatPulseState extends State<PartnerSeatPulse>
    with SingleTickerProviderStateMixin {
  static const double _dim = 0.45;
  static const double _lag = 0.1;

  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: SpotLook.spin,
    value: (1 - widget.order * _lag).clamp(0, 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: _dim, end: 1).animate(_beat),
    child: widget.child,
  );
}

/// As linhas antes da primeira resposta.
class PartnerSeatRowsSkeleton extends StatelessWidget {
  const PartnerSeatRowsSkeleton({super.key});

  static const List<(double, double)> _lines = [
    (128, 196),
    (104, 168),
    (140, 182),
    (116, 204),
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Buscando',
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          for (final (index, (first, second)) in _lines.indexed)
            PartnerSeatPulse(
              order: index,
              child: SizedBox(
                height: 60,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SpotLook.textInset,
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      const PartnerSeatBone.disc(44),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          PartnerSeatBone(width: first, height: 12),
                          PartnerSeatBone(width: second, height: 9),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
