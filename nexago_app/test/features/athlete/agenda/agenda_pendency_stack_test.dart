import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/formatting/app_currency_format.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pendency_stack.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

final _pill = find.byKey(const Key('agenda-pendency-stack'));
final _fan = find.byKey(const Key('agenda-pendency-fan'));
final _header = find.byKey(const Key('agenda-pendency-fan-header'));

Finder _inFan(Finder finder) => find.descendant(of: _fan, matching: finder);
Finder _inPill(Finder finder) => find.descendant(of: _pill, matching: finder);

Future<void> _pump(
  WidgetTester tester, {
  List<AgendaPendency> pendencies = const [],
  int scheduleOffers = 0,
  bool waitlistOffer = false,
  PendingArenaReview? review,
  Brightness brightness = Brightness.dark,
}) => pumpAgendaRouterHost(
  tester,
  const Padding(
    padding: EdgeInsets.fromLTRB(16, 105, 16, 0),
    child: Align(alignment: Alignment.topCenter, child: AgendaPendencyStack()),
  ),
  overrides: agendaPendencyOverrides(
    pendencies: pendencies,
    scheduleOffers: scheduleOffers,
    waitlistOffer: waitlistOffer,
    review: review,
  ),
  brightness: brightness,
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_pill);
  await pumpAgendaTransition(tester);
}

void main() {
  setUpAll(setUpAgendaPassTests);

  group('fechada', () {
    testWidgets('sem nada para fazer, some', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester);

      expect(_pill, findsNothing);
      expect(tester.getSize(find.byType(AgendaPendencyStack)).height, 0);
    });

    testWidgets('contagem, total e a frase da mais urgente', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: agendaThreePendencies);

      expect(_inPill(find.text('Precisa de você')), findsOneWidget);
      expect(_inPill(find.text('3')), findsOneWidget);
      expect(_inPill(find.text('Pix do Clubinho')), findsOneWidget);
      expect(_inPill(find.text(formatBRL(205))), findsOneWidget);
    });

    testWidgets('só convite: sem total em dinheiro', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: [agendaThreePendencies[1]]);

      expect(find.text('Convite de dupla de Marina Prado'), findsOneWidget);
      expect(find.textContaining(r'R$'), findsNothing);
    });

    testWidgets('vaga de plano e de espera contam; a avaliação não', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await _pump(
        tester,
        pendencies: agendaThreePendencies,
        scheduleOffers: 1,
        waitlistOffer: true,
        review: agendaPendingReview,
      );

      expect(_inPill(find.text('5')), findsOneWidget);
      expect(find.text('Abriu vaga no seu horário'), findsOneWidget);
    });

    testWidgets('mostra os cartões de trás só com mais de um item, na mesma '
        'altura', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: agendaThreePendencies);
      expect(find.byKey(const Key('agenda-pendency-behind-1')), findsOneWidget);
      expect(find.byKey(const Key('agenda-pendency-behind-2')), findsOneWidget);
      final many = tester.getSize(find.byType(AgendaPendencyStack)).height;

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, pendencies: [agendaThreePendencies.first]);
      expect(find.byKey(const Key('agenda-pendency-behind-1')), findsNothing);
      expect(tester.getSize(find.byType(AgendaPendencyStack)).height, many);
    });

    testWidgets('só avaliação: a pílula vira a pergunta, com a estrela', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await _pump(tester, review: agendaPendingReview);

      expect(find.text('Como foi jogar na Arena Litoral?'), findsOneWidget);
      expect(find.text('Precisa de você'), findsNothing);
      expect(_inPill(find.byIcon(Icons.star_outline_rounded)), findsOneWidget);
    });

    testWidgets('o leitor de tela ouve um botão com o resumo', (tester) async {
      final semantics = tester.ensureSemantics();
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: agendaThreePendencies);

      expect(
        find.bySemanticsLabel(
          'Precisa de você, 3. ${formatBRL(205)}. Pix do Clubinho. '
          'Abrir pendências',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('leque', () {
    testWidgets('mostra tudo, na ordem, com o cabeçalho no lugar da pílula', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await _pump(
        tester,
        pendencies: agendaThreePendencies,
        scheduleOffers: 1,
        waitlistOffer: true,
        review: agendaPendingReview,
      );
      await _open(tester);

      expect(
        tester.getTopLeft(_header),
        tester.getTopLeft(_pill),
        reason: 'o cabeçalho abre onde a pílula estava',
      );
      final tops = [
        for (final text in [
          'Abriu vaga no seu horário',
          'Abriu vaga na lista de espera',
          'Pix do Clubinho',
          'Convite de dupla',
          'Mensalidade de janeiro',
          'Como foi jogar na Arena Litoral?',
        ])
          tester.getTopLeft(_inFan(find.text(text))).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(_inFan(find.text('Mais urgente primeiro')), findsOneWidget);
    });

    testWidgets('mostra todas as pendências, sem "Ver todas"', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(
        tester,
        pendencies: [
          for (var i = 1; i <= 12; i++) agendaCharge('c$i', 'Cobrança $i', 10),
        ],
      );
      await _open(tester);

      expect(find.textContaining('Ver todas'), findsNothing);
      await tester.scrollUntilVisible(
        _inFan(find.text('Cobrança 12')),
        200,
        scrollable: _inFan(find.byType(Scrollable)),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getBottomLeft(_inFan(find.text('Cobrança 12'))).dy,
        lessThan(844 - 34),
      );
    });

    testWidgets('fecha na seta', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: agendaThreePendencies);
      await _open(tester);
      await tester.tap(_header);
      await pumpAgendaTransition(tester);

      expect(_fan, findsNothing);
      expect(_pill, findsOneWidget);
    });

    testWidgets('fecha ao tocar fora, não ao tocar num cartão', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, review: agendaPendingReview);
      await _open(tester);
      await tester.tap(_inFan(find.text('Toque numa estrela para avaliar')));
      await pumpAgendaTransition(tester);
      expect(_fan, findsOneWidget);

      await tester.tapAt(const Offset(195, 780));
      await pumpAgendaTransition(tester);
      expect(_fan, findsNothing);
    });

    testWidgets('fecha com o voltar do aparelho', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, pendencies: agendaThreePendencies);
      await _open(tester);
      await tester.binding.handlePopRoute();
      await pumpAgendaTransition(tester);

      expect(_fan, findsNothing);
      expect(_pill, findsOneWidget);
    });

    testWidgets('com movimento reduzido abre pronto', (tester) async {
      setAgendaPassSurface(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, pendencies: agendaThreePendencies);
      await tester.tap(_pill);
      await tester.pump();
      await tester.pump();

      final last = _inFan(find.text('Mensalidade de janeiro'));
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: last, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 1);
    });
  });

  group('cartão tocado fecha o leque e leva ao destino', () {
    final cases = [
      ('Abriu vaga no seu horário', '/meus-planos-horario'),
      ('Abriu vaga na lista de espera', '/athlete/lista-de-espera'),
      ('Convite de dupla', '/torneios-convite/inv-1'),
      ('Mensalidade de janeiro', '/teste/planos-de-treino'),
    ];
    for (final (label, location) in cases) {
      testWidgets(label, (tester) async {
        setAgendaPassSurface(tester);
        await _pump(
          tester,
          pendencies: agendaThreePendencies,
          scheduleOffers: 1,
          waitlistOffer: true,
        );
        await _open(tester);
        await tester.tap(_inFan(find.text(label)));
        await pumpAgendaTransition(tester);

        expect(find.text('destino $location'), findsOneWidget);
        // Voltar cai na Agenda, não no leque.
        await tester.binding.handlePopRoute();
        await pumpAgendaTransition(tester);
        expect(_fan, findsNothing);
        expect(_pill, findsOneWidget);
      });
    }

    testWidgets('a estrela abre a avaliação com a nota', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, review: agendaPendingReview);
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('agenda-review-star-4')));
      await pumpAgendaTransition(tester);

      expect(find.textContaining('/teste/avaliar/reserva-09'), findsOneWidget);
      expect(find.textContaining('=4'), findsOneWidget);
    });
  });

  testWidgets('"Agora não" tira a avaliação; sem mais nada, o leque fecha', (
    tester,
  ) async {
    setAgendaPassSurface(tester);
    await _pump(tester, review: agendaPendingReview);
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('agenda-review-dismiss')));
    await pumpAgendaTransition(tester);
    await pumpAgendaTransition(tester);

    expect(_fan, findsNothing);
    expect(_pill, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    for (final fit in agendaFitScenarios) {
      testWidgets('cabe em ${fit.size} × ${fit.scale} (${brightness.name})', (
        tester,
      ) async {
        setAgendaFitScenario(tester, fit);
        await _pump(
          tester,
          pendencies: [
            agendaCharge(
              'longa',
              'Reserva · Quadra 2 · 19/11 19:00',
              12345.67,
              state: AthleteChargeState.overdue,
              payee: 'Arena Pé na Areia do Setor Bueno',
              dueDate: '2027-01-05',
            ),
            ...agendaThreePendencies,
          ],
          scheduleOffers: 1,
          waitlistOffer: true,
          review: agendaPendingReview,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AgendaPendencyStack)).height,
          kAgendaPendencyStackHeight,
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
