import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_discovery_models.dart';
import 'groups_deck_atoms.dart';

/// "Dupla · 16 duplas": o que distingue uma categoria da outra na folha.
String groupsDeckCategoryMeta(TournamentCategoryOffer offer) {
  final spots = offer.maxTeams > 0 ? offer.maxTeams : offer.spotsTotal;
  return [
    offer.formatLabel,
    if (offer.level.trim().isNotEmpty) offer.level.trim(),
    if (spots > 0) '$spots ${offer.unitLabel}',
  ].join(' · ');
}

/// Folha de troca de categoria da página de grupos. Devolve o id escolhido, ou
/// `null` se a folha foi fechada sem escolha.
Future<String?> showGroupsDeckCategorySheet(
  BuildContext context, {
  required String tournamentName,
  required List<TournamentCategoryOffer> offers,
  required String selectedId,
  required Set<String> registeredIds,
}) {
  final colors = context.themeColors;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: colors.surfaceSheet,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final palette = GroupsDeckPalette.of(sheetContext);
      return GroupsDeckTextScale(
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Categorias',
                          style: AppTypography.soraRegular(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                            height: 26 / 20,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      if (tournamentName.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            tournamentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.soraRegular(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.2,
                              height: 18 / 13,
                              color: palette.soft,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    children: [
                      for (final offer in offers)
                        _CategoryOption(
                          offer: offer,
                          selected: offer.id == selectedId,
                          registered: registeredIds.contains(offer.id),
                          palette: palette,
                          onTap: () => Navigator.of(sheetContext).pop(offer.id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _CategoryOption extends StatelessWidget {
  const _CategoryOption({
    required this.offer,
    required this.selected,
    required this.registered,
    required this.palette,
    required this.onTap,
  });

  final TournamentCategoryOffer offer;
  final bool selected;
  final bool registered;
  final GroupsDeckPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = groupsDeckCategoryMeta(offer);
    return GroupsDeckPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: '${offer.name}, $meta'
          '${registered ? ', você joga' : ''}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.ink.withValues(alpha: 0.1) : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    offer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 22 / 16,
                      color: palette.ink,
                    ),
                  ),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      height: 18 / 13,
                      color: palette.soft,
                    ),
                  ),
                ],
              ),
            ),
            if (registered)
              Text(
                'Você joga',
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: palette.brandText,
                ),
              ),
            if (selected) ...[
              const SizedBox(width: 12),
              Icon(Icons.check_rounded, size: 20, color: palette.ink),
            ],
          ],
        ),
      ),
    );
  }
}
