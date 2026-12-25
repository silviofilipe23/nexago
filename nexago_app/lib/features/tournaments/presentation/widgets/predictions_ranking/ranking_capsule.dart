import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_enrolled/album_pressable.dart';
import 'ranking_avatar.dart';
import 'ranking_palette.dart';
import 'ranking_row_parts.dart';

/// A situação de quem olha, presa acima da ação. Sem [onTap] é só lida.
class RankingCapsule extends StatelessWidget {
  const RankingCapsule({super.key, required this.viewer, required this.onTap});

  static const double height = 64;
  static const double _avatarSize = 44;
  static const double _startPadding = 10;

  /// Sem rosto, o texto precisa de mais distância da curva.
  static const double _startPaddingNoFace = 24;
  static const double _endPadding = 18;
  static const double _gap = 10;
  static const double _pointsSize = 22;
  static const BoxShadow _shadow = BoxShadow(
    color: RankingPalette.scrim,
    offset: Offset(0, -4),
    blurRadius: 24,
  );
  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(height / 2),
  );

  final PredictionViewerCapsule viewer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final person = viewer.person;
    return AlbumPressable(
      semanticLabel: viewer.semanticLabel,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: RankingPalette.viewerRow,
          borderRadius: _radius,
          border: Border.all(color: RankingPalette.discOutline),
          boxShadow: const [_shadow],
        ),
        child: SizedBox(
          height: height,
          child: Padding(
            padding: EdgeInsets.only(
              left: person == null ? _startPaddingNoFace : _startPadding,
              right: _endPadding,
            ),
            child: Row(
              children: [
                if (person != null) ...[
                  RankingAvatar(person: person, size: _avatarSize),
                  const SizedBox(width: _gap),
                ],
                Expanded(child: _texts(context)),
                ..._points(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _texts(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _TitleLine(viewer: viewer),
      RankingRowSupport(viewer.detail, color: RankingPalette.viewerSoftInk),
    ],
  );

  List<Widget> _points() {
    final points = viewer.points;
    if (viewer.standing != PredictionViewerStanding.ranked || points == null) {
      return const [];
    }
    return [
      const SizedBox(width: _gap),
      RankingRowPoints(
        points: points,
        unit: viewer.pointsUnit ?? '',
        size: _pointsSize,
        unitColor: RankingPalette.viewerSoftInk,
      ),
    ];
  }
}

/// Título e movimento em uma linha. Quando os dois não cabem, o movimento cai
/// para a linha de baixo, que é cortada; o lugar encolhe antes de perder letra.
class _TitleLine extends StatelessWidget {
  const _TitleLine({required this.viewer});

  static const double _gap = 8;

  final PredictionViewerCapsule viewer;

  @override
  Widget build(BuildContext context) {
    final moveLabel = viewer.moveLabel;
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(RankingRowName.line),
      child: Wrap(
        spacing: _gap,
        clipBehavior: Clip.hardEdge,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RankingRowName(viewer.title, strong: true),
          ),
          if (moveLabel != null)
            RankingRowMove(delta: viewer.delta, label: moveLabel),
        ],
      ),
    );
  }
}
