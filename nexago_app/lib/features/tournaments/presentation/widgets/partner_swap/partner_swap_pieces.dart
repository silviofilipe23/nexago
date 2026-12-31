import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../domain/registration_spot/registration_spot.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import 'partner_swap_look.dart';
import 'partner_swap_pull.dart';

/// Um disco num ponto da cena. Ele viaja sozinho quando o ponto muda.
class PartnerSwapPiece extends StatelessWidget {
  const PartnerSwapPiece({
    super.key,
    required this.person,
    required this.center,
    required this.size,
    this.turn = 0,
    this.isOut = false,
    this.isHidden = false,
    this.light,
    this.lightFrom = SpotDisc.fromRight,
    this.ring,
    this.label,
    this.onTap,
    this.onPulled,
  });

  final PartnerSeatPerson person;
  final Offset center;
  final double size;

  /// Em voltas.
  final double turn;

  /// Fora do lugar: apagado.
  final bool isOut;

  /// Guarda o lugar enquanto o disco ainda está no ar.
  final bool isHidden;

  /// A luz que bate na borda.
  final Color? light;
  final Alignment lightFrom;

  /// O aro aceso em volta.
  final Color? ring;

  /// O que o leitor de tela diz; sem ele, o nome.
  final String? label;
  final VoidCallback? onTap;

  /// Puxar a peça para o lado; `null` com ela presa.
  final VoidCallback? onPulled;

  /// O tamanho em que o disco é desenhado.
  static const double base = 148;

  /// Uma cor de verdade, para o apagado não virar transparente.
  static const ColorFilter _dim = ColorFilter.mode(
    Color(0xFF8F8F94),
    BlendMode.modulate,
  );

  @override
  Widget build(BuildContext context) => AnimatedPositioned.fromRect(
    duration: SpotLook.motion(context, PartnerSwapLook.move),
    curve: SpotLook.curve,
    rect: Rect.fromCenter(center: center, width: size, height: size),
    child: AnimatedRotation(
      duration: SpotLook.motion(context, PartnerSwapLook.move),
      curve: SpotLook.curve,
      turns: turn,
      child: Opacity(
        opacity: isHidden ? 0 : 1,
        child: PartnerSwapPull(onPulled: onPulled, child: _tappable(context)),
      ),
    ),
  );

  Widget _tappable(BuildContext context) {
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        image: true,
        label: label ?? person.name,
        excludeSemantics: true,
        child: _disc(context),
      );
    }
    return SpotPressable(
      label: label ?? person.name,
      onTap: tap,
      child: _disc(context),
    );
  }

  Widget _disc(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ringColor = ring;
    final disc = SpotDisc(
      seat: partnerSwapSeat(person),
      size: base,
      isLitFromRight: light != null,
      light: light ?? AppColors.brand,
      lightFrom: lightFrom,
      hasEntrance: false,
    );
    return FittedBox(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            if (ringColor != null) ...[
              BoxShadow(
                color: ringColor.withValues(alpha: 0.5),
                blurRadius: 34,
              ),
              BoxShadow(color: ringColor, spreadRadius: 7),
              BoxShadow(color: palette.recess, spreadRadius: 4),
            ],
          ],
        ),
        child: isOut ? ColorFiltered(colorFilter: _dim, child: disc) : disc,
      ),
    );
  }
}

RegistrationSpotSeat partnerSwapSeat(PartnerSeatPerson person) =>
    RegistrationSpotSeat(
      name: person.name,
      initials: person.initials,
      photoUrl: person.photoUrl,
    );

/// Onde cada pessoa fica quando várias dividem o mesmo lugar de tamanho
/// [size]: a equipe que segue.
List<({Offset center, double size})> partnerSwapCluster(
  int count,
  Offset center,
  double size,
) {
  final k = size / PartnerSwapPiece.base;
  final (offsets, disc) = switch (count) {
    <= 1 => (const [Offset.zero], PartnerSwapPiece.base),
    2 => (const [Offset(-37, 0), Offset(37, 0)], 70.0),
    3 => (const [Offset(0, -39), Offset(-35, 21), Offset(35, 21)], 67.0),
    _ => (
      const [
        Offset(-35, -35),
        Offset(35, -35),
        Offset(-35, 35),
        Offset(35, 35),
      ],
      66.0,
    ),
  };
  return [
    for (final offset in offsets.take(count))
      (center: center + offset * k, size: disc * k),
  ];
}

/// O encaixe cavado no tampo.
class PartnerSwapGroove extends StatelessWidget {
  const PartnerSwapGroove({super.key, required this.rect, this.radius});

  final Rect rect;

  /// Sem ele, as pontas são redondas.
  final double? radius;

  @override
  Widget build(BuildContext context) => AnimatedPositioned.fromRect(
    duration: SpotLook.motion(context, PartnerSwapLook.move),
    curve: SpotLook.curve,
    rect: rect,
    child: SpotRecess(
      radius: radius ?? rect.shortestSide / 2,
      child: const SizedBox.expand(),
    ),
  );
}

/// A barra que prende os dois discos de uma dupla.
class PartnerSwapBar extends StatelessWidget {
  const PartnerSwapBar({super.key, required this.rect, this.isDone = false});

  final Rect rect;
  final bool isDone;

  @override
  Widget build(BuildContext context) => AnimatedPositioned.fromRect(
    duration: SpotLook.motion(context, PartnerSwapLook.move),
    curve: SpotLook.curve,
    rect: rect,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: SpotPalette.down(
          isDone
              ? const [Color(0xFF7FE3B0), AppColors.win]
              : const [Color(0xFFF4F4F7), Color(0xFF9C9CA6)],
        ),
      ),
    ),
  );
}

/// A plaquinha com o nome, em cima do tampo.
class PartnerSwapPlate extends StatelessWidget {
  const PartnerSwapPlate({
    super.key,
    required this.text,
    required this.center,
    this.glyph,
  });

  final String text;
  final Offset center;
  final SpotGlyph? glyph;

  static const Size _size = Size(84, 24);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return AnimatedPositioned.fromRect(
      duration: SpotLook.motion(context, PartnerSwapLook.move),
      curve: SpotLook.curve,
      rect: Rect.fromCenter(
        center: center,
        width: _size.width,
        height: _size.height,
      ),
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: palette.recess,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.glassEdge),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 5,
                children: [
                  if (glyph case final glyph?)
                    SpotIcon(glyph, size: 13, color: palette.text, stroke: 2.8),
                  Text(
                    text,
                    style: SpotText.sora(
                      12,
                      color: palette.text,
                      spacing: -0.2,
                      line: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O título da cena, uma linha por item: cada uma encolhe em vez de quebrar.
class PartnerSwapTitle extends StatelessWidget {
  const PartnerSwapTitle({super.key, required this.lines, this.size = 28});

  final List<String> lines;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: lines.join(' '),
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final line in lines)
          PartnerSeatFitText(
            line,
            alignment: Alignment.centerLeft,
            smallest: 0.6,
            style: SpotText.sora(
              size,
              weight: FontWeight.w800,
              color: SpotPalette.of(context).text,
              spacing: size * -0.043,
              line: size + 6,
            ),
          ),
      ],
    ),
  );
}

/// Uma nota com o ícone dela.
class PartnerSwapNote extends StatelessWidget {
  const PartnerSwapNote({
    super.key,
    required this.glyph,
    required this.text,
    required this.color,
    this.size = 13,
  });

  final SpotGlyph glyph;
  final String text;

  /// A cor do ícone.
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      SpotIcon(glyph, size: 19, color: color, stroke: 2.1),
      Expanded(
        child: Text(
          text,
          style: SpotText.sora(
            size,
            weight: FontWeight.w500,
            color: PartnerSwapLook.reading(SpotPalette.of(context)),
            spacing: -0.25,
            line: 19,
          ),
        ),
      ),
    ],
  );
}
