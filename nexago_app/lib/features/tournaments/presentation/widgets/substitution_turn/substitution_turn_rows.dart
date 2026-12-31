import 'package:flutter/material.dart';

import '../../../domain/substitution_turn/substitution_turn_copy.dart';
import '../../../domain/substitution_turn/substitution_turn_people.dart';
import '../../../domain/substitution_turn/substitution_turn_scene.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import '../registration_waiting_ring/waiting_ring_look.dart';
import 'substitution_turn_look.dart';
import 'substitution_turn_pieces.dart';

/// Entre uma linha e outra, quando o texto quebra.
const double _breath = 5;

/// O que não muda enquanto se espera, ou o que segue valendo sem a troca.
class SubstitutionTurnRows extends StatelessWidget {
  const SubstitutionTurnRows({
    super.key,
    required this.rows,
    required this.onPay,
  });

  final List<SubstitutionTurnRow> rows;
  final VoidCallback onPay;

  static const double _height = 50;
  static const double _payWidth = 82;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: SpotLook.textInset,
      right: SpotLook.margin,
    ),
    child: Column(
      children: [
        for (final row in rows)
          Container(
            constraints: const BoxConstraints(minHeight: _height),
            // O botão já tem a folga dele.
            padding: EdgeInsets.symmetric(vertical: row.canPay ? 0 : _breath),
            alignment: Alignment.centerLeft,
            child: Row(
              spacing: 12,
              children: [
                _icon(context, row),
                Expanded(
                  child: _RowText(
                    row.text,
                    titleSize: 14,
                    noteSize: 12.5,
                    isError: row.isError,
                  ),
                ),
                if (row.canPay)
                  SizedBox(
                    width: _payWidth,
                    child: WaitingRingButton(
                      key: const Key('turn-pay'),
                      label: 'Pagar',
                      kind: WaitingRingButtonKind.quiet,
                      height: SubstitutionTurnLook.minTarget,
                      radius: SubstitutionTurnLook.minTarget / 2,
                      textSize: 14,
                      onTap: onPay,
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _icon(BuildContext context, SubstitutionTurnRow row) {
    final palette = SpotPalette.of(context);
    return SpotIcon(
      _glyphOf(row.kind),
      size: 24,
      color: row.isError ? palette.error : palette.text,
      stroke: 2,
    );
  }
}

SpotGlyph _glyphOf(SubstitutionTurnRowKind kind) => switch (kind) {
  SubstitutionTurnRowKind.spot => SpotGlyph.shield,
  SubstitutionTurnRowKind.money => SpotGlyph.receipt,
  SubstitutionTurnRowKind.alert => SpotGlyph.alert,
  SubstitutionTurnRowKind.departure => SpotGlyph.person,
  SubstitutionTurnRowKind.organizer => SpotGlyph.flag,
};

/// A troca valendo: a frase e o que mudou para cada um.
class SubstitutionTurnDoneText extends StatelessWidget {
  const SubstitutionTurnDoneText({
    super.key,
    required this.scene,
    required this.onProfile,
  });

  final SubstitutionTurnScene scene;
  final ValueChanged<SubstitutionTurnPerson> onProfile;

  /// Do pé do palco ao meio da linha de quem saiu, na fonte do desenho.
  static const double leavingDrop = _top + 60 + _gap + _rowHeight / 2;
  static const double _top = 8;
  static const double _gap = 40;
  static const double _rowHeight = 70;
  static const double _bed = 48;
  static const double _rise = 14;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final (:title, :note) = scene.copy.status;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(
        SpotLook.textInset,
        _top,
        SpotLook.textInset,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            header: true,
            label: '$title. $note',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: SpotText.sora(
                      31,
                      weight: FontWeight.w800,
                      color: palette.text,
                      spacing: -1.5,
                      line: 38,
                    ),
                  ),
                ),
                Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SpotText.sora(
                    14,
                    weight: FontWeight.w500,
                    color: SubstitutionTurnLook.note(palette),
                    spacing: -0.25,
                    line: 20,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: _gap),
          for (final row in scene.rows)
            Container(
              constraints: const BoxConstraints(minHeight: _rowHeight),
              padding: const EdgeInsets.symmetric(vertical: _breath),
              alignment: Alignment.centerLeft,
              child: Row(
                spacing: 14,
                children: [
                  _icon(palette, row),
                  Expanded(
                    child: _RowText(row.text, titleSize: 15, noteSize: 13),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (!scene.progress.hasSeenAccept) return body;
    return SpotEntrance(
      duration: SubstitutionTurnLook.arrive,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, _rise * (1 - t)),
          child: child,
        ),
      ),
      child: body,
    );
  }

  Widget _icon(SpotPalette palette, SubstitutionTurnRow row) {
    if (row.kind == SubstitutionTurnRowKind.departure) {
      final leaving = scene.cast.leaving;
      return SizedBox.square(
        dimension: _bed,
        child: SubstitutionTurnDisc(
          key: const Key('turn-left'),
          person: leaving,
          size: _bed,
          label: leaving.isViewer ? 'Você' : leaving.firstName ?? 'Quem saiu',
          onProfile: onProfile,
        ),
      );
    }
    return Container(
      width: _bed,
      height: _bed,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: SubstitutionTurnLook.rowBed(palette),
      ),
      child: SpotIcon(
        _glyphOf(row.kind),
        size: 24,
        color: WaitingRingLook.notice(palette),
        stroke: 2,
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText(
    this.text, {
    required this.titleSize,
    required this.noteSize,
    this.isError = false,
  });

  final SubstitutionTurnText text;
  final double titleSize;
  final double noteSize;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Semantics(
      container: true,
      liveRegion: isError,
      label: '${text.title}. ${text.note}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text.title,
            style: SpotText.sora(
              titleSize,
              color: isError ? palette.error : palette.text,
              spacing: -0.4,
              line: titleSize + 5,
            ),
          ),
          Text(
            text.note,
            style: SpotText.sora(
              noteSize,
              weight: FontWeight.w500,
              color: SubstitutionTurnLook.note(palette),
              spacing: -0.25,
              line: noteSize + 4.5,
            ),
          ),
        ],
      ),
    );
  }
}
