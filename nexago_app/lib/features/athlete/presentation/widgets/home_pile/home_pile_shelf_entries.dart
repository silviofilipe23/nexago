import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../blog/presentation/blog_navigation.dart';
import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_match_tile.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_plus_tile.dart';
import 'home_pile_shelf_post_tile.dart';
import 'home_pile_shelf_row.dart';
import 'home_pile_shelf_tiles.dart';
import 'home_pile_shelf_tiles_for_you.dart';

/// Os cartões da fileira, na ordem das abas.
class HomePileShelfEntries {
  const HomePileShelfEntries({
    required this.content,
    required this.metrics,
    required this.isOpen,
  });

  final HomePileShelfContent content;
  final HomePileShelfMetrics metrics;
  final ValueListenable<bool> isOpen;

  static const int _loadingTiles = 2;

  List<HomePileShelfEntry> build(BuildContext context, WidgetRef ref) => [
    for (final tab in content.tabs)
      ...switch (tab) {
        HomePileShelfTab.live => _live(),
        HomePileShelfTab.tournaments => _tournaments(context, ref),
        HomePileShelfTab.forYou => _forYou(context),
        HomePileShelfTab.read => _read(context),
      },
  ];

  HomePileShelfEntry _entry(HomePileShelfTab tab, Widget child) =>
      HomePileShelfEntry(tab: tab, width: metrics.tileWidth, child: child);

  HomePileShelfEntry _more(
    HomePileShelfTab tab,
    String label,
    VoidCallback onTap,
  ) => HomePileShelfEntry(
    tab: tab,
    width: HomePileShelfMetrics.moreTileWidth,
    child: HomePileShelfMoreTile(label: label, onTap: onTap),
  );

  List<HomePileShelfEntry> _live() => [
    for (final match in content.matches)
      _entry(
        HomePileShelfTab.live,
        HomePileShelfMatchTile(
          key: ValueKey('match-${match.followed.matchId}'),
          match: match,
        ),
      ),
  ];

  List<HomePileShelfEntry> _tournaments(BuildContext context, WidgetRef ref) {
    const tab = HomePileShelfTab.tournaments;
    if (content.competitions.isEmpty) {
      return content.competitionsLoad == HomePileShelfLoad.loading
          ? [
              for (var i = 0; i < _loadingTiles; i++)
                _entry(tab, const HomePileShelfLoadingTile()),
            ]
          : [
              _entry(
                tab,
                HomePileShelfRetryTile(
                  onRetry: () => retryHomePileShelfCompetitions(ref),
                ),
              ),
            ];
    }
    return [
      for (final item in content.competitions)
        _entry(tab, HomePileShelfCompetitionTile(item: item)),
      _more(
        tab,
        'Mais\ntorneios',
        () => context.pushNamed(AppRouteNames.tournamentDiscoveryList),
      ),
    ];
  }

  /// A mesma ordem da Início de hoje: aniversário, retrospectiva, nexaGO+ e
  /// novidades.
  List<HomePileShelfEntry> _forYou(BuildContext context) {
    const tab = HomePileShelfTab.forYou;
    final gift = content.gift;
    final year = content.recapYear;
    return [
      if (gift != null) _entry(tab, HomePileShelfGiftTile(gift: gift)),
      if (year != null) _entry(tab, HomePileShelfRecapTile(year: year)),
      if (content.showsPlus)
        HomePileShelfEntry(
          tab: tab,
          width: math.min(
            metrics.viewportWidth - 2 * HomePileShelfMetrics.sideInset,
            HomePileShelfPlusTile.maxWidth,
          ),
          child: HomePileShelfPlusTile(isOpen: isOpen),
        ),
      for (final banner in content.news)
        _entry(
          tab,
          HomePileShelfNewsTile(
            key: ValueKey('news-${banner.id}'),
            banner: banner,
            isOpen: isOpen,
          ),
        ),
      if (content.hasNewsPage)
        _more(
          tab,
          'Mais\nnovidades',
          () => context.pushNamed(AppRouteNames.appNews),
        ),
    ];
  }

  List<HomePileShelfEntry> _read(BuildContext context) => [
    for (final post in content.posts)
      _entry(HomePileShelfTab.read, HomePileShelfPostTile(post: post)),
    _more(HomePileShelfTab.read, 'Mais\nno blog', () => openBlogFeed(context)),
  ];
}
