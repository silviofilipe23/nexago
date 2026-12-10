import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import 'organizer_event_card_parts.dart';
import 'organizer_home_events.dart';

/// Card de evento do layout de tablet de "Seus eventos", no desenho dos
/// protótipos de iPad: capa com o tipo e o status em cima e o nome e o local
/// embaixo, arrecadado no corpo e rodapé com botão em pílula e "…".
/// [dense] é a versão do tablet em pé (capa, margens e valor menores).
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
  static const double radius = 20;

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
        borderRadius: BorderRadius.circular(radius),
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
            dense: dense,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _CardLabel('ARRECADADO'),
                  const SizedBox(height: 4),
                  Text(
                    revenueLabel,
                    style: AppTypography.soraRegular(
                      // headline-md deitado; title-lg em pé.
                      fontSize: dense ? 18 : 22,
                      fontWeight: dense ? FontWeight.w600 : FontWeight.w700,
                      letterSpacing: dense ? -0.1 : -0.2,
                      height: dense ? 24 / 18 : 28 / 22,
                      color: colors.win,
                    ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const Spacer(),
                  // gap-16 deitado; gap-12 + pt-4 em pé: 16 nos dois.
                  const SizedBox(height: 16),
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
                    dense: dense,
                    onOpen: onOpen,
                    onOpenMenu: onOpenMenu,
                  ),
                  // Ações que só existem no app (não estão no protótipo):
                  // ficam embaixo do rodapé, discretas.
                  if (isDraft && onDiscardDraft != null)
                    TextButton(
                      onPressed: onDiscardDraft,
                      child: const Text('Descartar rascunho'),
                    ),
                  if (onAddStage != null)
                    TextButton.icon(
                      onPressed: onAddStage,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Adicionar etapa'),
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

/// Rótulo em caixa alta do card (label-md: 12, peso 600, espaçado).
class _CardLabel extends StatelessWidget {
  const _CardLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        height: 16 / 12,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}

/// Selo do tipo ("TORNEIO", "LIGA") sobre a capa: pílula translúcida do fundo
/// da tela com contorno claro.
class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: ShapeDecoration(
        color: colors.canvas.withValues(alpha: 0.8),
        shape: StadiumBorder(
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.15)),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          height: 16 / 12,
          color: colors.onSurface,
        ),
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
    required this.dense,
  });

  final Map<String, dynamic> data;
  final String name;
  final String status;
  final bool isLeague;
  final bool isLeagueDoc;
  final bool dense;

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
    // Deitado os selos ficam a 14 da borda; em pé, a 12.
    final badgeInset = dense ? 12.0 : 14.0;

    return SizedBox(
      height: dense
          ? OrganizerEventTabletCard.denseCoverHeight
          : OrganizerEventTabletCard.coverHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          OrganizerEventCover(
            imageUrl: organizerEventImageUrl(data),
            isLeague: isLeague,
          ),
          // O nome fica sobre a capa: o degradê sobe da cor do card (embaixo)
          // até um véu leve do fundo da tela (em cima, atrás dos selos).
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  colors.surfaceCard,
                  colors.surfaceCard.withValues(alpha: 0.5),
                  colors.canvas.withValues(alpha: 0.2),
                ],
              ),
            ),
          ),
          Positioned(
            top: badgeInset,
            left: badgeInset,
            right: badgeInset,
            child: Row(
              children: [
                _TypeBadge(label: isLeague ? 'LIGA' : 'TORNEIO'),
                const Spacer(),
                const SizedBox(width: 8),
                OrganizerEventStatusBadge(status: status, isLive: isLive),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: badgeInset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 28 / 22,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  // O tipo já está no selo: o subtítulo começa pelas etapas.
                  organizerEventSubtitle(
                    isLeague: isLeague,
                    locationName: location,
                    dateLabel: dateLabel,
                    stageOrder: _stageCount,
                    includeType: false,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 18 / 13,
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
    required this.dense,
    required this.onOpen,
    required this.onOpenMenu,
  });

  final String label;
  final bool prominent;
  final String eventName;
  final bool dense;
  final VoidCallback onOpen;
  final VoidCallback onOpenMenu;

  /// Botão e "…" com 44 de altura (alvo de toque do iPad).
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ring = BorderSide(color: colors.onSurface.withValues(alpha: 0.10));
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: onOpen,
            style: FilledButton.styleFrom(
              backgroundColor:
                  prominent ? AppColors.brand : colors.surfaceRaised,
              foregroundColor: prominent ? AppColors.black : colors.onSurface,
              minimumSize: const Size.fromHeight(height),
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 12 : 16,
                vertical: 12,
              ),
              shape: StadiumBorder(side: prominent ? BorderSide.none : ring),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 20 / 14,
              ),
            ),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Mais opções para $eventName',
          child: Material(
            color: colors.surfaceRaised,
            shape: CircleBorder(side: ring),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenMenu,
              child: SizedBox(
                width: height,
                height: height,
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 20,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
