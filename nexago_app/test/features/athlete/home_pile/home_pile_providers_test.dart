import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_providers.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_session.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'home_pile_sources_test_support.dart';
import 'home_pile_test_support.dart';

/// Assiste a pilha e devolve cada valor que a tela receberia.
Future<(ProviderContainer, List<HomePile>)> _watch(PileSources sources) async {
  final container = ProviderContainer(overrides: sources.overrides);
  addTearDown(container.dispose);
  final values = <HomePile>[];
  container.listen(
    homePileProvider,
    (_, next) => values.add(next),
    fireImmediately: true,
  );
  await _settle();
  return (container, values);
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _pumpAll(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('sem sessão resolvida fica carregando', () async {
    final (_, values) = await _watch(PileSources(auth: const Stream.empty()));

    expect(values.last.phase, HomePilePhase.loading);
  });

  test('tudo vazio numa conta sem histórico: primeiros passos', () async {
    final (_, values) = await _watch(PileSources());

    expect(values.last.phase, HomePilePhase.firstSteps);
    expect(values.last.isNewAccount, isTrue);
    expect(values.last.count, 3);
    // Nunca passou por "Tudo em dia" enquanto as fontes chegavam.
    expect(
      {for (final v in values) v.phase},
      {HomePilePhase.loading, HomePilePhase.firstSteps},
    );
  });

  test('quem já reservou e não tem nada vê "Tudo em dia"', () async {
    final reads = <int>[];
    final (_, values) = await _watch(
      PileSources(
        bookings: Stream.value([pileBooking(date: '2026-01-10')]),
        bannerReads: () => reads.add(1),
      ),
    );

    expect(values.last.phase, HomePilePhase.allClear);
    expect(values.last.headline, 'Nada te esperando agora');
    // Banner e catálogo só são lidos para conta nova.
    expect(reads, isEmpty);
  });

  test('uma fonte lenta não segura os cartões que já chegaram', () async {
    final (_, values) = await _watch(
      PileSources(
        bookings: StreamController<List<MyBookingItem>>().stream,
        charges: [pileCharge()],
      ),
    );

    expect(values.last.phase, HomePilePhase.cards);
    expect(idsOf(values.last.cards), ['pending:charges']);
    expect(values.last.canDefer, isFalse);
  });

  test('pilha vazia com fonte carregando não vira "Tudo em dia"', () async {
    final (_, slowBookings) = await _watch(
      PileSources(bookings: StreamController<List<MyBookingItem>>().stream),
    );
    final (_, slowCharges) = await _watch(PileSources(charges: null));

    expect(slowBookings.last.phase, HomePilePhase.loading);
    expect(slowCharges.last.phase, HomePilePhase.loading);
  });

  test('pilha vazia com fonte em erro oferece tentar de novo', () async {
    final (_, values) = await _watch(
      PileSources(bookings: Stream.error(StateError('sem rede'))),
    );

    expect(values.last.phase, HomePilePhase.unavailable);
    expect(values.last.error, isA<StateError>());
    expect(values.last.isNewAccount, isFalse);
  });

  test('erro depois do primeiro valor não esvazia a pilha', () async {
    final bookings = StreamController<List<MyBookingItem>>();
    addTearDown(bookings.close);
    final (_, values) = await _watch(PileSources(bookings: bookings.stream));

    bookings.add([pileBooking()]);
    await _settle();
    bookings.addError(StateError('caiu'));
    await _settle();

    expect(idsOf(values.last.cards), ['booking:b1']);
  });

  test('adiar, dar ciência e desfazer', () async {
    final (container, values) = await _watch(
      PileSources(
        bookings: Stream.value([pileBooking()]),
        trainings: [pileTraining(rsvp: 'going')],
      ),
    );
    final session = container.read(homePileSessionProvider.notifier);
    final booking = values.last.front!;

    session.defer(booking);
    await _settle();
    expect(idsOf(values.last.cards).last, booking.id);

    session.acknowledge(booking);
    session.acknowledge(values.last.front!);
    await _settle();
    expect(values.last.phase, HomePilePhase.allClear);
    expect(values.last.upcoming, hasLength(2));
    expect(values.last.headline, 'Próximo: hoje, 19:00');

    session.bringToFront(booking.id);
    await _settle();
    expect(idsOf(values.last.cards), [booking.id]);

    session.clear();
    await _settle();
    expect(values.last.count, 2);
  });

  test('trocar de conta zera o estado da sessão', () async {
    final auth = StreamController<User?>();
    addTearDown(auth.close);
    final (container, _) = await _watch(
      PileSources(auth: auth.stream, bookings: Stream.value([pileBooking()])),
    );
    container.listen(homePileSessionProvider, (_, _) {});
    auth.add(MockUser(uid: 'u1'));
    await _settle();
    container
        .read(homePileSessionProvider.notifier)
        .acknowledge(pileBookingCard());

    auth.add(MockUser(uid: 'u2'));
    await _settle();

    expect(container.read(homePileSessionProvider), const HomePileSession());
  });

  test('ponto marcado no jogo não refaz a tela', () async {
    final cards = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(cards.close);
    TournamentMatchCardViewModel scored(String points) =>
        TournamentMatchCardViewModel(
          match: pileMatch(status: 'in_progress', resultA: points),
          teamA: const TournamentMatchCardTeamViewModel(
            displayName: 'Caio / Duda',
            players: [],
          ),
          teamB: const TournamentMatchCardTeamViewModel(
            displayName: 'Téo / Guga',
            players: [],
          ),
        );
    final (_, values) = await _watch(
      PileSources(
        focus: AthleteNextMatch(
          match: pileMatch(),
          tournamentId: 't1',
          tournamentName: 'Open de Verão',
          isCourtCall: false,
        ),
        cards: cards.stream,
      ),
    );
    cards.add([scored('1')]);
    await _settle();
    final before = values.length;

    cards.add([scored('2')]);
    await _settle();

    expect(idsOf(values.last.cards), ['focus:t1']);
    expect(values, hasLength(before));
  });

  testWidgets('tentar de novo refaz só a fonte que falhou', (tester) async {
    var bookingReads = 0;
    var reviewReads = 0;
    late WidgetRef widgetRef;
    HomePile? pile;
    await tester.pumpWidget(
      ProviderScope(
        overrides: PileSources(
          openBookings: () {
            bookingReads++;
            return bookingReads == 1
                ? Stream.error(StateError('sem rede'))
                : Stream.value([pileBooking()]);
          },
          openReviews: () {
            reviewReads++;
            return Stream.value(const []);
          },
        ).overrides,
        child: Consumer(
          builder: (context, ref, _) {
            widgetRef = ref;
            pile = ref.watch(homePileProvider);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await _pumpAll(tester);
    expect(pile?.phase, HomePilePhase.unavailable);

    retryHomePile(widgetRef);
    await _pumpAll(tester);

    expect(idsOf(pile!.cards), ['booking:b1']);
    expect(reviewReads, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpAll(tester);
  });

  testWidgets('o minuto só avisa a tela quando algo muda', (tester) async {
    var now = DateTime(2026, 12, 23, 23, 58);
    final container = ProviderContainer(
      overrides: PileSources(
        bookings: Stream.value([pileBooking(date: '2026-12-24')]),
        clock: () => now,
      ).overrides,
    );
    addTearDown(container.dispose);
    final values = <HomePile>[];
    final sub = container.listen(
      homePileProvider,
      (_, next) => values.add(next),
    );
    await _pumpAll(tester);
    expect(values.last.front?.summary, 'amanhã, 19:00');
    final before = values.length;

    now = DateTime(2026, 12, 23, 23, 59);
    await tester.pump(const Duration(minutes: 1));
    await _pumpAll(tester);
    expect(values, hasLength(before));

    now = DateTime(2026, 12, 24);
    await tester.pump(const Duration(minutes: 1));
    await _pumpAll(tester);
    expect(values.last.front?.summary, 'hoje, 19:00');

    // Sem ouvinte o relógio para: timer pendente derrubaria o teste.
    sub.close();
    await _pumpAll(tester);
  });
}
