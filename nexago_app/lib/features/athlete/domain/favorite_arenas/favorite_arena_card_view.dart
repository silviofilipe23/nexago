import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/text/safe_display_text.dart';
import '../../../arenas/domain/arena_detail_agenda_labels.dart';
import '../../../arenas/domain/arena_detail_play_logic.dart';
import '../../../arenas/domain/arena_list_item.dart';
import '../../../arenas/domain/arena_search_providers.dart';
import '../../../arenas/domain/arena_slot.dart';
import '../../../arenas/domain/arena_sport_codes.dart';

/// O que o cartão sabe sobre o horário pedido na busca.
enum FavoriteArenaSlotStatus {
  /// Sem filtro de horário, ou busca ainda carregando: nada a dizer.
  unknown,

  /// Há vaga exatamente na hora pedida.
  exact,

  /// Há vaga em outra hora.
  other,

  /// Nenhum horário livre no dia.
  full,
}

/// Os textos e o estado de um cartão da pilha, prontos para desenhar.
@immutable
class FavoriteArenaCardView {
  const FavoriteArenaCardView({
    required this.arena,
    required this.name,
    required this.rating,
    required this.reviews,
    required this.place,
    required this.sports,
    required this.price,
    this.status = FavoriteArenaSlotStatus.unknown,
    this.slot,
    this.time,
    this.fullLabel,
  });

  /// [result] é o da busca de horários; nulo sem filtro ou enquanto carrega.
  factory FavoriteArenaCardView.from(
    ArenaListItem arena, {
    ArenaSearchResult? result,
  }) {
    final slot = result?.selectedSlot;
    final time = slot?.startTime.trim() ?? '';
    final hasTime = time.isNotEmpty;
    final status = result == null
        ? FavoriteArenaSlotStatus.unknown
        : !hasTime
            ? FavoriteArenaSlotStatus.full
            : result.isExactMatch
                ? FavoriteArenaSlotStatus.exact
                : FavoriteArenaSlotStatus.other;
    // Com a busca, o preço é o mesmo que ela mostrou (a menor hora das
    // quadras); sem ela, o do cadastro da arena.
    final price = result?.displayPricePerHourReais ?? arena.pricePerHourReais;
    final reviews = arena.reviewsCount;
    return FavoriteArenaCardView(
      arena: arena,
      name: sanitizeUtf16(arena.name.trim()),
      rating: arena.ratingAverage > 0
          ? NumberFormat.decimalPatternDigits(
              locale: 'pt_BR',
              decimalDigits: 1,
            ).format(arena.ratingAverage)
          : '—',
      reviews: switch (reviews) {
        <= 0 => 'Sem avaliação',
        1 => '1 avaliação',
        _ => '$reviews avaliações',
      },
      place: sanitizeUtf16(arena.locationLabel.trim()),
      sports: sanitizeUtf16(arenaSportLabels(arena.courtTypes).join(' · ')),
      price: price > 0 ? '${formatBRLWhole(price)}/h' : '',
      status: status,
      slot: hasTime ? slot : null,
      time: hasTime ? time : null,
      // A busca devolve o horário livre mais próximo do dia, por mais longe
      // que esteja da hora pedida: sem horário é o dia inteiro sem vaga.
      fullLabel:
          status == FavoriteArenaSlotStatus.full ? 'Sem vaga nesse dia' : null,
    );
  }

  final ArenaListItem arena;
  final String name;

  /// "4,8", ou "—" sem avaliação.
  final String rating;
  final String reviews;
  final String place;

  /// "Beach tennis · Vôlei de praia"; vazio quando a arena não informou.
  final String sports;

  /// "R$ 80/h"; vazio sem preço.
  final String price;
  final FavoriteArenaSlotStatus status;

  /// O horário que "Reservar" abre. Nulo sem vaga.
  final ArenaSlot? slot;

  /// "19:00".
  final String? time;

  /// "Sem vaga nesse dia", só com a busca feita e nada livre.
  final String? fullLabel;

  String get id => arena.id;

  bool get hasSlot => slot != null;

  bool get isFull => status == FavoriteArenaSlotStatus.full;

  bool get hasCover => arena.coverUrl?.trim().isNotEmpty ?? false;

  /// O que o leitor de tela diz do cartão: a ação do toque e, depois, o que
  /// está escrito nele.
  String semanticLabel({required bool isOpen}) {
    final details = <String>[
      if (time != null) 'próximo horário $time',
      if (isFull) isOpen ? fullLabel!.toLowerCase() : 'sem vaga',
      if (arena.ratingAverage > 0) 'nota $rating' else 'sem avaliação',
      if (isOpen && arena.reviewsCount > 0) reviews,
      if (place.isNotEmpty) place,
      if (isOpen && sports.isNotEmpty) sports.replaceAll(' · ', ', '),
      if (isOpen && price.isNotEmpty) price.replaceAll('/h', ' por hora'),
    ];
    final action = isOpen ? 'Abrir perfil de' : 'Abrir cartão de';
    return '$action $name, ${details.join(', ')}';
  }
}

/// O cartão que abre sozinho: a primeira arena com vaga. Sem filtro de horário
/// (ou sem vaga em nenhuma) a pilha começa fechada.
String? initialOpenFavoriteArena(List<FavoriteArenaCardView> cards) {
  for (final card in cards) {
    if (card.hasSlot) return card.id;
  }
  return null;
}

/// "1 arena", "6 arenas", separado para o número sair em mono.
({String number, String noun}) favoriteArenasCount(int count) =>
    (number: '$count', noun: count == 1 ? 'arena' : 'arenas');

/// Dia e hora da busca no cabeçalho: ("Hoje", "19h"), ("Qui, 10 dez",
/// "19h30") ou ("Hoje", "flexível").
({String day, String time}) favoriteArenasSearchLabel(
  ArenaSearchSlotFilters filters, {
  required DateTime today,
}) =>
    (
      day: agendaSelectionDayLabel(filters.dateOnly, today),
      time: filters.flexibleTime
          ? 'flexível'
          : clubHourLabel(filters.requestedTimeLabel),
    );
