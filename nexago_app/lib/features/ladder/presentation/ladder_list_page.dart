import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/nexa_card.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/ladder_providers.dart';
import '../domain/ladder_labels.dart';
import '../domain/ladder_ranking.dart';

/// `/ranking-escada`: os rankings em que o atleta está.
class LadderListPage extends ConsumerWidget {
  const LadderListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PrizeDrawHeader(
              title: 'Ranking Escada',
              subtitle: 'Grupos de 4, sobe e desce a cada rodada',
              fallbackLocation: AppRoutes.discover,
            ),
            Expanded(
              child: NexaAsyncView<List<MyLadder>>(
                value: ref.watch(myLaddersProvider),
                onRetry: () => ref.invalidate(activeLaddersProvider),
                errorMessage: 'Não foi possível carregar os rankings.',
                emptyWhen: (list) => list.isEmpty,
                empty: const AppEmptyView(
                  icon: Icons.stairs_outlined,
                  title: 'Você ainda não está num Ranking Escada',
                  subtitle: 'Quando o organizador incluir você na lista, o '
                      'ranking aparece aqui.',
                ),
                data: (list) => NexaReadableInset(
                  builder: (context, inset) => ListView.separated(
                    padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 32),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _LadderTile(my: list[i]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LadderTile extends StatelessWidget {
  const _LadderTile({required this.my});

  final MyLadder my;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ladder = my.ladder;
    return NexaCard(
      onTap: () => context.pushNamed(
        AppRouteNames.ladderDetail,
        pathParameters: {'ladderId': ladder.id},
      ),
      child: Row(
        children: [
          Icon(Icons.stairs_outlined, color: colors.brand),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ladder.name,
                  style: AppTypography.titleS.copyWith(color: colors.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  '${ladderSportLabel(ladder.sport)} · '
                  '${myLadderSummary(my, day: ladderDayKeyLabel)}',
                  style: AppTypography.bodyS
                      .copyWith(color: colors.onSurfaceMuted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
        ],
      ),
    );
  }
}
