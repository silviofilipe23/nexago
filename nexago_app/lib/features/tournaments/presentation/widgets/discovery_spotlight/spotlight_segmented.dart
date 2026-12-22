import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';

/// Tudo / Torneios / Ligas numa pílula de vidro.
///
/// Quando os rótulos não cabem (tela de 320, texto grande) a pílula rola na
/// horizontal em vez de cortar o texto ou empurrar os botões da barra.
class SpotlightSegmented extends StatefulWidget {
  const SpotlightSegmented({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onPhoto = true,
  });

  static const double height = 48;

  final DiscoveryListSegment selected;
  final ValueChanged<DiscoveryListSegment> onChanged;
  final bool onPhoto;

  @override
  State<SpotlightSegmented> createState() => _SpotlightSegmentedState();
}

class _SpotlightSegmentedState extends State<SpotlightSegmented> {
  static const _labels = {
    DiscoveryListSegment.all: 'Tudo',
    DiscoveryListSegment.tournaments: 'Torneios',
    DiscoveryListSegment.leagues: 'Ligas',
  };

  final _keys = {
    for (final segment in DiscoveryListSegment.values) segment: GlobalKey(),
  };

  @override
  void didUpdateWidget(covariant SpotlightSegmented oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
  }

  void _revealSelected() {
    if (!mounted) return;
    final target = _keys[widget.selected]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      curve: AppMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final onPhoto = widget.onPhoto;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'O que mostrar',
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: SpotlightSegmented.height,
            foregroundDecoration: BoxDecoration(
              borderRadius: AppRadii.pillAll,
              border: Border.all(
                color: onPhoto
                    ? AppColors.white.withValues(alpha: 0.16)
                    : colors.outline.withValues(alpha: 0.5),
              ),
            ),
            color: onPhoto
                ? AppColors.black.withValues(alpha: 0.42)
                : colors.surfaceRaised,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final entry in _labels.entries)
                          _Segment(
                            key: _keys[entry.key],
                            label: entry.value,
                            selected: entry.key == widget.selected,
                            onPhoto: onPhoto,
                            onTap: () => widget.onChanged(entry.key),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.onPhoto,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool onPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final selectedFill = onPhoto ? AppColors.onSurface : colors.onSurface;
    final selectedInk = onPhoto ? AppColors.canvas : colors.canvas;
    final idleInk = onPhoto ? AppColors.white : colors.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: SpotlightSegmented.height,
          child: Center(
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.fast,
              height: 40,
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selectedFill.withValues(alpha: selected ? 1 : 0),
                borderRadius: AppRadii.pillAll,
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? selectedInk : idleInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
