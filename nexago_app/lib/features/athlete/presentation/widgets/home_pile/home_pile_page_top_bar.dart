import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../messages/application/messages_providers.dart';
import '../../../domain/athlete_display_name.dart';
import '../../../domain/athlete_notifications_providers.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/gamification_providers.dart';
import '../../../domain/sand_rank/sand_rank_providers.dart';
import '../athlete_profile_avatar.dart';
import '../../sand_rank/widgets/sand_rank_avatar_frame.dart';
import '../athlete_home/athlete_account_sheet.dart';
import '../athlete_home/athlete_home_top_bar.dart';
import '../athlete_home/athlete_home_tour.dart';

/// XP de cada nível: enche o anel do avatar.
const int _xpPerLevel = 100;

/// O topo da Início com os dados do atleta: conta, mensagens e sino. Nada aqui
/// segura a pilha: sem o resumo de XP, o anel só fica vazio.
class HomePilePageTopBar extends ConsumerWidget {
  const HomePilePageTopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final xpInLevel = ref.watch(
      gamificationSummaryProvider.select(
        (summary) => summary.valueOrNull?.xpInCurrentLevel ?? 0,
      ),
    );
    return AthleteHomeTopBar(
      name: _firstName(
        profile != null ? athleteDisplayName(profile) : 'Atleta',
      ),
      xpProgress: xpInLevel / _xpPerLevel,
      // O avatar é a ÚNICA entrada para o perfil e os ajustes em todas as
      // cinco abas.
      avatar: AthleteHomeTourAnchor(
        target: AthleteHomeTourTarget.account,
        child: _AccountAvatar(
          initials: profile != null ? athleteInitials(profile) : '?',
          imageUrl: profile?.avatarUrl,
          sandRankEnabled:
              ref.watch(sandRankEnabledProvider).valueOrNull ?? false,
          sandRankFrameId: ref
              .watch(sandRankCosmeticsProvider)
              .valueOrNull
              ?.frameId,
        ),
      ),
      // Menu da conta: perfil, configurações e trocar papel. Avatar e saudação
      // são um alvo só, com a seta ⌄ dizendo que abre menu.
      onIdentityTap: () =>
          openAthleteAccountMenu(context, ref, origin: 'inicio'),
      identitySemanticLabel: athleteAccountMenuSemanticLabel,
      actions: _TopActions(
        unreadNotifications: ref.watch(athleteUnreadNotificationsCountProvider),
      ),
    );
  }
}

String _firstName(String displayName) {
  final first = displayName.trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? 'Atleta' : first;
}

/// Mensagens com os professores e sino: dois botões redondos, sem moldura.
class _TopActions extends ConsumerWidget {
  const _TopActions({required this.unreadNotifications});

  final int unreadNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadMessages = ref.watch(unreadMessagesCountProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TopActionButton(
          key: const Key('athlete-home-messages'),
          icon: Icons.chat_bubble_outline_rounded,
          iconSize: 20,
          semanticLabel: 'Mensagens',
          unreadCount: unreadMessages,
          onTap: () => context.pushNamed(AppRouteNames.athleteMessages),
        ),
        const SizedBox(width: 8),
        AthleteHomeTourAnchor(
          target: AthleteHomeTourTarget.notifications,
          child: _TopActionButton(
            key: const Key('athlete-home-notifications'),
            icon: Icons.notifications_outlined,
            iconSize: 22,
            semanticLabel: 'Notificações',
            unreadCount: unreadNotifications,
            onTap: () => context.pushNamed(AppRouteNames.athleteNotifications),
          ),
        ),
      ],
    );
  }
}

class _TopActionButton extends StatelessWidget {
  const _TopActionButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.semanticLabel,
    required this.unreadCount,
    required this.onTap,
  });

  final IconData icon;
  final double iconSize;
  final String semanticLabel;
  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.surfaceRaised,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: iconSize,
                color: colors.onSurface,
                semanticLabel: semanticLabel,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: _UnreadBadge(count: unreadCount),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contador de não lidas, com um anel da cor do fundo para descolar do botão.
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.brand,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: context.themeColors.canvas, width: 2),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: AppColors.black,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

/// Avatar do topo, com a moldura do Sand Rank quando ele está ligado. Sem o
/// escudo de nível no canto (pedido do dono): o nível já aparece no perfil e
/// na pílula de XP. O toque é do topo ([AthleteHomeTopBar.onIdentityTap]):
/// avatar e nome abrem o menu da conta juntos.
class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({
    required this.initials,
    required this.sandRankEnabled,
    this.imageUrl,
    this.sandRankFrameId,
  });

  static const double _avatarSize = 38;

  final String initials;
  final String? imageUrl;
  final bool sandRankEnabled;
  final String? sandRankFrameId;

  @override
  Widget build(BuildContext context) {
    final avatar = AthleteProfileAvatar(
      size: _avatarSize,
      initials: initials,
      imageUrl: imageUrl,
    );
    return KeyedSubtree(
      key: const Key('athlete-home-avatar'),
      child: sandRankEnabled
          ? SandRankAvatarFrame(
              frameId: sandRankFrameId,
              size: _avatarSize,
              child: avatar,
            )
          : avatar,
    );
  }
}
