import 'package:flutter/material.dart';

import '../../../../blog/domain/blog_post.dart';
import '../../../../blog/presentation/blog_navigation.dart';
import '../../../../blog/presentation/widgets/blog_parts.dart';
import 'home_pile_shelf_parts.dart';

/// Post do blog: o título grande, a capa e o tempo de leitura.
class HomePileShelfPostTile extends StatelessWidget {
  const HomePileShelfPostTile({super.key, required this.post});

  final BlogPost post;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    final minutes = '${post.readMinutes} min de leitura';
    return HomePileShelfCard(
      tapKey: Key('home-blog-${post.id}'),
      semanticsLabel: '${post.title}, $minutes',
      onTap: () => openBlogPost(context, post.id),
      background: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: tones.plainCard,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => _buildBody(context, tones, box, minutes),
      ),
    );
  }

  static const double _titleLine = 27;
  static const double _footerLine = 18;
  static const double _smallestCover = 36;
  static const double _coverGap = 12;

  /// Quantas linhas do título cabem sem sumir com a capa.
  int _titleLines(BuildContext context, double height) {
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(22) * _titleLine / 22;
    final footer = scaler.scale(13) * _footerLine / 13;
    final free = height - footer - _smallestCover - 2 * _coverGap;
    return (free / line).floor().clamp(1, 3);
  }

  Widget _buildBody(
    BuildContext context,
    HomePileShelfTones tones,
    BoxConstraints box,
    String minutes,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        post.title,
        maxLines: _titleLines(context, box.maxHeight),
        overflow: TextOverflow.ellipsis,
        style: homePileShelfText(
          22,
          weight: FontWeight.w700,
          line: _titleLine,
          tracking: -0.04,
          color: tones.ink,
        ),
      ),
      const SizedBox(height: _coverGap),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) =>
              BlogCover(post: post, height: box.maxHeight),
        ),
      ),
      const SizedBox(height: _coverGap),
      Row(
        children: [
          Icon(Icons.article_outlined, size: 17, color: tones.muted),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              minutes,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: homePileShelfText(
                13,
                line: _footerLine,
                color: tones.muted,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
