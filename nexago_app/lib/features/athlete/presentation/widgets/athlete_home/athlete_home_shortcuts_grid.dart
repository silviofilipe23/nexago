import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../athlete_training/application/athlete_training_providers.dart';
import '../../../../squad/application/squad_providers.dart';

/// Linha de atalhos da Home: Reservar, Ranking, Treinos, Meus torneios e —
/// para embaixador ou convidado do NexaSquad — Squad. O atalho com novidade
/// (contador > 0) ganha destaque laranja e o selo do contador.
class AthleteHomeShortcutsGrid extends ConsumerWidget {
  const AthleteHomeShortcutsGrid({
    super.key,
    required this.onReserveTap,
  });

  /// Aba Reservar do shell — atalho troca de aba em vez de empilhar rota.
  final VoidCallback onReserveTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainingBadge = ref.watch(athleteTrainingNewFeedbackCountProvider);
    // Mesma regra do card do Squad: só com o recurso ligado e para quem é
    // embaixador (abre o Squad) ou tem convite em aberto (abre o convite).
    final squad = ref.watch(squadEntryProvider);
    final squadInvite = squad.member == null ? squad.invite : null;
    final shortcuts = <_Shortcut>[
      _Shortcut(
        key: const Key('home-shortcut-reserve'),
        icon: Icons.add_circle_outline_rounded,
        label: 'Reservar',
        tone: AppColors.brand,
        filled: true,
        onTap: onReserveTap,
      ),
      _Shortcut(
        key: const Key('home-shortcut-ranking'),
        icon: Icons.leaderboard_outlined,
        label: 'Ranking',
        tone: AppColors.pending,
        onTap: () => context.pushNamed(AppRouteNames.athleteRanking),
      ),
      _Shortcut(
        key: const Key('home-shortcut-trainings'),
        icon: Icons.sports_rounded,
        label: 'Treinos',
        tone: AppColors.win,
        badge: trainingBadge,
        onTap: () => context.pushNamed(AppRouteNames.athleteTrainings),
      ),
      _Shortcut(
        key: const Key('home-shortcut-my-tournaments'),
        icon: Icons.confirmation_number_outlined,
        label: 'Meus torneios',
        tone: AppColors.invite,
        onTap: () => context.pushNamed(AppRouteNames.myTournaments),
      ),
      // "NexaSquad" (69px na Sora) não cabe no tile de 5 colunas.
      if (squad.member != null || squadInvite != null)
        _Shortcut(
          key: const Key('home-shortcut-squad'),
          icon: Icons.groups_rounded,
          label: 'Squad',
          tone: AppColors.squad,
          // Convite em aberto pede resposta: destaque e selo.
          badge: squadInvite != null ? 1 : 0,
          onTap: () => squadInvite != null
              ? context.pushNamed(
                  AppRouteNames.squadInvite,
                  pathParameters: {'inviteId': squadInvite.id},
                )
              : context.pushNamed(AppRouteNames.squad),
        ),
    ];

    // Cada atalho ocupa a coluna inteira: o primeiro encosta na margem
    // esquerda e o último na direita, alinhados com as outras seções.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < shortcuts.length; i++) ...[
          if (i > 0) const SizedBox(width: _shortcutGap),
          Expanded(child: _ShortcutTile(shortcut: shortcuts[i])),
        ],
      ],
    );
  }
}

class _Shortcut {
  const _Shortcut({
    required this.key,
    required this.icon,
    required this.label,
    required this.tone,
    required this.onTap,
    this.badge = 0,
    this.filled = false,
  });

  final Key key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  /// Cor da função: pinta o quadrado (translúcido) e o ícone.
  final Color tone;

  /// Quadrado cheio no tom: só a ação principal (Reservar).
  final bool filled;
}

/// Espaço entre os atalhos.
const double _shortcutGap = 8;

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.shortcut});

  /// Altura do quadrado colorido: a largura é a da coluna (62 com cinco
  /// atalhos, 80 com quatro numa tela de 390).
  static const double _tileHeight = 64;
  static const double _tileRadius = 20;

  final _Shortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final highlighted = shortcut.badge > 0;
    final iconColor =
        shortcut.filled ? AppColors.black : colors.readableTone(shortcut.tone);
    return Semantics(
      button: true,
      label: highlighted
          ? '${shortcut.label}, ${shortcut.badge} novidades'
          : shortcut.label,
      excludeSemantics: true,
      child: InkWell(
        key: shortcut.key,
        onTap: shortcut.onTap,
        borderRadius: BorderRadius.circular(_tileRadius),
        child: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // passthrough: o quadrado ocupa a largura da coluna; o selo
              // fica por cima, sem empurrar nada.
              Stack(
                clipBehavior: Clip.none,
                fit: StackFit.passthrough,
                children: [
                  Container(
                    height: _tileHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: shortcut.filled
                          ? shortcut.tone
                          : shortcut.tone.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(_tileRadius),
                    ),
                    child: Icon(shortcut.icon, size: 26, color: iconColor),
                  ),
                  if (highlighted)
                    Positioned(
                      top: -6,
                      right: -4,
                      child: _Badge(
                        key: Key(
                          '${(shortcut.key as ValueKey<String>).value}-badge',
                        ),
                        count: shortcut.badge,
                        ring: colors.canvas,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Coluna estreita (telas de 320px) cai de tamanho: "Reservar"
              // e "Torneios" medem ~52px a 11px na Sora.
              Text(
                shortcut.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.labelS.copyWith(
                  color: colors.onSurface,
                  fontSize: box.maxWidth < 56 ? 10 : 12,
                  height: 1.25,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({super.key, required this.count, required this.ring});

  final int count;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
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
        style: AppTypography.soraRegular(
          color: AppColors.black,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
