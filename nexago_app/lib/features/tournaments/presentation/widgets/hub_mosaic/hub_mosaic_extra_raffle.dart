import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/raffle/application/raffle_providers.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/presentation/widgets/raffle_hub_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';

const String _name = 'Sorteio nexaGO';

/// Mais que isso, o menu de atalhos vira lista; o resto está em "Todos".
const int _maxRaffleShortcuts = 3;

/// O que a peça escreve: o sorteio aberto ou, se há vários, quantos são.
({String headline, String? detail}) hubMosaicRaffleCopy(List<Raffle> open) {
  if (open.length != 1) {
    return open.isEmpty
        ? (headline: _name, detail: null)
        : (
            headline: '${open.length} sorteios abertos',
            detail: 'para atletas',
          );
  }
  final raffle = open.single;
  return (
    headline: raffle.title,
    detail: switch (raffle.entryMode) {
      RaffleEntryMode.everyone => 'todo mundo concorre, sem inscrição',
      RaffleEntryMode.selected => 'só para atletas escolhidos pela equipe',
      RaffleEntryMode.signup => null,
    },
  );
}

/// Peça do sorteio nexaGO: um bilhete dourado, na largura inteira.
class HubMosaicExtraRaffle extends ConsumerWidget {
  const HubMosaicExtraRaffle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openRafflesProvider);
    final copy = hubMosaicRaffleCopy(open);
    final detail = copy.detail;
    final palette = HubMosaicPalette.of(context);
    void openAll() => context.pushNamed(AppRouteNames.raffles);
    return HubMosaicTile(
      key: RaffleHubCard.cardKey,
      name: _name,
      semanticsLabel:
          '$_name. ${copy.headline}${detail == null ? '' : ', $detail'}',
      height: HubMosaicMetrics.raffleTileHeight,
      color: HubMosaicExtraFills.raffle,
      accent: palette.gold,
      moreColor: palette.onBrand,
      onTap: () =>
          open.length == 1 ? _openRaffle(context, open.single) : openAll(),
      shortcuts: [
        for (final raffle in open.take(_maxRaffleShortcuts))
          HubMosaicShortcut(
            label: open.length == 1 ? 'Ver o sorteio' : raffle.title,
            icon: Icons.card_giftcard_rounded,
            onTap: () => _openRaffle(context, raffle),
          ),
        HubMosaicShortcut(
          label: 'Todos os sorteios',
          icon: Icons.view_list_outlined,
          onTap: openAll,
        ),
      ],
      child: CustomPaint(
        painter: _TicketPainter(notch: context.themeColors.canvas),
        child: Row(
          children: [
            SizedBox(
              width: _TicketPainter.stubWidth,
              child: Icon(
                Icons.card_giftcard_rounded,
                size: 34,
                color: palette.onBrand,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _RaffleText(headline: copy.headline, detail: detail),
            ),
          ],
        ),
      ),
    );
  }

  static void _openRaffle(BuildContext context, Raffle raffle) =>
      context.pushNamed(
        AppRouteNames.raffleDetail,
        pathParameters: {'raffleId': raffle.id},
      );
}

class _RaffleText extends StatelessWidget {
  const _RaffleText({required this.headline, required this.detail});

  final String headline;
  final String? detail;

  /// Até a borda dos três pontos; o detalhe passa por baixo deles.
  static const double _moreInset = 40;

  @override
  Widget build(BuildContext context) {
    final small = AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: HubMosaicExtraFills.onRaffleMuted,
      letterSpacing: -0.2,
      height: 16 / 12,
    );
    final detail = this.detail;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: _moreInset),
          child: Text(
            _name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: small,
          ),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.only(right: _moreInset),
            child: HubMosaicExtraFittedText(
              headline,
              maxLines: detail == null ? 2 : 1,
              style: AppTypography.soraRegular(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: HubMosaicPalette.of(context).onBrand,
                letterSpacing: -0.6,
                height: 22 / 17,
              ),
            ),
          ),
        ),
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ),
      ],
    );
  }
}

/// O picote do bilhete: linha tracejada e meia-lua em cima e embaixo, na cor
/// da tela.
class _TicketPainter extends CustomPainter {
  const _TicketPainter({required this.notch});

  final Color notch;

  static const double stubWidth = 76;
  static const double _notchRadius = 9;
  static const double _dash = 4;
  static const double _dashGap = 3;
  static const Color _dashColor = Color(0x6B0A0A0A);

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = _dashColor
      ..strokeWidth = 2;
    final end = size.height - _notchRadius - _dashGap;
    for (var y = _notchRadius + _dashGap; y < end; y += _dash + _dashGap) {
      canvas.drawLine(
        Offset(stubWidth, y),
        Offset(stubWidth, (y + _dash).clamp(0, end)),
        line,
      );
    }
    final hole = Paint()..color = notch;
    canvas
      ..drawCircle(const Offset(stubWidth, 0), _notchRadius, hole)
      ..drawCircle(Offset(stubWidth, size.height), _notchRadius, hole);
  }

  @override
  bool shouldRepaint(_TicketPainter old) => old.notch != notch;
}
