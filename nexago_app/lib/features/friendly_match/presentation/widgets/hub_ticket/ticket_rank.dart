import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../athlete/domain/sand_rank/sand_rank_catalog.dart';
import '../../../../athlete/domain/sand_rank/sand_rank_providers.dart';
import '../../../../athlete/presentation/sand_rank/widgets/sand_rank_emblem.dart';

/// Elo de [uid] ao lado do nome. É a única parte do bilhete que lê provider;
/// com o elo desligado, sem elo ou ainda carregando, não ocupa espaço.
class TicketRank extends ConsumerWidget {
  const TicketRank({super.key, required this.uid});

  static const double _size = 30;

  /// Altura no fluxo: o emblema passa da linha do nome sem empurrá-la.
  static const double _lineHeight = 22;

  /// A arte tem respiro em volta; o desenho a mostra um pouco maior.
  static const double _zoom = 1.26;

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(sandRankEnabledProvider).valueOrNull ?? false;
    if (!enabled) return const SizedBox.shrink();
    final rank = ref.watch(publicSandRankByUserIdProvider(uid)).valueOrNull;
    final trackIndex = rank?.rank?.trackIndex;
    if (trackIndex == null) return const SizedBox.shrink();
    final step = sandRankStepByTrackIndex(trackIndex);
    if (step == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: SizedBox(
        width: _size,
        height: _lineHeight,
        child: OverflowBox(
          maxHeight: _size,
          child: Transform.scale(
            scale: _zoom,
            child: SandRankEmblem(
              rankCode: step.rankCode,
              division: step.division,
              size: SandRankEmblemSize.small,
            ),
          ),
        ),
      ),
    );
  }
}
