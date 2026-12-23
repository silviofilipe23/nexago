import 'package:flutter/material.dart';

import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_grid_motion.dart';
import 'album_grid_rows.dart';
import 'album_person_cell.dart';

/// Visão "Atletas": um rosto por pessoa, quem olha com o disco invertido. É um
/// **sliver** preguiçoso com margem lateral própria. A busca usa a mesma grade
/// com [showsWhere].
class AlbumPeopleGrid extends StatelessWidget {
  const AlbumPeopleGrid({
    super.key,
    required this.people,
    required this.onOpenPerson,
    this.showsWhere = false,
    this.resetKey = '',
  });

  static const double _discSize = 88;
  static const double _searchDiscSize = 80;
  static const double _rowGap = 20;

  final List<EnrolledAlbumPerson> people;
  final ValueChanged<String> onOpenPerson;

  /// "Em 3 categorias" no lugar de nível e cidade, sem entrada animada.
  final bool showsWhere;

  /// O id da categoria: mudou, os rostos entram de novo.
  final Object resetKey;

  @override
  Widget build(BuildContext context) {
    if (showsWhere) return _grid(context, null);
    return AlbumEntranceClock(resetKey: resetKey, builder: _grid);
  }

  Widget _grid(BuildContext context, Animation<double>? clock) {
    final enlargedBy = AlbumGridLayout.enlargedBy(context);
    return AlbumGridFrame(
      builder: (width) {
        final columns = AlbumGridLayout.personColumns(width, enlargedBy);
        final rows = packAlbumRows(count: people.length, columns: columns);
        return SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) => Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : _rowGap),
            child: AlbumGridRow(
              columns: columns,
              equalHeight: false,
              children: [for (final cell in rows[index]) _cell(cell, clock)],
            ),
          ),
        );
      },
    );
  }

  Widget _cell(AlbumCell cell, Animation<double>? clock) {
    final person = AlbumPersonCell(
      person: people[cell.order],
      discSize: showsWhere ? _searchDiscSize : _discSize,
      showsWhere: showsWhere,
      invertsViewer: true,
      onOpenPerson: onOpenPerson,
    );
    if (clock == null) return person;
    return AlbumEntrance(clock: clock, order: cell.order, child: person);
  }
}
