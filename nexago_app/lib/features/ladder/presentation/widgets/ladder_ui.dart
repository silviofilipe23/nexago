import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/nexa_card.dart';
import '../../../athlete/presentation/widgets/athlete_profile_avatar.dart';
import '../../domain/ladder_labels.dart';

/// Peças visuais repetidas nas telas do Ranking Escada.

String ladderInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return '$first$last'.toUpperCase();
}

class LadderAvatar extends StatelessWidget {
  const LadderAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 36,
  });

  final String name;
  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) => AthleteProfileAvatar(
        size: size,
        initials: ladderInitials(name),
        imageUrl: photoUrl,
      );
}

/// Pílula do movimento: ▲ sobe (verde), ▼ desce (vermelho), = fica.
class LadderMovePill extends StatelessWidget {
  const LadderMovePill({super.key, required this.label, required this.delta});

  /// Pílula a partir do deslocamento (`walkover` acrescenta "W.O.").
  factory LadderMovePill.delta(int delta, {Key? key, bool walkover = false}) =>
      LadderMovePill(
        key: key,
        label: walkover ? 'W.O. ${deltaLabel(delta)}' : deltaLabel(delta),
        delta: delta,
      );

  final String label;
  final int delta;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = delta < 0
        ? colors.win
        : delta > 0
            ? colors.live
            : colors.onSurfaceMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(label, style: AppTypography.monoMeta.copyWith(color: color)),
    );
  }
}

/// Card de seção: eyebrow em caixa alta, título e o conteúdo.
class LadderSectionCard extends StatelessWidget {
  const LadderSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.eyebrow,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return NexaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eyebrow != null) ...[
                      Text(
                        eyebrow!.toUpperCase(),
                        style: AppTypography.eyebrow
                            .copyWith(color: colors.onSurfaceMuted),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      title,
                      style: AppTypography.titleM
                          .copyWith(color: colors.onSurface),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// Texto de apoio (cinza) das seções.
class LadderNote extends StatelessWidget {
  const LadderNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppTypography.bodyS
            .copyWith(color: context.themeColors.onSurfaceMuted),
      );
}
