import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/layout/nexa_page_header.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../friendly_match/domain/friendly_match_providers.dart';
import '../../domain/athlete_profile_providers.dart';
import '../../domain/athlete_shell_providers.dart';
import '../../domain/jogar/jogar_hub_badges_provider.dart';
import '../../domain/jogar/jogar_hub_logic.dart';
import '../../domain/sport_art_catalog.dart';
import '../widgets/athlete_home/athlete_account_sheet.dart';
import 'jogar_destinations.dart';
import 'widgets/jogar_compact_card.dart';
import 'widgets/jogar_favorites_strip.dart';
import 'widgets/jogar_feature_card.dart';
import 'widgets/jogar_more_list.dart';
import 'widgets/jogar_next_game_card.dart';

/// A partir daqui o hub usa o layout de tablet (cards lado a lado).
const double _wideMinWidth = 600;
const double _gap = AppSpacing.md;
const double _wideGap = AppSpacing.lg;

/// Altura dos cards com foto: no celular o de quadra é o maior.
const double _courtsHeight = 176;
const double _tournamentsHeight = 144;
const double _wideFeatureHeight = 208;

const _tournamentsArt = 'assets/images/compete/torneios.webp';
const _courtsFallbackArt = 'assets/images/sports/beach_tennis.webp';

/// Hub da aba Jogar (protótipos "Jogar — Celular" e "Jogar — iPad"): o
/// próximo jogo, Reservar quadra e Torneios com foto, Clubinho e Bora Jogar
/// compactos, a lista "Mais jeitos de jogar" e as arenas favoritas. Cada card
/// abre uma tela que já existe; Reservar quadra troca para o mapa dentro da
/// própria aba.
class JogarHubPage extends ConsumerWidget {
  const JogarHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friendlyMatchEnabled =
        ref.watch(friendlyMatchConfigProvider).valueOrNull?.enabled ?? false;
    final layout = buildJogarHubLayout(
      friendlyMatchEnabled: friendlyMatchEnabled,
    );
    final bottomClearance = nexaBottomNavBarHeight(context) +
        MediaQuery.viewPaddingOf(context).bottom +
        AppSpacing.lg;

    return SafeArea(
      top: false,
      bottom: false,
      child: ColoredBox(
        color: context.themeColors.canvas,
        child: NexaReadableInset(
          builder: (_, inset) => Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: NexaPageHeader(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                12,
              ),
              header: const _JogarHeader(),
              child: CustomScrollView(
                controller: ref
                    .watch(athleteShellScrollRegistryProvider)
                    .controllerFor(athleteShellJogarTabIndex),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.xs,
                      AppSpacing.screenH,
                      bottomClearance,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: LayoutBuilder(
                        builder: (context, constraints) => _HubBody(
                          layout: layout,
                          wide: constraints.maxWidth >= _wideMinWidth,
                        ),
                      ),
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

class _HubBody extends ConsumerWidget {
  const _HubBody({required this.layout, required this.wide});

  final JogarHubLayout layout;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const JogarNextGameCard(),
        _PrimaryModes(layout: layout, wide: wide),
        const SizedBox(height: AppSpacing.sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            'MAIS JEITOS DE JOGAR',
            style: AppTypography.eyebrow.copyWith(
              color: colors.onSurfaceMuted,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        JogarMoreList(
          grid: wide,
          items: [for (final d in layout.more) _moreItem(context, ref, d)],
        ),
        SizedBox(height: wide ? _wideGap : _gap),
        JogarFavoritesStrip(
          wide: wide,
          onOpenAll: () => openJogarDestination(
            context,
            ref,
            JogarDestination.favoriteArenas,
          ),
        ),
      ],
    );
  }

  JogarMoreItem _moreItem(
    BuildContext context,
    WidgetRef ref,
    JogarDestination d,
  ) {
    final info = jogarDestinationInfo(d);
    return JogarMoreItem(
      key: Key('jogar-more-${d.name}'),
      title: info.title,
      description: wide ? info.description : info.shortDescription,
      icon: info.icon,
      accent: jogarDestinationAccent(context, d),
      onTap: () => openJogarDestination(context, ref, d),
    );
  }
}

/// Os quatro jeitos principais: dois com foto e dois compactos. Celular:
/// fotos empilhadas e compactos lado a lado. Tablet: grade 2×2.
class _PrimaryModes extends ConsumerWidget {
  const _PrimaryModes({required this.layout, required this.wide});

  final JogarHubLayout layout;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badges = ref.watch(jogarHubBadgesProvider);
    final sport = ref.watch(athleteProfileProvider).valueOrNull?.sport;
    final courtsArt = SportArtCatalog.assetFor(sport) ?? _courtsFallbackArt;
    final gap = wide ? _wideGap : _gap;

    Widget feature(JogarDestination d, double height) {
      final info = jogarDestinationInfo(d);
      final isCourts = d == JogarDestination.courts;
      return JogarFeatureCard(
        key: Key('jogar-door-${d.name}'),
        title: info.title,
        description: wide ? info.description : info.shortDescription,
        icon: info.icon,
        imageAsset: isCourts ? courtsArt : _tournamentsArt,
        height: height,
        badge: badges.of(d),
        highlighted: isCourts,
        largeTitle: wide,
        onTap: () => openJogarDestination(context, ref, d),
      );
    }

    Widget compact(JogarDestination d) {
      final info = jogarDestinationInfo(d);
      return JogarCompactCard(
        key: Key('jogar-door-${d.name}'),
        title: info.title,
        description: wide ? info.description : info.shortDescription,
        icon: info.icon,
        accent: jogarDestinationAccent(context, d),
        badge: badges.of(d),
        roomy: wide,
        onTap: () => openJogarDestination(context, ref, d),
      );
    }

    Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: a),
              SizedBox(width: gap),
              Expanded(child: b),
            ],
          ),
        );

    final courts = layout.featured.first;
    final tournaments = layout.featured.last;
    final compactRow = pair(
      compact(layout.compact.first),
      compact(layout.compact.last),
    );

    if (wide) {
      return Column(
        children: [
          pair(
            feature(courts, _wideFeatureHeight),
            feature(tournaments, _wideFeatureHeight),
          ),
          SizedBox(height: gap),
          compactRow,
        ],
      );
    }
    return Column(
      children: [
        feature(courts, _courtsHeight),
        SizedBox(height: gap),
        feature(tournaments, _tournamentsHeight),
        SizedBox(height: gap),
        compactRow,
      ],
    );
  }
}

/// Celular: a cidade em cima do título, como no protótipo. Tablet: o convite
/// em cima do título e a cidade numa pílula ao lado da busca.
class _JogarHeader extends ConsumerWidget {
  const _JogarHeader();

  static const _invite = 'ESCOLHA COMO VOCÊ QUER JOGAR';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final city =
        ref.watch(athleteProfileProvider).valueOrNull?.city.trim() ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideMinWidth;
        final showCityPill = wide && city.isNotEmpty;
        final eyebrow = wide || city.isEmpty ? _invite : city.toUpperCase();

        return Row(
          children: [
            const AthleteAccountButton(origin: 'jogar'),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.eyebrow.copyWith(
                      color: colors.brandText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Jogar',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: colors.onSurface,
                          letterSpacing: -0.5,
                        ),
                  ),
                ],
              ),
            ),
            if (showCityPill) ...[
              const SizedBox(width: AppSpacing.sm),
              _CityPill(city: city),
            ],
            const SizedBox(width: AppSpacing.sm),
            IconButton.filledTonal(
              key: const Key('jogar-search'),
              tooltip: 'Buscar quadra',
              onPressed: () => openJogarDestination(
                context,
                ref,
                JogarDestination.courts,
              ),
              style: IconButton.styleFrom(
                backgroundColor: colors.surfaceCard,
                foregroundColor: colors.onSurface,
              ),
              icon: const Icon(Icons.search_rounded, size: 20),
            ),
          ],
        );
      },
    );
  }
}

class _CityPill extends StatelessWidget {
  const _CityPill({required this.city});

  final String city;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: const Key('jogar-city'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on_rounded, size: 16, color: colors.brandText),
          const SizedBox(width: 4),
          Text(
            city,
            style: AppTypography.labelS.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
