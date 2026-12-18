import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../tournaments/presentation/widgets/compete_hub/compete_hub_wide_card.dart';
import '../../application/ladder_providers.dart';
import '../../domain/ladder_labels.dart';
import '../../domain/ladder_ranking.dart';

/// Entrada do Hub Competir para o Ranking Escada. Só aparece para quem está
/// num ranking em rascunho ou rodando; carregando, sem ranking ou com erro
/// não ocupa espaço.
class LadderHubCard extends ConsumerWidget {
  const LadderHubCard({super.key, this.bottomGap = 0});

  static const Key cardKey = Key('compete-hub-ladders');

  /// Respiro depois do card — só existe quando o card aparece.
  final double bottomGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myLaddersProvider).valueOrNull ?? const <MyLadder>[];
    if (mine.isEmpty) return const SizedBox.shrink();
    final single = mine.length == 1 ? mine.single : null;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: CompeteHubWideCard(
        key: cardKey,
        icon: Icons.stairs_outlined,
        title: single?.ladder.name ?? 'Ranking Escada',
        description: single == null
            ? 'Você está em ${mine.length} rankings'
            : myLadderSummary(single, day: ladderDayKeyLabel),
        onTap: () => single == null
            ? context.pushNamed(AppRouteNames.ladders)
            : context.pushNamed(
                AppRouteNames.ladderDetail,
                pathParameters: {'ladderId': single.ladder.id},
              ),
      ),
    );
  }
}
