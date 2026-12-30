import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_disc.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'substitution_turn_look.dart';

/// A ordem do leitor de tela não é a das camadas.
Widget substitutionTurnOrdered(double order, Widget child) =>
    Semantics(container: true, sortKey: OrdinalSortKey(order), child: child);

double substitutionTurnMix(double from, double to, double t) =>
    from + (to - from) * t;

/// Põe [child] com o meio em [center], sem depender do tamanho da pilha.
class SubstitutionTurnAt extends StatelessWidget {
  const SubstitutionTurnAt({
    super.key,
    required this.center,
    required this.size,
    required this.child,
    this.scale = 1,
  });

  final Offset center;
  final Size size;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: center - size.center(Offset.zero),
    child: Transform.scale(
      scale: scale,
      child: SizedBox.fromSize(size: size, child: child),
    ),
  );
}

/// O disco de alguém da troca. Com uid, abre o perfil.
class SubstitutionTurnDisc extends StatelessWidget {
  const SubstitutionTurnDisc({
    super.key,
    required this.person,
    required this.label,
    required this.onProfile,
    this.size = SubstitutionTurnPlan.discSize,
    this.grey,
    this.greyness,
  });

  final SubstitutionTurnPerson person;

  /// O que a pessoa faz na troca, para o leitor de tela.
  final String label;
  final ValueChanged<SubstitutionTurnPerson> onProfile;
  final double size;

  /// Quem não vai entrar perde a cor aos poucos; [greyness] vai de 0 a 1.
  final Listenable? grey;
  final double Function()? greyness;

  @override
  Widget build(BuildContext context) {
    final disc = Center(
      child: RepaintBoundary(
        child: SpotDisc(seat: person.seat, size: size, hasEntrance: false),
      ),
    );
    final listenable = grey;
    final content = listenable == null
        ? disc
        : AnimatedBuilder(
            animation: listenable,
            child: _Grey(person: person, size: size),
            builder: (_, grey) {
              final amount = greyness?.call() ?? 0;
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (amount < 1) disc,
                  Opacity(opacity: amount, child: grey),
                ],
              );
            },
          );
    if (person.uid.isEmpty) {
      return Semantics(
        container: true,
        image: true,
        label: label,
        excludeSemantics: true,
        child: content,
      );
    }
    return SpotPressable(
      label: '$label. Abrir o perfil',
      onTap: () => onProfile(person),
      child: content,
    );
  }
}

/// O disco sem cor e um pouco mais escuro.
class _Grey extends StatelessWidget {
  const _Grey({required this.person, required this.size});

  final SubstitutionTurnPerson person;
  final double size;

  static const List<double> _matrix = [
    0.18, 0.43, 0.05, 0, 0, //
    0.13, 0.48, 0.05, 0, 0, //
    0.13, 0.43, 0.10, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  @override
  Widget build(BuildContext context) => Center(
    child: ColorFiltered(
      colorFilter: const ColorFilter.matrix(_matrix),
      child: SpotDisc(
        seat: person.seat,
        size: size,
        hasEntrance: false,
        isFlat: true,
      ),
    ),
  );
}

/// O braço entre quem sai e quem entra: dois pratos e um pescoço.
class SubstitutionTurnArm extends StatelessWidget {
  const SubstitutionTurnArm({super.key, required this.size});

  /// `null` desenha o pescoço.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final size = this.size;
    if (size == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: SubstitutionTurnLook.neck(palette)),
        ),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: palette.edge(
          size / 2,
          top: SubstitutionTurnLook.armEdge(palette),
          bottom: Colors.transparent,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: SubstitutionTurnLook.arm(palette),
            boxShadow: [
              BoxShadow(
                color: palette.discShadow,
                offset: const Offset(0, 9),
                blurRadius: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plaquinha com o nome, embaixo do disco.
class SubstitutionTurnTag extends StatelessWidget {
  const SubstitutionTurnTag(
    this.text, {
    super.key,
    this.glyph,
    this.isIncoming = false,
  });

  final String text;

  /// Para onde a pessoa vai.
  final SpotGlyph? glyph;

  /// Em destaque: é quem ainda pode entrar.
  final bool isIncoming;

  static const Size size = Size(162, 30);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final ink = isIncoming
        ? PartnerSeatLook.onAmber
        : SubstitutionTurnLook.onTag(palette);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Center(
          child: Container(
            height: size.height,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size.height),
              border: Border.all(color: SubstitutionTurnLook.tagEdge(palette)),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size.height),
              color: isIncoming
                  ? PartnerSeatLook.amber
                  : SubstitutionTurnLook.tag(palette),
              boxShadow: [
                BoxShadow(
                  color: palette.plateShadow,
                  offset: const Offset(0, 5),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 170),
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SpotText.sora(
                          14,
                          color: ink,
                          spacing: -0.35,
                          line: 18,
                        ),
                      ),
                    ),
                  ),
                ),
                if (glyph case final glyph?)
                  SpotIcon(glyph, size: 14, color: ink, stroke: 3.2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O lugar que ficou aberto, ou fechado quando não dá mais para trocar.
class SubstitutionTurnWell extends StatelessWidget {
  const SubstitutionTurnWell({super.key, required this.onTap});

  /// `null`: fechado.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final well = CustomPaint(
      painter: _WellPainter(palette, isOpen: onTap != null),
      child: const SizedBox.expand(),
    );
    final tap = onTap;
    if (tap == null) return ExcludeSemantics(child: well);
    return SpotPressable(
      key: const Key('turn-open-seat'),
      label: 'Lugar aberto. Chamar outra pessoa',
      onTap: tap,
      child: well,
    );
  }
}

class _WellPainter extends CustomPainter {
  const _WellPainter(this.palette, {required this.isOpen});

  final SpotPalette palette;
  final bool isOpen;

  static const double _cross = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    canvas.drawOval(
      rect,
      Paint()
        ..color = isOpen
            ? SubstitutionTurnLook.well(palette)
            : SubstitutionTurnLook.lockedWell(palette),
    );
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    if (!isOpen) {
      canvas.drawOval(
        rect.deflate(0.75),
        stroke(palette.text.withValues(alpha: 0.16), 1.5),
      );
      return;
    }
    final accent = PartnerSeatLook.ring(palette);
    paintDashedCircle(
      canvas,
      center,
      size.width / 2 - 2,
      stroke(accent, 2.5),
      dash: 7,
      gap: 6.8,
    );
    canvas
      ..drawLine(
        center.translate(0, -_cross),
        center.translate(0, _cross),
        stroke(accent, 5),
      )
      ..drawLine(
        center.translate(-_cross, 0),
        center.translate(_cross, 0),
        stroke(accent, 5),
      );
  }

  @override
  bool shouldRepaint(_WellPainter old) =>
      old.isOpen != isOpen || old.palette.isDark != palette.isDark;
}

/// O cadeado do lugar fechado.
class SubstitutionTurnLock extends StatelessWidget {
  const SubstitutionTurnLock({super.key});

  static const double _size = 50;

  @override
  Widget build(BuildContext context) => Center(
    child: SpotIcon(
      SpotGlyph.lock,
      size: _size,
      color: SpotPalette.of(context).support,
      stroke: 1.7,
    ),
  );
}
