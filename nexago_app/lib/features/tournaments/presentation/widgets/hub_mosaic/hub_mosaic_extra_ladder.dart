import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/ladder/application/ladder_providers.dart';
import 'package:nexago_app/features/ladder/domain/ladder_labels.dart';
import 'package:nexago_app/features/ladder/domain/ladder_ranking.dart';
import 'package:nexago_app/features/ladder/presentation/widgets/ladder_hub_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

const String _defaultName = 'Ranking Escada';

/// Mais que isso, o menu de atalhos vira lista; o resto está em "Todos".
const int _maxLadderShortcuts = 3;

/// Peça do Ranking Escada: a posição grande e a rodada. Em mais de um
/// ranking, quantos são (o toque abre a lista).
class HubMosaicExtraLadder extends ConsumerWidget {
  const HubMosaicExtraLadder({super.key, required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myLaddersProvider).valueOrNull ?? const <MyLadder>[];
    final single = mine.length == 1 ? mine.single : null;
    final name = single?.ladder.name ?? _defaultName;
    final summary = switch (mine.length) {
      // A peça sai da grade no mesmo instante; não promete posição.
      0 => 'Grupos de 4, sobe e desce a cada rodada',
      1 => myLadderSummary(mine.single, day: ladderDayKeyLabel),
      final count => 'Você está em $count rankings',
    };
    final palette = HubMosaicPalette.of(context);
    return HubMosaicTile(
      key: LadderHubCard.cardKey,
      name: name,
      semanticsLabel: '$name. $summary',
      height: HubMosaicMetrics.extraTileHeight,
      accent: palette.orange,
      onTap: () => single == null
          ? context.pushNamed(AppRouteNames.ladders)
          : _openLadder(context, single),
      shortcuts: _shortcuts(context, mine),
      child: _LadderContent(
        name: name,
        summary: summary,
        position: single?.entry.position,
        wide: wide,
      ),
    );
  }

  static void _openLadder(BuildContext context, MyLadder my) =>
      context.pushNamed(
        AppRouteNames.ladderDetail,
        pathParameters: {'ladderId': my.ladder.id},
      );

  /// Campanha, prazos e lista moram na mesma tela: um atalho por ranking e a
  /// lista de todos.
  static List<HubMosaicShortcut> _shortcuts(
    BuildContext context,
    List<MyLadder> mine,
  ) =>
      [
        for (final my in mine.take(_maxLadderShortcuts))
          HubMosaicShortcut(
            label: mine.length == 1 ? 'Ver o ranking' : my.ladder.name,
            icon: Icons.stairs_outlined,
            value: my.entry.position == null ? null : '${my.entry.position}º',
            onTap: () => _openLadder(context, my),
          ),
        HubMosaicShortcut(
          label: 'Todos os rankings',
          icon: Icons.view_list_outlined,
          onTap: () => context.pushNamed(AppRouteNames.ladders),
        ),
      ];
}

class _LadderContent extends StatelessWidget {
  const _LadderContent({
    required this.name,
    required this.summary,
    required this.position,
    required this.wide,
  });

  final String name;
  final String summary;
  final int? position;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final position = this.position;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        HubMosaicMetrics.tilePadTop,
        HubMosaicMetrics.tilePadH,
        11,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset),
            child: wide
                ? HubMosaicTileTitle(
                    icon: Icons.stairs_outlined,
                    label: name,
                    iconColor: palette.orange,
                    textColor: palette.ink,
                  )
                : _NarrowTitle(name),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (position != null)
                    Flexible(child: _BigPosition(position))
                  else
                    const SizedBox.shrink(),
                  const SizedBox(width: 8),
                  _Steps(position: position),
                ],
              ),
            ),
          ),
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.inkMuted,
              letterSpacing: -0.3,
              height: 16 / 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Na meia largura o nome do ranking não divide a linha com o ícone: quem diz
/// "escada" é o desenho dos degraus.
class _NarrowTitle extends StatelessWidget {
  const _NarrowTitle(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: HubMosaicPalette.of(context).ink,
          letterSpacing: -0.4,
          height: 18 / 13,
        ),
      );
}

class _BigPosition extends StatelessWidget {
  const _BigPosition(this.position);

  final int position;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Text(
          '$positionº',
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(
            fontSize: 46,
            fontWeight: FontWeight.w800,
            color: HubMosaicPalette.of(context).ink,
            letterSpacing: -3,
            height: 40 / 46,
          ),
        ),
      );
}

/// Quatro degraus: o aceso é o da posição (4º no primeiro, 1º no último; do
/// 5º em diante, o primeiro).
class _Steps extends StatelessWidget {
  const _Steps({required this.position});

  final int? position;

  static const List<double> _heights = [12, 21, 30, 39];

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final position = this.position;
    final lit = position == null || position < 1
        ? -1
        : (_heights.length - position).clamp(0, _heights.length - 1);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < _heights.length; i++)
            Container(
              width: 11,
              height: _heights[i],
              margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
              decoration: BoxDecoration(
                color: i == lit
                    ? palette.brandFill
                    : palette.inkFaint.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
