import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

/// Peças comuns aos cards de "Seus eventos" (celular e tablet): capa, selos e
/// textos derivados do documento do evento.

/// Capa do evento (`coverUrl`, senão `imageUrl`), ou `null` sem nenhuma.
String? organizerEventImageUrl(Map<String, dynamic> event) {
  for (final field in ['coverUrl', 'imageUrl']) {
    final url = (event[field] as String?)?.trim();
    if (url != null && url.isNotEmpty) return url;
  }
  return null;
}

/// "Torneio · 1 etapa · Arena · 16/08". Sem [includeType] começa pelas
/// etapas, para quando o tipo já aparece num selo.
String organizerEventSubtitle({
  required bool isLeague,
  required String locationName,
  required String dateLabel,
  int? stageOrder,
  bool includeType = true,
}) {
  final stageLabel = stageOrder != null && stageOrder > 0
      ? '$stageOrder etapa${stageOrder == 1 ? '' : 's'}'
      : '1 etapa';
  return [
    if (includeType) isLeague ? 'Liga' : 'Torneio',
    stageLabel,
    if (locationName.isNotEmpty) locationName,
    if (dateLabel.isNotEmpty) dateLabel,
  ].join(' · ');
}

class OrganizerEventCover extends StatelessWidget {
  const OrganizerEventCover({
    super.key,
    required this.imageUrl,
    required this.isLeague,
  });

  final String? imageUrl;
  final bool isLeague;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null) return _OrganizerEventCoverPlaceholder(isLeague: isLeague);
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 220),
      placeholder: (_, _) =>
          _OrganizerEventCoverPlaceholder(isLeague: isLeague),
      errorWidget: (_, _, _) =>
          _OrganizerEventCoverPlaceholder(isLeague: isLeague),
    );
  }
}

class _OrganizerEventCoverPlaceholder extends StatelessWidget {
  const _OrganizerEventCoverPlaceholder({required this.isLeague});

  final bool isLeague;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLeague
              ? [
                  const Color(0xFF9333EA).withValues(alpha: 0.35),
                  context.themeColors.surfaceCard,
                ]
              : [
                  AppColors.brand.withValues(alpha: 0.28),
                  context.themeColors.surfaceRaised,
                ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.sports_volleyball_rounded,
          size: 44,
          color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

/// Selo escuro sobre a capa ("TORNEIO", "Rascunho"…).
class OrganizerEventHeroBadge extends StatelessWidget {
  const OrganizerEventHeroBadge({
    super.key,
    required this.label,
    this.muted = false,
  });

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.black.withValues(alpha: muted ? 0.55 : 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: muted
              ? colors.onSurfaceMuted.withValues(alpha: 0.35)
              : colors.onSurface.withValues(alpha: 0.12),
        ),
      ),
      child: Text(
        label,
        style: AppTypography.mono(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: muted ? colors.onSurfaceMuted : colors.onSurface,
        ),
      ),
    );
  }
}

/// Selo com ponto aceso ("Inscrições abertas", "Publicado").
class OrganizerEventLiveBadge extends StatelessWidget {
  const OrganizerEventLiveBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.live.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.live,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.live,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}

/// Selo de status do canto da capa; nada quando o status não tem selo.
class OrganizerEventStatusBadge extends StatelessWidget {
  const OrganizerEventStatusBadge({
    super.key,
    required this.status,
    required this.isLive,
  });

  final String status;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    if (isLive) {
      return const OrganizerEventLiveBadge(label: 'Inscrições abertas');
    }
    return switch (status) {
      'draft' ||
      'rascunho' =>
        const OrganizerEventHeroBadge(label: 'Rascunho', muted: true),
      'open' => const OrganizerEventLiveBadge(label: 'Publicado'),
      'closed' =>
        const OrganizerEventHeroBadge(label: 'Encerrada', muted: true),
      'cancelled' =>
        const OrganizerEventHeroBadge(label: 'Cancelada', muted: true),
      _ => const SizedBox.shrink(),
    };
  }
}
