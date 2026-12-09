import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_filter_logic.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_filters.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_search/arena_search_arena_card.dart';

const _arena = ArenaListItem(
  id: 'a1',
  name: 'Arena Teste',
  locationLabel: 'Goiânia · GO',
  pricePerHourReais: 60,
  city: 'Aparecida de Goiânia',
  state: 'GO',
);

ArenaSlot _slot(String court, String start, {DateTime? day}) {
  final now = DateTime.now();
  final h = int.parse(start.substring(0, 2)) + 1;
  return ArenaSlot(
    id: '$court-$start',
    arenaId: 'a1',
    courtId: court,
    date: day ?? DateTime(now.year, now.month, now.day),
    startTime: start,
    endTime: '${h.toString().padLeft(2, '0')}:00',
    rawStatus: 'available',
  );
}

FilteredArenaSearchResult _item({
  ArenaSlot? picked,
  List<ArenaSlot> cardSlots = const [],
}) {
  return FilteredArenaSearchResult(
    result: ArenaSearchResult(
      arena: _arena,
      selectedSlot: picked,
      courtName: picked == null ? null : 'Quadra 1',
      isExactMatch: picked != null,
      minutesDistance: null,
      displayPricePerHourReais: 60,
      availableCourtsCount: picked == null ? 0 : 12,
      cardSlots: cardSlots,
    ),
    kmDistance: 0.3,
  );
}

Future<void> _pump(
  WidgetTester tester,
  FilteredArenaSearchResult item, {
  VoidCallback? onOpenArena,
  ValueChanged<ArenaSlot>? onReserveSlot,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ArenaSearchArenaCard(
            item: item,
            searchQuery: '',
            isFavorite: false,
            isFavoritePending: false,
            isBestPrice: false,
            selectedSportChip: ArenaSportChip.all,
            onOpenArena: onOpenArena ?? () {},
            onToggleFavorite: () {},
            onReserveSlot: onReserveSlot,
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('mostra os horários do dia no lugar de um botão só', (
    tester,
  ) async {
    final slots = [
      _slot('q1', '19:00'),
      _slot('q2', '20:00'),
      _slot('q1', '21:00'),
    ];
    await _pump(tester, _item(picked: slots.first, cardSlots: slots));

    expect(find.text('RESERVAR HOJE'), findsOneWidget);
    for (final s in slots) {
      expect(find.text(s.startTime), findsOneWidget);
    }
    expect(find.text('Reservar'), findsNothing);
  });

  testWidgets('tocar num horário reserva aquele horário', (tester) async {
    final slots = [_slot('q1', '19:00'), _slot('q2', '20:00')];
    ArenaSlot? reserved;
    var opened = 0;
    await _pump(
      tester,
      _item(picked: slots.first, cardSlots: slots),
      onOpenArena: () => opened++,
      onReserveSlot: (s) => reserved = s,
    );

    await tester.tap(find.text('20:00'));
    await tester.pump();

    expect(reserved?.id, 'q2-20:00');
    expect(opened, 0, reason: 'o horário não abre a arena');
  });

  testWidgets('a linha "Ver arena" abre os detalhes da arena', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      _item(picked: _slot('q1', '19:00')),
      onOpenArena: () => opened++,
    );

    expect(find.text('Ver arena'), findsOneWidget);
    expect(find.text('Fotos, estrutura e avaliações'), findsOneWidget);
    await tester.tap(find.byKey(const Key('arena-card-view-arena')));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('sem a lista do card, ainda oferece o horário escolhido', (
    tester,
  ) async {
    await _pump(tester, _item(picked: _slot('q1', '19:00')));

    expect(find.text('19:00'), findsOneWidget);
  });

  testWidgets('outro dia aparece no rótulo dos horários', (tester) async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await _pump(tester, _item(picked: _slot('q1', '19:00', day: tomorrow)));

    expect(find.text('RESERVAR AMANHÃ'), findsOneWidget);
  });

  testWidgets('sem horário livre, avisa e mantém o caminho para a arena', (
    tester,
  ) async {
    await _pump(tester, _item());

    expect(find.text('Sem horário livre neste dia'), findsOneWidget);
    expect(find.byKey(const Key('arena-card-slots')), findsNothing);
    expect(find.text('Ver arena'), findsOneWidget);
  });
}
