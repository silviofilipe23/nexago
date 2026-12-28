import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/athlete/domain/athlete_discover_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_discover_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_athletes_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_avatar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_prepared_route.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

/// Peça "Atletas" do mosaico do Hub: até cinco rostos da prévia e quantos
/// estão online agora. Sem prévia, a descrição de sempre, na mesma altura.
class HubMosaicAthletesTile extends ConsumerStatefulWidget {
  const HubMosaicAthletesTile(
      {super.key, this.density = HubMosaicDensity.regular});

  final HubMosaicDensity density;

  @override
  ConsumerState<HubMosaicAthletesTile> createState() =>
      _HubMosaicAthletesTileState();
}

class _HubMosaicAthletesTileState extends ConsumerState<HubMosaicAthletesTile>
    with HubMosaicExtraSeen {
  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final view = HubMosaicAthletesView.from(
      wasSeen(context)
          ? ref.watch(competeHubAthletesPreviewProvider).valueOrNull
          : null,
    );
    return HubMosaicTile(
      name: 'Atletas',
      semanticsLabel: view.semanticsLabel,
      height: HubMosaicMetrics.smallHeight(widget.density),
      accent: palette.blue,
      onTap: _openDiscover,
      shortcuts: _shortcuts(),
      child: _AthletesContent(view: view, density: widget.density),
    );
  }

  void _openDiscover() => context.pushNamed(AppRouteNames.athleteDiscover);

  List<HubMosaicShortcut> _shortcuts() {
    final sameLevel = hubMosaicSameLevelFilters(
      ref.watch(athleteProfileProvider).valueOrNull,
    );
    return [
      HubMosaicShortcut(
        label: 'Procurando dupla',
        icon: Icons.person_add_alt_outlined,
        onTap: () => _openFiltered(
          const AthleteDiscoverFilters(lookingForPartnerOnly: true),
        ),
      ),
      if (sameLevel != null)
        HubMosaicShortcut(
          label: 'Do meu nível',
          icon: Icons.trending_up_rounded,
          onTap: () => _openFiltered(sameLevel),
        ),
      // A tela abre com o campo de busca no topo.
      HubMosaicShortcut(
        label: 'Buscar atleta',
        icon: Icons.search_rounded,
        onTap: _openDiscover,
      ),
    ];
  }

  /// Espera a primeira página: o filtro dispara a carga do catálogo inteiro,
  /// e a primeira página chegando depois cortaria a lista.
  void _openFiltered(AthleteDiscoverFilters filters) =>
      openHubMosaicPreparedRoute<AthleteDiscoverState>(
        context,
        routeName: AppRouteNames.athleteDiscover,
        provider: athleteDiscoverProvider,
        isReady: (state) => !state.isLoading,
        prepare: (container) => container
            .read(athleteDiscoverProvider.notifier)
            .applyFilters(filters),
      );
}

class _AthletesContent extends StatelessWidget {
  const _AthletesContent({required this.view, required this.density});

  final HubMosaicAthletesView view;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final compact = density == HubMosaicDensity.compact;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        HubMosaicMetrics.tilePadTop,
        HubMosaicMetrics.tilePadH,
        compact ? 7 : 11,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset),
            child: HubMosaicTileTitle(
              icon: Icons.people_outline_rounded,
              label: 'Atletas',
              iconColor: palette.blue,
              textColor: palette.ink,
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: view.isEmpty
                  ? HubMosaicExtraFittedText(
                      hubMosaicAthletesDescription,
                      style: _descriptionStyle(palette),
                    )
                  : HubMosaicAvatarStack(
                      density: density,
                      people: [for (final a in view.shown) _person(a)],
                    ),
            ),
          ),
          if (!view.isEmpty) ...[
            SizedBox(height: compact ? 2 : 7),
            _StatusLine(onlineCount: view.onlineCount),
          ],
        ],
      ),
    );
  }

  static HubMosaicPerson _person(CompeteHubAthletePreview athlete) =>
      HubMosaicPerson(
        initials: athlete.initials,
        color: athlete.avatarColor,
        imageUrl: athlete.avatarUrl,
        isOnline: athlete.isOnline,
      );
}

TextStyle _descriptionStyle(HubMosaicPalette palette) =>
    AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: palette.inkMuted,
      letterSpacing: -0.2,
      height: 16 / 12,
    );

/// "2 online agora", só quando há alguém; senão o convite de sempre.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.onlineCount});

  final int onlineCount;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final style = _descriptionStyle(palette);
    if (onlineCount <= 0) {
      return Text(
        hubMosaicAthletesShortDescription,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$onlineCount',
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: palette.online,
              height: 16 / 14,
            ),
          ),
          const TextSpan(text: ' online agora'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style.copyWith(color: palette.ink),
    );
  }
}
