import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

ArenaSlot _slot(String court, String start) {
  final now = DateTime.now();
  final h = int.parse(start.substring(0, 2)) + 1;
  return ArenaSlot(
    id: '$court-$start',
    arenaId: 'a1',
    courtId: court,
    date: DateTime(now.year, now.month, now.day),
    startTime: start,
    endTime: '${h.toString().padLeft(2, '0')}:00',
    rawStatus: 'available',
  );
}

FilteredArenaSearchResult _item({ArenaSlot? picked}) {
  return FilteredArenaSearchResult(
    result: ArenaSearchResult(
      arena: _arena,
      selectedSlot: picked,
      courtName: picked == null ? null : 'Quadra 1 – Vôlei',
      isExactMatch: picked != null,
      minutesDistance: picked == null ? null : 60,
      displayPricePerHourReais: 60,
      availableCourtsCount: picked == null ? 0 : 12,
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
  testWidgets('mostra o próximo horário e as duas ações', (tester) async {
    await _pump(tester, _item(picked: _slot('q1', '19:00')),
        onReserveSlot: (_) {});

    expect(find.text('Próximo: 19:00'), findsOneWidget);
    expect(find.text('Quadra 1 – Vôlei · em 60 min'), findsOneWidget);
    expect(find.text('Ver arena'), findsOneWidget);
    expect(find.text('Reservar 19:00'), findsOneWidget);
  });

  testWidgets('"Reservar HH:MM" reserva o horário sem abrir a arena', (
    tester,
  ) async {
    final slot = _slot('q2', '20:00');
    ArenaSlot? reserved;
    var opened = 0;
    await _pump(
      tester,
      _item(picked: slot),
      onOpenArena: () => opened++,
      onReserveSlot: (s) => reserved = s,
    );

    await tester.tap(find.byKey(const Key('arena-card-reserve')));
    await tester.pump();

    expect(reserved?.id, 'q2-20:00');
    expect(opened, 0, reason: 'reservar não abre a arena');
  });

  testWidgets('"Ver arena" abre os detalhes da arena', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      _item(picked: _slot('q1', '19:00')),
      onOpenArena: () => opened++,
      onReserveSlot: (_) {},
    );

    await tester.tap(find.byKey(const Key('arena-card-view-arena')));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('sem horário livre, fica só "Ver arena"', (tester) async {
    await _pump(tester, _item(), onReserveSlot: (_) {});

    expect(find.text('Sem disponibilidade'), findsOneWidget);
    expect(find.byKey(const Key('arena-card-reserve')), findsNothing);
    expect(find.byKey(const Key('arena-card-view-arena')), findsOneWidget);
  });

  testWidgets('sem ação de reservar, não mostra o botão', (tester) async {
    await _pump(tester, _item(picked: _slot('q1', '19:00')));

    expect(find.text('Próximo: 19:00'), findsOneWidget);
    expect(find.byKey(const Key('arena-card-reserve')), findsNothing);
  });
}
