import 'package:flutter/material.dart';

import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../registration_partner_seat/partner_seat_discs.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_look.dart';

/// Alguém foi tocado; a chave é a do disco, de onde ele sai voando.
typedef PartnerSwapPick =
    void Function(PartnerSeatPerson person, GlobalKey disc);

/// Com quem já se jogou, ao alcance do polegar: toque, ou segure e arraste até
/// o lugar.
class PartnerSwapTray extends StatelessWidget {
  const PartnerSwapTray({
    super.key,
    required this.people,
    required this.entering,
    required this.onPick,
  });

  final List<PartnerSeatPerson> people;
  final PartnerSeatPerson? entering;

  /// `null` com a tela travada.
  final PartnerSwapPick? onPick;

  static const int limit = 3;
  static const String title = 'Já jogaram com você';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final isSmall = entering != null;
    return Padding(
      padding: EdgeInsets.only(top: isSmall ? 4 : 14),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: SpotLook.textInset),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 12,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: SpotText.sora(
                        14.5,
                        color: palette.text,
                        spacing: -0.4,
                        line: 20,
                      ),
                    ),
                  ),
                ),
                Text(
                  isSmall ? 'Toque para trocar' : 'Toque ou arraste',
                  style: SpotText.sora(
                    12.5,
                    weight: FontWeight.w500,
                    color: PartnerSwapLook.note(palette),
                    spacing: -0.2,
                    line: 17,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: isSmall ? 4 : 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final person in people.take(limit))
                Expanded(
                  child: _TrayPerson(
                    key: ValueKey('tray-${person.userId}'),
                    person: person,
                    isSeated: person.userId == entering?.userId,
                    isSmall: isSmall,
                    onPick: onPick,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrayPerson extends StatefulWidget {
  const _TrayPerson({
    super.key,
    required this.person,
    required this.isSeated,
    required this.isSmall,
    required this.onPick,
  });

  final PartnerSeatPerson person;
  final bool isSeated;
  final bool isSmall;
  final PartnerSwapPick? onPick;

  @override
  State<_TrayPerson> createState() => _TrayPersonState();
}

class _TrayPersonState extends State<_TrayPerson> {
  final _disc = GlobalKey();

  /// O quanto o dedo andou com o disco na mão.
  double _way = 0;

  /// Segurar um pouco antes de levantar o disco deixa a página rolar.
  static const Duration _hold = Duration(milliseconds: 180);
  static const double _big = 100;
  static const double _small = 52;
  static const double _inHand = 112;

  /// Segurar sem sair do lugar ainda é um toque.
  static const double _slop = 12;

  void _pick() => widget.onPick?.call(widget.person, _disc);

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final canPick = widget.onPick != null && !widget.isSeated;
    return SpotPressable(
      radius: 28,
      label: [
        widget.isSeated
            ? '${person.name} já está no lugar'
            : 'Pôr ${person.name} no lugar',
        ?person.levelLabel,
        ?person.pendencyLabel,
      ].join('. '),
      onTap: canPick ? _pick : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(
          children: [
            _draggable(canPick),
            SizedBox(height: widget.isSmall ? 2 : 5),
            _name(),
          ],
        ),
      ),
    );
  }

  Widget _draggable(bool canPick) {
    final size = widget.isSmall ? _small : _big;
    final empty = PartnerSeatLeftDisc(size: size);
    return LongPressDraggable<PartnerSeatPerson>(
      data: widget.person,
      delay: _hold,
      maxSimultaneousDrags: canPick ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: _face(_inHand),
      ),
      childWhenDragging: empty,
      onDragStarted: () => _way = 0,
      onDragUpdate: (drag) => _way += drag.delta.distance,
      onDraggableCanceled: (_, _) {
        if (_way < _slop) _pick();
      },
      child: SizedBox.square(
        key: _disc,
        dimension: size,
        child: widget.isSeated ? empty : _face(size),
      ),
    );
  }

  Widget _face(double size) => PartnerSeatGraphiteDisc(
    initials: widget.person.initials,
    photoUrl: widget.person.photoUrl,
    size: size,
  );

  Widget _name() {
    final palette = SpotPalette.of(context);
    final person = widget.person;
    // A pendência importa mais que a cidade.
    final note = person.pendencyLabel ?? person.levelLabel;
    return Column(
      children: [
        PartnerSeatFitText(
          person.firstName,
          style: SpotText.sora(
            widget.isSmall ? 13 : 15,
            color: widget.isSeated ? palette.accent : palette.text,
            spacing: -0.35,
            line: 19,
          ),
        ),
        if (!widget.isSmall && note != null)
          PartnerSeatFitText(
            note,
            style: SpotText.sora(
              12.5,
              weight: FontWeight.w500,
              color: person.pendencyLabel == null
                  ? PartnerSwapLook.note(palette)
                  : palette.accent,
              spacing: -0.2,
              line: 17,
            ),
          ),
      ],
    );
  }
}

/// O recado no lugar da bandeja.
class PartnerSwapTrayNote extends StatelessWidget {
  const PartnerSwapTrayNote({super.key, this.title, required this.note});

  final String? title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 36, 40, 8),
      child: Column(
        spacing: 8,
        children: [
          if (title case final title?)
            Text(
              title,
              textAlign: TextAlign.center,
              style: SpotText.sora(
                19,
                weight: FontWeight.w800,
                color: palette.text,
                spacing: -0.7,
                line: 25,
              ),
            ),
          Text(
            note,
            textAlign: TextAlign.center,
            style: SpotText.sora(
              13.5,
              weight: FontWeight.w500,
              color: PartnerSwapLook.note(palette),
              spacing: -0.25,
              line: 20,
            ),
          ),
        ],
      ),
    );
  }
}
