import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/partner_invite_seat/partner_invite_copy.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_window.dart';
import 'partner_invite_ending_text.dart';
import 'partner_invite_info.dart';
import 'partner_invite_look.dart';
import 'partner_invite_shell.dart';
import 'partner_invite_stage.dart';

/// O que está em cima do tampo: o palco e os textos em volta dele. Rola quando
/// a tela é baixa ou a fonte é grande.
class PartnerInviteBoard extends StatelessWidget {
  const PartnerInviteBoard({
    super.key,
    required this.scene,
    required this.frame,
    required this.scroll,
    required this.onAccept,
    required this.onInviter,
    required this.onTournament,
    required this.onInside,
  });

  final PartnerInviteScene scene;
  final PartnerInviteFrame frame;
  final ScrollController scroll;
  final VoidCallback onAccept;
  final VoidCallback onInviter;
  final VoidCallback onTournament;
  final ValueChanged<bool> onInside;

  static const double _left = PartnerInvitePlan.infoLeft;

  /// Em tela alta o palco desce um pouco, sem ir ao meio.
  static const double _sink = 0.35;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = frame.scale;
      final available = box.maxHeight - WaitingRingWindow.fade;
      final plan = PartnerInvitePlan.forHeight(available / scale);
      final height = plan.height * scale;
      final isTerm = scene.stage == PartnerInviteStage.term;
      return WaitingRingWindow(
        controller: scroll,
        child: AnimatedPadding(
          duration: SpotLook.motion(context, PartnerInviteLook.move),
          curve: SpotLook.curve,
          padding: EdgeInsets.only(
            top: isTerm ? 0 : math.max(0, available - height) * _sink,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: height,
                  minWidth: frame.width,
                ),
                child: _words(context, height),
              ),
              Positioned(
                left: 0,
                top: 0,
                width: frame.width,
                height: height,
                child: _stage(context, plan),
              ),
              if (_title case final title?) _heading(context, title),
            ],
          ),
        ),
      );
    },
  );

  Widget _stage(BuildContext context, PartnerInvitePlan plan) {
    final scale = frame.scale;
    final isTerm = scene.stage == PartnerInviteStage.term;
    final peek = frame.termPeek / (PartnerInvitePlan.termPeek * scale);
    final fit = peek > 0 ? peek : 1.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: isTerm ? 1 : 0),
      duration: SpotLook.motion(context, PartnerInviteLook.move),
      curve: SpotLook.curve,
      builder: (_, t, child) {
        final small = PartnerInvitePlan.termScale * fit;
        // O palco encolhido fica no meio da largura, qualquer que seja o corte.
        final left =
            (PartnerInvitePlan.termShift.dx +
                PartnerInvitePlan.width *
                    PartnerInvitePlan.termScale *
                    (1 - fit) /
                    2) *
            scale;
        return Transform.translate(
          offset: Offset(
            left * t,
            PartnerInvitePlan.termShift.dy * scale * fit * t,
          ),
          child: Transform.scale(
            alignment: Alignment.topLeft,
            scale: 1 + (small - 1) * t,
            child: child,
          ),
        );
      },
      child: FittedBox(
        child: PartnerInviteStageView(
          scene: scene,
          plan: plan,
          onAccept: onAccept,
          onInviter: onInviter,
          onInside: onInside,
        ),
      ),
    );
  }

  String? get _title => switch (scene.stage) {
    PartnerInviteStage.invite ||
    PartnerInviteStage.refusing => scene.copy.title,
    PartnerInviteStage.gone => _gone.title,
    _ => null,
  };

  PartnerInviteGoneCopy get _gone =>
      scene.copy.gone(scene.goneReason ?? PartnerInviteGone.unavailable);

  Widget _heading(BuildContext context, String title) => Positioned(
    left: _left,
    right: SpotLook.margin,
    top: PartnerInvitePlan.titleTop * frame.scale,
    height: PartnerInvitePlan.titleHeight * frame.scale,
    child: _appear(
      ValueKey(title),
      Semantics(
        header: true,
        child: PartnerSeatFitText(
          title,
          alignment: Alignment.centerLeft,
          smallest: 0.6,
          style: SpotText.sora(
            36,
            weight: FontWeight.w800,
            color: SpotPalette.of(context).text,
            spacing: -1.5,
            line: 42,
          ),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context, double height) {
    final scale = frame.scale;
    return switch (scene.stage) {
      PartnerInviteStage.term => const SizedBox(),
      PartnerInviteStage.joining => _full(
        376 * scale,
        Semantics(
          liveRegion: true,
          child: Text(
            scene.copy.joiningLabel,
            textAlign: TextAlign.center,
            style: SpotText.sora(
              22,
              weight: FontWeight.w800,
              color: SpotPalette.of(context).text,
              spacing: -0.8,
              line: 28,
            ),
          ),
        ),
      ),
      PartnerInviteStage.joined => _full(298 * scale, switch (scene.ending) {
        final ending? => PartnerInviteEndingText(ending: ending),
        null => const SizedBox(),
      }),
      PartnerInviteStage.gone => _full(
        PartnerInvitePlan.infoTop * scale,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _narrow(_info),
            const SizedBox(height: 30),
            PartnerInviteGoneText(gone: _gone),
          ],
        ),
      ),
      PartnerInviteStage.invite ||
      PartnerInviteStage.refusing => _besideLane(height),
    };
  }

  /// A coluna ao lado da calha: o torneio em cima, a parte embaixo.
  Widget _besideLane(double height) {
    final top = PartnerInvitePlan.infoTop * frame.scale;
    return _full(
      top,
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: height - top),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _narrow(_info),
            ),
            Visibility(
              visible: scene.isInvite,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _narrow(
                _appear(
                  ValueKey((scene.error, scene.isBlocked)),
                  PartnerInviteShare(scene: scene),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget get _info =>
      PartnerInviteInfo(copy: scene.copy, onTournament: onTournament);

  Widget _narrow(Widget child) =>
      SizedBox(width: PartnerInvitePlan.infoWidth * frame.scale, child: child);

  Widget _full(double top, Widget child) => Padding(
    padding: EdgeInsets.fromLTRB(_left, top, _left, 0),
    child: _appear(ValueKey(scene.stage == PartnerInviteStage.joined), child),
  );

  static Widget _appear(Key key, Widget child) => SpotEntrance(
    key: key,
    duration: PartnerInviteLook.appear,
    builder: (_, t, child) => Opacity(opacity: t, child: child),
    child: child,
  );
}
