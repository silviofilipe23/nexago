import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../registration_spot/registration_spot_view.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import 'partner_seat_case.dart';
import 'partner_seat_foot.dart';
import 'partner_seat_layout.dart';
import 'partner_seat_list.dart';
import 'partner_seat_look.dart';
import 'partner_seat_scaffold.dart';

/// O elenco de quem não convida: sem busca, com o recado e o passo seguinte.
class PartnerSeatRosterView extends StatelessWidget {
  const PartnerSeatRosterView({
    super.key,
    required this.tournament,
    required this.spot,
    required this.copy,
    required this.note,
    required this.onBack,
    this.onContinue,
  });

  final SpotTournament tournament;
  final PartnerSeatSpot spot;
  final PartnerSeatCopy copy;
  final String note;
  final VoidCallback onBack;

  /// `null` quando não há para onde seguir.
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) => PartnerSeatScaffold(
    tournament: tournament,
    step: copy.step,
    onBack: onBack,
    isLit: spot.openCount > 0,
    body: (context, width) => SingleChildScrollView(
      clipBehavior: Clip.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _case(context, width - SpotLook.margin * 2),
          const SizedBox(height: 24),
          PartnerSeatNoteCard(title: note),
          const SizedBox(height: 16),
        ],
      ),
    ),
    footer: onContinue == null
        ? null
        : PartnerSeatAction(
            label: 'Continuar',
            glyph: SpotGlyph.forward,
            isBusy: false,
            onTap: onContinue,
          ),
  );

  Widget _case(BuildContext context, double width) {
    final layout = PartnerSeatLayout.of(
      mode: PartnerSeatMode.stage,
      seatCount: spot.size,
      width: width,
      textScale: SpotLook.systemScale(
        context,
      ).clamp(1.0, PartnerSeatLook.maxTextScale),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
      child: SizedBox(
        height: layout.height,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: PartnerSeatLook.maxTextScale,
          child: PartnerSeatCase(
            spot: spot,
            copy: copy,
            cover: tournament.cover,
            layout: layout,
            foot: PartnerSeatFoot.none,
            width: width,
            hasTitle: false,
            onOpen: null,
            onClear: () {},
            onInvite: () {},
          ),
        ),
      ),
    );
  }
}
