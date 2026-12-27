import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../domain/pelada.dart';
import 'sumula_look.dart';

/// `Dezembro 2026` e, embaixo, `4 horários · 11V 9D`.
class PeladasMonthHeader extends StatelessWidget {
  const PeladasMonthHeader({super.key, required this.group});

  final PeladaMonthGroup group;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final soft = SumulaLook.soft(colors);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 78),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 13),
        child: MergeSemantics(
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: group.month,
                    children: [
                      TextSpan(
                        text: ' ${group.year}',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: soft,
                        ),
                      ),
                    ],
                  ),
                  style: SumulaType.sora(
                    25,
                    line: 30,
                    weight: FontWeight.w800,
                    spacing: -0.9,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 1),
                Text.rich(
                  TextSpan(
                    text: '${group.sessionsLabel} · ',
                    children: [
                      TextSpan(
                        style: SumulaType.mono(13, line: 20),
                        children: [
                          TextSpan(
                            text: '${group.wins}V',
                            style: TextStyle(color: colors.onSurface),
                          ),
                          TextSpan(
                            text: ' ${group.losses}D',
                            style: const TextStyle(wordSpacing: -4),
                          ),
                        ],
                      ),
                    ],
                  ),
                  style: SumulaType.sora(
                    13,
                    line: 20,
                    weight: FontWeight.w600,
                    color: soft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
