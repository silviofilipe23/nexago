import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_surface.dart';
import '../../domain/home_banner.dart';
import '../home_banner_navigation.dart';

/// Tamanho do card de novidade na faixa.
const double kHomeNewsCardWidth = 290;
const double kHomeNewsCardHeight = 170;

const double _gap = 12;
const double _dismissSize = 32;

/// O card é foto com véu escuro: cores fixas em qualquer tema.
const Color _ink = Color(0xFFF5F5F7);
const Color _inkSoft = Color(0xFFC9C9D0);

/// "Novidades no app" (Início): faixa que desliza para o lado, um card com
/// foto por novidade, como os torneios e o blog. O card inteiro abre o
/// destino; o X no canto dispensa. Cada card conta como visto quando entra
/// na tela.
class HomeNewsCarousel extends StatelessWidget {
  const HomeNewsCarousel({
    super.key,
    required this.banners,
    required this.onOpen,
    required this.onDismiss,
    required this.onSeen,
    this.onSeeAll,
  });

  final List<HomeBanner> banners;
  final ValueChanged<HomeBanner> onOpen;
  final ValueChanged<HomeBanner> onDismiss;

  /// O card que entrou na tela.
  final ValueChanged<HomeBanner> onSeen;

  /// "Ver todas" no título: abre a tela de Novidades. `null` = sem link.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Novidades no app',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: AthleteHomeSectionTitle(
              title: 'Novidades no app',
              actionLabel: 'Ver todas',
              onAction: onSeeAll,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: kHomeNewsCardHeight,
            child: ListView.separated(
              key: const Key('home-news-rail'),
              scrollDirection: Axis.horizontal,
              // Só monta o card que aparece: montar é o "visto".
              cacheExtent: 0,
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
              itemCount: banners.length,
              separatorBuilder: (_, __) => const SizedBox(width: _gap),
              itemBuilder: (context, i) => _NewsCard(
                key: ValueKey(banners[i].id),
                banner: banners[i],
                onOpen: onOpen,
                onDismiss: onDismiss,
                onSeen: onSeen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatefulWidget {
  const _NewsCard({
    super.key,
    required this.banner,
    required this.onOpen,
    required this.onDismiss,
    required this.onSeen,
  });

  final HomeBanner banner;
  final ValueChanged<HomeBanner> onOpen;
  final ValueChanged<HomeBanner> onDismiss;
  final ValueChanged<HomeBanner> onSeen;

  @override
  State<_NewsCard> createState() => _NewsCardState();
}

class _NewsCardState extends State<_NewsCard> {
  @override
  void initState() {
    super.initState();
    // O rastreador grava cada marca uma vez só: voltar ao card não duplica.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSeen(widget.banner);
    });
  }

  @override
  Widget build(BuildContext context) {
    final banner = widget.banner;
    return SizedBox(
      width: kHomeNewsCardWidth,
      child: Material(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(kAthleteHomeCardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('home-news-card-${banner.id}'),
          onTap: () => widget.onOpen(banner),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Art(banner: banner),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00050505), Color(0xE6050505)],
                    stops: [0.3, 1],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      banner.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 22 / 18,
                        color: _ink,
                      ),
                    ),
                    if (banner.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        banner.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.ui(fontSize: 13, color: _inkSoft),
                      ),
                    ],
                  ],
                ),
              ),
              if (banner.dismissible)
                Positioned(
                  top: 10,
                  right: 10,
                  child: HomeNewsDismissButton(
                    key: Key('home-news-dismiss-${banner.id}'),
                    onPhoto: true,
                    onTap: () => widget.onDismiss(banner),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Art extends StatelessWidget {
  const _Art({required this.banner});

  final HomeBanner banner;

  @override
  Widget build(BuildContext context) {
    // Sem imagem (ou enquanto carrega): o ícone do destino sobre o laranja.
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1A08), AppColors.surfaceCard],
        ),
      ),
      child: Align(
        alignment: const Alignment(0.7, -0.5),
        child: Icon(
          homeBannerIcon(banner.destination),
          size: 56,
          color: AppColors.brand.withValues(alpha: 0.8),
        ),
      ),
    );
    final imageUrl = banner.imageUrl;
    if (imageUrl == null) return fallback;
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    );
  }
}

/// O X do banner. [onPhoto] = sobre a foto do card (fundo escuro fixo).
class HomeNewsDismissButton extends StatelessWidget {
  const HomeNewsDismissButton({
    super.key,
    required this.onTap,
    this.onPhoto = false,
  });

  final VoidCallback onTap;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      label: 'Dispensar novidade',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: _dismissSize,
          height: _dismissSize,
          decoration: BoxDecoration(
            color: onPhoto
                ? const Color(0x80050505)
                : colors.onSurface.withValues(alpha: 0.06),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.close_rounded,
            size: 16,
            color: onPhoto ? _ink : colors.onSurfaceMuted,
          ),
        ),
      ),
    );
  }
}
