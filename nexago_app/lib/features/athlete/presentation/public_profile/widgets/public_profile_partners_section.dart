import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_public_profile_models.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';

/// "Dupla": os parceiros frequentes, que levam ao perfil de cada um.
class PublicProfilePartnersSection extends StatelessWidget {
  const PublicProfilePartnersSection({
    super.key,
    required this.partners,
    required this.onPartnerTap,
  });

  static const int _max = 3;

  final List<AthletePublicPartnerEntry> partners;
  final ValueChanged<String> onPartnerTap;

  @override
  Widget build(BuildContext context) {
    if (partners.isEmpty) return const SizedBox.shrink();
    final shown = partners.take(_max).toList();
    // O mesmo rótulo para todos sobe para o título; diferente, fica na linha.
    final shared = {for (final p in shown) p.subtitle}.length == 1
        ? shown.first.subtitle
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: kPublicProfileSectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PublicProfileSectionTitle('Dupla', note: shared),
          const SizedBox(height: 6),
          for (final (i, partner) in shown.indexed)
            PublicProfileRow(
              leading: _Avatar(partner: partner, index: i),
              semanticLabel: 'Abrir perfil de ${partner.name}',
              onTap: () => onPartnerTap(partner.userId),
              child: _Name(
                name: partner.name,
                subtitle: shared == null ? partner.subtitle : '',
              ),
            ),
        ],
      ),
    );
  }
}

class _Name extends StatelessWidget {
  const _Name({required this.name, required this.subtitle});

  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: palette.ink,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.partner, required this.index});

  final AthletePublicPartnerEntry partner;
  final int index;

  @override
  Widget build(BuildContext context) {
    final tone = PublicProfilePalette.of(context).initials(index);
    final initials = PublicProfileDisc(
      color: tone.fill,
      child: Text(
        partner.initials,
        textScaler: TextScaler.noScaling,
        style: AppTypography.soraRegular(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: tone.ink,
        ),
      ),
    );
    final url = partner.avatarUrl?.trim() ?? '';
    if (url.isEmpty) return initials;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        width: PublicProfileDisc.size,
        height: PublicProfileDisc.size,
        fit: BoxFit.cover,
        placeholder: (_, _) => initials,
        errorWidget: (_, _, _) => initials,
      ),
    );
  }
}
