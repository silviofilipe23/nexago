import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/booking_details_page.dart';
import 'package:nexago_app/features/athlete/presentation/class_session_detail_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_item_navigation.dart';

import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

/// Toca num botão que chama [action] com o contexto da tela.
Future<void> _run(
  WidgetTester tester,
  void Function(BuildContext context) action,
) async {
  setAgendaPassSurface(tester);
  await pumpAgendaRouterHost(
    tester,
    Center(
      child: Builder(
        builder: (context) => TextButton(
          onPressed: () => action(context),
          child: const Text('abrir'),
        ),
      ),
    ),
    overrides: agendaActionOverrides(),
  );
  await tester.tap(find.text('abrir'));
  await tester.pump();
}

void main() {
  setUpAll(setUpAgendaPassTests);

  Future<void> open(WidgetTester tester, AthleteAgendaItem item) =>
      _run(tester, (context) => openAgendaItemDetail(context, item));

  group('detalhe por tipo', () {
    testWidgets('reserva abre o detalhe com os dados dela', (tester) async {
      await open(
        tester,
        agendaPassRental('reserva-12', DateTime(2027, 1, 12, 19)),
      );

      final page = tester.widget<BookingDetailsPage>(
        find.byType(BookingDetailsPage, skipOffstage: false),
      );
      expect(page.bookingId, 'reserva-12');
      expect(page.arenaName, 'Arena Pé na Areia');
      expect(page.courtName, 'Quadra 3');
      // A tela em si lê o Firebase; aqui só importa que foi ela que abriu.
      tester.takeException();
    });

    testWidgets('aula do aluno abre o detalhe do treino', (tester) async {
      await open(tester, agendaClassWithEntry());

      expect(
        find.byType(ClassSessionDetailPage, skipOffstage: false),
        findsOneWidget,
      );
      tester.takeException();
    });

    testWidgets('aula que o atleta dá não abre nada', (tester) async {
      await open(tester, agendaClassWithEntry(role: 'teacher'));
      await pumpAgendaTransition(tester);

      expect(find.byType(ClassSessionDetailPage), findsNothing);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('experimental abre o centro', (tester) async {
      await open(tester, agendaTrialClass);
      await pumpAgendaTransition(tester);

      expect(find.text('destino /competir/aulas/ct/ct-1'), findsOneWidget);
    });

    testWidgets('Clubinho abre a sessão', (tester) async {
      await open(tester, agendaPassClub('c13', DateTime(2027, 1, 13, 18)));
      await pumpAgendaTransition(tester);

      expect(find.text('destino /clubinho/c13'), findsOneWidget);
    });

    testWidgets('Bora Jogar abre o jogo', (tester) async {
      await open(tester, agendaPassFriendly('m14', DateTime(2027, 1, 14, 20)));
      await pumpAgendaTransition(tester);

      expect(find.text('destino /bora-jogar/m14'), findsOneWidget);
    });

    testWidgets('torneio abre o torneio', (tester) async {
      final day = DateTime(2027, 1, 16);
      await open(tester, agendaPassTournament('t1', day, day));
      await pumpAgendaTransition(tester);

      expect(find.text('destino /teste/torneio/t1'), findsOneWidget);
    });

    testWidgets('desafio avisa que ainda não existe', (tester) async {
      await open(
        tester,
        agendaItemWithoutPayload(AthleteAgendaItemKind.challenge),
      );

      expect(find.text('Desafios em breve no app.'), findsOneWidget);
    });

    for (final kind in AthleteAgendaItemKind.values) {
      if (kind == AthleteAgendaItemKind.challenge) continue;
      testWidgets('${kind.name} sem o dado do tipo: fica na tela', (
        tester,
      ) async {
        await open(tester, agendaItemWithoutPayload(kind));
        await pumpAgendaTransition(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('abrir'), findsOneWidget);
      });
    }
  });

  group('chave do torneio', () {
    AthleteAgendaTournamentPayload payload({
      String id = 't1',
      String category = 'misto-b',
    }) => AthleteAgendaTournamentPayload(
      tournamentId: id,
      registrationId: 'r1',
      isLive: true,
      categoryId: category,
    );

    testWidgets('abre a chave da categoria', (tester) async {
      await _run(tester, (c) => openAgendaTournamentBracket(c, payload()));
      await pumpAgendaTransition(tester);

      expect(find.text('destino /teste/chave/t1/misto-b'), findsOneWidget);
    });

    testWidgets('sem categoria avisa e abre o torneio', (tester) async {
      await _run(
        tester,
        (c) => openAgendaTournamentBracket(c, payload(category: ' ')),
      );
      await pumpAgendaTransition(tester);

      expect(find.text('destino /teste/torneio/t1'), findsOneWidget);
      expect(
        find.text('Categoria indisponível. Abrindo detalhes do torneio.'),
        findsOneWidget,
      );
    });

    testWidgets('sem torneio só avisa', (tester) async {
      await _run(
        tester,
        (c) => openAgendaTournamentBracket(c, payload(id: '')),
      );
      await pumpAgendaTransition(tester);

      expect(find.text('Torneio indisponível.'), findsOneWidget);
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('detalhe sem torneio só avisa', (tester) async {
      await _run(tester, (c) => openAgendaTournamentDetail(c, ' '));
      await pumpAgendaTransition(tester);

      expect(find.text('Torneio indisponível.'), findsOneWidget);
    });
  });
}
