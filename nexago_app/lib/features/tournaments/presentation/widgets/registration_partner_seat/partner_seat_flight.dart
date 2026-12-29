import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_look.dart';
import 'partner_seat_look.dart';

/// Um disco saindo da lista para o lugar.
@immutable
class PartnerSeatFlight {
  const PartnerSeatFlight({required this.person, required this.from});

  final PartnerSeatPerson person;

  /// Onde o disco estava, na tela.
  final Rect from;
}

/// O disco no ar: sai escuro da lista, passa um pouco do lugar e assenta.
class PartnerSeatFlyingDisc extends StatelessWidget {
  const PartnerSeatFlyingDisc({
    super.key,
    required this.flight,
    required this.to,
    required this.onLanded,
  });

  final PartnerSeatFlight flight;
  final Rect to;
  final VoidCallback onLanded;

  static const double _shade = 0.5;

  static final _path = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 0.86), weight: 68),
    TweenSequenceItem(tween: Tween(begin: 0.86, end: 1), weight: 32),
  ]);
  static final _lift = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 68),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 32),
  ]);
  static const double _overshoot = 0.09;
  static const double _rise = 16;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: PartnerSeatLook.flight,
    curve: SpotLook.curve,
    onEnd: onLanded,
    builder: (_, t, child) {
      final at = Rect.lerp(flight.from, to, _path.transform(t)) ?? to;
      final lift = _lift.transform(t);
      final side = at.width * (1 + _overshoot * lift);
      return Positioned.fromRect(
        rect: Rect.fromCenter(
          center: at.center - Offset(0, _rise * lift),
          width: side,
          height: side,
        ),
        child: IgnorePointer(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.black.withValues(alpha: _shade * (1 - t)),
            ),
            child: child,
          ),
        ),
      );
    },
    child: ExcludeSemantics(
      child: FittedBox(
        child: SpotDisc(
          seat: RegistrationSpotSeat(
            name: flight.person.name,
            initials: flight.person.initials,
            photoUrl: flight.person.photoUrl,
          ),
          size: 128,
          hasEntrance: false,
        ),
      ),
    ),
  );
}
