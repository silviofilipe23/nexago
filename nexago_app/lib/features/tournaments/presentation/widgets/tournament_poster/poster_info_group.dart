import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../organizer_public_profile/domain/organizer_public_profile_logic.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';

/// Bloco de linhas do fim da tela: inscrição, duplas, endereço, organizador e
/// regulamento. Só entram as linhas que têm para onde ir.
class PosterInfoGroup extends StatelessWidget {
  const PosterInfoGroup({
    super.key,
    required this.venue,
    required this.onOpenRoute,
    this.registrationSubtitle,
    this.onOpenRegistration,
    this.onOpenTeams,
    this.teamsTitle = 'Duplas do torneio',
    this.organizer,
    this.onOpenOrganizer,
    this.onOpenRegulation,
  });

  final PosterVenue venue;
  final VoidCallback onOpenRoute;

  /// "Confirmada com Bia Rocha".
  final String? registrationSubtitle;

  /// Não nulo = linha "Sua inscrição".
  final VoidCallback? onOpenRegistration;

  /// Não nulo = linha de quem está inscrito ([teamsTitle]).
  final VoidCallback? onOpenTeams;

  /// "Duplas do torneio", "Equipes do torneio" ou "Atletas do torneio".
  final String teamsTitle;

  /// Nulo = sem a linha.
  final PosterOrganizer? organizer;

  /// Nulo = o organizador não tem perfil público; a linha só informa.
  final VoidCallback? onOpenOrganizer;

  /// Não nulo = linha "Regulamento".
  final VoidCallback? onOpenRegulation;

  @override
  Widget build(BuildContext context) {
    final organizer = this.organizer;
    return PosterRowGroup(
      children: [
        if (onOpenRegistration != null)
          PosterRow(
            title: 'Sua inscrição',
            icon: Icons.confirmation_number_outlined,
            subtitle: registrationSubtitle,
            onTap: onOpenRegistration,
          ),
        if (onOpenTeams != null)
          PosterRow(
            title: teamsTitle,
            icon: Icons.people_outline_rounded,
            subtitle: 'Quem se inscreveu',
            onTap: onOpenTeams,
          ),
        _venueRow(),
        if (organizer != null)
          _OrganizerRow(organizer: organizer, onTap: onOpenOrganizer),
        if (onOpenRegulation != null)
          PosterRow(
            title: 'Regulamento',
            icon: Icons.description_outlined,
            subtitle: 'Inscrição, formato e premiação',
            onTap: onOpenRegulation,
          ),
      ],
    );
  }

  /// Sem texto para buscar no mapa, a linha só informa o local.
  Widget _venueRow() {
    final hasRoute = venue.mapsQuery.trim().isNotEmpty;
    final subtitle = venue.subtitle ?? '';
    return PosterRow(
      title: venue.title,
      icon: Icons.location_on_outlined,
      subtitle: venue.subtitle,
      trailing: hasRoute ? const _RouteLabel() : null,
      onTap: hasRoute ? onOpenRoute : null,
      semanticLabel: [
        venue.title,
        if (subtitle.isNotEmpty) subtitle,
        'abrir rotas',
      ].join(', '),
    );
  }
}

class _RouteLabel extends StatelessWidget {
  const _RouteLabel();

  @override
  Widget build(BuildContext context) {
    final ink = context.themeColors.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.near_me_outlined, size: 18, color: ink),
        const SizedBox(width: 6),
        Text(
          'Rotas',
          style: AppTypography.soraRegular(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: ink,
            height: 20 / 13,
          ),
        ),
      ],
    );
  }
}

/// Como [PosterRow], com a estrela da nota desenhada (o caractere "★" sai
/// como emoji ou some, conforme a fonte do aparelho).
class _OrganizerRow extends StatelessWidget {
  const _OrganizerRow({required this.organizer, required this.onTap});

  final PosterOrganizer organizer;
  final VoidCallback? onTap;

  String get _reputation =>
      (organizer.reputation ?? '').replaceFirst('★', '').trim();

  @override
  Widget build(BuildContext context) {
    final reputation = _reputation;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: [
        'Organização: ${organizer.name}',
        if (reputation.isNotEmpty) 'nota $reputation',
        'ver perfil',
      ].join(', '),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PosterRow.minHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              _OrganizerLogo(organizer: organizer),
              const SizedBox(width: 12),
              Expanded(
                child: _OrganizerTexts(
                  name: organizer.name,
                  reputation: reputation,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 12),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: context.themeColors.onSurfaceMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OrganizerTexts extends StatelessWidget {
  const _OrganizerTexts({required this.name, required this.reputation});

  final String name;

  /// "4,7 (86 avaliações em 5 torneios)"; vazio sem nota pública.
  final String reputation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasReputation = reputation.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 14,
            color: colors.onSurface,
            height: 20 / 14,
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasReputation) ...[
              Icon(Icons.star_rounded, size: 16, color: colors.pending),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                hasReputation ? reputation : 'Organização',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: colors.onSurfaceMuted,
                  height: 16 / 12,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Logo de 40 com raio 12; sem logo (ou se não carregar), as iniciais.
class _OrganizerLogo extends StatelessWidget {
  const _OrganizerLogo({required this.organizer});

  final PosterOrganizer organizer;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = organizer.logoUrl?.trim() ?? '';
    final cacheWidth =
        (PosterRow.leadingSize * MediaQuery.devicePixelRatioOf(context))
            .round();
    final initials = ColoredBox(
      color: colors.onSurface,
      child: Center(
        child: Text(
          organizerInitials(organizer.name),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: colors.canvas,
            height: 16 / 14,
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppRadii.mdAll,
        child: SizedBox.square(
          dimension: PosterRow.leadingSize,
          child: url.isEmpty
              ? initials
              : CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  memCacheWidth: cacheWidth,
                  placeholder: (_, __) => initials,
                  errorWidget: (_, __, ___) => initials,
                ),
        ),
      ),
    );
  }
}
