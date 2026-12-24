import 'package:flutter/material.dart';

import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_grid_motion.dart';
import 'album_grid_rows.dart';
import 'album_open_tile.dart';
import 'album_slot_tile.dart';
import 'album_team_tile.dart';
import 'album_tile_motion.dart';

/// A grade do Álbum: inscrições e, depois delas, as vagas. É um **sliver**, com
/// a margem lateral própria; o espaço em cima e embaixo é de quem monta.
///
/// Quem está aberto é estado do pai ([openRegistrationId]). Quando ele muda, o
/// bloco cresce no lugar e os vizinhos deslizam; quando a categoria muda, os
/// blocos entram de novo, escalonados.
class AlbumGrid extends StatefulWidget {
  const AlbumGrid({
    super.key,
    required this.category,
    required this.openRegistrationId,
    required this.onToggleTile,
    required this.onOpenPerson,
    required this.onOpenTeam,
    required this.onSlotTap,
    this.openTileKey,
  });

  final EnrolledAlbumCategory category;
  final String? openRegistrationId;

  /// Toque num bloco fechado ou no X do aberto.
  final ValueChanged<String> onToggleTile;
  final ValueChanged<String> onOpenPerson;
  final ValueChanged<String> onOpenTeam;
  final ValueChanged<EnrolledAlbumSlot> onSlotTap;

  /// Vai no bloco aberto, para `revealAlbumTile` (ou
  /// `Scrollable.ensureVisible`) achar onde ele está. Sem contexto enquanto a
  /// lista preguiçosa não montou a linha.
  final GlobalKey? openTileKey;

  @override
  State<AlbumGrid> createState() => _AlbumGridState();
}

class _AlbumGridState extends State<AlbumGrid>
    with SingleTickerProviderStateMixin {
  late final AlbumTileMotion _motion = AlbumTileMotion(this);

  @override
  void didUpdateWidget(AlbumGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category.id != widget.category.id) {
      _motion.stop();
      return;
    }
    if (oldWidget.openRegistrationId == widget.openRegistrationId) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else {
      _motion.start();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  bool _isOpen(EnrolledAlbumTile tile) =>
      tile.isExpandable && tile.registrationId == widget.openRegistrationId;

  List<_GridItem> _items() => [
    for (final tile in widget.category.tiles)
      _GridItem(
        id: tile.registrationId,
        isOpen: _isOpen(tile),
        isWide: tile.isMine || _isOpen(tile),
        child: _isOpen(tile) ? _openTile(tile) : _closedTile(tile),
      ),
    for (final (i, slot) in widget.category.slots.indexed)
      _GridItem(
        id: 'slot-$i',
        isWide:
            slot.kind == EnrolledAlbumSlotKind.freeBundle ||
            slot.kind == EnrolledAlbumSlotKind.empty,
        child: AlbumSlotTile(
          slot: slot,
          teamSize: widget.category.teamSize,
          onTap: widget.onSlotTap,
        ),
      ),
  ];

  Widget _openTile(EnrolledAlbumTile tile) => AlbumOpenTile(
    key: widget.openTileKey,
    tile: tile,
    onClose: () => widget.onToggleTile(tile.registrationId),
    onOpenPerson: widget.onOpenPerson,
    onOpenTeam: widget.onOpenTeam,
  );

  Widget _closedTile(EnrolledAlbumTile tile) =>
      AlbumTeamTile(tile: tile, onTap: _tapOf(tile));

  VoidCallback? _tapOf(EnrolledAlbumTile tile) {
    if (tile.isExpandable) {
      return () => widget.onToggleTile(tile.registrationId);
    }
    final uid = tile.members.firstOrNull?.uid ?? '';
    return uid.isEmpty ? null : () => widget.onOpenPerson(uid);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    return AlbumEntranceClock(
      resetKey: widget.category.id,
      builder: (context, clock) => AlbumGridFrame(
        builder: (width) =>
            _rows(items, clock, AlbumGridLayout.tileColumns(width)),
      ),
    );
  }

  Widget _rows(List<_GridItem> items, Animation<double> clock, int columns) {
    final rows = packAlbumRows(
      count: items.length,
      columns: columns,
      isWide: (order) => items[order].isWide,
    );
    final lifted = rows.indexWhere((row) => items[row.first.order].isOpen);
    return SliverAlbumRows(
      motion: _motion,
      liftedRow: lifted < 0 ? null : lifted,
      delegate: SliverChildBuilderDelegate(
        childCount: rows.length,
        (context, index) => Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : AlbumGridLayout.gap),
          child: AlbumGridRow(
            columns: columns,
            isWide: items[rows[index].first.order].isWide,
            children: [
              for (final cell in rows[index])
                _cell(items[cell.order], cell, clock),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(_GridItem item, AlbumCell cell, Animation<double> clock) =>
      AlbumTileMotionScope(
        key: ValueKey(item.id),
        motion: _motion,
        id: item.id,
        order: cell.order,
        column: cell.column,
        child: AlbumEntrance(
          clock: clock,
          order: cell.order,
          child: item.child,
        ),
      );
}

class _GridItem {
  const _GridItem({
    required this.id,
    required this.isWide,
    required this.child,
    this.isOpen = false,
  });

  final String id;
  final bool isWide;
  final bool isOpen;
  final Widget child;
}
