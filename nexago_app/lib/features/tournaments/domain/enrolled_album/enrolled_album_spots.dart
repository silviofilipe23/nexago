/// Lotação e blocos de vaga de uma categoria.
library;

import 'dart:math';

import 'enrolled_album_view.dart';
import 'enrolled_album_words.dart';

/// Até aqui, um bloco por vaga livre; acima, um só para todas.
const int _maxFreeTiles = 4;

/// Últimas vagas: a linha fica amarela.
const int _fewSpots = 2;
const double _almostFull = 0.9;

const String _enterHint = 'Entrar nesta vaga';

/// A vaga é ocupada por toda inscrição fora da fila; o bloco da grade, só pela
/// confirmada. A diferença são as vagas "em confirmação".
class AlbumOccupancy {
  /// [occupied] nulo = nada se afirma de vaga: a contagem viva não chegou ou a
  /// categoria não recebe mais inscrição.
  AlbumOccupancy({
    required this.confirmed,
    required this.total,
    required int? occupied,
  }) : _occupied = occupied == null ? null : max(occupied, confirmed);

  final int confirmed;

  /// 0 = capacidade indefinida.
  final int total;
  final int? _occupied;

  /// Nulo quando não dá para afirmar.
  int? get free {
    final occupied = _occupied;
    if (total <= 0 || occupied == null) return null;
    return max(0, total - occupied);
  }

  int get reserved {
    final occupied = _occupied;
    if (total <= 0 || occupied == null) return 0;
    return max(0, min(occupied, total) - confirmed);
  }

  bool get _isTight {
    final left = free;
    return left != null &&
        (left <= _fewSpots || (total - left) / total >= _almostFull);
  }

  /// "3 vagas livres", "Lotada, com fila"; nulo sem afirmação possível.
  String? spotsLine({required bool acceptsQueue}) => switch (free) {
    null => null,
    0 => acceptsQueue ? 'Lotada, com fila' : 'Lotada',
    final left => _freeLabel(left),
  };

  /// Amarelo só enquanto ainda há o que fazer.
  EnrolledAlbumTone toneWhen({required bool isOpen}) =>
      isOpen && _isTight ? EnrolledAlbumTone.warning : EnrolledAlbumTone.muted;
}

String _freeLabel(int count) =>
    count == 1 ? '1 vaga livre' : '$count vagas livres';

/// [tap] é o que o toque numa vaga livre faz para quem olha.
List<EnrolledAlbumSlot> buildAlbumSlots(
  AlbumOccupancy occupancy, {
  required EnrolledAlbumWords words,
  required EnrolledAlbumSlotTap tap,
  required bool isOpen,
}) => [
  if (occupancy.confirmed == 0)
    _emptySlot(occupancy, words: words, tap: tap, isOpen: isOpen)
  else
    ..._freeSlots(occupancy.free ?? 0, words: words, tap: tap),
  if (occupancy.reserved > 0) _reservedSlot(occupancy.reserved),
];

EnrolledAlbumSlot _emptySlot(
  AlbumOccupancy occupancy, {
  required EnrolledAlbumWords words,
  required EnrolledAlbumSlotTap tap,
  required bool isOpen,
}) {
  final free = occupancy.free ?? 0;
  final title = isOpen ? '${words.nobodyLabel} ainda' : words.nobodyLabel;
  final hint = switch (free) {
    0 => null,
    1 when occupancy.total == 1 => 'A única vaga está livre',
    _ when free == occupancy.total => 'As $free vagas estão livres',
    _ => _freeLabel(free),
  };
  // Sem ninguém confirmado não existe "minha dupla" para convidar outra.
  final isAction = tap == EnrolledAlbumSlotTap.action;
  return EnrolledAlbumSlot(
    kind: EnrolledAlbumSlotKind.empty,
    title: title,
    hint: hint,
    tap: isAction ? tap : EnrolledAlbumSlotTap.none,
    semanticLabel: [title, ?hint, if (isAction) words.registerLabel].join('. '),
  );
}

List<EnrolledAlbumSlot> _freeSlots(
  int free, {
  required EnrolledAlbumWords words,
  required EnrolledAlbumSlotTap tap,
}) {
  if (free <= 0) return const [];
  if (free > _maxFreeTiles) {
    return [
      _freeSlot(
        EnrolledAlbumSlotKind.freeBundle,
        title: _freeLabel(free),
        words: words,
        tap: tap,
      ),
    ];
  }
  return [
    for (var i = 0; i < free; i++)
      _freeSlot(
        EnrolledAlbumSlotKind.free,
        title: 'Vaga livre',
        words: words,
        // O convite aparece uma vez só, na primeira vaga.
        tap: tap == EnrolledAlbumSlotTap.invite && i > 0
            ? EnrolledAlbumSlotTap.none
            : tap,
      ),
  ];
}

EnrolledAlbumSlot _freeSlot(
  EnrolledAlbumSlotKind kind, {
  required String title,
  required EnrolledAlbumWords words,
  required EnrolledAlbumSlotTap tap,
}) {
  final hint = switch (tap) {
    EnrolledAlbumSlotTap.none => null,
    EnrolledAlbumSlotTap.invite => words.inviteLabel,
    EnrolledAlbumSlotTap.action => _enterHint,
  };
  return EnrolledAlbumSlot(
    kind: kind,
    title: title,
    hint: hint,
    tap: tap,
    semanticLabel: [title, ?hint?.toLowerCase()].join(', '),
  );
}

EnrolledAlbumSlot _reservedSlot(int count) {
  const hint = 'Aguardando pagamento ou parceiro';
  final title = count == 1
      ? '1 vaga em confirmação'
      : '$count vagas em confirmação';
  return EnrolledAlbumSlot(
    kind: EnrolledAlbumSlotKind.reserved,
    title: title,
    hint: hint,
    semanticLabel: '$title, ${hint.toLowerCase()}',
  );
}
