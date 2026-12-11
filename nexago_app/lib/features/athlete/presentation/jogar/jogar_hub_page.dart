import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../../core/layout/nexa_content_width.dart';
import '../../../../core/layout/nexa_page_header.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../friendly_match/domain/friendly_match_providers.dart';
import '../../domain/athlete_shell_providers.dart';
import '../../domain/jogar/jogar_hub_logic.dart';
import '../widgets/athlete_home/athlete_account_sheet.dart';
import 'jogar_destinations.dart';
import 'widgets/jogar_door_card.dart';
import 'widgets/jogar_more_list.dart';
import 'widgets/jogar_next_game_card.dart';

/// Respiro entre as portas, nos dois eixos.
const double _wideGridMinWidth = 600;
const double _gridGap = AppSpacing.md;

/// Hub da aba Jogar (direção "B · Portas" do canvas "Hub Jogar —
/// protótipos"): o próximo jogo, quatro portas grandes e a lista "Mais jeitos
/// de jogar". Cada porta abre uma tela que já existe; Reservar quadra troca
/// para o mapa dentro da própria aba.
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
                    sliver: SliverList.list(
                      children: [
                        const JogarNextGameCard(),
                        _DoorGrid(doors: layout.doors),
                        const SizedBox(height: AppSpacing.sectionGap),
                        Text(
                          'Mais jeitos de jogar',
                          style: AppTypography.titleM.copyWith(
                            color: context.themeColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        JogarMoreList(
                          items: [
                            for (final d in layout.more)
                              _moreItem(context, ref, d),
                          ],
                        ),
                      ],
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

  JogarMoreItem _moreItem(
    BuildContext context,
    WidgetRef ref,
    JogarDestination d,
  ) {
    final info = jogarDestinationInfo(d);
    return JogarMoreItem(
      key: Key('jogar-more-${d.name}'),
      title: info.title,
      description: info.description,
      icon: info.icon,
      accent: jogarDestinationAccent(context, d),
      onTap: () => openJogarDestination(context, ref, d),
    );
  }
}

class _JogarHeader extends StatelessWidget {
  const _JogarHeader();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        const AthleteAccountButton(origin: 'jogar'),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Jogar',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: colors.onSurface,
                      letterSpacing: -0.5,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                'ESCOLHA COMO VOCÊ QUER JOGAR',
                style: AppTypography.eyebrow.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DoorGrid extends ConsumerWidget {
  const _DoorGrid({required this.doors});

  final List<JogarDestination> doors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(friendlyMatchPendingCountProvider);

    Widget door(JogarDestination d) {
      final info = jogarDestinationInfo(d);
      return Expanded(
        child: JogarDoorCard(
          key: Key('jogar-door-${d.name}'),
          title: info.title,
          description: info.description,
          icon: info.icon,
          accent: jogarDestinationAccent(context, d),
          badge: d == JogarDestination.boraJogar
              ? boraJogarBadgeLabel(pending)
              : null,
          onTap: () => openJogarDestination(context, ref, d),
        ),
      );
    }

    // Tablet: as quatro portas numa linha só, senão viram cartazes enormes.
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= _wideGridMinWidth ? 4 : 2;
        return Column(
          children: [
            for (var row = 0; row < doors.length; row += columns) ...[
              if (row > 0) const SizedBox(height: _gridGap),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: _gridGap),
                    if (row + col < doors.length)
                      door(doors[row + col])
                    else
                      const Spacer(),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
