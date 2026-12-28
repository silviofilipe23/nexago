import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/presentation/lancar_placar/lancar_placar_page.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_actions_bar.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

final _today = DateTime(2027, 1, 12, 19);
final _duringGame = DateTime(2027, 1, 12, 19, 30);
final _afterGame = DateTime(2027, 1, 12, 20, 10);

Widget _bar(AthleteAgendaItem item, {DateTime? now}) => Center(
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: AgendaPassActionsBar(item: item, now: now ?? agendaPassTestNow),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  AthleteAgendaItem item, {
  DateTime? now,
  FakePeladaDrafts? drafts,
  Brightness brightness = Brightness.dark,
}) async {
  await pumpAgendaRouterHost(
    tester,
    _bar(item, now: now),
    overrides: agendaActionOverrides(drafts: drafts),
    brightness: brightness,
  );
  await tester.pump(const Duration(milliseconds: 300));
}

/// Rótulo do botão laranja e as dicas dos redondos, da esquerda à direita.
(String?, List<String>) _labels(WidgetTester tester) {
  final texts = tester.widgetList<Text>(
    find.descendant(
      of: find.byType(AgendaPassActionsBar),
      matching: find.byType(Text),
    ),
  );
  return (
    texts.isEmpty ? null : texts.single.data,
    [
      for (final tip in tester.widgetList<Tooltip>(find.byType(Tooltip)))
        tip.message ?? '',
    ],
  );
}

final _scenarios =
    <
      ({
        String name,
        AthleteAgendaItem item,
        DateTime now,
        String? primary,
        List<String> round,
      })
    >[
      (
        name: 'reserva hoje',
        item: agendaPassRental('reserva-12', _today),
        now: agendaPassTestNow,
        primary: 'Como chegar',
        round: ['Pôr no calendário', 'Postar no story'],
      ),
      (
        name: 'reserva a pagar',
        item: agendaPassRental(
          'reserva-12',
          _today,
          rawStatus: 'pending_payment',
          needsPayment: true,
          amountReais: 120,
        ),
        now: agendaPassTestNow,
        primary: 'Pagar R\$ 120',
        round: ['Como chegar', 'Pôr no calendário'],
      ),
      (
        name: 'reserva em andamento',
        item: agendaPassRental('reserva-12', _today, now: _duringGame),
        now: _duringGame,
        primary: 'Marcar ao vivo',
        round: ['Digitar o placar'],
      ),
      (
        name: 'reserva encerrada',
        item: agendaPassRental('reserva-12', _today, now: _afterGame),
        now: _afterGame,
        primary: 'Lançar placar',
        round: ['Postar no story'],
      ),
      (
        name: 'Clubinho com Pix',
        item: agendaPassClub('c13', DateTime(2027, 1, 13, 18, 30)),
        now: agendaPassTestNow,
        primary: 'Pagar Pix',
        round: ['Como chegar', 'Pôr no calendário'],
      ),
      (
        name: 'aula longe',
        item: agendaPassClass('a20', DateTime(2027, 1, 20, 7)),
        now: agendaPassTestNow,
        primary: 'Pôr no calendário',
        round: ['Como chegar'],
      ),
      (
        name: 'Bora Jogar',
        item: agendaPassFriendly('m14', DateTime(2027, 1, 14, 20)),
        now: agendaPassTestNow,
        primary: 'Ver jogo',
        round: ['Pôr no calendário'],
      ),
      (
        name: 'torneio ao vivo',
        item: agendaPassTournament(
          't1',
          DateTime(2027, 1, 12),
          DateTime(2027, 1, 13),
          isLive: true,
        ),
        now: agendaPassTestNow,
        primary: 'Ver chave',
        round: ['Ver torneio'],
      ),
    ];

void main() {
  setUpAll(setUpAgendaPassTests);

  for (final s in _scenarios) {
    testWidgets('${s.name}: ${s.primary} + ${s.round.length}', (tester) async {
      setAgendaPassSurface(tester);
      await _pump(tester, s.item, now: s.now);

      final (primary, round) = _labels(tester);
      expect(primary, s.primary);
      expect(round, s.round);
    });
  }

  testWidgets('marcação guardada vira "Continuar marcação"', (tester) async {
    setAgendaPassSurface(tester);
    await _pump(
      tester,
      agendaPassRental('reserva-12', _today, now: _duringGame),
      now: _duringGame,
      drafts: FakePeladaDrafts(agendaScoreDraft()),
    );

    final (primary, round) = _labels(tester);
    expect(primary, 'Continuar marcação');
    expect(round, ['Digitar o placar']);
  });

  testWidgets('reserva que ainda não começou nem pergunta pela marcação', (
    tester,
  ) async {
    final drafts = FakePeladaDrafts(agendaScoreDraft());
    setAgendaPassSurface(tester);
    await _pump(tester, agendaPassRental('reserva-12', _today), drafts: drafts);

    expect(drafts.loads, 0);
  });

  testWidgets('sem nenhuma ação a barra some', (tester) async {
    setAgendaPassSurface(tester);
    // Aula de hoje cedo, já dada pelo próprio atleta.
    await _pump(
      tester,
      agendaPassClass('a12', DateTime(2027, 1, 12, 7), isTeacher: true),
    );

    expect(tester.getSize(find.byType(AgendaPassActionsBar)).height, 0);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('o toque executa a ação', (tester) async {
    setAgendaPassSurface(tester);
    await _pump(
      tester,
      agendaPassRental('reserva-12', _today, now: _afterGame),
      now: _afterGame,
    );
    await tester.tap(find.text('Lançar placar'));
    await pumpAgendaTransition(tester);

    expect(find.byType(LancarPlacarPage), findsOneWidget);
  });

  testWidgets('o botão redondo também, e diz o que faz ao leitor de tela', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    setAgendaPassSurface(tester);
    final day = DateTime(2027, 1, 12);
    await _pump(tester, agendaPassTournament('t1', day, day, isLive: true));
    final trophy = find.bySemanticsLabel('Ver torneio');
    expect(trophy, findsOneWidget);
    expect(
      tester.getSemantics(trophy),
      isSemantics(isButton: true, hasTapAction: true, label: 'Ver torneio'),
    );

    await tester.tap(find.byTooltip('Ver torneio'));
    await pumpAgendaTransition(tester);

    expect(find.text('destino /teste/torneio/t1'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('trocar de passe não muda a altura', (tester) async {
    setAgendaPassSurface(tester);
    final front = ValueNotifier(agendaPassRental('reserva-12', _today));
    addTearDown(front.dispose);
    await pumpAgendaRouterHost(
      tester,
      ValueListenableBuilder(
        valueListenable: front,
        builder: (_, item, _) => _bar(item),
      ),
      overrides: agendaActionOverrides(),
    );
    await tester.pump(const Duration(milliseconds: 300));

    front.value = agendaPassClub('c13', DateTime(2027, 1, 13, 18, 30));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getSize(find.byType(AgendaPassActionsBar)).height, 56);
    }
    expect(find.text('Pagar Pix'), findsOneWidget);
    expect(find.byTooltip('Postar no story'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    for (final fit in agendaFitScenarios) {
      testWidgets('cabe em ${fit.size} × ${fit.scale} (${brightness.name})', (
        tester,
      ) async {
        setAgendaFitScenario(tester, fit);
        for (final s in _scenarios) {
          await _pump(tester, s.item, now: s.now, brightness: brightness);

          expect(tester.takeException(), isNull, reason: s.name);
          final bar = tester.getRect(find.byType(AgendaPassActionsBar));
          expect(bar.height, 56, reason: s.name);
          for (final button in find.byType(InkWell).evaluate()) {
            final box = button.renderObject! as RenderBox;
            expect(box.size.width, greaterThanOrEqualTo(56), reason: s.name);
          }
        }
      });
    }
  }
}
