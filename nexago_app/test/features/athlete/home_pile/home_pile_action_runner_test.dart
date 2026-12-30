import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/booking_story_providers.dart';
import 'package:nexago_app/features/arenas/presentation/booking_story_page.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_registration_progress_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/booking_invite_model.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_actions.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_session.dart';
import 'package:nexago_app/features/athlete/presentation/booking_details_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_invite_sheet.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/home_banners/application/home_banners_providers.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';

import 'home_pile_body_test_support.dart';
import 'home_pile_test_support.dart';

/// Presença sem rede: responde quando o teste manda.
class _FakePresence implements ClassPresenceRepository {
  final calls = <String>[];
  final answer = Completer<ClassRsvpResult>();

  @override
  Future<ClassRsvpResult> respond({
    required String sessionId,
    required bool going,
    String? reason,
    String? message,
  }) {
    calls.add('$sessionId:$going');
    return answer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRegistrations implements TournamentPartnerInviteService {
  _FakeRegistrations([this.error]);

  final Object? error;
  final cancelled = <String>[];

  @override
  Future<void> cancelRegistration(String registrationId) async {
    cancelled.add(registrationId);
    final error = this.error;
    if (error != null) throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTracker implements HomeBannerTracker {
  final log = <String>[];

  @override
  void mark(HomeBanner banner, HomeBannerMark mark) => log.add(mark.name);

  @override
  void hide(HomeBanner banner) => log.add('hide');
}

List<String> _captureLinks(WidgetTester tester, {bool succeeds = true}) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final links = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method != 'launch') return null;
    links.add((call.arguments as Map)['url'] as String);
    return succeeds;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return links;
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(PileTestFrame, skipOffstage: false)),
);

Finder _button(HomePileActionKind kind) =>
    find.byKey(ValueKey('home-pile-action-${kind.name}'));

/// Monta o cartão de verdade e toca na ação.
Future<void> _tap(
  WidgetTester tester,
  HomePileCard card,
  HomePileActionKind kind, {
  List<Override> overrides = const [],
  List<Override>? base,
}) async {
  setPileSurface(tester);
  await pumpPileHost(
    tester,
    PileTestFrame(card: card, size: const Size(358, 406)),
    overrides: [...base ?? pileBodyOverrides(), ...overrides],
  );
  await tester.tap(_button(kind));
  await tester.pump();
}

const _plan = LessonPlanView(
  id: 'v1',
  planId: 'pl1',
  professorName: 'Renata',
  lessonTitle: 'Ataque',
  date: '2026-12-24',
);

HomePileTrainingCard _trainingWithPlan() {
  final card = pileTrainingCard(pileTraining(rsvp: 'going'));
  return HomePileTrainingCard(
    training: card.training,
    state: card.state,
    dayLabel: card.dayLabel,
    plan: _plan,
  );
}

HomePilePendingCard _bookingInviteCard() => pilePendingCard(
  HomePendingKind.bookingInvite,
  source: BookingInvite.fromMap('conv-1', const {}),
);

void main() {
  setUpAll(setUpHomePileBodyTests);

  group('abre a tela certa', () {
    final invite = pilePartnerInvite();
    final cases = <(HomePileActionKind, HomePileCard, String)>[
      (
        HomePileActionKind.openFocus,
        pileFocusCard(match: pileMatchSoon),
        '/teste/focus/t1',
      ),
      (HomePileActionKind.openTrainings, pileTrainingCard(), '/teste/treinos'),
      (
        HomePileActionKind.trainingCheckIn,
        pileTrainingCard(
          pileTraining(startAt: pileNow.add(const Duration(minutes: 30))),
        ),
        '/teste/checkin/s1',
      ),
      (
        HomePileActionKind.openLessonPlan,
        _trainingWithPlan(),
        '/teste/plano/v1',
      ),
      (HomePileActionKind.openCharges, pileChargesCard(), '/teste/cobrancas'),
      (
        HomePileActionKind.openBookingInvite,
        _bookingInviteCard(),
        '/convite/conv-1',
      ),
      (
        HomePileActionKind.openPartnerInvite,
        pilePendingCard(HomePendingKind.partnerInviteReceived, source: invite),
        '/teste/convite/i1',
      ),
      (
        HomePileActionKind.reviewTournament,
        pilePendingCard(HomePendingKind.tournamentReview, source: pileReview()),
        '/teste/avaliar/t1',
      ),
      (
        HomePileActionKind.openInviteRegistration,
        pilePendingCard(HomePendingKind.partnerInviteWaiting, source: invite),
        '/teste/inscricao/t1?',
      ),
      (
        HomePileActionKind.openCenterInvite,
        pilePendingCard(HomePendingKind.trainingCenterInvite),
        '/teste/treinos/adicionar',
      ),
      (
        HomePileActionKind.openFeedback,
        pilePendingCard(HomePendingKind.trainingFeedback, source: _plan),
        '/teste/plano/v1',
      ),
      (
        HomePileActionKind.continueRegistration,
        HomePileRegistrationCard(pileThreeSteps()),
        '/teste/inscricao/t1?',
      ),
      (
        HomePileActionKind.findPartner,
        const HomePileFirstReserveCard(),
        '/teste/bora-jogar',
      ),
      (
        HomePileActionKind.openTournament,
        HomePileFirstTournamentCard(pileTournament()),
        '/teste/torneio/t1',
      ),
      (
        HomePileActionKind.browseTournaments,
        HomePileFirstTournamentCard(pileTournament()),
        '/teste/torneios',
      ),
    ];
    for (final (kind, card, location) in cases) {
      testWidgets(kind.name, (tester) async {
        await _tap(tester, card, kind);
        await pumpPileTransition(tester);

        expect(find.textContaining('destino $location'), findsOneWidget);
      });
    }

    for (final (kind, card, _) in cases.where(
      (c) => c.$3.startsWith('/teste/inscricao/'),
    )) {
      testWidgets('${kind.name} diz que veio da Início', (tester) async {
        await _tap(tester, card, kind);
        await pumpPileTransition(tester);

        expect(find.textContaining('from=home'), findsOneWidget);
      });
    }

    testWidgets('reservar leva ao mapa de quadras da aba Jogar', (
      tester,
    ) async {
      await _tap(
        tester,
        const HomePileFirstReserveCard(),
        HomePileActionKind.reserveCourt,
      );

      final container = _container(tester);
      expect(
        container.read(athleteShellTabIndexProvider),
        athleteShellJogarTabIndex,
      );
      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
    });
  });

  group('reserva', () {
    for (final (kind, status) in const [
      (HomePileActionKind.payBooking, 'PENDING_PAYMENT'),
      (HomePileActionKind.bookingCheckIn, 'CHECKIN_OPEN'),
      (HomePileActionKind.bookingDetails, 'CONFIRMED'),
    ]) {
      testWidgets('${kind.name} abre os detalhes', (tester) async {
        await _tap(tester, pileBookingCard(pileBooking(status: status)), kind);

        final page = tester.widget<BookingDetailsPage>(
          find.byType(BookingDetailsPage, skipOffstage: false),
        );
        expect(page.bookingId, 'b1');
        expect(page.startAt, DateTime(2026, 12, 23, 19));
        // A página de verdade busca dados que este teste não monta.
        tester.takeException();
      });
    }

    testWidgets('como chegar procura a arena no mapa', (tester) async {
      final links = _captureLinks(tester);
      await _tap(tester, pileBookingCard(), HomePileActionKind.directions);
      await tester.pump();

      expect(
        Uri.parse(links.single).queryParameters['query'],
        'Arena Pé na Areia',
      );
    });

    testWidgets('mapa que não abre avisa', (tester) async {
      _captureLinks(tester, succeeds: false);
      await _tap(tester, pileBookingCard(), HomePileActionKind.directions);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Não foi possível abrir o mapa.'), findsOneWidget);
    });

    testWidgets('convidar abre a folha com as vagas', (tester) async {
      await _tap(
        tester,
        pileBookingCard(),
        HomePileActionKind.inviteToBooking,
        base: pileBodyOverrides(team: pileTeam(confirmed: 2)),
      );

      final sheet = tester.widget<BookingInviteSheet>(
        find.byType(BookingInviteSheet, skipOffstage: false),
      );
      expect(sheet.bookingId, 'b1');
      expect(sheet.openSlots, 2);
      expect(sheet.playingUids, {'me', 'u2'});
      tester.takeException();
    });

    testWidgets('postar no story abre o editor', (tester) async {
      await _tap(
        tester,
        pileBookingCard(),
        HomePileActionKind.postBookingStory,
        overrides: [
          bookingStorySourceProvider('b1').overrideWith((ref) => null),
        ],
      );

      expect(
        find.byType(BookingStoryPage, skipOffstage: false),
        findsOneWidget,
      );
      tester.takeException();
    });
  });

  group('presença no treino', () {
    testWidgets('Vou espera, ignora o segundo toque e dá ciência', (
      tester,
    ) async {
      final presence = _FakePresence();
      final card = pileTrainingCard();
      await _tap(
        tester,
        card,
        HomePileActionKind.trainingGoing,
        overrides: [
          classPresenceRepositoryProvider.overrideWithValue(presence),
        ],
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(
        _button(HomePileActionKind.trainingGoing),
        warnIfMissed: false,
      );
      await tester.tap(_button(HomePileActionKind.later), warnIfMissed: false);
      await tester.pump();
      expect(presence.calls, ['s1:true']);
      final session = homePileSessionProvider;
      expect(_container(tester).read(session).deferred, isEmpty);

      presence.answer.complete(const ClassRsvpResult(credit: null));
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_container(tester).read(session).acknowledged.single.id, card.id);
    });

    for (final (name, error, message) in [
      (
        'recusa do servidor',
        const ClassPresenceException('A aula já começou.'),
        'A aula já começou.',
      ),
      (
        'falha inesperada',
        StateError('detalhe interno'),
        'Não foi possível confirmar sua presença',
      ),
    ]) {
      testWidgets('$name: avisa e o cartão fica', (tester) async {
        final presence = _FakePresence();
        await _tap(
          tester,
          pileTrainingCard(),
          HomePileActionKind.trainingGoing,
          overrides: [
            classPresenceRepositoryProvider.overrideWithValue(presence),
          ],
        );
        presence.answer.completeError(error);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining(message), findsOneWidget);
        expect(find.textContaining('detalhe interno'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(
          _container(tester).read(homePileSessionProvider).acknowledged,
          isEmpty,
        );
      });
    }

    testWidgets('Não vou abre a folha com o motivo', (tester) async {
      await _tap(
        tester,
        pileTrainingCard(),
        HomePileActionKind.trainingNotGoing,
      );
      await pumpPileTransition(tester);

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      tester.takeException();
    });
  });

  testWidgets('pagar uma cobrança abre a fatura', (tester) async {
    final links = _captureLinks(tester);
    await _tap(tester, pileChargesCard(), HomePileActionKind.payCharge);
    await tester.pump();

    expect(links, ['https://example.com']);
  });

  group('cancelar inscrição', () {
    List<Override> overrides(_FakeRegistrations service) => [
      tournamentPartnerInviteServiceProvider.overrideWithValue(service),
      myTournamentRegistrationsProvider.overrideWith(
        (ref) => Stream.value(const []),
      ),
      athleteHomeInProgressRegistrationsProvider.overrideWith(
        (ref) async => const [],
      ),
    ];

    Future<_FakeRegistrations> ask(WidgetTester tester, [Object? error]) async {
      final service = _FakeRegistrations(error);
      await _tap(
        tester,
        HomePileRegistrationCard(pileThreeSteps()),
        HomePileActionKind.cancelRegistration,
        overrides: overrides(service),
      );
      await pumpPileTransition(tester);
      expect(find.text('Cancelar inscrição?'), findsOneWidget);
      return service;
    }

    testWidgets('Voltar não cancela nada', (tester) async {
      final service = await ask(tester);
      await tester.tap(find.text('Voltar'));
      await pumpPileTransition(tester);

      expect(service.cancelled, isEmpty);
    });

    testWidgets('confirmar cancela e avisa', (tester) async {
      final service = await ask(tester);
      await tester.tap(find.text('Cancelar inscrição'));
      await pumpPileTransition(tester);

      expect(service.cancelled, ['r1']);
      expect(find.textContaining('Inscrição cancelada'), findsOneWidget);
    });

    testWidgets('recusa do servidor mostra o motivo', (tester) async {
      await ask(tester, TournamentPartnerInviteException('Já está paga.'));
      await tester.tap(find.text('Cancelar inscrição'));
      await pumpPileTransition(tester);

      expect(find.textContaining('Já está paga.'), findsOneWidget);
    });
  });

  group('novidade', () {
    testWidgets('abrir marca o toque e vai ao destino', (tester) async {
      final tracker = _FakeTracker();
      await _tap(
        tester,
        HomePileNewsCard(pileNews()),
        HomePileActionKind.openNews,
        overrides: [homeBannerTrackerProvider.overrideWithValue(tracker)],
      );
      await pumpPileTransition(tester);

      expect(tracker.log, ['clicked']);
      expect(find.text('destino /teste/bora-jogar'), findsOneWidget);
    });

    testWidgets('dispensar marca e esconde', (tester) async {
      final tracker = _FakeTracker();
      await _tap(
        tester,
        HomePileNewsCard(pileNews()),
        HomePileActionKind.dismissNews,
        overrides: [homeBannerTrackerProvider.overrideWithValue(tracker)],
      );

      expect(tracker.log, ['dismissed', 'hide']);
    });
  });

  group('sessão', () {
    testWidgets('Depois adia', (tester) async {
      await _tap(tester, pileChargesCard(), HomePileActionKind.later);
      expect(
        _container(tester).read(homePileSessionProvider).deferred.single.id,
        'pending:p1',
      );
    });

    testWidgets('Já vi dá ciência', (tester) async {
      await _tap(tester, pileBookingCard(), HomePileActionKind.acknowledge);
      expect(
        _container(tester).read(homePileSessionProvider).acknowledged.single.id,
        'booking:b1',
      );
    });
  });
}
