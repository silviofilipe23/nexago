import 'package:flutter/material.dart';

import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../../domain/substitution_journey_logic.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_waiting_ring/waiting_ring_look.dart';
import '../partner_swap_pieces.dart';
import 'partner_swap_follow_data.dart';
import 'partner_swap_follow_pieces.dart';

/// Onde cada peça fica com o convite respondido, vencido ou cancelado.
abstract final class PartnerSwapOutcomePlan {
  PartnerSwapOutcomePlan._();

  static const double doneHeight = 406;
  static const double restHeight = 366;

  static const Rect groove = Rect.fromLTWH(36, 142, 318, 168);
  static const Rect bar = Rect.fromLTWH(120, 200, 150, 52);
  static const Offset seal = Offset(195, 308);
  static const double sealSize = 48;

  static const Offset left = Offset(120, 226);
  static const Offset middle = Offset(195, 226);
  static const Offset right = Offset(270, 226);
  static const double doneDisc = 148;
  static const double restDisc = 140;

  /// Para onde vai quem saiu.
  static const Offset gone = Offset(440, 72);
  static const double goneTurn = 20 / 360;

  /// Quem foi convidado e não entrou.
  static const Offset out = Offset(336, 68);
  static const double outDisc = 68;
  static const double outOpacity = 0.55;
  static final Rect outWell = Rect.fromCircle(center: out, radius: 41);
  static const Offset outPlate = Offset(334, 108);

  static Rect _caption(double x, double top, double width) =>
      Rect.fromLTWH(x - width / 2, top, width, 32);

  /// No aceite, entre a borda e o selo.
  static final Rect doneLeft = _caption(120, 324, 102);
  static final Rect doneTeam = _caption(104, 324, 134);
  static final Rect doneRight = _caption(270, 324, 102);
  static final Rect doneAlone = _caption(195, 336, 200);

  static final Rect restLeft = _caption(120, 312, 140);
  static final Rect restRight = _caption(270, 312, 140);
}

/// Quem joga agora, com o laço verde em volta.
List<Widget> partnerSwapDonePieces(PartnerSwapFollowData data) {
  final copy = data.copy;
  // Quem deu o próprio lugar pode não ter mais a inscrição para mostrar.
  final isAlone = copy.staying.isEmpty;
  return [
    PartnerSwapFollowTitle(lines: copy.doneTitle, size: 36),
    const PartnerSwapGroove(
      key: PartnerSwapFollowKeys.groove,
      rect: PartnerSwapOutcomePlan.groove,
    ),
    const _Loop(),
    if (!copy.isTeam && !isAlone)
      const PartnerSwapBar(
        key: PartnerSwapFollowKeys.bar,
        rect: PartnerSwapOutcomePlan.bar,
        isDone: true,
      ),
    ..._seated(copy.staying, PartnerSwapOutcomePlan.doneDisc),
    PartnerSwapFollowDisc(
      key: PartnerSwapFollowKeys.person(data.leaving.userId),
      person: data.leaving,
      center: PartnerSwapOutcomePlan.gone,
      size: PartnerSwapOutcomePlan.outDisc,
      turn: PartnerSwapOutcomePlan.goneTurn,
      opacity: 0,
    ),
    PartnerSwapFollowDisc(
      key: PartnerSwapFollowKeys.entering,
      person: data.entering,
      center: isAlone
          ? PartnerSwapOutcomePlan.middle
          : PartnerSwapOutcomePlan.right,
      size: PartnerSwapOutcomePlan.doneDisc,
      light: WaitingRingLook.green,
      lightFrom: const Alignment(0.95, -0.55),
    ),
    const _Seal(),
    ..._doneNames(data, isAlone: isAlone),
  ];
}

List<Widget> _doneNames(PartnerSwapFollowData data, {required bool isAlone}) {
  final copy = data.copy;
  return [
    if (!isAlone)
      PartnerSwapCaption(
        name: copy.stayingLabel,
        rect: copy.isTeam
            ? PartnerSwapOutcomePlan.doneTeam
            : PartnerSwapOutcomePlan.doneLeft,
      ),
    PartnerSwapCaption(
      name: data.entering.firstName,
      rect: isAlone
          ? PartnerSwapOutcomePlan.doneAlone
          : PartnerSwapOutcomePlan.doneRight,
    ),
  ];
}

/// Tudo como estava, e o convite fora do lugar.
List<Widget> partnerSwapRestPieces(PartnerSwapFollowData data) {
  final copy = data.copy;
  return [
    PartnerSwapFollowTitle(lines: partnerSwapRestTitle(data), width: 262),
    const PartnerSwapGroove(
      key: PartnerSwapFollowKeys.groove,
      rect: PartnerSwapOutcomePlan.groove,
    ),
    if (!copy.isTeam && copy.staying.isNotEmpty)
      const PartnerSwapBar(
        key: PartnerSwapFollowKeys.bar,
        rect: PartnerSwapOutcomePlan.bar,
      ),
    ..._seated(copy.staying, PartnerSwapOutcomePlan.restDisc),
    PartnerSwapFollowDisc(
      key: PartnerSwapFollowKeys.person(data.leaving.userId),
      person: data.leaving,
      center: PartnerSwapOutcomePlan.right,
      size: PartnerSwapOutcomePlan.restDisc,
    ),
    ..._outside(data),
    if (copy.staying.isNotEmpty)
      PartnerSwapCaption(
        name: copy.stayingLabel,
        rect: PartnerSwapOutcomePlan.restLeft,
      ),
    PartnerSwapCaption(
      name: data.leaving.firstName,
      rect: PartnerSwapOutcomePlan.restRight,
    ),
  ];
}

/// Quem foi convidado e não entrou.
List<Widget> _outside(PartnerSwapFollowData data) => [
  PartnerSwapGroove(
    key: PartnerSwapFollowKeys.well,
    rect: PartnerSwapOutcomePlan.outWell,
  ),
  PartnerSwapFollowDisc(
    key: PartnerSwapFollowKeys.entering,
    person: data.entering,
    center: PartnerSwapOutcomePlan.out,
    size: PartnerSwapOutcomePlan.outDisc,
    opacity: PartnerSwapOutcomePlan.outOpacity,
  ),
  PartnerSwapPlate(
    text: data.entering.firstName,
    center: PartnerSwapOutcomePlan.outPlate,
  ),
];

List<String> partnerSwapRestTitle(PartnerSwapFollowData data) =>
    switch (data.outcome) {
      SubstitutionInviteOutcome.declined => data.copy.declinedTitle,
      SubstitutionInviteOutcome.expired => PartnerSwapCopy.expiredTitle,
      SubstitutionInviteOutcome.cancelled => PartnerSwapCopy.cancelledTitle,
      _ => const ['A troca foi', 'encerrada'],
    };

/// Quem segue, no lugar da esquerda.
List<Widget> _seated(List<PartnerSeatPerson> people, double size) {
  final seats = partnerSwapCluster(
    people.length,
    PartnerSwapOutcomePlan.left,
    size,
  );
  return [
    for (final (index, seat) in seats.indexed)
      if (index < people.length)
        PartnerSwapPiece(
          key: PartnerSwapFollowKeys.person(people[index].userId),
          person: people[index],
          center: seat.center,
          size: seat.size,
        ),
  ];
}

/// O laço verde em volta do encaixe.
class _Loop extends StatelessWidget {
  const _Loop();

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: PartnerSwapOutcomePlan.groove,
    child: SpotEntrance(
      duration: WaitingRingLook.embrace,
      delay: WaitingRingLook.afterJoin,
      builder: (_, t, child) => Opacity(opacity: t, child: child),
      child: const CustomPaint(painter: _LoopPainter()),
    ),
  );
}

class _LoopPainter extends CustomPainter {
  const _LoopPainter();

  static const double _stroke = 7;
  static const double _blur = 13;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_stroke / 2),
      Radius.circular(size.height / 2),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    canvas
      ..drawRRect(
        shape,
        paint
          ..color = WaitingRingLook.green.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _blur),
      )
      ..drawRRect(
        shape,
        paint
          ..color = WaitingRingLook.green
          ..maskFilter = null,
      );
  }

  @override
  bool shouldRepaint(_LoopPainter old) => false;
}

/// O selo que fecha o laço.
class _Seal extends StatelessWidget {
  const _Seal();

  static const double _rim = 5;

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: PartnerSwapOutcomePlan.seal,
      width: PartnerSwapOutcomePlan.sealSize + _rim * 2,
      height: PartnerSwapOutcomePlan.sealSize + _rim * 2,
    ),
    child: ExcludeSemantics(
      child: SpotEntrance(
        duration: WaitingRingLook.seal,
        delay: WaitingRingLook.embrace,
        builder: (_, t, child) => Transform.scale(scale: t, child: child),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: WaitingRingLook.green,
            border: Border.all(
              color: SpotPalette.of(context).recess,
              width: _rim,
            ),
          ),
          alignment: Alignment.center,
          child: const SpotIcon(
            SpotGlyph.check,
            size: 24,
            color: WaitingRingLook.onGreen,
            stroke: 3,
          ),
        ),
      ),
    ),
  );
}
