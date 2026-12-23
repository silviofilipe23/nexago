import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_avatars.dart';
import 'podium_block.dart';
import 'podium_motion.dart';
import 'podium_names.dart';
import 'podium_ordinal.dart';
import 'podium_palette.dart';
import 'podium_stage_metrics.dart';

/// Um degrau: o bloco e, apoiados nele, os rostos e os nomes. Tudo é um botão
/// só, do nome à base.
class PodiumStepColumn extends StatelessWidget {
  const PodiumStepColumn({
    super.key,
    required this.step,
    required this.slot,
    required this.sizes,
    required this.width,
    required this.unit,
    required this.stageHeight,
    required this.collapse,
    required this.selected,
    required this.notchColor,
    required this.onTap,
  });

  /// Fresta entre blocos vizinhos: metade de cada lado.
  static const double _seam = 1;
  static const double _nameInset = 4;

  final PodiumStepView step;
  final PodiumStepSlot slot;
  final PodiumStepSizes sizes;
  final double width;

  /// Escala dos rostos em tela estreita.
  final double unit;

  /// Altura do palco inteiro: dela sai o teto dos nomes.
  final double stageHeight;
  final double collapse;
  final bool selected;
  final Color notchColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final avatar = sizes.avatar * unit;
    final count = step.athletes.length;
    final blockHeight = sizes.heightAt(collapse);
    final namesCeiling =
        stageHeight -
        PodiumStageMetrics.topBarReserve -
        (sizes.height - PodiumStageMetrics.feetInset) -
        PodiumAvatarGroup.heightOf(count, avatar);

    return PodiumPressable(
      semanticLabel: step.semanticLabel,
      selected: selected,
      order: step.place.toDouble(),
      onTap: onTap,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: _seam,
            right: _seam,
            bottom: 0,
            height: blockHeight,
            child: _Block(
              step: step,
              slot: slot,
              numeralSize: sizes.numeralAt(collapse),
              collapse: collapse,
              contactWidth: PodiumAvatarGroup.widthOf(count, avatar),
              selected: selected,
              notchColor: notchColor,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              bottom: blockHeight - PodiumStageMetrics.feetInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PodiumNames(
                  lines: step.nameLines,
                  isViewer: step.isViewer,
                  width: width - 2 * _nameInset,
                  maxHeight: namesCeiling,
                  fontSize: sizes.name,
                  lineHeight: sizes.nameLine,
                  collapse: collapse,
                ),
                PodiumAvatarGroup(
                  athletes: step.athletes,
                  size: avatar,
                  initialsSize: sizes.initials,
                  ring: palette.metal(step.place),
                  scale: PodiumStageMetrics.crowdScale(collapse),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.step,
    required this.slot,
    required this.numeralSize,
    required this.collapse,
    required this.contactWidth,
    required this.selected,
    required this.notchColor,
  });

  static const double _numeralTop = 30;
  static const double _numeralTopCollapsed = 22;
  static const double _numeralSideInset = 6;

  final PodiumStepView step;
  final PodiumStepSlot slot;
  final double numeralSize;
  final double collapse;
  final double contactWidth;
  final bool selected;
  final Color notchColor;

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final tones = palette.step(step.place);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: reduceMotion ? Duration.zero : AppMotion.base,
      curve: Curves.easeOut,
      builder: (_, lit, __) => CustomPaint(
        painter: PodiumBlockPainter(
          face: tones.face,
          faceLit: tones.faceLit,
          top: tones.top,
          topLit: tones.topLit,
          edge: palette.edge,
          contactShadow: palette.contactShadow,
          contactWidths: [(0.5, contactWidth)],
          contactScale: PodiumStageMetrics.crowdScale(collapse),
          bevelLeft: slot.bevelLeft,
          bevelRight: slot.bevelRight,
          lit: lit,
          notch: notchColor,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            _numeralSideInset,
            PodiumStageMetrics.mix(_numeralTop, _numeralTopCollapsed, collapse),
            _numeralSideInset,
            0,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: PodiumOrdinal(
              number: '${step.place}',
              fontSize: numeralSize,
              color: Color.lerp(tones.numeral, tones.numeralLit, lit)!,
            ),
          ),
        ),
      ),
    );
  }
}
