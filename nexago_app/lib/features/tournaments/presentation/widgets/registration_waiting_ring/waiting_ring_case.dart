import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_case_body.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_look.dart';
import 'waiting_ring_panels.dart';
import 'waiting_ring_scene.dart';
import 'waiting_ring_stage.dart';

/// O estojo da vaga esperando a resposta: a categoria, os dois lugares, os
/// nomes e, no pé, os passos, a confirmação de cancelar, o erro ou o desfecho.
///
/// É a mesma peça em todos os estados: ela só muda de altura.
class WaitingRingCase extends StatelessWidget {
  const WaitingRingCase({
    super.key,
    required this.scene,
    required this.actions,
    required this.width,
    required this.isJoined,
    required this.isReleasing,
    required this.onReleasing,
  });

  final WaitingRingScene scene;
  final WaitingRingActions actions;
  final double width;
  final bool isJoined;
  final bool isReleasing;
  final ValueChanged<bool> onReleasing;

  static const double _headTop = 14;
  static const double _headGap = 12;
  static const double _captionGap = 8;

  double get _scale => width / WaitingRingPlan.size.width;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'A vaga em ${scene.categoryName}',
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: PartnerSeatLook.maxTextScale,
      child: Builder(builder: _build),
    ),
  );

  Widget _build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final textScale = SpotLook.systemScale(context);
    final glow = isJoined ? width / 2 : WaitingRingPlan.seat.dx * _scale;
    final stageTop =
        _headTop + (_Head.nameLine + _Head.metaLine) * textScale + _headGap;
    return WaitingRingToneBuilder(
      tone: WaitingRingTone.of(
        palette,
        stage: scene.copy.stage,
        isLow: scene.isLow,
        isDim: scene.isConfirming || isReleasing,
        isJoined: isJoined,
      ),
      builder: (context, tone, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: SpotCaseBody(
              isLit: true,
              glowAt: glow / width * 2 - 1,
              glowY: stageTop + WaitingRingPlan.centerY * _scale,
              glow: tone.glow,
              edgeTop: tone.edgeTop,
              edge: tone.edge,
              aura: tone.aura,
              child: const SizedBox.expand(),
            ),
          ),
          // Por cima do corpo, que corta na borda: o disco sai do estojo.
          _content(context, tone.plate, textScale),
        ],
      ),
    );
  }

  /// Os nomes e o pé são pintados antes dos dois lugares, e a categoria também:
  /// o disco puxado passa por cima de tudo.
  Widget _content(BuildContext context, Color plateLight, double textScale) =>
      Column(
        verticalDirection: VerticalDirection.up,
        children: [
          Column(
            children: [
              const SizedBox(height: _captionGap),
              _Captions(
                scene: scene,
                width: width,
                scale: _scale,
                textScale: textScale,
                isJoined: isJoined,
              ),
              _Reshape(child: _foot()),
            ],
          ),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, _headTop, 20, _headGap),
                child: _Head(
                  name: scene.categoryName,
                  details: scene.tournament.details,
                  badge: scene.copy.stage.isWaiting ? scene.copy.badge : null,
                  textScale: textScale,
                ),
              ),
              _seats(plateLight),
            ],
          ),
        ],
      );

  Widget _seats(Color plateLight) => SizedBox(
    width: width,
    height: WaitingRingPlan.size.height * _scale,
    child: FittedBox(
      child: WaitingRingStageView(
        scene: scene,
        plateLight: plateLight,
        isJoined: isJoined,
        onAskCancel: actions.onAskCancel,
        onChooseAnother: actions.onChooseAnother,
        onReleasing: onReleasing,
      ),
    ),
  );

  Widget _foot() {
    if (scene.copy.stage.isGone) {
      return Padding(
        key: const ValueKey('gone'),
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
        child: WaitingRingGonePanel(
          copy: scene.copy,
          photoUrl: scene.guestPhotoUrl,
          onChooseAnother: actions.onChooseAnother,
        ),
      );
    }
    const inset = EdgeInsets.fromLTRB(14, 16, 14, 14);
    return switch (scene.panel) {
      WaitingRingPanel.confirm => Padding(
        key: const ValueKey('confirm'),
        padding: inset,
        child: WaitingRingConfirmPanel(
          scene: scene,
          onKeep: actions.onKeep,
          onCancel: actions.onCancel,
        ),
      ),
      WaitingRingPanel.error => Padding(
        key: const ValueKey('error'),
        padding: inset,
        child: WaitingRingErrorPanel(
          scene: scene,
          onKeep: actions.onKeep,
          onRetry: actions.onCancel,
        ),
      ),
      WaitingRingPanel.none => Padding(
        key: const ValueKey('steps'),
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 17),
        child: WaitingRingSteps(copy: scene.copy, isJoined: isJoined),
      ),
    };
  }
}

/// O pé muda de altura junto com o que está nele.
class _Reshape extends StatelessWidget {
  const _Reshape({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = SpotLook.motion(context, WaitingRingLook.move);
    // O [AnimatedSize] não aceita duração zero: avisa no meio do layout.
    if (duration == Duration.zero) return child;
    return AnimatedSize(
      duration: duration,
      curve: SpotLook.curve,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: child,
    );
  }
}

/// A categoria, a data e o lugar; à direita, o que já se sabe da vaga.
class _Head extends StatelessWidget {
  const _Head({
    required this.name,
    required this.details,
    required this.badge,
    required this.textScale,
  });

  final String name;
  final String details;
  final String? badge;
  final double textScale;

  static const double nameLine = 20;
  static const double metaLine = 17;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SizedBox(
      height: (nameLine + metaLine) * textScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: nameLine.toInt(),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: PartnerSeatFitText(
                    name,
                    alignment: Alignment.centerLeft,
                    style: SpotText.sora(
                      14,
                      color: palette.text,
                      spacing: -0.4,
                      line: nameLine,
                    ),
                  ),
                ),
                if (badge case final badge?)
                  Text(
                    badge,
                    maxLines: 1,
                    style: SpotText.sora(
                      12,
                      color: palette.pending,
                      spacing: -0.2,
                      line: nameLine,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: metaLine.toInt(),
            child: PartnerSeatFitText(
              details,
              alignment: Alignment.centerLeft,
              style: SpotText.sora(
                12,
                weight: FontWeight.w500,
                color: palette.support,
                spacing: -0.15,
                line: metaLine,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// O nome embaixo de cada lugar, com a parte de cada um.
class _Captions extends StatelessWidget {
  const _Captions({
    required this.scene,
    required this.width,
    required this.scale,
    required this.textScale,
    required this.isJoined,
  });

  final WaitingRingScene scene;
  final double width;
  final double scale;
  final double textScale;
  final bool isJoined;

  static const double _nameLine = 21;
  static const double _shareLine = 19;
  static const double _athleteWidth = 110;
  static const double _guestWidth = 170;
  static const double _longWidth = 196;
  static const int _longName = 16;
  static const double _edge = 8;

  @override
  Widget build(BuildContext context) {
    final guest = scene.copy.guestCaption;
    final isLong = guest.length > _longName;
    final share = scene.copy.shareLabel;
    final lines = _nameLine + (share == null ? 0 : _shareLine);
    return ExcludeSemantics(
      child: SizedBox(
        height: lines * textScale,
        child: Stack(
          children: [
            _slot(
              context,
              key: 'athlete',
              center: isJoined
                  ? WaitingRingPlan.athleteJoined
                  : WaitingRingPlan.athlete,
              slot: _athleteWidth,
              name: scene.athlete.name,
              px: 16,
              share: share,
            ),
            _slot(
              context,
              key: 'guest',
              center: isJoined
                  ? WaitingRingPlan.guestJoined
                  : WaitingRingPlan.guest,
              slot: isLong ? _longWidth : _guestWidth,
              name: guest,
              px: isLong ? 13 : 16,
              share: share,
            ),
          ],
        ),
      ),
    );
  }

  Widget _slot(
    BuildContext context, {
    required String key,
    required Rect center,
    required double slot,
    required String name,
    required double px,
    required String? share,
  }) {
    final palette = SpotPalette.of(context);
    final room = slot * scale;
    return AnimatedPositioned(
      key: ValueKey(key),
      duration: SpotLook.motion(context, WaitingRingLook.move),
      curve: SpotLook.curve,
      left: math.min(width - _edge - room, center.center.dx * scale - room / 2),
      top: 0,
      width: room,
      child: Column(
        children: [
          // O nome comprido encolhe sem subir o valor embaixo dele.
          SizedBox(
            height: _nameLine * textScale,
            child: PartnerSeatFitText(
              name,
              style: SpotText.sora(
                px,
                color: palette.text,
                spacing: -0.4,
                line: _nameLine,
              ),
            ),
          ),
          if (share != null)
            PartnerSeatFitText(
              share,
              style: SpotText.sora(
                14,
                weight: FontWeight.w600,
                color: PartnerSeatLook.value(palette),
                spacing: -0.35,
                line: _shareLine,
              ),
            ),
        ],
      ),
    );
  }
}
