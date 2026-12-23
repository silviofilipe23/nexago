import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'podium_avatars.dart';
import 'podium_block.dart';
import 'podium_ordinal.dart';
import 'podium_palette.dart';

/// Faixa encostada na base do palco para quem jogou e ficou fora do pódio:
/// "4º · Você, com a Rede Furada". Com campanha, abre o painel dela.
class PodiumOutsiderStrip extends StatelessWidget {
  const PodiumOutsiderStrip({
    super.key,
    required this.outsider,
    required this.selected,
    this.onTap,
  });

  static const double minHeight = 64;
  static const double _avatarSize = 38;
  static const double _placeWidth = 44;
  static const double _placeSize = 32;

  final PodiumOutsiderView outsider;
  final bool selected;
  final VoidCallback? onTap;

  bool get _hasPanel => outsider.campaign != null;

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final isOpen = selected && _hasPanel;
    final place = outsider.placeLabel;

    final strip = CustomPaint(
      foregroundPainter: isOpen ? _NotchPainter(palette.ground) : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: minHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenH,
          vertical: AppSpacing.sm,
        ),
        color: isOpen ? palette.stripSelected : palette.strip,
        child: Row(
          children: [
            if (place != null) ...[
              SizedBox(
                width: _placeWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: PodiumOrdinal(
                    number: place.replaceAll('º', ''),
                    fontSize: _placeSize,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            PodiumAvatarDisc(
              athlete: outsider.athlete,
              size: _avatarSize,
              initialsSize: 13,
              fill: palette.ground,
              ring: palette.avatarOutline,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _texts(palette, isOpen)),
            if (_hasPanel) ...[
              const SizedBox(width: AppSpacing.md),
              // Aberta, a seta some mas guarda o lugar: o texto não anda.
              Opacity(
                opacity: isOpen ? 0 : 1,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 24,
                  color: palette.ink,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final onTap = _hasPanel ? this.onTap : null;
    if (onTap == null) {
      return Semantics(
        container: true,
        label: outsider.semanticLabel,
        excludeSemantics: true,
        child: strip,
      );
    }
    return PosterPressable(
      onTap: onTap,
      semanticLabel: outsider.semanticLabel,
      selected: selected,
      child: strip,
    );
  }

  Widget _texts(PodiumPalette palette, bool isOpen) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        outsider.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 14,
          color: palette.ink,
          height: 20 / 14,
        ),
      ),
      if (outsider.subtitle.isNotEmpty)
        Text(
          outsider.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: palette.stripSoftInk(selected: isOpen),
            height: 16 / 12,
          ),
        ),
    ],
  );
}

class _NotchPainter extends CustomPainter {
  const _NotchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintPodiumNotch(canvas, size, color);

  @override
  bool shouldRepaint(_NotchPainter old) => old.color != color;
}
