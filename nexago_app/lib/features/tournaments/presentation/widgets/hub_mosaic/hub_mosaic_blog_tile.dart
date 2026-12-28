import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/blog/application/blog_providers.dart';
import 'package:nexago_app/features/blog/domain/blog_post.dart';
import 'package:nexago_app/features/blog/presentation/blog_navigation.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

/// Descrição de sempre do destino: carregando, erro ou nenhum post.
const String hubMosaicBlogDescription =
    'Notícias, dicas de treino e regras do jogo';

/// Peça "Blog" do mosaico do Hub: categoria e título do post mais recente. É
/// a mesma lista "Do blog" da Início ([blogHomePostsProvider]).
class HubMosaicBlogTile extends ConsumerStatefulWidget {
  const HubMosaicBlogTile({super.key, this.density = HubMosaicDensity.regular});

  static const Key tileKey = Key('compete-hub-blog');

  final HubMosaicDensity density;

  @override
  ConsumerState<HubMosaicBlogTile> createState() => _HubMosaicBlogTileState();
}

class _HubMosaicBlogTileState extends ConsumerState<HubMosaicBlogTile>
    with HubMosaicExtraSeen {
  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final posts =
        wasSeen(context) ? ref.watch(blogHomePostsProvider).valueOrNull : null;
    final latest = posts == null || posts.isEmpty ? null : posts.first;
    final category = latest == null
        ? null
        : ref.watch(blogTaxonomyProvider).of(latest.categoryKey)?.label;
    return HubMosaicTile(
      key: HubMosaicBlogTile.tileKey,
      name: 'Blog',
      semanticsLabel: latest == null
          ? 'Blog, novo. $hubMosaicBlogDescription'
          : 'Blog, novo. ${category == null ? '' : '$category: '}'
              '${latest.title}',
      height: HubMosaicMetrics.mediaHeight(widget.density),
      gradient: HubMosaicExtraFills.blog(palette),
      accent: palette.lilac,
      onTap: () => openBlogFeed(context),
      shortcuts: _shortcuts(latest),
      child: _BlogContent(
        category: category,
        title: latest?.title,
        density: widget.density,
      ),
    );
  }

  List<HubMosaicShortcut> _shortcuts(BlogPost? latest) => [
        if (latest != null)
          HubMosaicShortcut(
            label: 'Ler o mais recente',
            icon: Icons.article_outlined,
            onTap: () => openBlogPost(context, latest.id),
          ),
        HubMosaicShortcut(
          label: 'Salvos e lendo',
          icon: Icons.bookmark_border_rounded,
          onTap: () => openBlogSaved(context),
        ),
        HubMosaicShortcut(
          label: 'Todos os posts',
          icon: Icons.view_list_outlined,
          onTap: () => openBlogFeed(context),
        ),
      ];
}

class _BlogContent extends StatelessWidget {
  const _BlogContent({
    required this.category,
    required this.title,
    required this.density,
  });

  final String? category;
  final String? title;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final title = this.title;
    final category = this.category;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        HubMosaicMetrics.tilePadTop,
        10,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset + 4),
            child: HubMosaicTileTitle(
              icon: Icons.article_outlined,
              label: 'Blog',
              iconColor: palette.lilac,
              textColor: palette.ink,
              trailing: const HubMosaicBadge(),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Na peça compacta só cabe o título.
                if (category != null && density == HubMosaicDensity.regular)
                  Text(
                    category.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: palette.lilac,
                      letterSpacing: 0.6,
                      height: 16 / 10,
                    ),
                  ),
                Flexible(
                  child: HubMosaicExtraFittedText(
                    title ?? hubMosaicBlogDescription,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight:
                          title == null ? FontWeight.w600 : FontWeight.w700,
                      color: title == null ? palette.inkMuted : palette.ink,
                      letterSpacing: -0.45,
                      height: 16 / 13,
                    ),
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
