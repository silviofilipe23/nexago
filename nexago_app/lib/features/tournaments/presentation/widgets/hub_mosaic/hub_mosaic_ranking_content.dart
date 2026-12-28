import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_ruler.dart';

/// Rótulo da temporada sobre o laranja: um tom abaixo da tinta.
const Color _seasonOnBrand = Color(0xFF431900);

const double _bottomPad = 14;
const double _rulerGap = 8;

TextStyle _seasonStyle(Color color) => AppTypography.mono(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      color: color,
      letterSpacing: 0.6,
      height: 1.4,
    );

/// Moldura comum: conteúdo à esquerda, régua à direita.
class _RankingFrame extends StatelessWidget {
  const _RankingFrame({
    required this.density,
    required this.content,
    this.ruler,
  });

  final HubMosaicDensity density;
  final Widget content;
  final Widget? ruler;

  @override
  Widget build(BuildContext context) {
    final ruler = this.ruler;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        density == HubMosaicDensity.compact ? 42 : 48,
        HubMosaicMetrics.tilePadH,
        _bottomPad,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: content),
          if (ruler != null) ...[
            const SizedBox(width: _rulerGap),
            SizedBox(width: HubMosaicRankingRuler.width, child: ruler),
          ],
        ],
      ),
    );
  }
}

/// "#12", os pontos e quanto falta para subir, em tinta escura no laranja.
class HubMosaicRankingPositionContent extends StatelessWidget {
  const HubMosaicRankingPositionContent({
    super.key,
    required this.view,
    required this.density,
  });

  final HubMosaicRankingPosition view;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final ink = HubMosaicPalette.of(context).onBrand;
    return _RankingFrame(
      density: density,
      ruler: view.canPromote || view.isLeader ? _ruler(ink) : null,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _position(ink)),
          if (view.canPromote) _MissingPoints(view: view, ink: ink),
        ],
      ),
    );
  }

  Widget _position(Color ink) {
    final numberHeight = density == HubMosaicDensity.compact ? 50.0 : 64.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            view.seasonLabel,
            maxLines: 1,
            style: _seasonStyle(_seasonOnBrand),
          ),
        ),
        const SizedBox(height: 4),
        // Encolhe com texto grande ou posição de três dígitos em vez de
        // empurrar os pontos.
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: numberHeight),
            child: FittedBox(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                // O "#" nasce com folga à esquerda; aqui ele encosta na margem.
                offset: const Offset(-4, 0),
                child: Text(
                  view.rankLabel,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.mono(
                    fontSize: 66,
                    fontWeight: FontWeight.w800,
                    color: ink,
                    letterSpacing: -6.5,
                    height: 64 / 66,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            view.pointsLabel,
            maxLines: 1,
            style: AppTypography.mono(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.6,
              height: 22 / 17,
            ).copyWith(wordSpacing: -4),
          ),
        ),
      ],
    );
  }

  Widget _ruler(Color ink) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (view.canPromote) ...[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              view.nextRankLabel,
              maxLines: 1,
              style: AppTypography.mono(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: ink,
                height: 14 / 11,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: HubMosaicRankingRuler(
            color: ink,
            fadedColor: ink.withValues(alpha: 0.36),
            progress: view.progress,
          ),
        ),
      ],
    );
  }
}

/// "faltam 160 pts / para a #11".
class _MissingPoints extends StatelessWidget {
  const _MissingPoints({required this.view, required this.ink});

  final HubMosaicRankingPosition view;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final strong = AppTypography.mono(
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: ink,
    ).copyWith(wordSpacing: -3);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${view.missingVerb} '),
            TextSpan(text: view.missingLabel, style: strong),
            const TextSpan(text: '\npara a '),
            TextSpan(text: view.nextRankLabel, style: strong),
          ],
        ),
        style: AppTypography.soraRegular(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
          letterSpacing: -0.2,
          height: 17 / 13,
        ),
      ),
    );
  }
}

/// Sem posição (ou carregando): a frase e a régua ainda sem marca.
class HubMosaicRankingMessageContent extends StatelessWidget {
  const HubMosaicRankingMessageContent({
    super.key,
    required this.view,
    required this.density,
  });

  final HubMosaicRankingMessage view;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final seasonLabel = view.seasonLabel;
    return _RankingFrame(
      density: density,
      ruler: HubMosaicRankingRuler(
        color: palette.inkMuted,
        fadedColor: palette.ink.withValues(alpha: 0.16),
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              view.message,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.ink,
                letterSpacing: -0.35,
                height: 18 / 14,
              ),
            ),
          ),
          if (seasonLabel != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                seasonLabel,
                maxLines: 1,
                style: _seasonStyle(palette.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}
