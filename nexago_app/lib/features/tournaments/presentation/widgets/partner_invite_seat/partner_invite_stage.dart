import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_gauge.dart';
import '../registration_waiting_ring/waiting_ring_loop.dart';
import 'partner_invite_bed.dart';
import 'partner_invite_discs.dart';
import 'partner_invite_look.dart';

/// Quem convidou, o lugar vazio e o disco de quem foi convidado.
///
/// Arrastar o disco até o lugar aceita; tocar nele dá no mesmo. O gesto começa
/// só em cima do disco: no resto do palco o dedo rola a tela.
class PartnerInviteStageView extends StatefulWidget {
  const PartnerInviteStageView({
    super.key,
    required this.scene,
    required this.plan,
    required this.onAccept,
    required this.onInviter,
    required this.onInside,
  });

  final PartnerInviteScene scene;
  final PartnerInvitePlan plan;

  /// Aceita, ou leva a completar o perfil.
  final VoidCallback onAccept;
  final VoidCallback onInviter;

  /// O disco entrou ou saiu do lugar, na ponta do dedo.
  final ValueChanged<bool> onInside;

  @override
  State<PartnerInviteStageView> createState() => _PartnerInviteStageViewState();
}

class _PartnerInviteStageViewState extends State<PartnerInviteStageView> {
  final _board = GlobalKey();

  /// Onde o dedo pegou o disco, e onde ele está agora.
  Offset? _grab;
  Offset? _held;

  PartnerInviteScene get _scene => widget.scene;
  bool get _canAnswer => _scene.isInvite && !_scene.isBusy;
  bool get _canDrag => _canAnswer && !_scene.isBlocked;

  bool get _isInside => switch (_held) {
    final held? =>
      (held - PartnerInvitePlan.seat).distance < PartnerInvitePlan.magnet,
    null => false,
  };

  @override
  void didUpdateWidget(PartnerInviteStageView old) {
    super.didUpdateWidget(old);
    // O prazo pode acabar com o disco na mão.
    if (_held != null && !_canDrag) _held = _grab = null;
  }

  Offset _toBoard(Offset global) {
    final box = _board.currentContext?.findRenderObject();
    return box is RenderBox ? box.globalToLocal(global) : global;
  }

  void _start(DragStartDetails details) =>
      _grab = _toBoard(details.globalPosition);

  void _update(DragUpdateDetails details) {
    final grab = _grab;
    if (grab == null) return;
    final dock = widget.plan.dock;
    final moved = dock + _toBoard(details.globalPosition) - grab;
    _hold(
      Offset(
        moved.dx.clamp(60, 330),
        moved.dy.clamp(PartnerInvitePlan.inviter.dy - 68, dock.dy + 26),
      ),
    );
  }

  void _end(DragEndDetails _) {
    final isAccepted = _isInside;
    _cancel();
    if (isAccepted) widget.onAccept();
  }

  void _cancel() {
    _grab = null;
    _hold(null);
  }

  void _hold(Offset? held) {
    final wasInside = _isInside;
    setState(() => _held = held);
    if (wasInside == _isInside) return;
    if (_isInside) HapticFeedback.selectionClick();
    widget.onInside(_isInside);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    key: _board,
    width: PartnerInvitePlan.width,
    height: widget.plan.height,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(child: ExcludeSemantics(child: _decor(context))),
        ),
        _inviter(context),
        _invitee(context),
        if (_scene.isJoined)
          Positioned.fromRect(
            rect: Rect.fromCircle(center: PartnerInvitePlan.seal, radius: 22),
            child: const ExcludeSemantics(child: WaitingRingSeal()),
          ),
      ],
    ),
  );

  Widget _decor(BuildContext context) {
    final scene = _scene;
    final tone = PartnerInviteTone.of(scene, isInside: _isInside);
    final plate = scene.plate;
    final hasLane = scene.isInvite;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PartnerInviteBed(
          plan: widget.plan,
          tone: tone,
          plate: plate,
          isPlateLit: scene.isLow,
          hasLane: hasLane,
          isJoined: scene.isJoined,
        ),
        if (hasLane) _laneMark(),
        if (hasLane && !scene.isBlocked && _held == null) _hint(context),
        if (scene.isJoined) _loop(),
        if (!scene.isJoined && scene.stage != PartnerInviteStage.joining)
          _at(
            PartnerInvitePlan.seat,
            PartnerInvitePlan.seatSize,
            PartnerInviteWell(tone: tone, label: _wellLabel),
          ),
        if (plate != null) ...[
          Positioned.fill(
            child: WaitingRingGauge(
              lit: scene.isGone ? 0 : scene.time.lit,
              opening: PartnerInvitePlan.openingFor(plate),
              isLow: scene.isLow,
              track: PartnerInvitePlan.track,
            ),
          ),
          Positioned.fromRect(
            rect: PartnerInvitePlan.plate(plate),
            child: _plate(context, plate),
          ),
        ],
        if (scene.stage == PartnerInviteStage.joining)
          _at(
            PartnerInvitePlan.seat,
            PartnerInvitePlan.track.radius * 2 + 9,
            SpotSpinner(
              size: PartnerInvitePlan.track.radius * 2 + 9,
              stroke: 9,
              color: SpotPalette.of(context).text,
            ),
          ),
      ],
    );
  }

  String get _wellLabel => switch (_scene.stage) {
    PartnerInviteStage.gone => 'Lugar vazio',
    PartnerInviteStage.term => '',
    _ => _isInside ? 'Solte' : _scene.copy.seatLabel,
  };

  Widget _laneMark() {
    final from = PartnerInvitePlan.seat.dy + PartnerInvitePlan.dishSize / 2;
    final to = widget.plan.dock.dy - PartnerInvitePlan.dockBed / 2;
    final center = Offset(PartnerInvitePlan.seat.dx, (from + to) / 2);
    if (_scene.isBlocked) {
      return Positioned.fromRect(
        rect: Rect.fromCenter(
          center: center,
          width: PartnerInviteLock.size.width,
          height: PartnerInviteLock.size.height,
        ),
        child: const PartnerInviteLock(),
      );
    }
    if (_held != null) return const SizedBox();
    final count = ((to - from) / PartnerInviteChevrons.step).floor().clamp(
      1,
      3,
    );
    return Positioned.fromRect(
      rect: Rect.fromCenter(
        center: center,
        width: PartnerInvitePlan.laneWidth,
        height: PartnerInviteChevrons.step * count,
      ),
      child: PartnerInviteChevrons(count: count),
    );
  }

  Widget _hint(BuildContext context) => Positioned(
    left: PartnerInvitePlan.seat.dx - 72,
    top: widget.plan.hintTop,
    width: 144,
    child: PartnerSeatFitText(
      _scene.copy.dragHint,
      style: SpotText.sora(
        12.5,
        weight: FontWeight.w600,
        color: PartnerSeatLook.value(SpotPalette.of(context)),
        spacing: -0.2,
        line: 17,
      ),
    ),
  );

  Widget _loop() => Positioned.fill(
    child: Transform.rotate(
      angle: PartnerInvitePlan.joinedTurn,
      origin:
          PartnerInvitePlan.joinedBed.center -
          Offset(PartnerInvitePlan.width / 2, widget.plan.height / 2),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          WaitingRingLoop(
            from: PartnerInvitePlan.joinedLoopStart,
            to: PartnerInvitePlan.joinedLoop,
            size: Size(PartnerInvitePlan.width, widget.plan.height),
          ),
          Positioned.fromRect(
            rect: PartnerInvitePlan.joinedLoop,
            child: const WaitingRingWave(),
          ),
        ],
      ),
    ),
  );

  Widget _plate(BuildContext context, String plate) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: PartnerSeatFitText(
        plate,
        smallest: 0.6,
        style: SpotText.sora(
          PartnerInvitePlan.isLongPlate(plate) ? 13.5 : 19,
          weight: FontWeight.w800,
          color: _scene.isGone
              ? palette.support
              : _scene.isLow
              ? PartnerSeatLook.onAmber
              : palette.pending,
          spacing: -0.6,
          line: 24,
        ),
      ),
    );
  }

  static Widget _at(Offset center, double size, Widget child) =>
      Positioned.fromRect(
        rect: Rect.fromCenter(center: center, width: size, height: size),
        child: child,
      );

  Widget _inviter(BuildContext context) {
    final scene = _scene;
    final canOpen =
        scene.stage != PartnerInviteStage.joining && !scene.isJoined;
    return AnimatedPositioned.fromRect(
      rect: Rect.fromCenter(
        center: scene.isJoined
            ? PartnerInvitePlan.inviterJoined
            : PartnerInvitePlan.inviter,
        width: scene.isJoined
            ? PartnerInvitePlan.joinedSize
            : PartnerInvitePlan.inviterSize,
        height: scene.isJoined
            ? PartnerInvitePlan.joinedSize
            : PartnerInvitePlan.inviterSize,
      ),
      duration: SpotLook.motion(context, PartnerInviteLook.move),
      curve: SpotLook.curve,
      child: PartnerInviteHostDisc(
        seat: scene.inviter,
        tone: PartnerInviteTone.of(scene),
        onTap: canOpen && !scene.isBusy ? widget.onInviter : null,
        hasBadge: canOpen && scene.stage != PartnerInviteStage.term,
      ),
    );
  }

  Widget _invitee(BuildContext context) {
    final scene = _scene;
    final held = _held;
    final (center, size) = switch (scene.stage) {
      _ when held != null && !_isInside => (held, 118.0),
      _ when held != null => (
        PartnerInvitePlan.seat + (held - PartnerInvitePlan.seat) * 0.18,
        116.0,
      ),
      PartnerInviteStage.term => (const Offset(300, 310), 112.0),
      PartnerInviteStage.joining => (PartnerInvitePlan.seat, 116.0),
      PartnerInviteStage.joined => (
        PartnerInvitePlan.inviteeJoined,
        PartnerInvitePlan.joinedSize,
      ),
      _ => (widget.plan.dock, 112.0),
    };
    final isAway = scene.isGone || scene.stage == PartnerInviteStage.refusing;
    final follows = held != null && !_isInside;
    final duration = follows
        ? Duration.zero
        : SpotLook.motion(context, PartnerInviteLook.move);
    return AnimatedPositioned.fromRect(
      rect: Rect.fromCenter(center: center, width: size, height: size),
      duration: duration,
      curve: SpotLook.curve,
      child: IgnorePointer(
        ignoring: !_canAnswer,
        child: AnimatedOpacity(
          opacity: isAway ? 0 : 1,
          duration: duration,
          child: AnimatedRotation(
            turns: scene.stage == PartnerInviteStage.term ? 9 / 360 : 0,
            duration: duration,
            curve: SpotLook.curve,
            child: ExcludeSemantics(
              excluding: !_canAnswer,
              child: GestureDetector(
                key: const Key('partner-invite-disc'),
                onVerticalDragStart: _canDrag ? _start : null,
                onVerticalDragUpdate: _canDrag ? _update : null,
                onVerticalDragEnd: _canDrag ? _end : null,
                onVerticalDragCancel: _canDrag ? _cancel : null,
                child: PartnerInviteGuestDisc(
                  seat: scene.invitee,
                  tone: PartnerInviteTone.of(scene),
                  isLocked: scene.isBlocked,
                  isInvite: scene.isInvite,
                  label: scene.isBlocked
                      ? 'Seu disco. Complete o perfil para aceitar'
                      : 'Seu disco. Tocar ou arrastar até o lugar para '
                            '${scene.copy.needsUniform ? 'continuar' : 'aceitar'}',
                  onTap: widget.onAccept,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
