import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';

/// Seção "Sobre": a bio do atleta sob um título, sem cartão.
///
/// Não aparece com a bio vazia, como as outras seções do perfil.
class PublicProfileAboutSection extends StatelessWidget {
  const PublicProfileAboutSection({super.key, required this.bio});

  final String bio;

  @override
  Widget build(BuildContext context) {
    final text = bio.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: kPublicProfileSectionGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PublicProfileSectionTitle('Sobre'),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Text(
              text,
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.2,
                height: 25 / 16,
                color: PublicProfilePalette.of(context).softInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
