import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../friendly_match/domain/friendly_match_providers.dart';
import '../../../tournaments/presentation/widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import '../../domain/athlete_profile_providers.dart';
import '../../domain/athlete_shell_providers.dart';
import '../../domain/jogar/jogar_hub_badges_provider.dart';
import '../../domain/jogar/jogar_hub_logic.dart';
import '../../domain/jogar/jogar_next_game_provider.dart';
import '../../domain/sport_art_catalog.dart';
import 'jogar_destinations.dart';
import 'widgets/jogar_header.dart';
import 'widgets/jogar_look.dart';
import 'widgets/jogar_scroll_motion.dart';
import 'widgets/jogar_stage.dart';
import 'widgets/jogar_surface.dart';

/// A partir daqui o hub usa o layout de tablet (cards lado a lado).
const double _wideMinWidth = 600;

/// Abaixo disto a tela é baixa: celular deitado.
const double _shortMaxHeight = 480;

const _courtsFallbackArt = 'assets/images/sports/beach_tennis.webp';

/// Hub da aba Jogar (desenho "Imersiva"): a foto de Reservar quadra é o palco
/// do topo, com o próximo jogo em vidro, e o resto (Torneios, Clubinho e Bora
/// Jogar, "Mais jeitos de jogar", arenas favoritas) fica numa superfície que
/// rola por cima dele. Cada card abre uma tela que já existe; Reservar quadra
/// troca para o mapa dentro da própria aba.
class JogarHubPage extends ConsumerStatefulWidget {
  const JogarHubPage({super.key});

  @override
  ConsumerState<JogarHubPage> createState() => _JogarHubPageState();
}

class _JogarHubPageState extends ConsumerState<JogarHubPage> {
  late final ScrollController _scroll = ref
      .read(athleteShellScrollRegistryProvider)
      .controllerFor(athleteShellJogarTabIndex);
  late final JogarScrollMotion _motion = JogarScrollMotion(_scroll);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _openCourts() =>
      openJogarDestination(context, ref, JogarDestination.courts);

  @override
  Widget build(BuildContext context) {
    final friendlyMatchEnabled =
        ref.watch(friendlyMatchConfigProvider).valueOrNull?.enabled ?? false;
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final hasNextGame = ref.watch(jogarNextGameProvider) != null;
    final badges = ref.watch(jogarHubBadgesProvider);

    final layout = buildJogarHubLayout(
      friendlyMatchEnabled: friendlyMatchEnabled,
    );
    final courts = layout.featured.first;
    final courtsInfo = jogarDestinationInfo(courts);
    final courtsArt =
        SportArtCatalog.assetFor(profile?.sport) ?? _courtsFallbackArt;

    // O fundo aparece ao puxar a lista além do fim: segue a superfície.
    return ColoredBox(
      color: JogarLook.surfaceBase(context.themeColors),
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      child: GroupsDeckTextScale(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final frame = _HubFrame.of(context, constraints);
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    // Uma peça só: a superfície precisa pintar por cima do
                    // palco, que continua por baixo dos cantos dela.
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          JogarStage(
                            motion: _motion,
                            metrics: frame.header,
                            photoAsset: courtsArt,
                            title: courtsInfo.title,
                            description: courtsInfo.shortDescription,
                            badge: badges.of(courts),
                            hasNextGame: hasNextGame,
                            margins: frame.margins,
                            compact: frame.short,
                            onOpenCourts: _openCourts,
                          ),
                          JogarSurface(
                            layout: layout,
                            wide: frame.wide,
                            fallbackArt: courtsArt,
                            margins: frame.margins,
                            bottomClearance: frame.bottomClearance,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                JogarHeader(
                  motion: _motion,
                  metrics: frame.header,
                  city: profile?.city.trim() ?? '',
                  wide: frame.wide,
                  margins: frame.margins,
                  onSearch: _openCourts,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Medidas da tela que o palco, a superfície e o cabeçalho dividem. O fundo de
/// cada um vai de borda a borda; só o conteúdo respeita [margins].
class _HubFrame {
  const _HubFrame({
    required this.header,
    required this.margins,
    required this.wide,
    required this.short,
    required this.bottomClearance,
  });

  factory _HubFrame.of(BuildContext context, BoxConstraints constraints) {
    final padding = MediaQuery.paddingOf(context);
    final usable = constraints.maxWidth - padding.horizontal;
    final inset = NexaContentWidth.insetFor(usable);
    return _HubFrame(
      header: JogarHeaderMetrics(
        safeTop: padding.top,
        scaler: MediaQuery.textScalerOf(context).clamp(
          maxScaleFactor: JogarHeaderMetrics.maxTextScale,
        ),
      ),
      margins: EdgeInsets.only(
        left: padding.left + inset,
        right: padding.right + inset,
      ),
      wide: usable - 2 * inset - 2 * AppSpacing.screenH >= _wideMinWidth,
      short: constraints.maxHeight < _shortMaxHeight,
      bottomClearance: nexaBottomNavBarHeight(context) +
          MediaQuery.viewPaddingOf(context).bottom +
          AppSpacing.lg,
    );
  }

  final JogarHeaderMetrics header;
  final EdgeInsets margins;
  final bool wide;
  final bool short;
  final double bottomClearance;
}
