import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_story.dart';
import 'prize_draw_atoms.dart';
import 'prize_draw_buttons.dart';
import 'prize_story_card.dart';

/// "Padrão | Com foto".
class PrizeStoryVariantSwitch extends StatelessWidget {
  const PrizeStoryVariantSwitch({
    super.key,
    required this.variant,
    required this.onChanged,
  });

  final PrizeStoryVariant variant;
  final ValueChanged<PrizeStoryVariant> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget option(PrizeStoryVariant value, String label) {
      final selected = value == variant;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('prize-story-variant-${value.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.brand : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? const Color(0xFF0A0A0A) : colors.onSurface,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          option(PrizeStoryVariant.standard, 'Padrão'),
          option(PrizeStoryVariant.photo, 'Com foto'),
        ],
      ),
    );
  }
}

/// Prévia da arte no espaço que sobrar. A [RepaintBoundary] mede a base
/// 360×640 dentro do [FittedBox]: a captura em 3× sai 1080×1920 como está
/// na tela, enquadramento incluso.
class PrizeStoryPreview extends StatelessWidget {
  const PrizeStoryPreview({
    super.key,
    required this.cardKey,
    required this.card,
  });

  final GlobalKey cardKey;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const base = PrizeStoryCard.size;
        final scale = [
          constraints.maxWidth / base.width,
          constraints.maxHeight / base.height,
        ].reduce((a, b) => a < b ? a : b);
        return Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox.fromSize(
              size: base * scale,
              child: FittedBox(
                child: RepaintBoundary(key: cardKey, child: card),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Enquadrar, tirar foto, escolher da galeria e o aviso de privacidade.
class PrizeStoryPhotoControls extends StatelessWidget {
  const PrizeStoryPhotoControls({
    super.key,
    required this.hasPhoto,
    required this.onCamera,
    required this.onGallery,
  });

  final bool hasPhoto;
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Column(
        children: [
          Text(
            hasPhoto
                ? 'Arraste a foto para enquadrar · pince para aproximar'
                : 'Tire uma foto ou escolha uma da galeria',
            textAlign: TextAlign.center,
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PrizeGhostButton(
                  key: const Key('prize-story-camera'),
                  label: 'Tirar foto',
                  icon: Icons.photo_camera_outlined,
                  compact: true,
                  onPressed: onCamera,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrizeGhostButton(
                  key: const Key('prize-story-gallery'),
                  label: 'Escolher da galeria',
                  icon: Icons.photo_library_outlined,
                  compact: true,
                  onPressed: onGallery,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const PrizeNotice(
            icon: Icons.lock_outline_rounded,
            text: 'A foto fica só no seu aparelho. Ela vai para o Instagram '
                'dentro da imagem do story, não para o nexaGO.',
          ),
        ],
      ),
    );
  }
}

/// "Compartilhar no Instagram" e "Salvar imagem" (folha nativa nos dois).
class PrizeStoryShareBar extends StatelessWidget {
  const PrizeStoryShareBar({
    super.key,
    required this.busy,
    required this.onShare,
    required this.onSave,
  });

  final bool busy;
  final VoidCallback onShare;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        children: [
          PrizePrimaryButton(
            key: const Key('prize-story-share'),
            label: 'Compartilhar no Instagram',
            busy: busy,
            onPressed: onShare,
          ),
          const SizedBox(height: 8),
          PrizeGhostButton(
            key: const Key('prize-story-save'),
            label: 'Salvar imagem',
            icon: Icons.download_rounded,
            onPressed: busy ? null : onSave,
          ),
        ],
      ),
    );
  }
}
