import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/blog/domain/blog_post.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_blog_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

import 'hub_mosaic_extra_test_support.dart';

void main() {
  const tile = HubMosaicBlogTile();
  final byKey = find.byKey(const Key('compete-hub-blog'));
  List<Override> withPost([BlogPost post = latestPost]) =>
      hubPeopleOverrides(posts: () => Stream.value([post]));

  testWidgets('mostra categoria e título do post mais recente', (tester) async {
    await pumpHubTile(tester, tile, overrides: withPost());

    expect(find.text(latestPost.title), findsOneWidget);
    expect(find.text('TREINO'), findsOneWidget);
    expect(find.text('NOVO'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Blog, novo\\. .*${latestPost.title}')),
      findsOneWidget,
    );
  });

  testWidgets('categoria desconhecida não aparece', (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: withPost(
        const BlogPost(id: 'p', title: 'Post novo', categoryKey: 'xpto'),
      ),
    );

    expect(find.text('XPTO'), findsNothing);
    expect(find.bySemanticsLabel('Blog, novo. Post novo'), findsOneWidget);
  });

  testWidgets('na peça compacta fica só o título', (tester) async {
    await pumpHubTile(
      tester,
      const HubMosaicBlogTile(density: HubMosaicDensity.compact),
      overrides: withPost(),
    );

    expect(find.text(latestPost.title), findsOneWidget);
    expect(find.text('TREINO'), findsNothing);
  });

  final emptyStates = <String, List<Override> Function()>{
    'carregando': () =>
        hubPeopleOverrides(posts: () => StreamController<Never>().stream),
    'erro': () =>
        hubPeopleOverrides(posts: () => Stream.error(Exception('sem rede'))),
    'vazio': hubPeopleOverrides,
  };
  for (final MapEntry(key: name, value: overrides) in emptyStates.entries) {
    testWidgets('$name: descrição de sempre, na mesma altura', (tester) async {
      await pumpHubTile(tester, tile, overrides: overrides());

      expect(find.text(hubMosaicBlogDescription), findsOneWidget);
      expect(
        tester.getSize(byKey).height,
        HubMosaicMetrics.mediaHeight(HubMosaicDensity.regular),
      );
    });
  }

  for (final density in HubMosaicDensity.values) {
    testWidgets('letra 1,3x na peça ${density.name} não estoura',
        (tester) async {
      await pumpHubTile(
        tester,
        HubMosaicBlogTile(density: density),
        overrides: withPost(),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tema claro: título, descrição e categoria têm contraste',
      (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: withPost(),
      brightness: Brightness.light,
    );
    final palette = HubMosaicPalette.of(tester.element(byKey));
    final fill = HubMosaicExtraFills.blog(palette).colors.last;

    for (final color in [
      textColorOf(tester, latestPost.title),
      textColorOf(tester, 'TREINO'),
      palette.inkMuted,
    ]) {
      expect(contrastOf(color, fill), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('o toque abre o blog', (tester) async {
    await pumpHubTile(tester, tile, overrides: withPost());

    await tester.tap(byKey);
    await tester.pumpAndSettle();

    expect(find.text('ROTA:${AppRouteNames.blog}'), findsOneWidget);
  });

  testWidgets('"Ler o mais recente" abre o post', (tester) async {
    await pumpHubTile(tester, tile, overrides: withPost());

    await tapShortcut(tester, tile: 'Blog', label: 'Ler o mais recente');

    expect(find.textContaining('post-1'), findsOneWidget);
  });

  testWidgets('sem post, o menu fica com salvos e todos os posts',
      (tester) async {
    await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());
    await openShortcuts(tester, 'Blog');

    expect(find.text('Ler o mais recente'), findsNothing);
    await tester.tap(find.text('Salvos e lendo'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('ROTA:${AppRouteNames.blogSaved}'),
      findsOneWidget,
    );
  });
}
