import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/registration_waiting_ring/waiting_ring_time.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_recess.dart';
import '../../registration_spot/spot_text.dart';
import '../../registration_waiting_ring/waiting_ring_gauge.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';
import 'partner_swap_follow_data.dart';
import 'partner_swap_follow_pieces.dart';

/// Onde cada peça fica enquanto o convite não é respondido.
abstract final class PartnerSwapWaitPlan {
  PartnerSwapWaitPlan._();

  static const double height = 436;
  static const Offset ring = Offset(270, 248);
  static const double wellRadius = 103;
  static const double ringRadius = 87;

  static const Rect groove = Rect.fromLTWH(20, 72, 204, 108);
  static const Rect bar = Rect.fromLTWH(74, 108, 96, 36);
  static const Offset staying = Offset(74, 126);
  static const Offset leaving = Offset(170, 126);
  static const double disc = 92;

  static const double guest = 140;

  /// Fora do lugar, enquanto a tela pergunta se é para cancelar.
  static const Offset lifted = Offset(286, 258);
  static const double liftedSize = 128;
  static const double liftedTurn = 8 / 360;

  static const Rect unit = Rect.fromLTWH(20, 192, 144, 62);
  static const Rect guestName = Rect.fromLTWH(170, 366, 200, 62);
  static const Rect silence = Rect.fromLTWH(20, 310, 144, 104);

  static const double _plateTop = 316;
  static const double _plateHeight = 36;
  static const double _plateGap = 9;

  static double plateWidth(String label) => label.length > 9 ? 142 : 112;
  static Rect plate(String label) => Rect.fromLTWH(
    ring.dx - plateWidth(label) / 2,
    _plateTop,
    plateWidth(label),
    _plateHeight,
  );

  /// Meio ângulo da abertura que a plaquinha ocupa no anel.
  static double opening(String label) =>
      math.asin((plateWidth(label) / 2 + _plateGap) / ringRadius);
}

/// As peças da espera: quem segue por enquanto, e o convite com o prazo em
/// volta.
List<Widget> partnerSwapWaitPieces(
  PartnerSwapFollowData data, {
  required bool isConfirming,
  required VoidCallback? onPulled,
}) {
  final copy = data.copy;
  return [
    PartnerSwapFollowTitle(lines: [copy.waitingTitle]),
    const PartnerSwapGroove(
      key: PartnerSwapFollowKeys.groove,
      rect: PartnerSwapWaitPlan.groove,
    ),
    if (!copy.isTeam)
      const PartnerSwapBar(
        key: PartnerSwapFollowKeys.bar,
        rect: PartnerSwapWaitPlan.bar,
      ),
    ..._current(data),
    PartnerSwapCaption(
      name: copy.currentUnit,
      note: copy.currentNote,
      rect: PartnerSwapWaitPlan.unit,
      isLeading: true,
    ),
    if (!isConfirming) _Silence(copy: copy),
    ..._invite(data, isConfirming: isConfirming, onPulled: onPulled),
  ];
}

/// O convite no anel, com o prazo e o nome.
List<Widget> _invite(
  PartnerSwapFollowData data, {
  required bool isConfirming,
  required VoidCallback? onPulled,
}) {
  final time = WaitingRingTime.ofInvite(data.invite, data.now);
  return [
    const _Well(key: PartnerSwapFollowKeys.well),
    Positioned.fill(
      child: ExcludeSemantics(
        child: WaitingRingGauge(
          lit: time.lit,
          opening: PartnerSwapWaitPlan.opening(time.label),
          isLow: time.isLow,
          isDim: isConfirming,
          track: const WaitingRingTrack(
            center: PartnerSwapWaitPlan.ring,
            radius: PartnerSwapWaitPlan.ringRadius,
          ),
        ),
      ),
    ),
    PartnerSwapFollowDisc(
      key: PartnerSwapFollowKeys.entering,
      person: data.entering,
      center: isConfirming
          ? PartnerSwapWaitPlan.lifted
          : PartnerSwapWaitPlan.ring,
      size: isConfirming
          ? PartnerSwapWaitPlan.liftedSize
          : PartnerSwapWaitPlan.guest,
      turn: isConfirming ? PartnerSwapWaitPlan.liftedTurn : 0,
      onPulled: onPulled,
    ),
    _TimePlate(time: time),
    PartnerSwapCaption(
      name: data.entering.name,
      note: PartnerSwapCopy.viewedLabel(data.invite.viewedAt, data.now),
      rect: PartnerSwapWaitPlan.guestName,
    ),
  ];
}

/// Quem está na inscrição hoje, com a luz do anel na borda.
List<Widget> _current(PartnerSwapFollowData data) {
  final seats = partnerSwapCluster(
    data.staying.length,
    PartnerSwapWaitPlan.staying,
    PartnerSwapWaitPlan.disc,
  );
  return [
    for (final (index, seat) in seats.indexed)
      if (index < data.staying.length)
        PartnerSwapPiece(
          key: PartnerSwapFollowKeys.person(data.staying[index].userId),
          person: data.staying[index],
          center: seat.center,
          size: seat.size,
          light: PartnerSeatLook.amber,
        ),
    PartnerSwapFollowDisc(
      key: PartnerSwapFollowKeys.person(data.leaving.userId),
      person: data.leaving,
      center: PartnerSwapWaitPlan.leaving,
      size: PartnerSwapWaitPlan.disc,
      light: PartnerSeatLook.amber,
      lightFrom: const Alignment(-1.15, 0.03),
    ),
  ];
}

/// O encaixe do anel, com a luz do âmbar no fundo.
class _Well extends StatelessWidget {
  const _Well({super.key});

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: Rect.fromCircle(
      center: PartnerSwapWaitPlan.ring,
      radius: PartnerSwapWaitPlan.wellRadius,
    ),
    child: SpotRecess(
      radius: PartnerSwapWaitPlan.wellRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              PartnerSeatLook.amber.withValues(alpha: 0.24),
              PartnerSeatLook.amber.withValues(alpha: 0.04),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Quanto o convite ainda vale.
class _TimePlate extends StatelessWidget {
  const _TimePlate({required this.time});

  final WaitingRingTime time;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Positioned.fromRect(
      rect: PartnerSwapWaitPlan.plate(time.label),
      child: Semantics(
        container: true,
        label: 'O convite vale mais ${time.label}',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: time.isLow ? PartnerSeatLook.amber : palette.recess,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: palette.glassEdge),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                time.label,
                style: SpotText.sora(
                  21,
                  weight: FontWeight.w800,
                  color: time.isLow ? PartnerSeatLook.onAmber : palette.pending,
                  spacing: -0.9,
                  line: 26,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quem ainda não sabe da troca.
class _Silence extends StatelessWidget {
  const _Silence({required this.copy});

  final PartnerSwapCopy copy;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Positioned.fromRect(
      rect: PartnerSwapWaitPlan.silence,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: PartnerSwapWaitPlan.silence.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 7,
            children: [
              SpotIcon(
                SpotGlyph.bellOff,
                size: 21,
                color: palette.pending,
                stroke: 2.1,
              ),
              Text(
                copy.silence,
                style: SpotText.sora(
                  13,
                  weight: FontWeight.w500,
                  color: PartnerSwapLook.note(palette),
                  spacing: -0.2,
                  line: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
