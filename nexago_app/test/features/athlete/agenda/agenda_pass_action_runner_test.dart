import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/data/pelada_live_draft_store.dart';
import 'package:nexago_app/features/arenas/presentation/booking_result_page.dart';
import 'package:nexago_app/features/arenas/presentation/booking_story_page.dart';
import 'package:nexago_app/features/arenas/presentation/lancar_placar/lancar_placar_page.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/booking_details_page.dart';
import 'package:nexago_app/features/athlete/presentation/class_story_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_action_runner.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

final _rental = agendaPassRental('reserva-12', DateTime(2027, 1, 12, 19));
final _club = agendaPassClub('c13', DateTime(2027, 1, 13, 18, 30));
final _tournament = agendaPassTournament(
  't1',
  DateTime(2027, 1, 16),
  DateTime(2027, 1, 17),
);

const _arena = ArenaListItem(
  id: 'arena-reserva-12',
  name: 'Arena do Cadastro',
  locationLabel: 'Goiânia',
  pricePerHourReais: 100,
  addressLine: 'Rua das Palmeiras, 10',
);

Future<void> _run(
  WidgetTester tester,
  AthleteAgendaItem item,
  AgendaPassActionKind kind, {
  FakePeladaDrafts? drafts,
  ArenaListItem? arena = _arena,
}) async {
  setAgendaPassSurface(tester);
  await pumpAgendaRouterHost(
    tester,
    Center(
      child: Consumer(
        builder: (context, ref, _) {
          // Como a barra de ações: alguém está ouvindo o rascunho.
          final rental = item.rental;
          if (rental != null) {
            ref.watch(peladaLiveDraftProvider(rental.bookingId));
          }
          return TextButton(
            onPressed: () => runAgendaPassAction(context, ref, item, kind),
            child: const Text('agir'),
          );
        },
      ),
    ),
    overrides: agendaActionOverrides(drafts: drafts, arena: arena),
  );
  await tester.tap(find.text('agir'));
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(setUpAgendaPassTests);

  group('rotas', () {
    final cases = [
      (AgendaPassActionKind.openDetail, _club, '/clubinho/c13'),
      (AgendaPassActionKind.pay, _club, '/clubinho/c13'),
      (
        AgendaPassActionKind.tournamentBracket,
        _tournament,
        '/teste/chave/t1/misto-b',
      ),
      (AgendaPassActionKind.tournamentDetail, _tournament, '/teste/torneio/t1'),
    ];
    for (final (kind, item, location) in cases) {
      testWidgets('${kind.name} leva a $location', (tester) async {
        await _run(tester, item, kind);
        await pumpAgendaTransition(tester);

        expect(find.text('destino $location'), findsOneWidget);
      });
    }

    testWidgets('pagar a reserva abre o detalhe dela', (tester) async {
      await _run(tester, _rental, AgendaPassActionKind.pay);

      expect(
        find.byType(BookingDetailsPage, skipOffstage: false),
        findsOneWidget,
      );
      tester.takeException();
    });
  });

  group('mapa', () {
    testWidgets('reserva leva o endereço do cadastro da arena', (tester) async {
      final links = captureAgendaLinks(tester);
      await _run(tester, _rental, AgendaPassActionKind.directions);
      await tester.pump();

      expect(
        Uri.parse(links.single).queryParameters['query'],
        'Arena Pé na Areia, Rua das Palmeiras, 10',
      );
    });

    testWidgets('Clubinho procura a arena pelo nome', (tester) async {
      final links = captureAgendaLinks(tester);
      await _run(tester, _club, AgendaPassActionKind.directions);

      expect(Uri.parse(links.single).queryParameters['query'], 'Arena Litoral');
    });

    testWidgets('link que não abre avisa', (tester) async {
      captureAgendaLinks(tester, succeeds: false);
      await _run(tester, _club, AgendaPassActionKind.directions);
      await tester.pump();

      expect(find.text('Não foi possível abrir o mapa.'), findsOneWidget);
    });

    testWidgets('sem lugar nenhum avisa em vez de abrir um mapa qualquer', (
      tester,
    ) async {
      final links = captureAgendaLinks(tester);
      await _run(
        tester,
        agendaPassRental(
          'reserva-12',
          DateTime(2027, 1, 12, 19),
          arena: 'Arena',
        ),
        AgendaPassActionKind.directions,
        arena: null,
      );
      await tester.pump();

      expect(links, isEmpty);
      expect(find.text('Não foi possível abrir o mapa.'), findsOneWidget);
    });
  });

  group('calendário', () {
    testWidgets('reserva sem nome usa o do cadastro', (tester) async {
      final links = captureAgendaLinks(tester);
      await _run(
        tester,
        agendaPassRental(
          'reserva-12',
          DateTime(2027, 1, 12, 19),
          arena: 'Arena',
        ),
        AgendaPassActionKind.addToCalendar,
      );
      await tester.pump();

      final params = Uri.parse(links.single).queryParameters;
      expect(params['text'], 'Reserva · Arena do Cadastro');
      expect(params['dates'], startsWith('20270112T'));
    });

    testWidgets('demais tipos usam o evento do passe', (tester) async {
      final links = captureAgendaLinks(tester);
      await _run(tester, _club, AgendaPassActionKind.addToCalendar);

      expect(links.single, agendaItemCalendarUrl(_club));
    });

    testWidgets('torneio de dia inteiro não tem evento: avisa', (tester) async {
      final links = captureAgendaLinks(tester);
      await _run(tester, _tournament, AgendaPassActionKind.addToCalendar);
      await tester.pump();

      expect(links, isEmpty);
      expect(find.text('Não foi possível abrir o calendário.'), findsOneWidget);
    });
  });

  group('story e placar', () {
    testWidgets('story da reserva leva arena, quadra e horário', (
      tester,
    ) async {
      await _run(tester, _rental, AgendaPassActionKind.postBookingStory);
      await pumpAgendaTransition(tester);

      final args = tester
          .widget<BookingStoryPage>(find.byType(BookingStoryPage))
          .args;
      expect(args.bookingId, 'reserva-12');
      expect(args.arenaName, 'Arena Pé na Areia');
      expect(args.courtName, 'Quadra 3');
      expect(args.dateKey, '2027-01-12');
      expect((args.startTime, args.endTime), ('19:00', '20:00'));
    });

    testWidgets('story do resultado abre o pós-jogo', (tester) async {
      await _run(tester, _rental, AgendaPassActionKind.postResultStory);
      await pumpAgendaTransition(tester);

      expect(find.byType(BookingResultPage), findsOneWidget);
    });

    testWidgets('story da aula abre o editor do treino', (tester) async {
      await _run(
        tester,
        agendaClassWithEntry(myMark: 'present', status: 'completed'),
        AgendaPassActionKind.postClassStory,
      );

      expect(find.byType(ClassStoryPage, skipOffstage: false), findsOneWidget);
      tester.takeException();
    });

    for (final (kind, mode) in [
      (AgendaPassActionKind.scoreLive, LancarPlacarMode.live),
      (AgendaPassActionKind.continueScoring, LancarPlacarMode.live),
      (AgendaPassActionKind.scoreTyped, LancarPlacarMode.typed),
      (AgendaPassActionKind.launchScore, LancarPlacarMode.typed),
    ]) {
      testWidgets('${kind.name} abre o placar em ${mode.name}', (tester) async {
        await _run(tester, _rental, kind);
        await pumpAgendaTransition(tester);

        final page = tester.widget<LancarPlacarPage>(
          find.byType(LancarPlacarPage),
        );
        expect(page.mode, mode);
      });
    }

    testWidgets('na volta do placar a marcação guardada é relida', (
      tester,
    ) async {
      final drafts = FakePeladaDrafts();
      await _run(
        tester,
        _rental,
        AgendaPassActionKind.scoreTyped,
        drafts: drafts,
      );
      await pumpAgendaTransition(tester);
      final before = drafts.loads;

      Navigator.of(tester.element(find.byType(LancarPlacarPage))).pop();
      await pumpAgendaTransition(tester);

      expect(drafts.loads, greaterThan(before));
    });
  });

  group('ação que não é do tipo', () {
    for (final kind in AgendaPassActionKind.values) {
      // Esses três avisam ou abrem o detalhe do próprio tipo.
      if (kind == AgendaPassActionKind.openDetail ||
          kind == AgendaPassActionKind.directions ||
          kind == AgendaPassActionKind.addToCalendar) {
        continue;
      }
      testWidgets('${kind.name} no Bora Jogar não faz nada', (tester) async {
        await _run(
          tester,
          agendaPassFriendly('m14', DateTime(2027, 1, 14, 20)),
          kind,
        );
        await pumpAgendaTransition(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('agir'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
      });
    }
  });
}
