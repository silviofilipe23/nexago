import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_mode_toggle_button.dart';

/// Ação do polegar: o botão principal do item atual e, ao lado, o botão
/// redondo que leva para a lista.
class SpotlightActionBar extends StatelessWidget {
  const SpotlightActionBar({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onToggleMode,
    required this.onPhoto,
  });

  static const double buttonHeight = 56;

  final SpotlightItem item;
  final VoidCallback onOpen;
  final VoidCallback onToggleMode;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final detail = item.ctaDetail;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: [item.ctaLabel, if (detail != null) detail].join(', '),
            onTap: onOpen,
            excludeSemantics: true,
            child: Material(
              color: AppColors.brand,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onOpen,
                child: SizedBox(
                  height: buttonHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            item.ctaLabel,
                            style: AppTypography.soraRegular(
                              fontSize: 16,
                              color: AppColors.black,
                              height: 20 / 16,
                            ),
                          ),
                          if (detail != null && detail.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              detail,
                              style: AppTypography.soraRegular(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                                height: 20 / 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SpotlightModeToggleButton(
          mode: DiscoveryViewMode.posters,
          onTap: onToggleMode,
          onPhoto: onPhoto,
        ),
      ],
    );
  }
}
