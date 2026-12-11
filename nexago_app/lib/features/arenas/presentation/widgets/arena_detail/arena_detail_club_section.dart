import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_club_providers.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/arena_detail_play_logic.dart';
import 'arena_detail_play_sections.dart';

/// Seção "Clubinho" no detalhe da arena: próximas sessões abertas, cada uma
/// com dia e horário, preço por atleta, vagas e "Entrar na lista". Não
/// renderiza nada quando a arena não tem sessões futuras.
class ArenaDetailClubSection extends ConsumerWidget {
  const ArenaDetailClubSection({
    super.key,
    required this.arenaId,
    this.topSpacing = 28,
  });

  final String arenaId;

  /// Espaço acima do título; a aba do perfil usa o vão dela.
  final double topSpacing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(arenaUpcomingClubSessionsProvider(arenaId)).valueOrNull ??
            const <ArenaClubSession>[];
    if (sessions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: topSpacing),
        const ArenaDetailPlaySectionTitle('Clubinho'),
        const SizedBox(height: 8),
        for (var i = 0; i < sessions.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          ClubSessionCard(session: sessions[i]),
        ],
      ],
    );
  }
}

/// Uma sessão de Clubinho: quando, preço, vagas e "Entrar na lista".
class ClubSessionCard extends StatelessWidget {
  const ClubSessionCard({
    super.key,
    required this.session,
    this.showPlace = false,
  });

  final ArenaClubSession session;

  /// Mostra o nome do clubinho e da arena (fora do detalhe da arena).
  final bool showPlace;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isFull = session.isFull;
    void open() => context.pushNamed(
          AppRouteNames.clubSession,
          pathParameters: {'sessionId': session.id},
        );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: arenaDetailPlayCardDecoration(
            context,
            borderColor: AppColors.brand.withValues(alpha: 0.22),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showPlace) ...[
                        Text(
                          '${session.clubName} · ${session.arenaName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.brandText,
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],
                      Text(
                        clubSessionWhenLabel(session),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${clubSessionPriceLabel(session.priceReais)} por atleta',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        clubSessionSpotsLabel(session),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isFull ? colors.live : colors.win,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: open,
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isFull ? colors.surfaceRaised : AppColors.brand,
                    foregroundColor:
                        isFull ? colors.onSurface : AppColors.black,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    isFull ? 'Ver lista' : 'Entrar na lista',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
