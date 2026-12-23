import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_avatars.dart';
import 'album_palette.dart';
import 'album_pressable.dart';
import 'album_roster_text.dart';
import 'album_tile_surface.dart';

/// Uma inscrição, fechada: rostos em cima e nomes embaixo. A de quem olha
/// ([EnrolledAlbumTile.isMine]) é larga, mais clara, com o selo e os rostos à
/// esquerda.
class AlbumTeamTile extends StatelessWidget {
  const AlbumTeamTile({super.key, required this.tile, required this.onTap});

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 12,
  );

  final EnrolledAlbumTile tile;

  /// Abre o bloco no lugar ou, na categoria individual, o perfil do atleta.
  /// Nulo quando não há para onde ir.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final color = tile.isMine ? palette.tileMine : palette.tile;
    return AlbumTileSurface(
      color: color,
      radius: tile.isMine ? AppRadii.xl : AppRadii.lg,
      child: AlbumPressable(
        semanticLabel: tile.semanticLabel,
        expanded: tile.isExpandable ? false : null,
        onTap: onTap,
        child: tile.isMine
            ? _MineFace(tile: tile, color: color)
            : Padding(padding: _padding, child: _face(color)),
      ),
    );
  }

  Widget _face(Color color) => Column(
    children: [
      AlbumCrowd(members: tile.members, ringColor: color),
      const SizedBox(height: 10),
      AlbumTitleLines(
        lines: [
          for (final line in tile.titleLines) EnrolledAlbumSearchLine(line),
        ],
      ),
      if (tile.rosterLines.isNotEmpty)
        AlbumRosterText(
          lines: [
            for (final line in tile.rosterLines) EnrolledAlbumSearchLine(line),
          ],
          flows: tile.members.length >= AlbumRosterText.flowFrom,
        ),
    ],
  );
}

class _MineFace extends StatelessWidget {
  const _MineFace({required this.tile, required this.color});

  final EnrolledAlbumTile tile;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final label = tile.mineLabel;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          AlbumCrowd(members: tile.members, ringColor: color),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null) ...[
                  _MineBadge(label: label),
                  const SizedBox(height: 6),
                ],
                Text(
                  AlbumRosterText.unbrokenNames(
                    context,
                    _joined(tile.titleLines),
                  ),
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    color: palette.ink,
                    height: 20 / 16,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Aqui os nomes ficam numa frase só ("Bia Rocha e Lu Prado").
  static String _joined(List<String> names) => names.length < 2
      ? names.join()
      : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
}

class _MineBadge extends StatelessWidget {
  const _MineBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      decoration: BoxDecoration(
        color: palette.pill,
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        style: AppTypography.soraRegular(
          fontSize: 13,
          color: palette.pillInk,
          height: 20 / 13,
        ),
      ),
    );
  }
}
