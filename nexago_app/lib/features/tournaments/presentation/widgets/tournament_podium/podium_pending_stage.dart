import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_avatars.dart';
import 'podium_beam.dart';
import 'podium_block.dart';
import 'podium_motion.dart';
import 'podium_names.dart';
import 'podium_palette.dart';
import 'podium_stage_metrics.dart';

/// Palco sem pódio ainda: um bloco largo com a frase na face e, quando já se
/// sabe quem está na final, as duas equipes em cima dele.
class PodiumPendingStage extends StatelessWidget {
  const PodiumPendingStage({
    super.key,
    required this.category,
    required this.size,
    required this.collapse,
    this.onOpenFinalist,
  });

  static const double _slab = 200;
  static const double _slabCollapsed = 52;
  static const double _bevel = 14;
  static const double _beamWidth = 440;
  static const double _beamOverlap = 12;
  static const double _beamBlur = 20;
  static const double _sideInset = 10;
  static const double _teamWidth = 175;
  static const double _versusBottom = 18;
  static const double _versusBottomCollapsed = -4;

  final PodiumCategoryView category;
  final Size size;
  final double collapse;
  final ValueChanged<PodiumFinalistView>? onOpenFinalist;

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final widthScale = size.width / PodiumStageMetrics.referenceWidth;
    final slab = PodiumStageMetrics.mix(_slab, _slabCollapsed, collapse);
    final finalists = category.finalists.take(2).toList(growable: false);
    final teamWidth = _teamWidth * widthScale;
    final inset = _sideInset * widthScale;
    final beam = palette.slabBeam;

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PodiumBeamPainter(
              center: size.width / 2,
              width: _beamWidth * widthScale,
              height: size.height - slab + _beamOverlap,
              color: beam.withValues(alpha: beam.a * (1 - collapse)),
              blurSigma: _beamBlur,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: slab,
          child: CustomPaint(
            painter: PodiumBlockPainter(
              face: palette.slabFace,
              faceLit: palette.slabFace,
              top: palette.slabTop,
              topLit: palette.slabTop,
              edge: palette.edge,
              contactShadow: palette.contactShadow,
              contactWidths: [
                for (final (i, finalist) in finalists.indexed)
                  (
                    _centerOf(i, inset, teamWidth) / size.width,
                    _Finalist.crowdWidthOf(finalist, size.width),
                  ),
              ],
              contactScale: PodiumStageMetrics.crowdScale(collapse),
              bevelLeft: _bevel,
              bevelRight: _bevel,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: PodiumStageMetrics.lidHeight),
              child: _SlabMessage(
                title: category.pendingTitle,
                message: category.pendingMessage,
                collapse: collapse,
                width: size.width - 2 * AppSpacing.screenH,
              ),
            ),
          ),
        ),
        for (final (i, finalist) in finalists.indexed)
          Positioned(
            left: _centerOf(i, inset, teamWidth) - teamWidth / 2,
            width: teamWidth,
            bottom: slab - PodiumStageMetrics.feetInset,
            child: PodiumEntrance(
              key: ValueKey('${category.categoryId}/${finalist.teamId}/$i'),
              duration: const Duration(milliseconds: 200),
              builder: (value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - value)),
                  child: child,
                ),
              ),
              child: _Finalist(
                finalist: finalist,
                stageWidth: size.width,
                width: teamWidth,
                collapse: collapse,
                order: i.toDouble(),
                onOpen: onOpenFinalist,
              ),
            ),
          ),
        if (finalists.length == 2)
          Positioned(
            left: 0,
            right: 0,
            bottom:
                slab +
                PodiumStageMetrics.mix(
                  _versusBottom,
                  _versusBottomCollapsed,
                  collapse,
                ),
            child: const _Versus(),
          ),
      ],
    );
  }

  double _centerOf(int index, double inset, double teamWidth) =>
      index == 0 ? inset + teamWidth / 2 : size.width - inset - teamWidth / 2;
}

class _Versus extends StatelessWidget {
  const _Versus();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Text(
        '×',
        textAlign: TextAlign.center,
        style: AppTypography.mono(
          fontSize: 24,
          color: PodiumPalette.of(context).softInk,
          height: 28 / 24,
        ),
      ),
    ),
  );
}

class _Finalist extends StatelessWidget {
  const _Finalist({
    required this.finalist,
    required this.stageWidth,
    required this.width,
    required this.collapse,
    required this.order,
    required this.onOpen,
  });

  static const double _pairSize = 84;
  static const double _gridSize = 54;
  static const double _nameGap = 12;
  static const double _slabFull = PodiumPendingStage._slab;

  final PodiumFinalistView finalist;
  final double stageWidth;
  final double width;
  final double collapse;
  final double order;
  final ValueChanged<PodiumFinalistView>? onOpen;

  static bool _isGrid(PodiumFinalistView finalist) =>
      finalist.athletes.length >= PodiumStepSizes.gridFrom;

  static double _avatarOf(PodiumFinalistView finalist, double stageWidth) =>
      (_isGrid(finalist) ? _gridSize : _pairSize) *
      PodiumStageMetrics.contentUnit(stageWidth);

  static double crowdWidthOf(PodiumFinalistView finalist, double stageWidth) =>
      PodiumAvatarGroup.widthOf(
        finalist.athletes.length,
        _avatarOf(finalist, stageWidth),
      );

  @override
  Widget build(BuildContext context) {
    final avatar = _avatarOf(finalist, stageWidth);
    final onOpen = this.onOpen;
    final canOpen = finalist.profileTeamId != null && onOpen != null;

    return PodiumPressable(
      semanticLabel: finalist.semanticLabel,
      order: order,
      onTap: canOpen ? () => onOpen(finalist) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PodiumNames(
            lines: finalist.nameLines,
            isViewer: finalist.isViewer,
            width: width,
            maxHeight:
                PodiumStageMetrics.fullFinalists -
                PodiumStageMetrics.topBarReserve -
                (_slabFull - PodiumStageMetrics.feetInset) -
                PodiumAvatarGroup.heightOf(finalist.athletes.length, avatar),
            fontSize: 19,
            lineHeight: 25,
            collapse: collapse,
            gap: _nameGap,
          ),
          PodiumAvatarGroup(
            athletes: finalist.athletes,
            size: avatar,
            initialsSize: _isGrid(finalist) ? 15 : 21,
            ring: PodiumPalette.of(context).avatarOutline,
            ringWidth: 1,
            scale: PodiumStageMetrics.crowdScale(collapse),
          ),
        ],
      ),
    );
  }
}

/// A frase na face. Encolhendo, a segunda linha se recolhe e fica o título.
class _SlabMessage extends StatelessWidget {
  const _SlabMessage({
    required this.title,
    required this.message,
    required this.collapse,
    required this.width,
  });

  static const double _titleSize = 32;
  static const double _titleSizeCollapsed = 18;

  final String title;
  final String message;
  final double collapse;
  final double width;

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final messageOpacity = PodiumStageMetrics.nameOpacity(collapse);

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: PodiumStageMetrics.mix(
                    _titleSize,
                    _titleSizeCollapsed,
                    collapse,
                  ),
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                  height: 1.25,
                  letterSpacing: -1 + collapse * 0.6,
                ),
              ),
              if (messageOpacity > 0 && message.isNotEmpty)
                Align(
                  heightFactor: messageOpacity,
                  child: Opacity(
                    opacity: messageOpacity,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.soraRegular(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: palette.slabSoftInk,
                          height: 20 / 13,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
