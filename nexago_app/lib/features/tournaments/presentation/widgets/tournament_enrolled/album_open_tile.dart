import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_grid_motion.dart';
import 'album_grid_rows.dart';
import 'album_palette.dart';
import 'album_person_cell.dart';
import 'album_pressable.dart';
import 'album_tile_surface.dart';

/// Uma inscrição aberta no lugar: cada atleta com nível e cidade, o perfil da
/// equipe e o X para fechar.
class AlbumOpenTile extends StatelessWidget {
  const AlbumOpenTile({
    super.key,
    required this.tile,
    required this.onClose,
    required this.onOpenPerson,
    required this.onOpenTeam,
  });

  final EnrolledAlbumTile tile;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenPerson;
  final ValueChanged<String> onOpenTeam;

  @override
  Widget build(BuildContext context) {
    final profileLabel = tile.profileLabel;
    return AlbumTileSurface(
      color: AlbumPalette.of(context).tile,
      radius: AppRadii.xl,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        expanded: true,
        label: tile.semanticLabel,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _OpenHeader(title: tile.openTitle, onClose: onClose),
              const SizedBox(height: 4),
              _FadeIn(
                key: ValueKey(tile.registrationId),
                child: _Members(
                  members: tile.members,
                  onOpenPerson: onOpenPerson,
                ),
              ),
              if (profileLabel != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: _ProfileButton(
                    label: profileLabel,
                    onTap: () => onOpenTeam(tile.teamId),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenHeader extends StatelessWidget {
  const _OpenHeader({required this.title, required this.onClose});

  static const double _closeTarget = 44;

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return Row(
      children: [
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTypography.soraRegular(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.ink,
                height: 24 / 20,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        AlbumPressable(
          semanticLabel: 'Fechar',
          onTap: onClose,
          child: SizedBox.square(
            dimension: _closeTarget,
            child: Icon(Icons.close_rounded, size: 22, color: palette.inkSoft),
          ),
        ),
      ],
    );
  }
}

/// Dupla lado a lado; equipe em duas colunas, ou mais quando o bloco é largo.
class _Members extends StatelessWidget {
  const _Members({required this.members, required this.onOpenPerson});

  static const int _columns = 2;
  static const double _discSize = 80;
  static const double _gap = 4;

  /// Só a tela larga (tablet) abre espaço para uma fileira única.
  static const double _wideFrom = 600;

  final List<EnrolledAlbumPerson> members;
  final ValueChanged<String> onOpenPerson;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= _wideFrom
          ? math.max(_columns, math.min(members.length, _columns * 2))
          : _columns;
      final rows = packAlbumRows(count: members.length, columns: columns);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, row) in rows.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
              child: AlbumGridRow(
                columns: columns,
                equalHeight: false,
                children: [
                  for (final cell in row)
                    AlbumPersonCell(
                      person: members[cell.order],
                      discSize: _discSize,
                      nameWeight: FontWeight.w700,
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
                      onOpenPerson: onOpenPerson,
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.label, required this.onTap});

  static const double _minHeight = 48;

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return AlbumPressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: palette.tileMine,
          borderRadius: AppRadii.pillAll,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                  height: 20 / 14,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: palette.ink),
          ],
        ),
      ),
    );
  }
}

/// Aparece uma vez, ao montar.
class _FadeIn extends StatelessWidget {
  const _FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AlbumGridMotion.openFade,
      curve: Curves.easeOut,
      child: child,
      builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
    );
  }
}
