import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/auth/auth_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/data/slot_vacancy_alert_service.dart';
import 'package:nexago_app/features/arenas/data/waitlist_repository.dart';
import 'package:nexago_app/features/arenas/domain/arena_booking_confirm_args.dart';
import 'package:nexago_app/features/arenas/domain/arena_booking_waitlist_entry.dart';
import 'package:nexago_app/features/arenas/domain/arena_court.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arena_peak_rule.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';
import 'package:nexago_app/features/arenas/domain/arenas_providers.dart';
import 'package:nexago_app/features/arenas/domain/slot_vacancy_alert.dart';
import 'package:nexago_app/features/arenas/domain/slot_vacancy_alerts_provider.dart';
import 'package:nexago_app/features/arenas/domain/slots_providers.dart';
import 'package:nexago_app/features/arenas/domain/slots_suggestion_models.dart';
import 'package:nexago_app/features/arenas/domain/slots_suggestions_providers.dart';
import 'package:nexago_app/features/arenas/domain/waitlist_providers.dart';
import 'package:nexago_app/features/arenas/presentation/court_slots_view.dart';
import 'package:nexago_app/features/arenas/presentation/slots_page.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/slots/court_slots_widgets.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';

/// Fiação da tela de horários numa arena em que o atleta escolhe a quadra
/// (canvas Q2): horário primeiro, quadras embaixo, fila na quadra ocupada.
final day = DateTime(2030, 11, 8);

const arena = ArenaListItem(
  id: 'a1',
  name: 'Arena Sol',
  locationLabel: 'Goiânia, GO',
  pricePerHourReais: 70,
  surfaces: ['Areia'],
);

const courts = [
  ArenaCourt(id: 'q1', name: 'Quadra 1', basePricePerHourReais: 70),
  ArenaCourt(id: 'q2', name: 'Quadra 2', basePricePerHourReais: 70),
  ArenaCourt(id: 'q3', name: 'Quadra 3', basePricePerHourReais: 90),
];

ArenaSlot slot(String courtId, String start, String end, String status) =>
    ArenaSlot(
      id: '$courtId-$start',
      arenaId: 'a1',
      courtId: courtId,
      date: day,
      startTime: start,
      endTime: end,
      rawStatus: status,
      priceReais: courtId == 'q3' ? 90 : 70,
    );

/// 18:00: Quadras 1 e 3 livres, Quadra 2 reservada. 19:00: 1 e 2 livres, 3
/// reservada. 20:00: 1 e 2 livres, 3 bloqueada. 21:00: tudo reservado.
final daySlots = [
  slot('q1', '18:00', '19:00', 'available'),
  slot('q2', '18:00', '19:00', 'booked'),
  slot('q3', '18:00', '19:00', 'available'),
  slot('q1', '19:00', '20:00', 'available'),
  slot('q2', '19:00', '20:00', 'available'),
  slot('q3', '19:00', '20:00', 'booked'),
  slot('q1', '20:00', '21:00', 'available'),
  slot('q2', '20:00', '21:00', 'available'),
  slot('q3', '20:00', '21:00', 'blocked'),
  slot('q1', '21:00', '22:00', 'booked'),
  slot('q2', '21:00', '22:00', 'booked'),
  slot('q3', '21:00', '22:00', 'booked'),
];

const peakNight = ArenaPeakRule(
  id: 'r1',
  active: true,
  label: 'Pico',
  courtIds: [],
  weekdays: [],
  startTime: '19:00',
  endTime: '21:00',
  minDurationMinutes: 120,
);

class _FakeWaitlistRepository implements WaitlistRepository {
  final joined = <({String courtId, String start, String end})>[];

  @override
  Future<String> join({
    required String arenaId,
    required String courtId,
    required String dateKey,
    required String startTime,
    required String endTime,
    String? arenaName,
    String? courtName,
  }) async {
    joined.add((courtId: courtId, start: startTime, end: endTime));
    return 'w1';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAlertService implements SlotVacancyAlertService {
  final subscribed = <String>[];
  final unsubscribed = <String>[];

  @override
  Future<void> subscribe({
    required String userId,
    required SlotVacancyAlertKey key,
    String? arenaName,
    String? courtName,
  }) async {
    expect(key.startTime, isNull, reason: 'aviso do dia inteiro');
    subscribed.add(key.courtId);
  }

  @override
  Future<void> unsubscribe({
    required String userId,
    required SlotVacancyAlertKey key,
  }) async {
    unsubscribed.add(key.courtId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<List<Object?>> pumpSlots(
  WidgetTester tester, {
  List<ArenaPeakRule> peakRules = const [],
  List<ArenaBookingWaitlistEntry> waitlist = const [],
  WaitlistRepository? waitlistRepository,
  String? initialCourtId,
  String? initialStartTime,
  Map<DateTime, List<ArenaSlot>>? slotsByDay,
  List<SlotsSuggestion> suggestions = const [],
  List<SlotVacancyAlert> dayAlerts = const [],
  SlotVacancyAlertService? alertService,
  List<Uri>? openedSlots,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await initializeDateFormatting('pt_BR');

  final confirmExtras = <Object?>[];
  final router = GoRouter(
    initialLocation: '/arena/a1/slots',
    routes: [
      GoRoute(
        path: AppRoutes.arenaSlots,
        name: AppRouteNames.arenaSlots,
        builder: (context, state) {
          openedSlots?.add(state.uri);
          return SlotsPage(
            arenaId: 'a1',
            initialDate: day,
            initialCourtId: initialCourtId,
            initialStartTime: initialStartTime,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.arenaBookingConfirm,
        name: AppRouteNames.arenaBookingConfirm,
        builder: (context, state) {
          confirmExtras.add(state.extra);
          return const Scaffold(body: Text('confirmação'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        arenaByIdProvider.overrideWith((ref, id) => Stream.value(arena)),
        courtsStreamProvider.overrideWith((ref, id) => Stream.value(courts)),
        arenaDaySlotsProvider.overrideWith(
          (ref, params) => Stream.value(
            slotsByDay == null ? daySlots : slotsByDay[params.day] ?? const [],
          ),
        ),
        courtSlotsSmartSuggestionsProvider.overrideWith(
          (ref, params) async => suggestions,
        ),
        slotVacancyDayAlertsProvider.overrideWith(
          (ref, query) => Stream.value(dayAlerts),
        ),
        arenaPeakRulesProvider.overrideWith(
          (ref, id) => Stream.value(peakRules),
        ),
        myWaitlistStreamProvider.overrideWith((ref) => Stream.value(waitlist)),
        if (waitlistRepository != null)
          waitlistRepositoryProvider.overrideWithValue(waitlistRepository),
        if (alertService != null) ...[
          slotVacancyAlertServiceProvider.overrideWithValue(alertService),
          athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        ],
        if (waitlistRepository != null || alertService != null) ...[
          authServiceProvider.overrideWithValue(
            AuthService(
              MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u1')),
            ),
          ),
        ],
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  // Sugestões e avisos do dia chegam depois da grade.
  await tester.pump();
  return confirmExtras;
}

Finder timeChip(String start) => find.byKey(Key('court-time-$start'));
Finder courtRow(String courtId) => find.byKey(Key('court-row-$courtId'));
Finder inRow(String courtId, String text) =>
    find.descendant(of: courtRow(courtId), matching: find.text(text));

Finder durationCard(String label) => find.descendant(
      of: find.byKey(const Key('capacity-durations')),
      matching: find.text(label),
    );

final saturday = DateTime(2030, 11, 9);

/// Sexta com todas as quadras reservadas; sábado com a Quadra 3 livre.
final fullDay = <DateTime, List<ArenaSlot>>{
  day: [
    slot('q1', '18:00', '19:00', 'booked'),
    slot('q2', '18:00', '19:00', 'booked'),
    slot('q3', '18:00', '19:00', 'blocked'),
  ],
  saturday: [
    for (final s in [
      slot('q1', '18:00', '19:00', 'booked'),
      slot('q3', '18:00', '19:00', 'available'),
    ])
      ArenaSlot(
        id: s.id,
        arenaId: s.arenaId,
        courtId: s.courtId,
        date: saturday,
        startTime: s.startTime,
        endTime: s.endTime,
        rawStatus: s.rawStatus,
        priceReais: s.priceReais,
      ),
  ],
};

final nextDaySuggestion = SlotsSuggestion(
  kind: SlotsSuggestionKind.nextDay,
  title: 'Sáb, 9 nov · Quadra 3 · 18h',
  subtitle: 'Próximo dia com quadra livre',
  actionLabel: 'Ir',
  actionStyle: SlotsSuggestionActionStyle.outlined,
  icon: Icons.calendar_month_rounded,
  iconBackground: Colors.green,
  arenaId: 'a1',
  courtId: 'q3',
  date: saturday,
  startTime: '18:00',
  endTime: '19:00',
);

const nearbySuggestion = SlotsSuggestion(
  kind: SlotsSuggestionKind.nearbyArena,
  title: 'Arena Mar · 19h',
  subtitle: 'A 2.0 km · 3 horários na sexta-feira',
  actionLabel: 'Ver',
  actionStyle: SlotsSuggestionActionStyle.outlined,
  icon: Icons.place_rounded,
  iconBackground: Colors.orange,
  arenaId: 'a2',
  courtId: 'm1',
  startTime: '19:00',
  arena: ArenaListItem(
    id: 'a2',
    name: 'Arena Mar',
    locationLabel: 'Goiânia, GO',
    pricePerHourReais: 80,
  ),
);

FilledButton continueButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continuar'));

void main() {
  testWidgets('abre pelos horários, com quantas quadras estão livres em cada',
      (tester) async {
    await pumpSlots(tester);

    expect(find.byType(CourtSlotsView), findsOneWidget);
    expect(find.text('Reservar horário'), findsOneWidget);
    expect(find.text('Arena Sol'), findsOneWidget);
    expect(find.text('Que horas?'), findsOneWidget);
    expect(
      find.descendant(of: timeChip('18:00'), matching: find.text('2 quadras')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: timeChip('21:00'), matching: find.text('Lotado')),
      findsOneWidget,
    );
    expect(durationCard('1h'), findsOneWidget);
    expect(find.textContaining('desde R'), findsNWidgets(3));

    // Sem horário escolhido: nenhuma quadra na tela e o botão apagado.
    expect(find.byType(CourtSlotRow), findsNothing);
    expect(
      find.text('Escolha um horário para ver as quadras livres.'),
      findsOneWidget,
    );
    expect(find.text('Escolha um horário'), findsOneWidget);
    expect(continueButton(tester).onPressed, isNull);
  });

  testWidgets('não mostra os selos antigos nem o texto cortado da fila',
      (tester) async {
    await pumpSlots(tester);
    await tester.tap(timeChip('18:00'));
    await tester.pump();

    expect(find.textContaining('MAIS POPULAR'), findsNothing);
    expect(find.textContaining('grade fixa'), findsNothing);
    expect(find.textContaining('ENTRAR NA'), findsNothing);
    expect(find.textContaining('ÚLTIMO SLOT'), findsNothing);
  });

  testWidgets('escolher o horário mostra as quadras, livres na frente',
      (tester) async {
    await pumpSlots(tester);

    await tester.tap(timeChip('18:00'));
    await tester.pump();

    expect(find.text('Quadras às 18:00'), findsOneWidget);
    final rows = tester.widgetList<CourtSlotRow>(find.byType(CourtSlotRow));
    expect([for (final r in rows) r.row.court.id], ['q1', 'q3', 'q2']);
    expect([for (final r in rows) r.selected], [true, false, false]);
    expect(inRow('q1', 'Areia · livre até 22:00'), findsNothing);
    expect(inRow('q1', 'Areia · livre até 21:00'), findsOneWidget);
    expect(inRow('q2', 'Ocupada neste horário'), findsOneWidget);
    expect(inRow('q2', 'Lista de espera'), findsOneWidget);

    expect(find.textContaining('Sex, 8 nov · 18:00–19:00'), findsOneWidget);
    expect(find.textContaining('Quadra 1 · 1h · R'), findsOneWidget);
    expect(continueButton(tester).onPressed, isNotNull);
  });

  testWidgets('continuar leva a quadra escolhida para a confirmação',
      (tester) async {
    final extras = await pumpSlots(tester);

    await tester.tap(timeChip('18:00'));
    await tester.pump();
    await tester.tap(courtRow('q3'));
    await tester.pump();
    expect(find.textContaining('Quadra 3 · 1h · R'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    final args = extras.single as ArenaBookingConfirmArgs;
    expect(args.courtId, 'q3');
    expect(args.courtName, 'Quadra 3');
    expect(args.capacity, isFalse);
    expect(args.startTime, '18:00');
    expect(args.endTime, '19:00');
    expect(args.amountReais, 90);
    expect(args.selectedSlotStartTimes, ['18:00']);
    expect(args.isValid, isTrue);
  });

  testWidgets('a duração refaz a grade e soma os slots da reserva',
      (tester) async {
    final extras = await pumpSlots(tester);

    await tester.tap(durationCard('2h'));
    await tester.pump();
    // 2h a partir das 18:00 só fecha na Quadra 1.
    expect(
      find.descendant(of: timeChip('18:00'), matching: find.text('1 quadra')),
      findsOneWidget,
    );

    await tester.tap(timeChip('18:00'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    final args = extras.single as ArenaBookingConfirmArgs;
    expect(args.courtId, 'q1');
    expect(args.endTime, '20:00');
    expect(args.amountReais, 140);
    expect(args.selectedSlotStartTimes, ['18:00', '19:00']);
  });

  testWidgets('horário e quadra do link já vêm escolhidos', (tester) async {
    await pumpSlots(tester, initialCourtId: 'q3', initialStartTime: '18:00');

    expect(find.text('Quadras às 18:00'), findsOneWidget);
    expect(find.textContaining('Quadra 3 · 1h · R'), findsOneWidget);
    expect(continueButton(tester).onPressed, isNotNull);
  });

  testWidgets('a quadra preferida segue escolhida no próximo horário livre',
      (tester) async {
    await pumpSlots(tester);

    await tester.tap(timeChip('19:00'));
    await tester.pump();
    await tester.tap(courtRow('q2'));
    await tester.pump();
    await tester.tap(timeChip('20:00'));
    await tester.pump();

    expect(find.textContaining('Quadra 2 · 1h · R'), findsOneWidget);
  });

  group('horário de pico', () {
    testWidgets('mostra "mín. 2h" no horário e na quadra, sem deixar reservar',
        (tester) async {
      final extras = await pumpSlots(tester, peakRules: const [peakNight]);

      expect(
        find.descendant(of: timeChip('19:00'), matching: find.text('mín. 2h')),
        findsOneWidget,
      );

      await tester.tap(timeChip('19:00'));
      await tester.pump();

      expect(
        inRow('q1', 'Horário concorrido · mínimo de 2h'),
        findsOneWidget,
      );
      expect(
        find.text('Reserva mínima de 2h neste horário'),
        findsOneWidget,
      );
      expect(continueButton(tester).onPressed, isNull);
      expect(extras, isEmpty);
    });

    testWidgets('"Ver 2h" troca a duração e libera a reserva do horário',
        (tester) async {
      final extras = await pumpSlots(tester, peakRules: const [peakNight]);

      await tester.tap(timeChip('19:00'));
      await tester.pump();
      await tester.tap(inRow('q1', 'Ver 2h'));
      await tester.pump();

      expect(find.textContaining('Sex, 8 nov · 19:00–21:00'), findsOneWidget);
      expect(find.textContaining('Quadra 1 · 2h · R'), findsOneWidget);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      final args = extras.single as ArenaBookingConfirmArgs;
      expect(args.startTime, '19:00');
      expect(args.endTime, '21:00');
      expect(args.selectedSlotStartTimes, ['19:00', '20:00']);
    });
  });

  group('lista de espera', () {
    testWidgets('horário lotado abre as quadras para entrar na fila',
        (tester) async {
      final repository = _FakeWaitlistRepository();
      final extras = await pumpSlots(tester, waitlistRepository: repository);

      await tester.tap(timeChip('21:00'));
      await tester.pump();

      expect(find.text('Lista de espera'), findsNWidgets(3));
      expect(find.text('Sem quadra livre neste horário'), findsOneWidget);
      expect(continueButton(tester).onPressed, isNull);

      await tester.tap(inRow('q2', 'Lista de espera'));
      await tester.pumpAndSettle();
      expect(find.text('Entrar na lista de espera?'), findsOneWidget);
      expect(
        find.textContaining('21:00–22:00 em Quadra 2'),
        findsOneWidget,
      );

      await tester.tap(find.text('Entrar na fila'));
      await tester.pumpAndSettle();

      expect(repository.joined, [
        (courtId: 'q2', start: '21:00', end: '22:00'),
      ]);
      expect(extras, isEmpty);
    });

    testWidgets('quem já está na fila vê "Você está na fila"', (tester) async {
      await pumpSlots(
        tester,
        waitlist: const [
          ArenaBookingWaitlistEntry(
            id: 'w1',
            arenaId: 'a1',
            courtId: 'q2',
            dateKey: '2030-11-08',
            startTime: '18:00',
            endTime: '19:00',
            athleteId: 'u1',
            status: ArenaBookingWaitlistStatus.waiting,
          ),
        ],
      );

      await tester.tap(timeChip('18:00'));
      await tester.pump();

      expect(inRow('q2', 'Você está na fila'), findsOneWidget);
      expect(inRow('q2', 'Lista de espera'), findsNothing);
    });

    testWidgets('quadra bloqueada pela arena não oferece fila', (tester) async {
      await pumpSlots(tester);

      await tester.tap(timeChip('20:00'));
      await tester.pump();

      expect(inRow('q3', 'Ocupada neste horário'), findsOneWidget);
      expect(inRow('q3', 'Lista de espera'), findsNothing);
    });
  });

  group('dia lotado', () {
    testWidgets('traz o aviso do dia, as sugestões e o "Avisar quando liberar"',
        (tester) async {
      await pumpSlots(
        tester,
        slotsByDay: fullDay,
        suggestions: [nextDaySuggestion, nearbySuggestion],
      );

      expect(
        find.descendant(of: timeChip('18:00'), matching: find.text('Lotado')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('court-day-block')), findsOneWidget);
      expect(find.text('Sexta-feira lotou.'), findsOneWidget);
      expect(
        find.textContaining('Ou veja 2 alternativas abaixo.'),
        findsOneWidget,
      );
      expect(find.text('SUGESTÕES INTELIGENTES'), findsOneWidget);
      expect(find.text('Sáb, 9 nov · Quadra 3 · 18h'), findsOneWidget);
      expect(find.text('Arena Mar · 19h'), findsOneWidget);
      expect(find.text('Avisar quando liberar'), findsOneWidget);
      expect(find.text('Ativar'), findsOneWidget);
      expect(find.textContaining('Dia lotado. Toque'), findsNothing);
    });

    testWidgets('dia aberto não mostra o bloco', (tester) async {
      await pumpSlots(tester, suggestions: [nextDaySuggestion]);

      expect(find.byKey(const Key('court-day-block')), findsNothing);
      expect(find.text('Avisar quando liberar'), findsNothing);
    });

    testWidgets('dia sem grade mostra o bloco no lugar da grade',
        (tester) async {
      await pumpSlots(tester, slotsByDay: {day: const []});

      expect(find.byType(CourtTimesGrid), findsNothing);
      expect(find.text('Sem horários neste dia'), findsOneWidget);
      expect(
        find.text('A arena não abriu horários para este dia.'),
        findsOneWidget,
      );
      expect(find.text('Sem horários neste dia. Escolha outro dia.'),
          findsNothing);
      expect(find.text('Avisar quando liberar'), findsOneWidget);
    });

    testWidgets('a fila do horário lotado segue acima do bloco',
        (tester) async {
      await pumpSlots(tester, slotsByDay: fullDay);

      await tester.tap(timeChip('18:00'));
      await tester.pump();

      expect(find.text('Quadras às 18:00'), findsOneWidget);
      expect(inRow('q1', 'Lista de espera'), findsOneWidget);
      expect(find.byKey(const Key('court-day-block')), findsOneWidget);
    });

    testWidgets('"Ir" abre o próximo dia com o horário e a quadra escolhidos',
        (tester) async {
      final extras = await pumpSlots(
        tester,
        slotsByDay: fullDay,
        suggestions: [nextDaySuggestion],
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Ir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('court-day-block')), findsNothing);
      expect(find.text('Quadras às 18:00'), findsOneWidget);
      expect(find.textContaining('Sáb, 9 nov · 18:00–19:00'), findsOneWidget);
      expect(find.textContaining('Quadra 3 · 1h · R'), findsOneWidget);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      final args = extras.single as ArenaBookingConfirmArgs;
      expect(args.courtId, 'q3');
      expect(args.date, saturday);
    });

    testWidgets('arena perto abre os horários dela', (tester) async {
      final opened = <Uri>[];
      await pumpSlots(
        tester,
        slotsByDay: fullDay,
        suggestions: const [nearbySuggestion],
        openedSlots: opened,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Ver'));
      await tester.pumpAndSettle();

      final nearby = opened.where((u) => u.path == '/arena/a2/slots');
      expect(nearby, isNotEmpty);
      expect(nearby.last.queryParameters, {
        'date': '2030-11-08',
        'courtId': 'm1',
        'startTime': '19:00',
      });
    });

    testWidgets('"Ativar" liga o aviso do dia em todas as quadras',
        (tester) async {
      final service = _FakeAlertService();
      await pumpSlots(
        tester,
        slotsByDay: fullDay,
        dayAlerts: const [
          SlotVacancyAlert(
            id: 'x',
            arenaId: 'a1',
            courtId: 'q2',
            dateKey: '2030-11-08',
          ),
        ],
        alertService: service,
      );

      await tester.tap(find.text('Ativar'));
      await tester.pumpAndSettle();

      expect(service.subscribed, ['q1', 'q3']);
      expect(
        find.text(
            'Você será avisado se abrir vaga em alguma quadra neste dia.'),
        findsOneWidget,
      );
    });

    testWidgets('com o aviso em todas as quadras, "Ativo" desliga',
        (tester) async {
      final service = _FakeAlertService();
      await pumpSlots(
        tester,
        slotsByDay: fullDay,
        dayAlerts: [
          for (final c in courts)
            SlotVacancyAlert(
              id: c.id,
              arenaId: 'a1',
              courtId: c.id,
              dateKey: '2030-11-08',
            ),
        ],
        alertService: service,
      );

      await tester.tap(find.text('Ativo'));
      await tester.pumpAndSettle();

      expect(service.unsubscribed, ['q1', 'q2', 'q3']);
      expect(service.subscribed, isEmpty);
    });
  });
}
