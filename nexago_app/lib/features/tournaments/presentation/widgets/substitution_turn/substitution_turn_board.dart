import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../registration_spot/spot_glyph.dart';
import 'substitution_turn_band.dart';
import 'substitution_turn_bed.dart';
import 'substitution_turn_look.dart';
import 'substitution_turn_motion.dart';
import 'substitution_turn_piece.dart';
import 'substitution_turn_pieces.dart';
import 'substitution_turn_staying.dart';
import 'substitution_turn_tongue.dart';

/// O palco: a dupla de agora em cima, quem pode entrar embaixo e a peça que
/// gira entre os dois.
///
/// Desenhado em [SubstitutionTurnPlan]; quem usa escala o conjunto.
class SubstitutionTurnBoard extends StatelessWidget {
  const SubstitutionTurnBoard({
    super.key,
    required this.scene,
    required this.motion,
    required this.isDone,
    required this.extra,
    required this.outY,
    required this.canScroll,
    required this.onProfile,
    required this.onAnother,
  });

  final SubstitutionTurnScene scene;
  final SubstitutionTurnMotion motion;

  /// A troca vale e a peça já parou.
  final bool isDone;

  /// Quanto o encaixe do texto cresce com a fonte do aparelho.
  final double extra;

  /// A altura da linha do aviso, aonde vai quem sai.
  final double outY;

  /// A tela rola: o arraste na vertical é dela.
  final bool canScroll;
  final ValueChanged<SubstitutionTurnPerson> onProfile;
  final VoidCallback onAnother;

  static double heightFor({required bool isDone, required double extra}) =>
      isDone
      ? SubstitutionTurnPlan.doneHeight
      : math.max(
          SubstitutionTurnPlan.height,
          SubstitutionTurnPlan.tongue.bottom + extra + 6,
        );

  bool get _isWaiting => scene.stage.isWaiting;
  bool get _isTurning => motion.isTurning;

  /// Lugar aberto ou fechado no fim da peça.
  bool get _isEnded => scene.stage.isEnded;
  bool get _isFresh => scene.progress.hasSeenAccept;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned.fill(child: SubstitutionTurnBed()),
      if (!isDone) ..._under(),
      _band(),
      if (isDone && _isFresh)
        Positioned.fromRect(
          rect: SubstitutionTurnPlan.band,
          child: const SubstitutionTurnWave(
            duration: SubstitutionTurnLook.wave,
            color: SubstitutionTurnLook.green,
            width: 3,
          ),
        ),
      Positioned.fill(
        child: substitutionTurnOrdered(
          2,
          SubstitutionTurnStaying(
            cast: scene.cast,
            isWaiting: _isWaiting,
            onProfile: onProfile,
          ),
        ),
      ),
      Positioned.fill(
        child: SubstitutionTurnPiece(
          scene: scene,
          motion: motion,
          isDone: isDone,
          outY: outY,
          canScroll: canScroll,
          onProfile: onProfile,
          onAnother: onAnother,
        ),
      ),
      ..._tags(),
      _bandLabel(),
      if (!isDone && !_isTurning) _axis(),
      if (!isDone) ..._texts(),
      if (isDone)
        Positioned.fromRect(
          rect: Rect.fromCenter(
            center: SubstitutionTurnPlan.seal,
            width: SubstitutionTurnPlan.sealSize,
            height: SubstitutionTurnPlan.sealSize,
          ),
          child: SubstitutionTurnSeal(isFresh: _isFresh),
        ),
    ],
  );

  AnimatedBuilder _frame(Widget Function() builder) =>
      AnimatedBuilder(animation: motion.frames, builder: (_, _) => builder());

  /// O encaixe do prazo, com a luz do anel.
  List<Widget> _under() => [
    Positioned.fill(
      child: _frame(
        () => Opacity(
          opacity: 1 - motion.leaving,
          child: RepaintBoundary(
            child: SubstitutionTurnRecess(isLit: _isWaiting, extra: extra),
          ),
        ),
      ),
    ),
  ];

  SubstitutionTurnBandKind get _bandKind => isDone
      ? SubstitutionTurnBandKind.done
      : motion.isPreviewing && motion.isTurned
      ? SubstitutionTurnBandKind.preview
      : SubstitutionTurnBandKind.now;

  Widget _band() => Positioned.fromRect(
    rect: SubstitutionTurnPlan.band,
    child: _frame(
      () => Opacity(
        opacity: 1 - 0.7 * SubstitutionTurnPlan.tilt(motion.angle),
        child: SubstitutionTurnBand(kind: _bandKind),
      ),
    ),
  );

  Widget _bandLabel() => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: const Offset(
        SubstitutionTurnPlan.width / 2,
        SubstitutionTurnPlan.bandLabelY,
      ),
      width: SubstitutionTurnBandLabel.size.width,
      height: SubstitutionTurnBandLabel.size.height,
    ),
    child: _frame(
      () => SubstitutionTurnBandLabel(
        kind: _bandKind,
        name: scene.copy.band.name,
        tail: isDone || _isEnded ? scene.copy.band.tail : 'AGORA',
      ),
    ),
  );

  // ── plaquinhas, eixo e textos ────────────────────────────────────────────

  static const double _tagDrop = 61;

  List<Widget> _tags() {
    final copy = scene.copy;
    Widget tag(Offset disc, double drop, double opacity, Widget child) =>
        Opacity(
          opacity: opacity.clamp(0, 1),
          child: SubstitutionTurnAt(
            center: disc.translate(0, drop),
            size: SubstitutionTurnTag.size,
            child: child,
          ),
        );
    final leaving = SubstitutionTurnTag(
      copy.leavingPlate,
      glyph: _isWaiting ? SpotGlyph.forward : null,
    );
    final incoming = SubstitutionTurnTag(
      copy.incomingPlate,
      glyph: _isWaiting ? SpotGlyph.up : null,
      isIncoming: _isWaiting,
    );
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: _frame(() {
            final angle = motion.angle;
            final share = (angle / 180).clamp(0.0, 1.0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                tag(
                  SubstitutionTurnPlan.staying,
                  scene.cast.staying.length > 1 ? _tagDrop + 8 : _tagDrop,
                  1,
                  SubstitutionTurnTag(copy.stayingPlate),
                ),
                if (!isDone)
                  tag(
                    SubstitutionTurnPlan.armSeat(angle, isIncoming: false).at,
                    _tagDrop,
                    1 - motion.leaving * 3,
                    leaving,
                  ),
                tag(
                  SubstitutionTurnPlan.armSeat(angle, isIncoming: true).at,
                  _isWaiting
                      ? substitutionTurnMix(45, _tagDrop, share)
                      : _tagDrop,
                  1 - motion.away * 4,
                  incoming,
                ),
              ],
            );
          }),
        ),
      ),
    ];
  }

  Widget _axis() {
    const size = SubstitutionTurnAxis.size;
    final knob = size.height / 2;
    return Positioned(
      left: SubstitutionTurnPlan.axis.dx + knob - size.width,
      top: SubstitutionTurnPlan.axis.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: substitutionTurnOrdered(
        6,
        _frame(
          () => SubstitutionTurnAxis(
            isLocked: !_isWaiting,
            label: 'Prévia: ver ${scene.copy.previewTitle}',
            turn: _isWaiting ? motion.angle * math.pi / 180 : 0,
            isLabelShown: motion.angle < 15 || motion.angle > 165,
            onTap: () {
              HapticFeedback.selectionClick();
              motion.togglePreview();
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _texts() {
    const place = SubstitutionTurnPlan.tongueText;
    Widget at(Widget Function() frame) => Positioned(
      left: place.left,
      top: place.top,
      width: place.width,
      height: place.height + extra,
      child: IgnorePointer(
        child: substitutionTurnOrdered(
          1,
          // Um texto que quebra a mais encolhe em vez de passar do encaixe.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: _isEnded ? Alignment.bottomLeft : Alignment.centerLeft,
            child: SizedBox(width: place.width, child: _frame(frame)),
          ),
        ),
      ),
    );
    final status = SubstitutionTurnStatusText(scene: scene);
    final preview = SubstitutionTurnPreviewText(title: scene.copy.previewTitle);
    return [
      at(
        () => Opacity(
          opacity:
              (_isEnded ? motion.away * 2 - 1 : 1 - motion.angle.abs() / 50)
                  .clamp(0, 1),
          child: status,
        ),
      ),
      if (_isWaiting)
        at(
          () => motion.isPreviewing || motion.angle > 0
              ? Opacity(
                  opacity: ((motion.angle - 120) / 50).clamp(0, 1),
                  child: preview,
                )
              : const SizedBox.shrink(),
        ),
    ];
  }
}
