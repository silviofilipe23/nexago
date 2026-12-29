import 'package:flutter/material.dart';

import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'partner_seat_exits.dart';
import 'partner_seat_people.dart';
import 'partner_seat_recents.dart';
import 'partner_seat_skeleton.dart';

/// O que a busca tem para mostrar.
enum PartnerSeatResults { idle, waiting, found, nobody, failed }

/// Tudo o que rola embaixo da vaga: as parceiras anteriores, os resultados e
/// as outras saídas, que ficam no fundo quando sobra espaço.
class PartnerSeatList extends StatelessWidget {
  const PartnerSeatList({
    super.key,
    required this.results,
    required this.people,
    required this.resultsLabel,
    required this.isRefreshing,
    required this.recents,
    required this.picking,
    required this.exits,
    required this.isTeam,
    required this.hasHint,
    required this.hasRoomForBlocks,
    required this.formedPairNote,
    required this.tailX,
    required this.onRetry,
    this.controller,
  });

  final PartnerSeatResults results;
  final List<PartnerSeatPerson> people;

  /// "6 RESULTADOS · INTE".
  final String resultsLabel;

  /// Os resultados na tela são da busca anterior.
  final bool isRefreshing;

  /// `null` enquanto não chegam.
  final List<PartnerSeatPerson>? recents;
  final PartnerSeatPicking picking;
  final PartnerSeatExits exits;
  final bool isTeam;

  /// Campo em foco e ainda vazio: diz quantas letras a busca pede.
  final bool hasHint;
  final bool hasRoomForBlocks;

  /// Por que não dá para guardar a vaga sem dupla.
  final String? formedPairNote;
  final double? tailX;
  final VoidCallback onRetry;
  final ScrollController? controller;

  static const String hint = 'Digite ao menos 3 letras do nome para buscar.';
  static const double _fadeTop = 10;
  static const double _fadeBottom = 14;

  bool get _isIdle => results == PartnerSeatResults.idle;
  bool get _isNobody => results == PartnerSeatResults.nobody;
  bool get _hasRecents =>
      (recents == null || recents!.isNotEmpty) && (_isIdle || _isNobody);

  /// Na equipe o link fica nas saídas, e não entre as parceiras.
  bool get _hasLinkCell => !_isNobody && !isTeam;

  List<PartnerSeatExit> get _exits => [
    for (final exit in exits.items)
      if (exit.kind != PartnerSeatExitKind.link ||
          !(_isIdle && _hasRecents && _hasLinkCell))
        exit,
  ];

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [
        0,
        _stop(_fadeTop, rect.height),
        1 - _stop(_fadeBottom, rect.height),
        1,
      ],
      colors: const [
        Color(0x00000000),
        Color(0xFF000000),
        Color(0xFF000000),
        Color(0x00000000),
      ],
    ).createShader(rect),
    child: LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        controller: controller,
        // Rolar não fecha o teclado: quem procura está comparando nomes.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _top(),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _bottom(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  static double _stop(double px, double height) =>
      height <= 0 ? 0 : (px / height).clamp(0, 0.5);

  List<Widget> _top() => [
    if (hasHint && _isIdle) const _Hint(hint),
    ...switch (results) {
      PartnerSeatResults.idle => const [],
      PartnerSeatResults.waiting => const [PartnerSeatRowsSkeleton()],
      PartnerSeatResults.failed => [_Retry(onTap: onRetry)],
      PartnerSeatResults.nobody => [
        PartnerSeatNobody(exits: exits.only(_exits), tailX: tailX),
      ],
      PartnerSeatResults.found => [
        const SizedBox(height: 4),
        PartnerSeatEyebrow(resultsLabel, isLive: true),
        const SizedBox(height: 4),
        AnimatedOpacity(
          opacity: isRefreshing ? 0.5 : 1,
          duration: SpotLook.light,
          child: Column(
            children: [
              for (final person in people)
                PartnerSeatRow(
                  key: ValueKey('person-${person.userId}'),
                  person: person,
                  picking: picking,
                ),
            ],
          ),
        ),
      ],
    },
    if (_hasRecents)
      Padding(
        padding: EdgeInsets.only(top: _isNobody ? 20 : 4),
        child: PartnerSeatRecents(
          people: recents,
          picking: picking,
          hasLink: _hasLinkCell,
          isLinkBusy: exits.busy == PartnerSeatExitKind.link,
          onLink: () => exits.onTap(PartnerSeatExitKind.link),
        ),
      ),
  ];

  Widget _bottom() {
    final shown = exits.only(
      results == PartnerSeatResults.waiting || _isNobody ? const [] : _exits,
    );
    final note = _isIdle ? formedPairNote : null;
    final isBlocks =
        hasRoomForBlocks && _isIdle && !_hasRecents && shown.items.length == 2;
    return Column(
      spacing: 8,
      children: [
        if (note != null) _FormedPairNote(note),
        if (isBlocks)
          PartnerSeatExitBlocks(exits: shown)
        else if (shown.items.isNotEmpty)
          PartnerSeatExitRows(exits: shown),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotLook.textInset,
      2,
      SpotLook.textInset,
      6,
    ),
    child: Text(text, style: _bodyStyle(SpotPalette.of(context))),
  );
}

TextStyle _bodyStyle(
  SpotPalette palette, {
  FontWeight weight = FontWeight.w500,
  Color? color,
}) => SpotText.sora(
  13,
  weight: weight,
  color: color ?? palette.support,
  spacing: -0.2,
  line: 18,
);

/// A busca não respondeu: dizer isso, em vez de "nenhum atleta".
class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});

  final VoidCallback onTap;

  static const String _title = 'Não foi possível buscar agora.';
  static const String _action = 'Tentar de novo';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotLook.textInset),
      child: SpotPressable(
        key: const Key('partner-seat-retry-search'),
        radius: 12,
        label: '$_title $_action',
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
          child: Row(
            spacing: 8,
            children: [
              SpotIcon(
                SpotGlyph.alert,
                size: 18,
                color: palette.error,
                stroke: 2.2,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_title, style: _bodyStyle(palette)),
                    Text(
                      _action,
                      style: _bodyStyle(
                        palette,
                        weight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A primeira frase da nota é a regra; o resto explica.
class _FormedPairNote extends StatelessWidget {
  const _FormedPairNote(this.text);

  final String text;

  static final _sentenceEnd = RegExp(r'(?<=[.!]) ');

  @override
  Widget build(BuildContext context) {
    final cut = text.indexOf(_sentenceEnd);
    return PartnerSeatNoteCard(
      title: cut < 0 ? text : text.substring(0, cut),
      body: cut < 0 ? null : text.substring(cut + 1),
    );
  }
}

/// Um recado da tela, sem ação.
class PartnerSeatNoteCard extends StatelessWidget {
  const PartnerSeatNoteCard({super.key, required this.title, this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final style = _bodyStyle(palette);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(SpotLook.actionRadius),
          color: palette.text.withValues(alpha: 0.05),
          border: Border.all(color: palette.text.withValues(alpha: 0.09)),
        ),
        child: Row(
          spacing: 14,
          children: [
            SpotIcon(
              SpotGlyph.info,
              size: 24,
              color: palette.support,
              stroke: 2,
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: title,
                      style: body == null
                          ? null
                          : TextStyle(
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                            ),
                    ),
                    if (body case final body?) TextSpan(text: '\n$body'),
                  ],
                ),
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
