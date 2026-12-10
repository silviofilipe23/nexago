import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import 'organizer_event_card_parts.dart';
import 'organizer_home_events.dart';

/// Card de evento do layout de tablet de "Seus eventos": capa com nome e
/// local sobre ela, arrecadado embaixo e botão em pílula. [dense] é a versão
/// do tablet em pé (capa e valor menores).
///
/// Ocupa a altura que receber: na grade, os dois cards de uma linha ficam da
/// mesma altura e os botões alinhados no rodapé.
class OrganizerEventTabletCard extends StatelessWidget {
  const OrganizerEventTabletCard({
    super.key,
    required this.data,
    required this.revenueLabel,
    required this.onOpen,
    required this.onOpenMenu,
    this.onAddStage,
    this.onDiscardDraft,
    this.dense = false,
  });

  final Map<String, dynamic> data;
  final String revenueLabel;
  final VoidCallback onOpen;
  final VoidCallback onOpenMenu;
  final VoidCallback? onAddStage;
  final VoidCallback? onDiscardDraft;
  final bool dense;

  static const double coverHeight = 176;
  static const double denseCoverHeight = 160;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final name = (data['name'] as String?) ?? 'Evento';
    final status = organizerEventListingStatus(data);
    final isDraft = isOrganizerEventDraft(data);
    final isLeagueDoc = data['_kind'] == 'league';
    final isLeague = isLeagueDoc || data['leagueId'] != null;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.10)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Cover(
            data: data,
            name: name,
            status: status,
            isLeague: isLeague,
            isLeagueDoc: isLeagueDoc,
            height: dense ? denseCoverHeight : coverHeight,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ARRECADADO',
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    revenueLabel,
                    style: AppTypography.soraRegular(
                      fontSize: dense ? 18 : 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: colors.win,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(height: dense ? 12 : 16),
                  _Actions(
                    label: isDraft
                        ? 'Continuar rascunho'
                        : isLeagueDoc
                            ? 'Ver circuito'
                            : 'Gerenciar inscrições',
                    // Rascunho e evento publicado pedem ação; encerrado e
                    // cancelado ficam com o botão apagado.
                    prominent: isDraft || status == 'open',
                    eventName: name,
                    onOpen: onOpen,
                    onOpenMenu: onOpenMenu,
                  ),
                  if (isDraft && onDiscardDraft != null)
                    TextButton(
                      onPressed: onDiscardDraft,
                      child: const Text('Descartar rascunho'),
                    ),
                  if (onAddStage != null)
                    TextButton.icon(
                      onPressed: onAddStage,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text(
                        'Adicionar etapa',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.data,
    required this.name,
    required this.status,
    required this.isLeague,
    required this.isLeagueDoc,
    required this.height,
  });

  final double height;
  final Map<String, dynamic> data;
  final String name;
  final String status;
  final bool isLeague;
  final bool isLeagueDoc;

  int? get _stageCount {
    if (!isLeagueDoc) return (data['leagueStageOrder'] as num?)?.toInt();
    final planned = (data['plannedStagesCount'] as num?)?.toInt();
    if (planned != null) return planned;
    final stages = data['stages'];
    return stages is List ? stages.length : null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final location = isLeagueDoc
        ? (data['city'] as String?) ?? ''
        : (data['locationName'] as String?) ??
            (data['location'] as String?) ??
            '';
    final dateLabel = (data['dateLabel'] as String?) ??
        (data['seasonLabel'] as String?) ??
        '';
    final isLive =
        status == 'open' && organizerEventIsSoon(data, now: DateTime.now());

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          OrganizerEventCover(
            imageUrl: organizerEventImageUrl(data),
            isLeague: isLeague,
          ),
          // O nome fica sobre a capa: o degradê sobe do fundo do card para
          // o texto ler em qualquer foto.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  colors.surfaceCard,
                  colors.surfaceCard.withValues(alpha: 0.5),
                  AppColors.black.withValues(alpha: 0.2),
                ],
              ),
            ),
          ),
          Positioned(
            top: 14,
            left: 14,
            right: 14,
            child: Row(
              children: [
                OrganizerEventHeroBadge(label: isLeague ? 'LIGA' : 'TORNEIO'),
                const Spacer(),
                OrganizerEventStatusBadge(status: status, isLive: isLive),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  organizerEventSubtitle(
                    isLeague: isLeague,
                    locationName: location,
                    dateLabel: dateLabel,
                    stageOrder: _stageCount,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.label,
    required this.prominent,
    required this.eventName,
    required this.onOpen,
    required this.onOpenMenu,
  });

  final String label;
  final bool prominent;
  final String eventName;
  final VoidCallback onOpen;
  final VoidCallback onOpenMenu;

  static const double _height = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final pill = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_height / 2),
    );
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: onOpen,
            style: FilledButton.styleFrom(
              backgroundColor:
                  prominent ? AppColors.brand : colors.surfaceRaised,
              foregroundColor: prominent ? AppColors.black : colors.onSurface,
              minimumSize: const Size.fromHeight(_height),
              shape: pill,
              side: prominent
                  ? null
                  : BorderSide(color: colors.onSurface.withValues(alpha: 0.10)),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Mais opções para $eventName',
          child: Material(
            color: colors.surfaceRaised,
            shape: CircleBorder(
              side: BorderSide(color: colors.onSurface.withValues(alpha: 0.10)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenMenu,
              child: const SizedBox(
                width: _height,
                height: _height,
                child: Icon(Icons.more_horiz_rounded),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
