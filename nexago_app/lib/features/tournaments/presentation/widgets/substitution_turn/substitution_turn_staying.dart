import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../registration_spot/spot_look.dart';
import 'substitution_turn_look.dart';
import 'substitution_turn_pieces.dart';

/// Quem fica: um disco na dupla; na equipe, até três e o que passar disso.
class SubstitutionTurnStaying extends StatelessWidget {
  const SubstitutionTurnStaying({
    super.key,
    required this.cast,
    required this.isWaiting,
    required this.onProfile,
  });

  final SubstitutionTurnCast cast;
  final bool isWaiting;
  final ValueChanged<SubstitutionTurnPerson> onProfile;

  static const int _seats = 3;

  @override
  Widget build(BuildContext context) {
    final people = cast.staying;
    // Numa pilha: cada disco fica do tamanho dele, e não do palco.
    if (!cast.isTeam || people.length == 1) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          _disc(
            people.isEmpty ? cast.partner : people.first,
            SubstitutionTurnPlan.staying,
            SubstitutionTurnPlan.discSize,
          ),
        ],
      );
    }
    const spots = SubstitutionTurnPlan.trio;
    const size = SubstitutionTurnPlan.smallDisc;
    final hidden = people.length - _seats;
    final shown = hidden > 0 ? people.take(_seats - 1).toList() : people;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (index, person) in shown.indexed)
          _disc(
            person,
            people.length == 2 ? spots[index + 1] : spots[index],
            size,
          ),
        if (hidden > 0)
          SubstitutionTurnAt(
            center: spots.last,
            size: const Size.square(size),
            child: _More(count: hidden + 1),
          ),
      ],
    );
  }

  Widget _disc(SubstitutionTurnPerson person, Offset center, double size) =>
      SubstitutionTurnAt(
        center: center,
        size: Size.square(size),
        child: SubstitutionTurnDisc(
          person: person,
          size: size,
          label: _label(person),
          onProfile: onProfile,
        ),
      );

  String _label(SubstitutionTurnPerson person) {
    final name = person.isViewer
        ? 'Você'
        : person.firstName ?? 'Atleta sem nome no app';
    return isWaiting ? '$name fica na ${cast.unit}' : '$name, na ${cast.unit}';
  }
}

/// "+2": quem não coube.
class _More extends StatelessWidget {
  const _More({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      label: 'E mais $count na equipe',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: SubstitutionTurnLook.tag(palette),
          border: Border.all(
            color: SubstitutionTurnLook.tagEdge(palette),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Text(
            '+$count',
            textScaler: TextScaler.noScaling,
            style: ClassTicketText.sora(
              24,
              weight: FontWeight.w800,
              color: SubstitutionTurnLook.onTag(palette),
              spacing: -1,
              line: 28,
            ),
          ),
        ),
      ),
    );
  }
}
