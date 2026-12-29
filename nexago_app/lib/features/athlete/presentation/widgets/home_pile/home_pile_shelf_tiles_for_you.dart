import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../birthday_gift/application/birthday_gift_providers.dart';
import '../../../../birthday_gift/domain/birthday_gift.dart';
import '../../../../home_banners/application/home_banners_providers.dart';
import '../../../../home_banners/domain/home_banner.dart';
import '../../../../home_banners/presentation/home_banner_navigation.dart';
import '../../../../home_banners/presentation/widgets/home_news_carousel.dart'
    show HomeNewsDismissButton;
import '../../../domain/athlete_profile_providers.dart';
import '../athlete_home/athlete_home_moment_card.dart'
    show athleteHomeMomentArt;
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_parts.dart';
import 'home_pile_shelf_tiles.dart' show HomePileShelfPhotoLine;

/// Cartões de "Pra você": aniversário, retrospectiva e novidades.

/// Título e frase na base de um cartão escuro.
class _PhotoCopy extends StatelessWidget {
  const _PhotoCopy({required this.title, required this.subtitle, this.top});

  final String title;
  final String subtitle;
  final Widget? top;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: top ?? const SizedBox.shrink()),
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: homePileShelfText(
          21,
          weight: FontWeight.w800,
          line: 26,
          tracking: -0.04,
          color: HomePileShelfPhotoInk.strong,
        ),
      ),
      const SizedBox(height: 3),
      if (subtitle.isNotEmpty) HomePileShelfPhotoLine(subtitle, maxLines: 2),
    ],
  );
}

/// Número gigante no alto do cartão ("2026", "15%").
class _BigFigure extends StatelessWidget {
  const _BigFigure(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: Text(
      text,
      textScaler: TextScaler.noScaling,
      style: homePileShelfText(
        82,
        weight: FontWeight.w800,
        line: 82,
        tracking: -0.08,
        color: HomePileShelfPhotoInk.strong,
      ),
    ),
  );
}

/// Ícone no alto do cartão: encolhe com o espaço e some quando não cabe.
class _TopIcon extends StatelessWidget {
  const _TopIcon(
    this.icon, {
    required this.size,
    required this.color,
    this.alignment = Alignment.center,
  });

  final IconData icon;
  final double size;
  final Color color;
  final Alignment alignment;

  static const double _smallest = 36;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxHeight < _smallest
        ? const SizedBox.shrink()
        : Align(
            alignment: alignment,
            child: Icon(
              icon,
              size: math.min(size, box.maxHeight),
              color: color,
            ),
          ),
  );
}

/// Foto de dupla do esporte do atleta, com véu.
class _MomentArt extends ConsumerWidget {
  const _MomentArt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.surfaceCard),
        Image.asset(
          athleteHomeMomentArt(
            profile?.primarySportFirestoreId ?? profile?.sport,
          ),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        const HomePileShelfPhotoVeil(topAlpha: 0.7),
      ],
    );
  }
}

class HomePileShelfRecapTile extends StatelessWidget {
  const HomePileShelfRecapTile({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context) => HomePileShelfCard(
    tapKey: const Key('year-recap-home-card'),
    semanticsLabel:
        'Seu $year na areia. Seu ano em números, pronto para postar.',
    onTap: () => context.push(AppRoutes.yearRecapFor(year)),
    background: const _MomentArt(),
    child: _PhotoCopy(
      top: _BigFigure('$year'),
      title: 'Seu $year na areia',
      subtitle: 'Seu ano em números, pronto para postar.',
    ),
  );
}

class HomePileShelfGiftTile extends ConsumerWidget {
  const HomePileShelfGiftTile({super.key, required this.gift});

  final BirthdayGift gift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(birthdayGiftClockProvider)();
    final coupon = gift.coupon;
    final title = homePileShelfGiftTitle(gift.title);
    final subtitle = coupon == null
        ? 'A equipe nexaGO deseja um ano cheio de jogos.'
        : '${coupon.percent}% na Loja · '
              '${birthdayDaysLeftLabel(gift.daysLeft(now))}';
    return HomePileShelfCard(
      tapKey: const Key('birthday-gift-home-card'),
      semanticsLabel: '$title $subtitle',
      onTap: () => context.push(AppRoutes.birthdayGiftFor(gift.year)),
      background: const _MomentArt(),
      child: _PhotoCopy(
        top: coupon == null
            ? const _TopIcon(
                Icons.cake_rounded,
                size: 64,
                alignment: Alignment.topLeft,
                color: AppColors.brandHover,
              )
            : _BigFigure('${coupon.percent}%'),
        title: title,
        subtitle: subtitle,
      ),
    );
  }
}

/// Novidade do app. Conta como vista com a prateleira aberta, a fileira parada
/// e o cartão à vista: passar por ela a caminho de outra aba não conta.
class HomePileShelfNewsTile extends ConsumerStatefulWidget {
  const HomePileShelfNewsTile({
    super.key,
    required this.banner,
    required this.isOpen,
  });

  final HomeBanner banner;
  final ValueListenable<bool> isOpen;

  @override
  ConsumerState<HomePileShelfNewsTile> createState() =>
      _HomePileShelfNewsTileState();
}

class _HomePileShelfNewsTileState extends ConsumerState<HomePileShelfNewsTile> {
  ValueListenable<bool>? _isScrolling;

  @override
  void initState() {
    super.initState();
    widget.isOpen.addListener(_markSeen);
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isScrolling?.removeListener(_markSeen);
    _isScrolling = Scrollable.maybeOf(context)?.position.isScrollingNotifier
      ?..addListener(_markSeen);
  }

  @override
  void dispose() {
    widget.isOpen.removeListener(_markSeen);
    _isScrolling?.removeListener(_markSeen);
    super.dispose();
  }

  /// Metade do cartão na tela, no mínimo.
  bool get _isInView {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final left = box.localToGlobal(Offset.zero).dx;
    final half = box.size.width / 2;
    return left + half >= 0 && left + half <= MediaQuery.sizeOf(context).width;
  }

  // O rastreador grava cada marca uma vez só.
  void _markSeen() {
    if (!mounted || !widget.isOpen.value) return;
    if ((_isScrolling?.value ?? false) || !_isInView) return;
    ref
        .read(homeBannerTrackerProvider)
        .mark(widget.banner, HomeBannerMark.seen);
  }

  void _open() {
    ref
        .read(homeBannerTrackerProvider)
        .mark(widget.banner, HomeBannerMark.clicked);
    unawaited(openHomeBannerDestination(context, ref, widget.banner));
  }

  void _dismiss() {
    ref.read(homeBannerTrackerProvider)
      ..mark(widget.banner, HomeBannerMark.dismissed)
      ..hide(widget.banner);
  }

  @override
  Widget build(BuildContext context) {
    final banner = widget.banner;
    return HomePileShelfCard(
      tapKey: Key('home-news-card-${banner.id}'),
      semanticsLabel: '${banner.title}. ${banner.description}',
      onTap: _open,
      corner: banner.dismissible
          // O X tem 32; o alvo do toque, 44.
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _dismiss,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: HomeNewsDismissButton(
                  key: Key('home-news-dismiss-${banner.id}'),
                  onPhoto: true,
                  onTap: _dismiss,
                ),
              ),
            )
          : null,
      background: _NewsArt(banner: banner),
      child: _PhotoCopy(
        top: banner.imageUrl == null
            ? _TopIcon(
                homeBannerIcon(banner.destination),
                size: 88,
                color: AppColors.invite,
              )
            : null,
        title: banner.title,
        subtitle: banner.description,
      ),
    );
  }
}

class _NewsArt extends StatelessWidget {
  const _NewsArt({required this.banner});

  final HomeBanner banner;

  @override
  Widget build(BuildContext context) {
    // Sem imagem, ou enquanto carrega.
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(AppColors.inviteLight, AppColors.canvas, 0.4)!,
            Color.lerp(AppColors.inviteLight, AppColors.canvas, 0.82)!,
          ],
        ),
      ),
    );
    final url = banner.imageUrl;
    if (url == null) return fallback;
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) => fallback,
        ),
        const HomePileShelfPhotoVeil(),
      ],
    );
  }
}
