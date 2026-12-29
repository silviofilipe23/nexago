import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../registration_spot/spot_case_body.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_photo.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_band.dart';
import 'partner_seat_captions.dart';
import 'partner_seat_discs.dart';
import 'partner_seat_foot.dart';
import 'partner_seat_layout.dart';
import 'partner_seat_look.dart';

/// O estojo da vaga: os lugares, quem está em cada um e, com alguém no lugar
/// aberto, o botão de convidar.
///
/// Muda de tamanho com [layout]; as peças andam até a nova medida.
class PartnerSeatCase extends StatelessWidget {
  const PartnerSeatCase({
    super.key,
    required this.spot,
    required this.copy,
    required this.cover,
    required this.layout,
    required this.foot,
    required this.width,
    required this.hasTitle,
    required this.onOpen,
    required this.onClear,
    required this.onInvite,
    this.chosen,
    this.isLanding = false,
    this.isInviting = false,
    this.isHolding = false,
    this.isLocked = false,
    this.hasFailed = false,
  });

  final PartnerSeatSpot spot;
  final PartnerSeatCopy copy;
  final SpotCover cover;
  final PartnerSeatLayout layout;
  final PartnerSeatFoot foot;
  final double width;

  /// O título da tela já diz quantos são no elenco.
  final bool hasTitle;
  final PartnerSeatPerson? chosen;

  /// O disco da escolhida ainda vem pelo ar.
  final bool isLanding;
  final bool isInviting;
  final bool isHolding;
  final bool isLocked;
  final bool hasFailed;

  final VoidCallback? onOpen;
  final VoidCallback onClear;
  final VoidCallback onInvite;

  bool get _isSent => layout.mode == PartnerSeatMode.done;
  bool get _hasHead =>
      layout.mode == PartnerSeatMode.stage ||
      (spot.isTeam && layout.mode == PartnerSeatMode.list);

  @override
  Widget build(BuildContext context) {
    final seats = spot.seats(chosen: chosen, isSent: _isSent);
    final target = spot.openCount > 0 ? spot.targetIndex : seats.length - 1;
    final glow = layout.seatCenter(target);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: spot.isTeam
          ? 'Equipe ${spot.name}, ${spot.rosterLabel.toLowerCase()}'
          : 'A vaga em ${spot.name}',
      child: SpotCaseBody(
        isLit: spot.openCount > 0,
        glowAt: glow.dx / width * 2 - 1,
        glowY: glow.dy,
        glow: _isSent ? PartnerSeatLook.amber.withValues(alpha: 0.18) : null,
        radius: layout.isBand
            ? PartnerSeatLook.bandRadius
            : SpotLook.caseRadius,
        child: SizedBox.expand(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _head(context),
              _moving(
                context,
                key: 'recess',
                rect: layout.recess,
                child: _Recess(
                  glowAt: glow - layout.recess.topLeft,
                  reach: layout.discSize,
                  isLit: spot.openCount > 0,
                  isSent: _isSent,
                ),
              ),
              for (final (index, seat) in seats.indexed)
                _moving(
                  context,
                  key: 'seat-$index',
                  rect: layout.seatRect(index),
                  child: _disc(seat, index, target),
                ),
              for (final (index, seat) in seats.indexed)
                _moving(
                  context,
                  key: 'caption-$index',
                  rect: _captionRect(index),
                  child: PartnerSeatCaption(
                    seat: seat,
                    shareLabel: spot.isTeam ? null : spot.shareLabel,
                    isSmall: spot.isTeam,
                    isShown: !layout.isBand,
                  ),
                ),
              ..._footPieces(),
              if (layout.isBand)
                Positioned(
                  left: layout.recess.right + 12,
                  right: 10,
                  top: 0,
                  bottom: 0,
                  child: PartnerSeatBand(
                    spot: spot,
                    copy: copy,
                    chosen: chosen,
                    isBusy: isInviting,
                    onInvite: isLocked ? null : onInvite,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _disc(PartnerSeat seat, int index, int target) => PartnerSeatDisc(
    seat: seat,
    isBusy: index == target && (isInviting || isHolding),
    order: index - target,
    state: PartnerSeatDiscState(
      cover: cover,
      isBand: layout.isBand,
      isTeam: spot.isTeam,
      isSent: _isSent,
      isLocked: isLocked || _isSent,
      isLanding: isLanding,
      onOpen: onOpen,
      onClear: onClear,
    ),
  );

  Rect _captionRect(int index) => Rect.fromLTWH(
    layout.seatCenter(index).dx - layout.captionWidth / 2,
    layout.isBand ? layout.recess.top : layout.captionTop,
    layout.captionWidth,
    60,
  );

  Widget _moving(
    BuildContext context, {
    required String key,
    required Rect rect,
    required Widget child,
  }) => AnimatedPositioned(
    key: ValueKey(key),
    duration: SpotLook.motion(context, PartnerSeatLook.reshape),
    curve: SpotLook.curve,
    left: rect.left,
    top: rect.top,
    width: rect.width,
    height: rect.height,
    child: child,
  );

  Widget _head(BuildContext context) => Positioned(
    left: 20,
    right: 20,
    top: PartnerSeatLayout.headTop,
    child: IgnorePointer(
      child: ExcludeSemantics(
        excluding: !_hasHead,
        child: AnimatedOpacity(
          opacity: _hasHead ? 1 : 0,
          duration: SpotLook.motion(context, SpotLook.light),
          child: _Head(name: spot.name, notes: _headNotes()),
        ),
      ),
    ),
  );

  /// Do mais completo ao mais curto: com fonte grande o nome da categoria vale
  /// mais que a explicação do valor.
  List<String> _headNotes() {
    if (!spot.isTeam) {
      final total = spot.totalLabel;
      return total == null ? const ['Gratuita'] : ['$total a dupla', total];
    }
    final each = spot.shareLabel == null ? null : '${spot.shareLabel} cada';
    if (hasTitle) return [?each];
    return [if (each != null) '${spot.rosterLabel} · $each', spot.rosterLabel];
  }

  List<Widget> _footPieces() {
    final guest = chosen;
    Widget at({required double top, double? height, required Widget child}) =>
        Positioned(
          left: PartnerSeatLayout.footInset,
          right: PartnerSeatLayout.footInset,
          top: top,
          height: height,
          child: child,
        );
    return switch (foot) {
      PartnerSeatFoot.none => const [],
      PartnerSeatFoot.steps => [
        at(
          top: layout.footTop,
          child: PartnerSeatSteps(steps: copy.steps),
        ),
      ],
      PartnerSeatFoot.reservation => [
        if (copy.reservationNote case final note?)
          at(
            top: layout.footTop,
            height: layout.footHeight,
            child: PartnerSeatReservationNote(note: note),
          ),
      ],
      PartnerSeatFoot.invite => [
        if (hasFailed)
          at(
            top: layout.errorTop,
            height: layout.footTop - layout.errorTop - 6,
            child: const PartnerSeatInviteError(),
          ),
        if (guest != null)
          at(
            top: layout.footTop,
            height: layout.footHeight,
            child: PartnerSeatInviteButton(
              label: copy.inviteLabel(guest.firstName, hasFailed: hasFailed),
              note: isInviting
                  ? PartnerSeatCopy.sending
                  : copy.inviteNote(guest.firstName),
              isBusy: isInviting,
              onTap: isLocked ? null : onInvite,
            ),
          ),
      ],
    };
  }
}

/// A categoria (ou a equipe) à esquerda e o valor à direita.
class _Head extends StatelessWidget {
  const _Head({required this.name, required this.notes});

  final String name;

  /// A primeira que couber ao lado do nome.
  final List<String> notes;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final nameStyle = SpotText.sora(
      14,
      color: palette.text,
      spacing: -0.4,
      line: 20,
    );
    final noteStyle = SpotText.sora(
      11.5,
      weight: FontWeight.w600,
      color: PartnerSeatLook.value(palette),
      spacing: -0.25,
      line: 20,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final room =
            box.maxWidth -
            _gap -
            PartnerSeatFitText.widthOf(context, name, nameStyle) *
                PartnerSeatFitText.floor;
        final note = notes.isEmpty
            ? null
            : notes.firstWhere(
                (note) =>
                    PartnerSeatFitText.widthOf(context, note, noteStyle) <=
                    room,
                orElse: () => notes.last,
              );
        return Row(
          spacing: _gap,
          children: [
            Expanded(
              child: PartnerSeatFitText(
                name,
                alignment: Alignment.centerLeft,
                style: nameStyle,
              ),
            ),
            if (note != null) Text(note, maxLines: 1, style: noteStyle),
          ],
        );
      },
    );
  }
}

/// O encaixe dos lugares, com a luz de quem está aceso no fundo dele.
class _Recess extends StatelessWidget {
  const _Recess({
    required this.glowAt,
    required this.reach,
    required this.isLit,
    required this.isSent,
  });

  final Offset glowAt;
  final double reach;
  final bool isLit;
  final bool isSent;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final glow = isSent
        ? PartnerSeatLook.amber.withValues(alpha: 0.42)
        : palette.slotGlow;
    return SpotRecess(
      radius: 999,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (isLit)
              Positioned(
                left: glowAt.dx - reach * 1.35,
                top: glowAt.dy - reach * 0.9,
                width: reach * 2.7,
                height: reach * 1.8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.75,
                      stops: const [0, 0.6, 1],
                      colors: [
                        glow,
                        glow.withValues(alpha: glow.a * 0.29),
                        glow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
