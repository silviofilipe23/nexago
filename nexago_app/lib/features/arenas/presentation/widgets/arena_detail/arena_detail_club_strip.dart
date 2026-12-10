import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../domain/arena_club_providers.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/arena_detail_play_logic.dart';
import 'arena_detail_strip.dart';

/// Faixa do Clubinho no topo do perfil: a próxima sessão aberta (dia,
/// horário, preço e vagas). Tocar leva direto à sessão, onde o atleta entra
/// na lista. Nada aparece sem sessão futura.
class ArenaDetailClubStrip extends ConsumerWidget {
  const ArenaDetailClubStrip({
    super.key,
    required this.arenaId,
    required this.onOpen,
  });

  final String arenaId;
  final ValueChanged<ArenaClubSession> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(arenaUpcomingClubSessionsProvider(arenaId)).valueOrNull ??
        const <ArenaClubSession>[];
    if (sessions.isEmpty) return const SizedBox.shrink();

    final colors = context.themeColors;
    final next = sessions.first;
    final spots = clubSessionSpotsLabel(next);
    final detail =
        '${clubSessionStartLabel(next)} · ${clubSessionPriceLabel(next.priceReais)}';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ArenaDetailStrip(
        icon: Icons.groups_2_outlined,
        title: 'Clubinho',
        accent: spots,
        accentColor: next.isFull ? colors.live : colors.win,
        detail: detail,
        semanticsLabel:
            'Clubinho: ${clubSessionWhenLabel(next)}, '
            '${clubSessionPriceLabel(next.priceReais)}, $spots. '
            'Abrir o Clubinho',
        onTap: () => onOpen(next),
      ),
    );
  }
}
