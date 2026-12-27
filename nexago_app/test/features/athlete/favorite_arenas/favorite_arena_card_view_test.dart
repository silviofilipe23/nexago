import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_providers.dart';
import 'package:nexago_app/features/athlete/domain/favorite_arenas/favorite_arena_card_view.dart';

import 'favorite_arenas_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final arena = sixArenas.first;
  FavoriteArenaCardView at(String? time) => FavoriteArenaCardView.from(
        arena,
        result: testResult(arena, time),
      );

  test('sem busca não há horário, e a nota tem uma casa', () {
    final view = FavoriteArenaCardView.from(arena);
    expect(view.status, FavoriteArenaSlotStatus.unknown);
    expect(view.time, isNull);
    expect(view.hasSlot, isFalse);
    expect(view.rating, '4,8');
    expect(view.reviews, '132 avaliações');
    expect(view.sports, 'Beach tennis · Vôlei de praia');
    expect(view.price, 'R\$\u00a080/h');
  });

  test('sem avaliação mostra travessão', () {
    expect(FavoriteArenaCardView.from(sixArenas[4]).rating, '—');
  });

  test('horário exato, outro horário e sem vaga', () {
    expect(at('19:00').status, FavoriteArenaSlotStatus.exact);
    expect(at('20:00').status, FavoriteArenaSlotStatus.other);
    expect(at('20:00').time, '20:00');
    final full = at(null);
    expect(full.isFull, isTrue);
    expect(full.hasSlot, isFalse);
    expect(full.fullLabel, 'Sem vaga nesse dia');
  });

  test('busca ainda sem resposta não vira "sem vaga"', () {
    final view = FavoriteArenaCardView.from(arena);
    expect(view.status, FavoriteArenaSlotStatus.unknown);
    expect(view.isFull, isFalse);
  });

  test('o leitor de tela ouve a ação, o horário e a nota', () {
    expect(
      at('19:00').semanticLabel(isOpen: false),
      'Abrir cartão de Arena Beira Lago, próximo horário 19:00, nota 4,8, '
      'Lago Norte',
    );
    expect(
      at(null).semanticLabel(isOpen: true),
      startsWith('Abrir perfil de Arena Beira Lago, sem vaga nesse dia'),
    );
  });

  group('cartão aberto na chegada', () {
    test('sem horários, nenhum', () {
      expect(
        initialOpenFavoriteArena(
          [for (final arena in sixArenas) FavoriteArenaCardView.from(arena)],
        ),
        isNull,
      );
    });

    test('com horários, a primeira com vaga na ordem da lista', () {
      expect(
        initialOpenFavoriteArena([
          for (final (i, time) in [null, '21:00', '19:00'].indexed)
            FavoriteArenaCardView.from(
              sixArenas[i],
              result: testResult(sixArenas[i], time),
            ),
        ]),
        sixArenas[1].id,
      );
    });

    test('todas sem vaga, nenhum', () {
      expect(initialOpenFavoriteArena([at(null)]), isNull);
    });
  });

  test('contagem no singular e no plural', () {
    expect(favoriteArenasCount(1), (number: '1', noun: 'arena'));
    expect(favoriteArenasCount(6), (number: '6', noun: 'arenas'));
  });

  test('dia e hora da busca', () {
    final today = DateTime(2026, 7, 14, 10);
    ({String day, String time}) label(int day, {bool flexible = false}) =>
        favoriteArenasSearchLabel(
          ArenaSearchSlotFilters(
            date: DateTime(2026, 7, day),
            requestedTime: const TimeOfDay(hour: 19, minute: 0),
            flexibleTime: flexible,
          ),
          today: today,
        );
    expect(label(14), (day: 'Hoje', time: '19h'));
    expect(label(15, flexible: true), (day: 'Amanhã', time: 'flexível'));
  });
}
