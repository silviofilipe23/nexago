import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'public_profile_palette.dart';

/// "Campeão" · "Vice" · "3º lugar".
String publicProfilePlaceLabel(int place) => switch (place) {
      1 => 'Campeão',
      2 => 'Vice',
      _ => '$placeº lugar',
    };

/// Quantas vezes em cada degrau, desenhado como pódio. Com destaque eleito,
/// ganha uma medalha ao lado.
class PublicProfilePodiumSummary extends StatelessWidget {
  const PublicProfilePodiumSummary({
    super.key,
    required this.counts,
    required this.awards,
  });

  /// O campeão no meio, como no pódio.
  static const _steps = [
    (place: 2, height: 104.0, fontSize: 50.0),
    (place: 1, height: 130.0, fontSize: 60.0),
    (place: 3, height: 84.0, fontSize: 40.0),
  ];

  final Map<int, int> counts;
  final int awards;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final step in _steps) ...[
            if (step != _steps.first) const SizedBox(width: 6),
            Expanded(
              child: _Step(
                label: publicProfilePlaceLabel(step.place),
                count: counts[step.place] ?? 0,
                // Zero fica apagado: a vitrine não grita o que não há.
                tone: (counts[step.place] ?? 0) == 0
                    ? null
                    : palette.place(step.place),
                height: step.height,
                fontSize: step.fontSize,
              ),
            ),
          ],
          if (awards > 0) ...[
            const SizedBox(width: 6),
            Expanded(
              child: _Step(
                label: 'Destaque',
                count: awards,
                tone: palette.award,
                height: 84,
                fontSize: 40,
                isMedal: true,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.count,
    required this.tone,
    required this.height,
    required this.fontSize,
    this.isMedal = false,
  });

  static const _corners = BorderRadius.vertical(
    top: Radius.circular(18),
    bottom: Radius.circular(6),
  );

  final String label;
  final int count;

  /// Nulo quando não há nenhum.
  final ({Color fill, Color ink})? tone;
  final double height;
  final double fontSize;
  final bool isMedal;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 16 / 12.5,
                color: tone?.ink ?? palette.muted,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: height,
            width: isMedal ? height : null,
            alignment: isMedal ? Alignment.center : Alignment.topCenter,
            padding: EdgeInsets.only(top: isMedal ? 0 : 16),
            decoration: isMedal
                ? BoxDecoration(shape: BoxShape.circle, color: tone?.fill)
                : BoxDecoration(
                    color: tone?.fill ?? palette.tile,
                    borderRadius: _corners,
                  ),
            child: Text(
              '$count',
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: AppTypography.mono(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                height: 1,
                color:
                    tone == null ? palette.tileMuted : PublicProfilePalette.onFill,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
