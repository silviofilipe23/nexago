import 'package:flutter/material.dart';

import '../../../../data/partner_search_service.dart';
import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_partner_seat/partner_seat_search.dart';
import '../../registration_partner_seat/partner_seat_skeleton.dart';
import '../../registration_spot/spot_atoms.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../../registration_spot/spot_text.dart';
import '../partner_swap_look.dart';
import 'partner_swap_tray.dart';

/// Quem a busca achou. Antes de digitar, quem já jogou com a pessoa.
class PartnerSwapResults extends StatelessWidget {
  const PartnerSwapResults({
    super.key,
    required this.search,
    required this.found,
    required this.recents,
    required this.onPick,
    required this.onRetry,
  });

  final PartnerSeatSearchState search;

  /// Dos achados, quem cabe no lugar.
  final List<PartnerSeatPerson> found;
  final List<PartnerSeatPerson> recents;
  final PartnerSwapPick onPick;
  final VoidCallback onRetry;

  static const String _ask =
      'Digite pelo menos $kPartnerSearchMinQueryLength letras';

  bool get _isBlank => search.text.trim().isEmpty;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: SpotLook.textInset),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [const SizedBox(height: 14), ..._content(context)],
    ),
  );

  List<Widget> _content(BuildContext context) {
    if (search.hasFailed) {
      return [
        const _Label('A busca não respondeu'),
        const SizedBox(height: 4),
        _Retry(onTap: onRetry),
      ];
    }
    if (!search.isActive) {
      final hasRecents = _isBlank && recents.isNotEmpty;
      return [
        _Label(hasRecents ? PartnerSwapTray.title : _ask),
        if (hasRecents) ..._rows(recents),
      ];
    }
    if (found.isEmpty && search.isLoading) {
      return const [_Label('Buscando'), PartnerSeatRowsSkeleton()];
    }
    if (found.isEmpty) return [_Nobody(query: search.text.trim())];
    return [
      _Label(found.length == 1 ? '1 pessoa' : '${found.length} pessoas'),
      AnimatedOpacity(
        opacity: search.isLoading ? 0.5 : 1,
        duration: SpotLook.light,
        child: Column(children: _rows(found)),
      ),
    ];
  }

  List<Widget> _rows(List<PartnerSeatPerson> people) => [
    for (final person in people)
      _Row(
        key: ValueKey('result-${person.userId}'),
        person: person,
        hasPlayed: recents.any((recent) => recent.userId == person.userId),
        onPick: onPick,
      ),
  ];
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: SpotText.sora(
        13,
        weight: FontWeight.w600,
        color: PartnerSwapLook.note(SpotPalette.of(context)),
        spacing: -0.25,
        line: 18,
      ),
    ),
  );
}

class _Nobody extends StatelessWidget {
  const _Nobody({required this.query});

  final String query;

  static const String _note =
      'Confira como o nome está escrito. '
      'A pessoa precisa ter conta no app e caber nesta categoria.';

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: PartnerSwapTrayNote(title: 'Ninguém com “$query”', note: _note),
  );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});

  final VoidCallback onTap;

  static const String _label = 'Tentar de novo';

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return SpotPressable(
      key: const Key('partner-swap-retry-search'),
      radius: 12,
      label: _label,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: SpotLook.minTarget),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            _label,
            style: SpotText.sora(
              14.5,
              color: palette.accent,
              spacing: -0.3,
              line: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    super.key,
    required this.person,
    required this.hasPlayed,
    required this.onPick,
  });

  final PartnerSeatPerson person;
  final bool hasPlayed;
  final PartnerSwapPick onPick;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  final _disc = GlobalKey();

  static const double _discSize = 52;
  static const double _minHeight = 72;

  String get _details => [
    ?widget.person.pendencyLabel,
    ?widget.person.levelLabel,
    if (widget.hasPlayed) 'Já jogou com você' else ?widget.person.details,
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final person = widget.person;
    return SpotPressable(
      radius: 0,
      label: ['Pôr ${person.name} no lugar', _details].join('. '),
      onTap: () => widget.onPick(person, _disc),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: PartnerSeatLook.hairline(palette)),
          ),
        ),
        child: Row(
          spacing: 14,
          children: [
            SizedBox.square(
              key: _disc,
              dimension: _discSize,
              child: PartnerSeatGraphiteDisc(
                initials: person.initials,
                photoUrl: person.photoUrl,
                size: _discSize,
              ),
            ),
            Expanded(child: _texts(palette)),
            SpotIcon(
              SpotGlyph.up,
              size: 24,
              color: palette.accent,
              stroke: 2.2,
            ),
          ],
        ),
      ),
    );
  }

  Widget _texts(SpotPalette palette) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        widget.person.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SpotText.sora(16, color: palette.text, spacing: -0.4, line: 21),
      ),
      if (_details.isNotEmpty)
        Text(
          _details,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: SpotText.sora(
            13,
            weight: FontWeight.w500,
            color: PartnerSwapLook.note(palette),
            spacing: -0.25,
            line: 18,
          ),
        ),
    ],
  );
}
