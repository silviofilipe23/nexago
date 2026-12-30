import 'package:flutter/material.dart';

import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_spot/spot_disc.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';
import '../partner_swap_pull.dart';

/// Cada peça guarda a chave de um momento ao outro: é assim que ela viaja.
abstract final class PartnerSwapFollowKeys {
  PartnerSwapFollowKeys._();

  static const Key groove = ValueKey('swap-follow-groove');
  static const Key bar = ValueKey('swap-follow-bar');
  static const Key well = ValueKey('swap-follow-well');
  static const Key entering = ValueKey('swap-follow-entering');

  static Key person(String uid) => ValueKey('swap-follow-person-$uid');
}

/// O disco de quem entra ou sai, que viaja e se apaga de um momento ao outro.
/// Com [onPulled] ele se puxa para fora.
class PartnerSwapFollowDisc extends StatelessWidget {
  const PartnerSwapFollowDisc({
    super.key,
    required this.person,
    required this.center,
    required this.size,
    this.turn = 0,
    this.opacity = 1,
    this.light,
    this.lightFrom = SpotDisc.fromRight,
    this.onPulled,
  });

  final PartnerSeatPerson person;
  final Offset center;
  final double size;

  /// Em voltas.
  final double turn;
  final double opacity;
  final Color? light;
  final Alignment lightFrom;
  final VoidCallback? onPulled;

  @override
  Widget build(BuildContext context) => AnimatedPositioned.fromRect(
    duration: SpotLook.motion(context, PartnerSwapLook.move),
    curve: SpotLook.curve,
    rect: Rect.fromCenter(center: center, width: size, height: size),
    child: PartnerSwapPull(
      onPulled: onPulled,
      child: AnimatedRotation(
        duration: SpotLook.motion(context, PartnerSwapLook.move),
        curve: SpotLook.curve,
        turns: turn,
        child: AnimatedOpacity(
          duration: SpotLook.motion(context, PartnerSwapLook.move),
          opacity: opacity,
          child: Semantics(
            hidden: opacity == 0,
            image: true,
            label: person.name,
            excludeSemantics: true,
            child: FittedBox(
              child: SpotDisc(
                seat: partnerSwapSeat(person),
                size: PartnerSwapPiece.base,
                hasEntrance: false,
                isLitFromRight: light != null,
                light: light ?? PartnerSeatLook.amber,
                lightFrom: lightFrom,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// O nome embaixo de uma peça, com uma linha de apoio.
class PartnerSwapCaption extends StatelessWidget {
  const PartnerSwapCaption({
    super.key,
    required this.name,
    required this.rect,
    this.note,
    this.isLeading = false,
  });

  final String name;

  /// Uma linha por `\n`.
  final String? note;

  /// O texto encolhe para caber aqui.
  final Rect rect;

  /// Encosta na esquerda.
  final bool isLeading;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final side = isLeading ? Alignment.centerLeft : Alignment.center;
    return Positioned.fromRect(
      rect: rect,
      child: MergeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: isLeading ? Alignment.topLeft : Alignment.topCenter,
          child: SizedBox(
            width: rect.width,
            child: Column(
              crossAxisAlignment: isLeading
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                PartnerSeatFitText(
                  name,
                  alignment: side,
                  smallest: 0.6,
                  style: SpotText.sora(
                    17,
                    color: palette.text,
                    spacing: -0.5,
                    line: 21,
                  ),
                ),
                for (final line in note?.split('\n') ?? const <String>[])
                  PartnerSeatFitText(
                    line,
                    alignment: side,
                    smallest: 0.6,
                    style: SpotText.sora(
                      13,
                      weight: FontWeight.w500,
                      color: isLeading
                          ? PartnerSwapLook.reading(palette)
                          : PartnerSwapLook.note(palette),
                      spacing: -0.2,
                      line: 17,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// As notas embaixo do tampo.
class PartnerSwapNotes extends StatelessWidget {
  const PartnerSwapNotes({
    super.key,
    required this.notes,
    required this.color,
    this.size = 13,
    this.gap = 10,
  });

  final List<({SpotGlyph glyph, String text})> notes;
  final Color color;
  final double size;
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotLook.textInset,
      20,
      SpotLook.textInset,
      0,
    ),
    child: Column(
      spacing: gap,
      children: [
        for (final note in notes)
          MergeSemantics(
            child: PartnerSwapNote(
              glyph: note.glyph,
              text: note.text,
              color: color,
              size: size,
            ),
          ),
      ],
    ),
  );
}

/// O título da cena. Ele é lido sozinho quando o momento muda.
class PartnerSwapFollowTitle extends StatelessWidget {
  const PartnerSwapFollowTitle({
    super.key,
    required this.lines,
    this.size = 28,
    this.width = 350,
  });

  final List<String> lines;
  final double size;
  final double width;

  static const double _top = 14;

  @override
  Widget build(BuildContext context) => Positioned(
    left: SpotLook.textInset,
    top: _top,
    width: width,
    child: Semantics(
      container: true,
      liveRegion: true,
      child: PartnerSwapTitle(lines: lines, size: size),
    ),
  );
}
