import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_look.dart';
import 'partner_seat_people.dart';
import 'partner_seat_skeleton.dart';

/// "JOGOU COM VOCÊ": as parceiras anteriores e, no fim, o convite por link.
class PartnerSeatRecents extends StatelessWidget {
  const PartnerSeatRecents({
    super.key,
    required this.people,
    required this.picking,
    required this.isLinkBusy,
    required this.onLink,
    this.hasLink = true,
  });

  /// `null` enquanto não chegam.
  final List<PartnerSeatPerson>? people;
  final PartnerSeatPicking picking;
  final bool hasLink;
  final bool isLinkBusy;
  final VoidCallback onLink;

  static const String title = 'JOGOU COM VOCÊ';
  static const int _columns = 4;
  static const int _waiting = 3;
  static const double _side = 12;
  static const double _rowGap = 12;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final cells = [
      if (people case final people?)
        for (final person in people)
          PartnerSeatRecent(
            key: ValueKey('recent-${person.userId}'),
            person: person,
            picking: picking,
          )
      else
        for (var i = 0; i < _waiting; i++)
          PartnerSeatPulse(
            order: i,
            child: PartnerSeatRecentCell(
              name: ' ',
              color: palette.text,
              disc: const PartnerSeatBone.disc(PartnerSeatRecentCell.discSize),
            ),
          ),
      if (hasLink) _link(palette),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PartnerSeatEyebrow(title),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Column(
            spacing: _rowGap,
            children: [
              for (var i = 0; i < cells.length; i += _columns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var j = i; j < i + _columns; j++)
                      Expanded(
                        child: j < cells.length
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: cells[j],
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _link(SpotPalette palette) => SpotPressable(
    key: const Key('partner-seat-link'),
    radius: 24,
    label: 'Convidar por link',
    onTap: picking.isLocked ? null : onLink,
    child: PartnerSeatRecentCell(
      name: 'Por link',
      color: palette.isDark ? const Color(0xFFC9C9D0) : palette.support,
      disc: Container(
        width: PartnerSeatRecentCell.discSize,
        height: PartnerSeatRecentCell.discSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: palette.text.withValues(alpha: 0.24),
            width: 1.5,
          ),
        ),
        child: isLinkBusy
            ? SpotSpinner(size: 24, stroke: 3, color: palette.text, sweep: 0.62)
            : SpotIcon(
                SpotGlyph.link,
                size: 26,
                color: PartnerSeatLook.value(palette),
                stroke: 2,
              ),
      ),
    ),
  );
}

/// O rótulo pequeno em cima de cada bloco da lista.
class PartnerSeatEyebrow extends StatelessWidget {
  const PartnerSeatEyebrow(this.text, {super.key, this.isLive = false});

  final String text;

  /// Lido em voz alta quando muda (a contagem de resultados).
  final bool isLive;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: SpotLook.textInset),
    child: Semantics(
      header: true,
      liveRegion: isLive,
      child: Text(text, style: SpotText.eyebrow(SpotPalette.of(context).quiet)),
    ),
  );
}
