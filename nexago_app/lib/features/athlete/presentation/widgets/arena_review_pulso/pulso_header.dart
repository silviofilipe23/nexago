import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_glass.dart';
import 'pulso_glyph.dart';
import 'pulso_look.dart';

/// Topo do palco: voltar e a cápsula com a reserva avaliada.
class PulsoHeader extends StatelessWidget {
  const PulsoHeader({
    super.key,
    required this.arenaName,
    required this.bookingLine,
    required this.onBack,
  });

  final String arenaName;

  /// "Quadra 2 · Sáb 26/12 · 18:00 – 19:00".
  final String bookingLine;
  final VoidCallback onBack;

  static const double _size = ArenaPulsoMetrics.headerHeight;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          PulsoPressable(
            onTap: onBack,
            label: 'Voltar',
            child: const PulsoGlass(
              child: SizedBox.square(
                dimension: _size,
                child: Center(
                  child: PulsoIcon(
                    PulsoGlyph.back,
                    color: PulsoLook.text,
                    stroke: 2.2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              namesRoute: true,
              label: 'Avaliar a arena',
              child: PulsoGlass(child: _booking()),
            ),
          ),
        ],
      );

  Widget _booking() => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _size),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                arenaName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SumulaType.sora(
                  14,
                  line: 18,
                  weight: FontWeight.w700,
                  spacing: -0.14,
                  color: PulsoLook.text,
                ),
              ),
              if (bookingLine.isNotEmpty)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    bookingLine,
                    maxLines: 1,
                    style: SumulaType.sora(
                      11.5,
                      line: 16,
                      weight: FontWeight.w400,
                      spacing: -0.17,
                      color: PulsoLook.textSoft,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
