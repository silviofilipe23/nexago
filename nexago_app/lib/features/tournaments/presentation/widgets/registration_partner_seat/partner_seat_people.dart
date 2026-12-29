import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_discs.dart';
import 'partner_seat_look.dart';

/// Alguém foi tocado; a chave é a do disco, de onde ele sai voando.
typedef PartnerSeatPick =
    void Function(PartnerSeatPerson person, GlobalKey disc);

/// A lista vista de quem está sentada agora.
@immutable
class PartnerSeatPicking {
  const PartnerSeatPicking({
    required this.chosen,
    required this.isLocked,
    required this.onPick,
    required this.onClear,
  });

  final PartnerSeatPerson? chosen;
  final bool isLocked;
  final PartnerSeatPick onPick;
  final VoidCallback onClear;

  bool isSeated(PartnerSeatPerson person) => chosen?.userId == person.userId;

  /// O que o toque faz com [person], para o leitor de tela.
  String actionLabel(PartnerSeatPerson person) {
    if (isSeated(person)) return 'Tirar ${person.name} do lugar';
    final guest = chosen;
    return guest == null
        ? 'Pôr ${person.name} no lugar aberto'
        : 'Trocar ${guest.firstName} por ${person.name}';
  }

  VoidCallback? tap(PartnerSeatPerson person, GlobalKey disc) {
    if (isLocked) return null;
    return isSeated(person) ? onClear : () => onPick(person, disc);
  }
}

/// Uma pessoa encontrada na busca.
class PartnerSeatRow extends StatefulWidget {
  const PartnerSeatRow({
    super.key,
    required this.person,
    required this.picking,
  });

  final PartnerSeatPerson person;
  final PartnerSeatPicking picking;

  @override
  State<PartnerSeatRow> createState() => _PartnerSeatRowState();
}

class _PartnerSeatRowState extends State<PartnerSeatRow> {
  final _disc = GlobalKey();

  static const double _discSize = 44;
  static const double _minHeight = 60;

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final picking = widget.picking;
    final palette = SpotPalette.of(context);
    final isSeated = picking.isSeated(person);
    return SpotPressable(
      radius: 0,
      label: [
        picking.actionLabel(person),
        ?person.levelLabel,
        ?person.pendencyLabel,
        ?person.details,
      ].join('. '),
      onTap: picking.tap(person, _disc),
      child: Padding(
        padding: const EdgeInsets.only(
          left: SpotLook.textInset,
          right: SpotLook.margin,
        ),
        child: Row(
          spacing: 12,
          children: [
            SizedBox.square(
              key: _disc,
              dimension: _discSize,
              child: isSeated
                  ? const PartnerSeatLeftDisc(size: _discSize)
                  : PartnerSeatGraphiteDisc(
                      initials: person.initials,
                      photoUrl: person.photoUrl,
                      size: _discSize,
                    ),
            ),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: _minHeight),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: PartnerSeatLook.hairline(palette),
                    ),
                  ),
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _Lines(person: person, isSeated: isSeated),
                    ),
                    _trailing(palette, isSeated: isSeated),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trailing(SpotPalette palette, {required bool isSeated}) => isSeated
      ? Text(
          'No lugar',
          style: SpotText.sora(
            12.5,
            color: palette.accent,
            spacing: -0.2,
            line: 18,
          ),
        )
      : _ActionMark(isSwap: widget.picking.chosen != null);
}

/// "+" senta; as setas trocam quem está no lugar.
class _ActionMark extends StatelessWidget {
  const _ActionMark({required this.isSwap});

  final bool isSwap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: palette.text.withValues(alpha: 0.26),
          width: 1.5,
        ),
      ),
      child: SpotIcon(
        isSwap ? SpotGlyph.swap : SpotGlyph.plus,
        size: isSwap ? 24 : 16,
        color: PartnerSeatLook.value(palette),
        stroke: isSwap ? 1.7 : 3,
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.person, required this.isSeated});

  final PartnerSeatPerson person;
  final bool isSeated;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // O nível desce de linha em vez de espremer o nome.
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SpotText.sora(
                15,
                color: isSeated ? palette.accent : palette.text,
                spacing: -0.35,
                line: 21,
              ),
            ),
            ?_tag(palette),
          ],
        ),
        if (person.details case final details?)
          Text(
            details,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SpotText.sora(
              12,
              weight: FontWeight.w500,
              color: palette.support,
              spacing: -0.15,
              line: 17,
            ),
          ),
      ],
    );
  }

  Widget? _tag(SpotPalette palette) {
    if (person.pendencyLabel case final pendency?) {
      return Container(
        margin: const EdgeInsets.only(bottom: 1.5),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.badge.withValues(alpha: 0.55)),
        ),
        child: Text(
          pendency,
          style: SpotText.sora(
            11,
            weight: FontWeight.w600,
            color: palette.accent,
            spacing: -0.15,
            line: 16,
          ),
        ),
      );
    }
    final level = person.levelLabel;
    if (level == null) return null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 1.5),
      child: Text(
        level,
        style: SpotText.sora(
          11.5,
          weight: FontWeight.w500,
          color: palette.support,
          spacing: -0.1,
          line: 16,
        ),
      ),
    );
  }
}

/// Uma parceira anterior, num toque só.
class PartnerSeatRecent extends StatefulWidget {
  const PartnerSeatRecent({
    super.key,
    required this.person,
    required this.picking,
  });

  final PartnerSeatPerson person;
  final PartnerSeatPicking picking;

  @override
  State<PartnerSeatRecent> createState() => _PartnerSeatRecentState();
}

class _PartnerSeatRecentState extends State<PartnerSeatRecent> {
  final _disc = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final palette = SpotPalette.of(context);
    final isSeated = widget.picking.isSeated(person);
    return SpotPressable(
      radius: 24,
      label: widget.picking.actionLabel(person),
      onTap: widget.picking.tap(person, _disc),
      child: PartnerSeatRecentCell(
        name: person.firstName,
        color: isSeated ? palette.accent : palette.text,
        disc: SizedBox.square(
          key: _disc,
          dimension: PartnerSeatRecentCell.discSize,
          child: isSeated
              ? const PartnerSeatLeftDisc(size: PartnerSeatRecentCell.discSize)
              : PartnerSeatGraphiteDisc(
                  initials: person.initials,
                  photoUrl: person.photoUrl,
                  size: PartnerSeatRecentCell.discSize,
                ),
        ),
      ),
    );
  }
}

/// Um disco grande com o nome embaixo.
class PartnerSeatRecentCell extends StatelessWidget {
  const PartnerSeatRecentCell({
    super.key,
    required this.name,
    required this.color,
    required this.disc,
  });

  static const double discSize = 76;
  static const double _gap = 6;

  final String name;
  final Color color;
  final Widget disc;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: _gap,
    children: [
      FittedBox(fit: BoxFit.scaleDown, child: disc),
      PartnerSeatFitText(
        name,
        style: SpotText.sora(
          13,
          weight: FontWeight.w600,
          color: color,
          spacing: -0.25,
          line: 18,
        ),
      ),
    ],
  );
}
