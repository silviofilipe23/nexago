import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../tournaments/domain/tournament_discovery_providers.dart';
import '../application/prize_draw_providers.dart';
import '../domain/prize_draw.dart';
import '../domain/prize_draw_labels.dart';
import '../domain/prize_draw_results.dart';
import 'widgets/prize_draw_atoms.dart';
import 'widgets/prize_draw_header.dart';
import 'widgets/prize_draw_list_view.dart';
import 'widgets/prize_win_view.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

/// `/torneios/:tournamentId/brindes`: lista, ao vivo e "Você ganhou!" —
/// tudo derivado do doc do sorteio e da entrada do atleta, ao vivo.
class PrizeDrawPage extends ConsumerStatefulWidget {
  const PrizeDrawPage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  ConsumerState<PrizeDrawPage> createState() => _PrizeDrawPageState();
}

class _PrizeDrawPageState extends ConsumerState<PrizeDrawPage> {
  /// "Ver resultado do sorteio" troca a tela do prêmio pela lista.
  bool _showResults = false;
  Set<String> _busy = const {};

  String get _id => widget.tournamentId;

  Future<void> _join(List<String> prizeIds) async {
    if (prizeIds.isEmpty || prizeIds.any(_busy.contains)) return;
    setState(() => _busy = {..._busy, ...prizeIds});
    final feedback = await ref
        .read(prizeDrawActionsProvider)
        .join(tournamentId: _id, prizeIds: prizeIds);
    if (!mounted) return;
    setState(() => _busy = _busy.difference(prizeIds.toSet()));
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
  }

  Future<void> _leave(String prizeId) async {
    if (_busy.contains(prizeId)) return;
    setState(() => _busy = {..._busy, prizeId});
    final feedback = await ref
        .read(prizeDrawActionsProvider)
        .leave(tournamentId: _id, prizeId: prizeId);
    if (!mounted) return;
    setState(() => _busy = _busy.difference({prizeId}));
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
  }

  void _openRequirements(String prizeId) => context.pushNamed(
        AppRouteNames.tournamentPrizeDrawRequirements,
        pathParameters: {'tournamentId': _id, 'prizeId': prizeId},
      );

  void _openStory(String prizeId) => context.pushNamed(
        AppRouteNames.tournamentPrizeDrawStory,
        pathParameters: {'tournamentId': _id, 'prizeId': prizeId},
      );

  void _openCategories() => context.pushNamed(
        AppRouteNames.tournamentCategories,
        pathParameters: {'tournamentId': _id},
      );

  @override
  Widget build(BuildContext context) {
    final drawAsync = ref.watch(prizeDrawProvider(_id));
    final tournamentName =
        ref.watch(tournamentDetailProvider(_id)).valueOrNull?.name ?? '';
    final draw = drawAsync.valueOrNull;
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PrizeDrawHeader(
              title: 'Sorteio de brindes',
              subtitle: prizeDrawSubtitle(tournamentName, draw?.drawAt),
              fallbackLocation: AppRoutes.tournamentDetail.replaceAll(
                ':tournamentId',
                _id,
              ),
              trailing: draw?.status == PrizeDrawStatus.live
                  ? const PrizeTag(label: 'Ao vivo', tone: PrizeTagTone.live)
                  : null,
            ),
            Expanded(
              child: NexaAsyncView<PrizeDraw?>(
                value: drawAsync,
                onRetry: () => ref.invalidate(prizeDrawProvider(_id)),
                errorTitle: 'Não foi possível carregar',
                errorMessage: 'Não foi possível carregar o sorteio.',
                emptyWhen: (d) => d == null || d.publishedPrizes.isEmpty,
                empty: const AppEmptyView(
                  icon: Icons.card_giftcard_rounded,
                  title: 'Nenhum brinde por aqui ainda',
                  subtitle: 'Quando a organização publicar os brindes, eles '
                      'aparecem nesta tela.',
                ),
                data: (d) => _content(d!),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(PrizeDraw draw) {
    final entry = ref.watch(prizeDrawEntryProvider(_id)).valueOrNull;
    final win = standingWin(draw, entry);
    if (win != null && !_showResults) {
      return NexaReadableInset(
          builder: (context, inset) => ListView(
                padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 32),
                children: [
                  PrizeWinView(
                    win: win,
                    rules: draw.rules,
                    onShareStory: () => _openStory(win.prize.id),
                    onSeeResults: () => setState(() => _showResults = true),
                  ),
                ],
              ));
    }
    return PrizeDrawListView(
      draw: draw,
      entry: entry,
      isRegistered: ref.watch(prizeDrawIsRegisteredProvider(_id)),
      busyPrizeIds: _busy,
      callbacks: PrizeListCallbacks(
        onJoin: _join,
        onLeave: _leave,
        onOpenRequirements: _openRequirements,
        onOpenCategories: _openCategories,
        onOpenWin: () => setState(() => _showResults = false),
      ),
    );
  }
}
