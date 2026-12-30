import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_court.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_focus_ring.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_now.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_pair.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_pending.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_plan.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_receipt.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_body_registration.dart';
import 'package:nexago_app/features/home_banners/application/home_banners_providers.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/tournaments/domain/registration_progress_logic.dart';

import 'home_pile_body_test_support.dart';
import 'home_pile_test_support.dart';

const _tall = Size(358, 406);

Future<void> _pump(
  WidgetTester tester,
  HomePileCard card, {
  Size size = _tall,
  bool canDefer = true,
  Brightness brightness = Brightness.dark,
  List<Override>? overrides,
}) => pumpPileHost(
  tester,
  PileTestFrame(card: card, size: size, canDefer: canDefer),
  brightness: brightness,
  overrides: overrides,
);

Finder _action(String kind) => find.byKey(ValueKey('home-pile-action-$kind'));

Finder _actionLabel(String kind, String label) =>
    find.descendant(of: _action(kind), matching: find.text(label));

class _RecordingTracker implements HomeBannerTracker {
  final marks = <HomeBannerMark>[];

  @override
  void mark(HomeBanner banner, HomeBannerMark mark) => marks.add(mark);

  @override
  void hide(HomeBanner banner) {}
}

void main() {
  setUpAll(setUpHomePileBodyTests);

  group('o que cada cartão mostra', () {
    testWidgets('Focus: hora, quadra, contagem, duplas e a borda', (
      tester,
    ) async {
      await _pump(tester, pileFocusCard(match: pileMatchSoon));

      expect(find.text('Open de Verão'), findsOneWidget);
      expect(find.text('Quadra 3'), findsOneWidget);
      expect(find.text('começa em 25 min'), findsOneWidget);
      expect(find.text('Lia Prado e Duda Farias'), findsOneWidget);
      expect(find.byType(HomePileFocusRing), findsOneWidget);
      expect(_actionLabel('openFocus', 'Entrar no Modo Focus'), findsOneWidget);
    });

    testWidgets('Focus chamado: para onde ir, no lugar da hora', (
      tester,
    ) async {
      await _pump(
        tester,
        pileFocusCard(
          match: pileMatch(time: pileNow, queueStatus: 'on_court'),
        ),
      );

      expect(find.text('A mesa chamou sua dupla'), findsOneWidget);
      expect(find.text('Vá para a Quadra 3'), findsOneWidget);
      expect(_actionLabel('openFocus', 'Estou indo'), findsOneWidget);
    });

    testWidgets('reserva: hora, arena, quadra e jogadores', (tester) async {
      await _pump(tester, pileBookingCard());

      expect(find.text('Hoje, em 1h20'), findsOneWidget);
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('Arena Pé na Areia'), findsOneWidget);
      expect(find.text('Quadra 2, confirmada'), findsOneWidget);
      expect(find.text('4 de 4 jogadores'), findsOneWidget);
      expect(find.byType(HomePileCourt), findsOneWidget);
      expect(_actionLabel('directions', 'Como chegar'), findsOneWidget);
    });

    testWidgets('reserva com vaga: o dono convida', (tester) async {
      await _pump(
        tester,
        pileBookingCard(),
        overrides: pileBodyOverrides(team: pileTeam(confirmed: 2)),
      );

      expect(find.text('2 de 4 jogadores'), findsOneWidget);
      expect(_action('inviteToBooking'), findsOneWidget);
      expect(_action('postBookingStory'), findsNothing);
    });

    testWidgets('reserva com vaga: o convidado não convida', (tester) async {
      await _pump(
        tester,
        pileBookingCard(),
        overrides: pileBodyOverrides(
          team: pileTeam(confirmed: 2, viewerIsOwner: false),
        ),
      );

      expect(_action('inviteToBooking'), findsNothing);
    });

    testWidgets('treino sem resposta: Vou e Não vou', (tester) async {
      await _pump(tester, pileTrainingCard());

      expect(find.text('Amanhã'), findsOneWidget);
      expect(find.text('07:00'), findsOneWidget);
      expect(find.text('Treino de ataque'), findsOneWidget);
      expect(find.text('Prof. Renata, CT Maré Alta'), findsOneWidget);
      expect(_actionLabel('trainingGoing', 'Vou'), findsOneWidget);
      expect(_actionLabel('trainingNotGoing', 'Não vou'), findsOneWidget);
    });

    testWidgets('treino respondido diz a resposta', (tester) async {
      await _pump(tester, pileTrainingCard(pileTraining(rsvp: 'going')));

      expect(find.text('Presença confirmada'), findsOneWidget);
      expect(_action('trainingGoing'), findsNothing);
    });

    testWidgets('cobrança: o valor, a quem e pagar', (tester) async {
      await _pump(tester, pileChargesCard());

      expect(find.text('120,00'), findsOneWidget);
      expect(find.text('CT Maré Alta'), findsOneWidget);
      expect(find.byType(HomePileReceipt), findsOneWidget);
      expect(_action('payCharge'), findsOneWidget);
    });

    testWidgets('várias cobranças: soma e lista', (tester) async {
      await _pump(tester, pileChargesCard(4));

      expect(find.text('570,00'), findsOneWidget);
      expect(find.text('e mais 2'), findsOneWidget);
      expect(_action('openCharges'), findsOneWidget);
    });

    testWidgets('convite de dupla: os dois, falta você', (tester) async {
      await _pump(
        tester,
        pilePendingCard(
          HomePendingKind.partnerInviteReceived,
          source: pilePartnerInvite(),
          title: 'Duda Farias quer jogar com você',
          subtitle: 'Falta só você · expira em 2 dias',
        ),
      );

      final pair = tester.widget<HomePilePair>(find.byType(HomePilePair));
      expect((pair.first.initials, pair.first.isPending), ('DF', false));
      expect((pair.second.initials, pair.second.isPending), ('LP', true));
      expect(find.text('Falta só você, expira em 2 dias'), findsOneWidget);
      expect(
        _actionLabel('openPartnerInvite', 'Responder convite'),
        findsOneWidget,
      );
    });

    for (final (kind, inviterUid, partnerIsFirst) in [
      (HomePendingKind.partnerInviteReceived, 'u2', true),
      (HomePendingKind.partnerInviteWaiting, 'me', false),
      (HomePendingKind.partnerInvitePayment, 'me', false),
    ]) {
      testWidgets('convite de dupla (${kind.name}): a foto do parceiro', (
        tester,
      ) async {
        await _pump(
          tester,
          pilePendingCard(
            kind,
            source: pilePartnerInvite(inviterUid: inviterUid),
          ),
          overrides: pileBodyOverrides(
            photos: const {'u2': pilePartnerPhoto, 'me': 'https://x/errada.jpg'},
          ),
        );

        final pair = tester.widget<HomePilePair>(find.byType(HomePilePair));
        final partner = partnerIsFirst ? pair.first : pair.second;
        expect(partner.photoUrl, pilePartnerPhoto);
        expect(
          tester
              .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
              .map((image) => image.imageUrl),
          [pilePartnerPhoto],
        );
      });
    }

    testWidgets('avaliação: a pergunta, sem estrelas no cartão', (
      tester,
    ) async {
      await _pump(
        tester,
        pilePendingCard(
          HomePendingKind.tournamentReview,
          source: pileReview(),
          title: 'Como foi o Open de Verão?',
        ),
      );

      expect(find.text('Como foi o Open de Verão?'), findsOneWidget);
      expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
      expect(_actionLabel('reviewTournament', 'Avaliar'), findsOneWidget);
    });

    final genericKinds = {
      HomePendingKind.bookingInvite: 'openBookingInvite',
      HomePendingKind.trainingCenterInvite: 'openCenterInvite',
      HomePendingKind.trainingFeedback: 'openFeedback',
    };
    for (final MapEntry(key: kind, value: action) in genericKinds.entries) {
      testWidgets('${kind.name}: título, apoio e a ação', (tester) async {
        await _pump(tester, pilePendingCard(kind));

        expect(find.text('Título'), findsOneWidget);
        expect(find.text('Apoio'), findsOneWidget);
        expect(_action(action), findsOneWidget);
      });
    }

    testWidgets('inscrição: passos e o que falta', (tester) async {
      await _pump(tester, HomePileRegistrationCard(pileThreeSteps()));

      expect(find.text('Open de Verão'), findsOneWidget);
      expect(find.text('Misto B'), findsOneWidget);
      expect(find.text('Falta o pagamento'), findsOneWidget);
      expect(find.text('Passo 2 de 3'), findsOneWidget);
      final bar = tester.widget<HomePileStepsBar>(
        find.byType(HomePileStepsBar),
      );
      expect(
        [for (final s in bar.steps) s.state],
        [
          RegistrationStepState.done,
          RegistrationStepState.current,
          RegistrationStepState.todo,
        ],
      );
      expect(_action('continueRegistration'), findsOneWidget);
      expect(_action('cancelRegistration'), findsOneWidget);
    });

    testWidgets('primeira quadra: você e três vagas', (tester) async {
      await _pump(tester, const HomePileFirstReserveCard());

      expect(find.text('Reserve sua primeira quadra'), findsOneWidget);
      final court = tester.widget<HomePileCourt>(find.byType(HomePileCourt));
      expect(court.spots.first, const HomePileCourtSpot.viewer('LP'));
      expect(court.spots.where((s) => s.isOpen), hasLength(3));
      expect(_action('reserveCourt'), findsOneWidget);
    });

    testWidgets('primeiro torneio, com e sem torneio aberto', (tester) async {
      await _pump(tester, HomePileFirstTournamentCard(pileTournament()));
      expect(find.text('Open de Verão'), findsOneWidget);
      expect(find.text('Inscrições abertas'), findsOneWidget);
      expect(_action('openTournament'), findsOneWidget);

      await _pump(tester, const HomePileFirstTournamentCard(null));
      expect(find.text('Inscrições abertas'), findsNothing);
      expect(_action('browseTournaments'), findsOneWidget);
    });

    testWidgets('novidade só conta como vista quando chega à frente', (
      tester,
    ) async {
      final tracker = _RecordingTracker();
      final card = HomePileNewsCard(pileNews());
      final front = StateProvider<List<HomePileCard>>(
        (ref) => [const HomePileFirstReserveCard(), card],
      );
      await _pump(
        tester,
        card,
        overrides: [
          ...pileBodyOverrides().take(3),
          homeBannerTrackerProvider.overrideWithValue(tracker),
          homePileProvider.overrideWith(
            (ref) =>
                HomePile(phase: HomePilePhase.cards, cards: ref.watch(front)),
          ),
        ],
      );
      expect(find.text('Bora Jogar chegou'), findsOneWidget);
      expect(tracker.marks, isEmpty);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PileTestFrame)),
      );
      container.read(front.notifier).state = [card];
      await tester.pump();
      expect(tracker.marks, [HomeBannerMark.seen]);
    });
  });

  group('Depois e Já vi', () {
    testWidgets('compromisso resolvido oferece só o Já vi', (tester) async {
      await _pump(tester, pileBookingCard());
      expect(_action('acknowledge'), findsOneWidget);
      expect(_action('later'), findsNothing);
    });

    testWidgets('pendência oferece o Depois', (tester) async {
      await _pump(tester, pileChargesCard());
      expect(_action('later'), findsOneWidget);
      expect(_action('acknowledge'), findsNothing);
    });

    testWidgets('último cartão não tem Depois', (tester) async {
      await _pump(tester, pileChargesCard(), canDefer: false);
      expect(_action('later'), findsNothing);
    });
  });

  group('cabe em qualquer tamanho', () {
    const scenarios = [
      (size: Size(358, 406), scale: 1.0),
      (size: Size(358, 406), scale: 1.3),
      (size: Size(398, 500), scale: 1.0),
      // 320×568, com a pilha apertada entre o topo e a barra.
      (size: Size(288, 300), scale: 1.0),
      (size: Size(288, 250), scale: 1.3),
      (size: Size(288, 170), scale: 1.3),
      (size: Size(288, 300), scale: 2.0),
      (size: Size(700, 420), scale: 1.0),
    ];
    final galleries = {
      'comum': pileCardGallery(),
      'longo': pileLongNameGallery(),
    };
    for (final (:size, :scale) in scenarios) {
      for (final brightness in Brightness.values) {
        testWidgets('${size.width}×${size.height} em $scale, '
            '${brightness.name}', (tester) async {
          setPileSurface(tester, size: const Size(720, 900), textScale: scale);
          for (final MapEntry(key: set, value: cards) in galleries.entries) {
            for (final MapEntry(key: name, value: card) in cards.entries) {
              await _pump(tester, card, size: size, brightness: brightness);
              expect(tester.takeException(), isNull, reason: '$set/$name');
              _expectButtonsInside(tester, card, reason: '$set/$name');
            }
          }
        });
      }
    }

    testWidgets('sem altura a quadra sai e a hora fica', (tester) async {
      await _pump(tester, pileBookingCard(), size: const Size(288, 250));

      expect(find.byType(HomePileCourt), findsNothing);
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('Arena Pé na Areia'), findsOneWidget);
    });
  });

  testWidgets('a virada do minuto só refaz a contagem', (tester) async {
    var now = pileNow;
    await _pump(
      tester,
      pileBookingCard(),
      overrides: [
        homePileClockProvider.overrideWithValue(() => now),
        ...pileBodyOverrides().skip(1),
      ],
    );
    final before = tester.widget(find.byType(HomePileCourt));

    now = pileNow.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 60));

    expect(find.text('Hoje, em 1h19'), findsOneWidget);
    expect(tester.widget(find.byType(HomePileCourt)), same(before));
  });

  group('regras de texto e desenho', () {
    test('quando começa', () {
      String at(Duration delta, [String day = 'Hoje']) =>
          homePileStartsInLabel(day, pileNow.add(delta), pileNow);

      expect(at(const Duration(minutes: 40)), 'Hoje, em 40 min');
      expect(at(const Duration(seconds: 20)), 'Hoje, começa agora');
      expect(at(const Duration(hours: 20), 'Amanhã'), 'Amanhã');
      expect(at(const Duration(minutes: -5)), 'Hoje, já começou');
    });

    test('apoio vira frase e não manda tocar no cartão', () {
      expect(
        homePilePlainSubtitle('Arena Pé na Areia · Hoje, 19:00'),
        'Arena Pé na Areia, hoje, 19:00',
      );
      expect(
        homePilePlainSubtitle('Convite enviado · toque para ver'),
        'Convite enviado',
      );
    });

    test('lugares da quadra: você, quem confirmou e as vagas', () {
      expect(homePileCourtSpotsOf(null), isEmpty);
      expect(homePileCourtSpotsOf(pileTeam(confirmed: 2)), const [
        HomePileCourtSpot.viewer('LP'),
        HomePileCourtSpot.player('DF'),
        HomePileCourtSpot.open(),
        HomePileCourtSpot.open(),
      ]);
    });

    test('rede só em esporte de rede; sem esporte, com rede', () {
      expect(homePileCourtHasNet('beachTennis'), isTrue);
      expect(homePileCourtHasNet(null), isTrue);
      expect(homePileCourtHasNet('football'), isFalse);
    });
  });
}

/// Os botões ficam dentro do cartão e com altura de toque.
void _expectButtonsInside(
  WidgetTester tester,
  HomePileCard card, {
  required String reason,
}) {
  final bounds = tester.getRect(find.byType(PileTestFrame));
  final buttons = find.byWidgetPredicate(
    (w) => '${w.key}'.contains('home-pile-action-'),
  );
  expect(buttons, findsWidgets, reason: reason);
  for (final element in buttons.evaluate()) {
    final rect = tester.getRect(find.byElementPredicate((e) => e == element));
    expect(rect.height, greaterThanOrEqualTo(44), reason: reason);
    expect(rect.width, greaterThanOrEqualTo(44), reason: reason);
    expect(bounds.contains(rect.topLeft), isTrue, reason: reason);
    expect(bounds.contains(rect.bottomRight), isTrue, reason: reason);
  }
}
