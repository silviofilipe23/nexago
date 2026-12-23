import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Campo de busca da barra superior, com o botão de limpar o texto.
class SpotlightSearchField extends StatelessWidget {
  const SpotlightSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    this.onPhoto = true,
  });

  static const double height = 48;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = onPhoto ? AppColors.white : colors.onSurface;
    final hintInk = onPhoto ? const Color(0xFFC2C2CA) : colors.onSurfaceMuted;

    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: height,
          padding: const EdgeInsets.only(left: 14),
          decoration: BoxDecoration(
            color: onPhoto
                ? AppColors.black.withValues(alpha: 0.72)
                : colors.surfaceRaised,
            borderRadius: AppRadii.pillAll,
            border: Border.all(
              color: onPhoto
                  ? AppColors.white.withValues(alpha: 0.16)
                  : colors.outline.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(Icons.search_rounded, size: 20, color: ink),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  cursorColor: AppColors.brand,
                  onTapOutside: (_) {},
                  onSubmitted: (_) => focusNode.unfocus(),
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0,
                    color: ink,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Torneio, arena ou cidade',
                    hintMaxLines: 1,
                    hintStyle: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                      color: hintInk,
                    ),
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox(width: 14)
                    : IconButton(
                        tooltip: 'Limpar texto',
                        onPressed: () {
                          controller.clear();
                          focusNode.requestFocus();
                        },
                        icon: Icon(Icons.close_rounded, size: 20, color: ink),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
