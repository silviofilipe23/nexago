import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete_training/application/athlete_training_providers.dart';
import '../../../../squad/application/squad_providers.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_parts.dart';

/// Atalhos fixos no pé da Início: os mesmos destinos, condições e selos de
/// `AthleteHomeShortcutsGrid`. O laranja cheio agora é da ação do cartão da
/// pilha; aqui só o ícone de Reservar leva a cor.
class HomePileDock extends ConsumerWidget {
  const HomePileDock({super.key, required this.onReserveTap});

  /// Troca de aba em vez de empilhar rota.
  final VoidCallback onReserveTap;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shortcuts = _shortcuts(context, ref);
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: HomePileShelfMetrics.scalerOf(context)),
      child: NexaContentWidth(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HomePileShelfMetrics.sideInset,
          ),
          child: SizedBox(
            height: HomePileShelfMetrics.dockHeightOf(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: [
                for (final shortcut in shortcuts)
                  Expanded(
                    flex: shortcut.flex,
                    child: _ShortcutTile(shortcut: shortcut),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<_Shortcut> _shortcuts(BuildContext context, WidgetRef ref) {
    final squad = ref.watch(squadEntryProvider);
    final invite = squad.member == null ? squad.invite : null;
    return [
      _Shortcut(
        id: 'home-shortcut-reserve',
        icon: Icons.add_circle_outline_rounded,
        label: 'Reservar',
        isBrand: true,
        onTap: onReserveTap,
      ),
      _Shortcut(
        id: 'home-shortcut-ranking',
        icon: Icons.leaderboard_outlined,
        label: 'Ranking',
        onTap: () => context.pushNamed(AppRouteNames.athleteRanking),
      ),
      _Shortcut(
        id: 'home-shortcut-trainings',
        icon: Icons.sports_rounded,
        label: 'Treinos',
        badge: ref.watch(athleteTrainingNewFeedbackCountProvider),
        onTap: () => context.pushNamed(AppRouteNames.athleteTrainings),
      ),
      _Shortcut(
        id: 'home-shortcut-my-tournaments',
        icon: Icons.confirmation_number_outlined,
        label: 'Meus torneios',
        flex: 13,
        onTap: () => context.pushNamed(AppRouteNames.myTournaments),
      ),
      if (squad.member != null || invite != null)
        _Shortcut(
          id: 'home-shortcut-squad',
          icon: Icons.groups_rounded,
          label: 'Squad',
          // Convite em aberto pede resposta.
          badge: invite == null ? 0 : 1,
          onTap: () => invite == null
              ? context.pushNamed(AppRouteNames.squad)
              : context.pushNamed(
                  AppRouteNames.squadInvite,
                  pathParameters: {'inviteId': invite.id},
                ),
        ),
    ];
  }
}

@immutable
class _Shortcut {
  const _Shortcut({
    required this.id,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
    this.flex = 10,
    this.isBrand = false,
  });

  final String id;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final int flex;
  final bool isBrand;
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.shortcut});

  final _Shortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    final hasBadge = shortcut.badge > 0;
    return HomePileShelfPressable(
      key: Key(shortcut.id),
      semanticsLabel: hasBadge
          ? '${shortcut.label}, ${shortcut.badge} novidades'
          : shortcut.label,
      onTap: shortcut.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: tones.raised,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tones.edge),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    shortcut.icon,
                    size: 23,
                    color: shortcut.isBrand
                        ? tones.colors.brandText
                        : tones.ink,
                  ),
                  const SizedBox(height: 4),
                  // Uma linha sempre: na coluna estreita a letra cede.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      shortcut.label,
                      maxLines: 1,
                      style: homePileShelfText(
                        11.5,
                        line: 15,
                        color: tones.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasBadge)
            Positioned(
              top: -5,
              right: -3,
              child: _Badge(
                key: Key('${shortcut.id}-badge'),
                count: shortcut.badge,
                ring: tones.sheet,
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({super.key, required this.count, required this.ring});

  final int count;
  final Color ring;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 20),
    height: 20,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: ring, width: 2),
    ),
    child: Text(
      count > 9 ? '9+' : '$count',
      textScaler: TextScaler.noScaling,
      style: homePileShelfText(
        10,
        weight: FontWeight.w700,
        line: 10,
        color: AppColors.black,
      ),
    ),
  );
}
