import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/raffle_providers.dart';
import '../domain/raffle.dart';
import 'widgets/raffle_list_tile.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

/// `/sorteios`: os sorteios nexaGO abertos, encerrados e com resultado.
class RaffleListPage extends ConsumerWidget {
  const RaffleListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rafflesAsync = ref.watch(rafflesProvider);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PrizeDrawHeader(
              title: 'Sorteios nexaGO',
              subtitle: 'Prêmios para a comunidade de atletas',
              fallbackLocation: AppRoutes.discover,
            ),
            Expanded(
              child: NexaAsyncView<List<Raffle>>(
                value: rafflesAsync,
                onRetry: () => ref.invalidate(rafflesProvider),
                errorTitle: 'Não foi possível carregar',
                errorMessage: 'Não foi possível carregar os sorteios.',
                emptyWhen: (list) => list.isEmpty,
                empty: const AppEmptyView(
                  icon: Icons.card_giftcard_rounded,
                  title: 'Nenhum sorteio por aqui ainda',
                  subtitle:
                      'Quando a equipe nexaGO abrir um sorteio, ele '
                      'aparece nesta tela.',
                ),
                data: (raffles) => NexaReadableInset(builder: (context, inset) => ListView.separated(
                  padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 32),
                  itemCount: raffles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => RaffleListTile(
                    raffle: raffles[i],
                    onTap: () => context.pushNamed(
                      AppRouteNames.raffleDetail,
                      pathParameters: {'raffleId': raffles[i].id},
                    ),
                  ),
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
