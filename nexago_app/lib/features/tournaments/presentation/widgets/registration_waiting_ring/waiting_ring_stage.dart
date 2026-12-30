import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_discs.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_spot/spot_well.dart';
import 'waiting_ring_bed.dart';
import 'waiting_ring_gauge.dart';
import 'waiting_ring_look.dart';
import 'waiting_ring_loop.dart';
import 'waiting_ring_scene.dart';

/// Os dois lugares: quem espera, e quem foi chamado dentro do anel do tempo.
///
/// Puxar o disco para fora do lugar pede para cancelar, como o "x" dele e o
/// botão do pé. Tudo é desenhado no tamanho de [WaitingRingPlan.size]; quem
/// usa a peça ajusta a escala.
class WaitingRingStageView extends StatefulWidget {
  const WaitingRingStageView({
    super.key,
    required this.scene,
    required this.plateLight,
    required this.isJoined,
    required this.onAskCancel,
    required this.onChooseAnother,
    required this.onReleasing,
  });

  final WaitingRingScene scene;
  final Color plateLight;

  /// O anel já fechou e abraçou os dois.
  final bool isJoined;
  final VoidCallback onAskCancel;
  final VoidCallback onChooseAnother;

  /// Soltar o disco agora pede para cancelar.
  final ValueChanged<bool> onReleasing;

  @override
  State<WaitingRingStageView> createState() => _WaitingRingStageViewState();
}

class _WaitingRingStageViewState extends State<WaitingRingStageView> {
  /// Quanto o dedo já levou o disco; `null` com ele no lugar.
  Offset? _pull;

  static const double _release = 64;

  WaitingRingScene get _scene => widget.scene;
  WaitingRingStage get _stage => _scene.copy.stage;
  bool get _isReleasing => (_pull?.distance ?? 0) > _release;
  bool get _canPull => _stage.isWaiting && !_scene.isPanelOpen;
  bool get _isOut => _pull != null || _scene.isConfirming;

  @override
  void didUpdateWidget(WaitingRingStageView old) {
    super.didUpdateWidget(old);
    // O aceite, a recusa ou a confirmação chegaram com o disco no dedo.
    if (!_canPull) _pull = null;
  }

  void _move(Offset delta) {
    final wasReleasing = _isReleasing;
    setState(() => _pull = (_pull ?? Offset.zero) + delta);
    if (_isReleasing != wasReleasing) widget.onReleasing(_isReleasing);
  }

  void _drop({required bool isCancelled}) {
    if (_pull == null) return;
    final shouldAsk = _isReleasing && !isCancelled;
    if (_isReleasing) widget.onReleasing(false);
    setState(() => _pull = null);
    if (shouldAsk) widget.onAskCancel();
  }

  @override
  Widget build(BuildContext context) {
    final guest = _stage.isGone ? _openSeat() : _guest(context);
    final gauge = _gauge();
    return SizedBox.fromSize(
      size: WaitingRingPlan.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: WaitingRingBed(
                light: widget.plateLight,
                plate: _plateRect,
                isPlateLit: _scene.isLow,
                isJoined: widget.isJoined,
              ),
            ),
          ),
          if (widget.isJoined) const Positioned.fill(child: WaitingRingLoop()),
          _athlete(context),
          // Fora do lugar, o disco passa por cima do anel.
          if (!_isOut) guest,
          Positioned.fill(
            key: const ValueKey('ring'),
            child: IgnorePointer(child: ExcludeSemantics(child: gauge)),
          ),
          if (_isOut && _pull == null) guest,
          if (_plateRect case final rect?) _plate(context, rect),
          if (_pull != null) guest,
          if (widget.isJoined) ...[
            Positioned.fromRect(
              rect: WaitingRingPlan.loop,
              child: const IgnorePointer(child: WaitingRingWave()),
            ),
            Positioned.fromRect(
              rect: WaitingRingPlan.seal,
              child: const ExcludeSemantics(child: WaitingRingSeal()),
            ),
          ],
        ],
      ),
    );
  }

  String? get _plateLabel => _scene.copy.plate;
  Rect? get _plateRect =>
      _plateLabel == null ? null : WaitingRingPlan.plate(_plateLabel);

  Widget? _gauge() {
    final time = _scene.copy.time;
    if (_stage.isWaiting && time != null) {
      return WaitingRingGauge(
        lit: time.lit,
        opening: WaitingRingPlan.openingFor(time.label),
        isLow: time.isLow,
        isDim: _isReleasing || _scene.isConfirming,
      );
    }
    if (_stage == WaitingRingStage.expired) {
      return WaitingRingGauge(
        key: const ValueKey('spent'),
        lit: 0,
        opening: WaitingRingPlan.openingFor(_plateLabel),
      );
    }
    if (!_stage.isAccepted || widget.isJoined || time == null) return null;
    return WaitingRingClosing(
      lit: time.lit,
      opening: WaitingRingPlan.openingFor(time.label),
    );
  }

  Widget _athlete(BuildContext context) => _moving(
    context,
    key: 'athlete',
    rect: widget.isJoined
        ? WaitingRingPlan.athleteJoined
        : WaitingRingPlan.athlete,
    child: Semantics(
      label: [_scene.athlete.name, 'você', ?_scene.copy.shareLabel].join(', '),
      image: true,
      excludeSemantics: true,
      child: _disc(_scene.athlete, light: _reflection),
    ),
  );

  /// A luz do lugar ao lado, na borda de quem espera.
  Color get _reflection {
    if (_stage.isAccepted) return WaitingRingLook.green;
    if (_stage.isGone) return AppColors.brand;
    return _scene.isLow ? const Color(0xFFE9DBB2) : PartnerSeatLook.amber;
  }

  Widget _guest(BuildContext context) {
    final pull = _pull;
    final rect = widget.isJoined
        ? WaitingRingPlan.guestJoined
        : pull != null
        ? WaitingRingPlan.guestHeld.shift(pull)
        : _scene.isConfirming
        ? WaitingRingPlan.guestLifted
        : WaitingRingPlan.guest;
    return _moving(
      context,
      key: 'guest',
      rect: rect,
      isInstant: pull != null,
      child: AnimatedRotation(
        turns: _scene.isConfirming ? WaitingRingPlan.liftedTurn : 0,
        duration: SpotLook.motion(context, WaitingRingLook.move),
        curve: SpotLook.curve,
        child: _pullable(_guestDisc(context)),
      ),
    );
  }

  /// O disco segue o dedo só para os lados: na vertical o gesto é da rolagem,
  /// mesmo começando em cima dele.
  Widget _pullable(Widget child) => GestureDetector(
    excludeFromSemantics: true,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragUpdate: _canPull ? (details) => _move(details.delta) : null,
    onHorizontalDragEnd: _canPull ? (_) => _drop(isCancelled: false) : null,
    onHorizontalDragCancel: _canPull ? () => _drop(isCancelled: true) : null,
    child: child,
  );

  Widget _guestDisc(BuildContext context) {
    final copy = _scene.copy;
    final disc = _disc(
      RegistrationSpotSeat(
        name: copy.guestName,
        initials: copy.guestInitials,
        photoUrl: _scene.guestPhotoUrl,
      ),
    );
    if (!_canPull) {
      return Semantics(
        label: _stage.isAccepted ? copy.guestJoined : copy.guestName,
        image: true,
        excludeSemantics: true,
        child: disc,
      );
    }
    return SpotPressable(
      key: const Key('waiting-ring-guest'),
      label: copy.guestRemoval,
      onTap: widget.onAskCancel,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          disc,
          if (_pull == null)
            Positioned(
              right: _badgeInset,
              top: _badgeInset,
              child: PartnerSeatBadge(
                size: _badge,
                color: const Color(0xFF2A2729),
                rim: SpotPalette.of(context).recess,
                rimWidth: 3.4,
                glyph: SpotGlyph.close,
                ink: PartnerSeatLook.onGraphite,
                stroke: 3.4,
                hasEdge: true,
              ),
            ),
        ],
      ),
    );
  }

  static const double _badge = 31.5;
  static const double _badgeInset = 14.6;

  Widget _openSeat() {
    final rect = _stage == WaitingRingStage.expired
        ? WaitingRingPlan.openInRing
        : WaitingRingPlan.open;
    return Positioned.fromRect(
      key: const ValueKey('open'),
      rect: rect,
      child: SpotEntrance(
        duration: SpotLook.merge,
        builder: (_, t, child) => Opacity(opacity: t, child: child),
        child: SpotPressable(
          key: const Key('waiting-ring-open'),
          label: 'Lugar aberto. ${WaitingRingCopy.chooseAnother}',
          onTap: widget.onChooseAnother,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SpotLitHole(cover: _scene.tournament.cover, size: rect.width),
              const SpotIcon(
                SpotGlyph.plus,
                size: 52,
                color: AppColors.white,
                stroke: 2.2,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _plate(BuildContext context, Rect rect) {
    final palette = SpotPalette.of(context);
    final isExpired = _stage == WaitingRingStage.expired;
    final color = _scene.isLow
        ? PartnerSeatLook.onAmber
        : isExpired
        ? PartnerSeatLook.value(palette)
        : palette.pending;
    final px = isExpired
        ? 18.0
        : WaitingRingPlan.isLongPlate(_plateLabel)
        ? 15.5
        : 21.0;
    return Positioned.fromRect(
      key: const ValueKey('plate'),
      rect: rect,
      child: IgnorePointer(
        child: Semantics(
          container: true,
          label: _scene.copy.plateSpoken,
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: PartnerSeatFitText(
                _plateLabel ?? '',
                smallest: 0.5,
                style: SpotText.sora(
                  px,
                  weight: FontWeight.w800,
                  color: color,
                  spacing: -0.7,
                  line: px + 5,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// O disco é desenhado em [_drawn] e encolhe inteiro.
  Widget _disc(RegistrationSpotSeat seat, {Color? light}) => FittedBox(
    child: SpotDisc(
      seat: seat,
      size: _drawn,
      isLitFromRight: light != null,
      light: light ?? AppColors.brand,
      hasEntrance: false,
      isFlat: widget.isJoined,
    ),
  );
  static const double _drawn = 128;

  Widget _moving(
    BuildContext context, {
    required String key,
    required Rect rect,
    required Widget child,
    bool isInstant = false,
  }) => AnimatedPositioned(
    key: ValueKey(key),
    duration: isInstant
        ? Duration.zero
        : SpotLook.motion(context, WaitingRingLook.move),
    curve: SpotLook.curve,
    left: rect.left,
    top: rect.top,
    width: rect.width,
    height: rect.height,
    child: child,
  );
}
