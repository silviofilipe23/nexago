import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_avatars.dart';
import 'album_grid_rows.dart';
import 'album_palette.dart';
import 'album_people_grid.dart';
import 'album_pressable.dart';
import 'album_roster_text.dart';
import 'album_tile_surface.dart';

/// O que a busca achou: atletas, depois inscrições, ou a frase de nada
/// encontrado. Rola sozinho (o campo é de quem monta) e arrastar fecha o
/// teclado.
class AlbumSearchResults extends StatelessWidget {
  const AlbumSearchResults({
    super.key,
    required this.result,
    required this.onOpenPerson,
    required this.onOpenEntry,
    this.controller,
  });

  static const double _top = 8;
  static const double _bottom = 32;
  static const double _sectionGap = 28;

  final EnrolledAlbumSearchResult result;
  final ValueChanged<String> onOpenPerson;
  final ValueChanged<EnrolledAlbumSearchEntry> onOpenEntry;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final emptyLine = result.emptyLine;
    final hasPeople = result.people.isNotEmpty;
    final hasEntries = result.entries.isNotEmpty;
    return CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: _top)),
        if (hasPeople) ...[
          _SectionHeader(
            title: result.peopleTitle,
            count: result.people.length,
          ),
          AlbumPeopleGrid(
            people: result.people,
            onOpenPerson: onOpenPerson,
            showsWhere: true,
          ),
        ],
        if (hasPeople && hasEntries)
          const SliverToBoxAdapter(child: SizedBox(height: _sectionGap)),
        if (hasEntries) ...[
          _SectionHeader(title: 'Inscrições', count: result.entries.length),
          _EntryGrid(entries: result.entries, onOpenEntry: onOpenEntry),
        ],
        if (!hasPeople && !hasEntries && emptyLine != null)
          SliverToBoxAdapter(child: _EmptyMessage(text: emptyLine)),
        SliverToBoxAdapter(
          child: SizedBox(
            height: _bottom + MediaQuery.viewPaddingOf(context).bottom,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return AlbumGridFrame(
      builder: (_) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MergeSemantics(
            child: Semantics(
              header: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppTypography.soraRegular(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                        height: 28 / 20,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '$count',
                    style: AppTypography.mono(
                      fontSize: 14,
                      color: palette.inkSoft,
                      height: 20 / 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryGrid extends StatelessWidget {
  const _EntryGrid({required this.entries, required this.onOpenEntry});

  final List<EnrolledAlbumSearchEntry> entries;
  final ValueChanged<EnrolledAlbumSearchEntry> onOpenEntry;

  @override
  Widget build(BuildContext context) => AlbumGridFrame(
    builder: (width) {
      final columns = AlbumGridLayout.tileColumns(width);
      final rows = packAlbumRows(count: entries.length, columns: columns);
      return SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : AlbumGridLayout.gap),
          child: AlbumGridRow(
            columns: columns,
            children: [
              for (final cell in rows[index])
                _EntryTile(
                  entry: entries[cell.order],
                  onTap: () => onOpenEntry(entries[cell.order]),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Uma inscrição achada: rostos, as linhas que bateram em destaque e a
/// categoria no rodapé.
class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onTap});

  final EnrolledAlbumSearchEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final tile = entry.tile;
    return AlbumTileSurface(
      color: palette.tile,
      radius: AppRadii.lg,
      child: AlbumPressable(
        semanticLabel: '${tile.semanticLabel}, ${entry.categoryName}',
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            children: [
              AlbumCrowd(
                members: tile.members,
                ringColor: palette.tile,
                compact: true,
              ),
              const SizedBox(height: 10),
              AlbumTitleLines(
                lines: entry.titleLines,
                // Nome de equipe não apaga: é ele que diz de quem é o elenco.
                dimsMisses: entry.rosterLines.isEmpty,
              ),
              if (entry.rosterLines.isNotEmpty)
                AlbumRosterText(
                  lines: entry.rosterLines,
                  flows: tile.members.length >= AlbumRosterText.flowFrom,
                ),
              const Spacer(),
              const SizedBox(height: 10),
              _footer(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer(AlbumPalette palette) => Container(
    width: double.infinity,
    padding: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: palette.hairline)),
    ),
    child: Text(
      entry.categoryName,
      textAlign: TextAlign.center,
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: palette.ink,
        height: 18 / 13,
        letterSpacing: -0.3,
      ),
    ),
  );
}

/// A primeira linha do texto é o título; o que vier depois da quebra, apoio.
class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({required this.text});

  static const double _top = 72;
  static const double _maxWidth = 360;

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final [title, ...support] = text.split('\n');
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, _top, 40, 0),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.soraRegular(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                    height: 28 / 20,
                    letterSpacing: -0.5,
                  ),
                ),
                if (support.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    support.join('\n'),
                    textAlign: TextAlign.center,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: palette.inkSoft,
                      height: 22 / 14,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
