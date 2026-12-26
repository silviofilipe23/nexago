import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_court_compact_side.dart';
import 'duel_court_geometry.dart';
import 'duel_court_labels.dart';
import 'duel_court_look.dart';
import 'duel_court_motion.dart';
import 'duel_court_painter.dart';
import 'duel_court_side.dart';
import 'duel_court_touch.dart';
import 'duel_palette.dart';

/// Tudo da quadra menos a bola: areia, atletas, metades tocáveis, rede e
/// rodapé, com a rede cedendo e as cores trocando sozinhas.
class DuelCourtScene extends StatelessWidget {
  const DuelCourtScene({
    super.key,
    required this.game,
    required this.settled,
    required this.isStill,
    required this.preview,
    required this.pressed,
    required this.onTapSide,
    required this.onPressedSide,
    required this.front,
  });

  final PredictionDuelGame game;

  /// As medidas com a rede já no lugar final.
  final DuelCourtGeometry settled;

  /// Animações do sistema desligadas.
  final bool isStill;

  /// O lado sob a bola puxada e o lado sob o dedo.
  final PredictionDuelSide? preview;
  final PredictionDuelSide? pressed;
  final ValueChanged<PredictionDuelSide> onTapSide;

  /// Nulo quando o dedo saiu.
  final ValueChanged<PredictionDuelSide?> onPressedSide;

  /// O que vai por cima da rede: a bola e a etiqueta dela.
  final List<Widget> front;

  Duration _time(Duration duration) => isStill ? Duration.zero : duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: settled.shift),
      duration: _time(DuelCourtMotion.net),
      curve: DuelCourtMotion.netCurve,
      builder: (context, shift, _) => _withLook(
        PredictionDuelSide.a,
        (lookA) => _withLook(
          PredictionDuelSide.b,
          (lookB) => _court(settled.withShift(shift), lookA, lookB),
        ),
      ),
    );
  }

  Widget _withLook(
    PredictionDuelSide side,
    Widget Function(DuelSideLook look) builder,
  ) {
    return TweenAnimationBuilder<DuelSideLook>(
      tween: DuelSideLookTween(
        end: DuelSideLook.of(
          game,
          side,
          isPreview: preview == side,
          isPressed: pressed == side,
        ),
      ),
      duration: _time(DuelCourtMotion.tone),
      curve: Curves.easeOut,
      builder: (context, look, _) => builder(look),
    );
  }

  Widget _court(
    DuelCourtGeometry geometry,
    DuelSideLook lookA,
    DuelSideLook lookB,
  ) {
    final tones = game.isFinal ? DuelPalette.gold : DuelPalette.sand;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: DuelGroundPainter(
              geometry: geometry,
              groundA: lookA.ground,
              groundB: lookB.ground,
              face: tones.face,
            ),
          ),
        ),
        _content(PredictionDuelSide.a, lookA, geometry),
        _touch(PredictionDuelSide.a),
        _content(PredictionDuelSide.b, lookB, geometry),
        _touch(PredictionDuelSide.b),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: DuelNetPainter(geometry: geometry, tape: tones.tape),
            ),
          ),
        ),
        if (game.isFinal) _footer(geometry),
        if (game.isLive) _liveTag(geometry),
        ...front,
      ],
    );
  }

  Widget _content(
    PredictionDuelSide side,
    DuelSideLook look,
    DuelCourtGeometry geometry,
  ) {
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: geometry.isCompact
              ? DuelCourtCompactSide(
                  team: game.team(side),
                  side: side,
                  isLive: game.isLive,
                  geometry: geometry,
                  look: look,
                )
              : DuelCourtSide(
                  team: game.team(side),
                  side: side,
                  isLive: game.isLive,
                  geometry: geometry,
                  look: look,
                ),
        ),
      ),
    );
  }

  Widget _touch(PredictionDuelSide side) {
    final isFar = side == PredictionDuelSide.a;
    return Positioned(
      left: 0,
      right: 0,
      top: isFar ? 0 : settled.netY,
      height: isFar ? settled.netY : settled.courtHeight - settled.netY,
      child: DuelSideTouch(
        team: game.team(side),
        isPicked: game.pick == side,
        onTap: () => onTapSide(side),
        onPressed: (isDown) => onPressedSide(isDown ? side : null),
      ),
    );
  }

  Widget _footer(DuelCourtGeometry geometry) {
    final edge = geometry.edgeAt(geometry.courtHeight);
    return Positioned(
      left: edge,
      right: edge,
      top: geometry.courtHeight,
      height: geometry.faceHeight,
      child: DuelFinalFooter(
        points: game.points,
        isShort: geometry.hasShortFooter,
      ),
    );
  }

  Widget _liveTag(DuelCourtGeometry geometry) {
    final lean = geometry.liveTagLean;
    return Positioned(
      left: 0,
      right: 0,
      top: geometry.netY - geometry.netHeight * (1 - lean),
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: Offset(0, -lean),
          child: Center(
            child: DuelLiveTag(
              scale: geometry.scale,
              isCompact: geometry.isCompact,
            ),
          ),
        ),
      ),
    );
  }
}
