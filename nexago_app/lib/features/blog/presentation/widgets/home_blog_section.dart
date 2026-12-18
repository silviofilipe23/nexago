import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_rail.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_surface.dart';
import '../../application/blog_providers.dart';
import '../../domain/blog_post.dart';
import '../blog_navigation.dart';
import 'blog_parts.dart';

const double _cardWidth = 220;
const double _coverHeight = 124;

/// Capa + título em até duas linhas + tempo de leitura.
const double _railHeight = 196;

/// "Do blog" na Início: os posts mais recentes numa faixa que desliza para o
/// lado e "Ver tudo" para o feed. Sem post (ou carregando, ou com erro), não
/// ocupa espaço — nem o respiro da seção.
class HomeBlogSection extends ConsumerWidget {
  const HomeBlogSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(blogHomePostsProvider).valueOrNull ?? const [];
    if (posts.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: AthleteHomeSectionTitle(
              title: 'Do blog',
              actionLabel: 'Ver tudo',
              onAction: () => openBlogFeed(context),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AthleteHomeRail(
            height: _railHeight,
            itemCount: posts.length,
            itemBuilder: (context, i) => _PostCard(
              post: posts[i],
              onTap: () => openBlogPost(context, posts[i].id),
            ),
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onTap});

  final BlogPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      width: _cardWidth,
      child: InkWell(
        key: Key('home-blog-${post.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BlogCover(post: post, height: _coverHeight, radius: 20),
            const SizedBox(height: 10),
            Text(
              post.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.ui(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.33,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${post.readMinutes} min de leitura',
              style: AppTypography.ui(
                fontSize: 12,
                color: colors.onSurfaceMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
