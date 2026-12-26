import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/athlete_podiums.dart';
import 'package:nexago_app/features/tournaments/domain/my_tournaments_agenda.dart';
import 'package:nexago_app/features/tournaments/domain/my_tournaments_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';

import 'my_tournaments/page_test_support.dart';

void main() {
  setUpAll(initializeNexagoEventTimezone);

  MyTournamentEnrollment enrolled(MyTournamentRegistration r) =>
      MyTournamentEnrollment(registration: r);

  MyTournamentEnrollment dated(DateTime? start, [DateTime? end]) =>
      enrolled(registration('d', 'D', start: start, end: end));

  group('datas', () {
    test('um dia, dois dias, vários e virada de mês', () {
      String label(DateTime start, [DateTime? end]) =>
          myTournamentDateLabel(dated(start, end));
      expect(label(day(2027, 1, 16)), 'Sáb 16 jan');
      expect(label(day(2027, 1, 16), day(2027, 1, 17)), 'Sáb 16 e dom 17 jan');
      expect(label(day(2027, 1, 16), day(2027, 1, 20)), '16 a 20 jan');
      expect(
        label(day(2027, 1, 31), day(2027, 2, 1)),
        'Dom 31 jan e seg 1 fev',
      );
      expect(label(day(2027, 1, 30), day(2027, 2, 2)), '30 jan a 2 fev');
    });

    test('contagem', () {
      int? days(DateTime? start, [DateTime? end]) =>
          myTournamentDaysUntil(dated(start, end), clock);
      expect(days(day(2027, 1, 16)), 9);
      expect(days(day(2027, 1, 8)), 1);
      expect(days(day(2027, 1, 7)), 0);
      expect(days(day(2027, 1, 6), day(2027, 1, 8)), 0);
      expect(days(day(2027, 1, 5)), -2);
      expect(days(null), isNull);
    });

    test('ao vivo é hoje mesmo sem data', () {
      final live = enrolled(
        registration('v', 'V', listing: TournamentListingStatus.live),
      );
      expect(myTournamentDaysUntil(live, clock), 0);
    });
  });

  group('pendência', () {
    test('falta de parceiro vem antes do pagamento', () {
      expect(myTournamentNeedOf(openVolei), MyTournamentNeed.partner);
      expect(myTournamentNeedOf(liga), MyTournamentNeed.payment);
    });

    test('fila, paga e aguardando organizador não pedem nada', () {
      expect(myTournamentNeedOf(outono), MyTournamentNeed.none);
      expect(myTournamentNeedOf(copa), MyTournamentNeed.none);
      final reserved = registration('r', 'R', reserved: true);
      expect(myTournamentNeedOf(reserved), MyTournamentNeed.none);
    });
  });

  test('local sem os rótulos de preenchimento do mapper', () {
    String place(String line) =>
        myTournamentPlace(enrolled(registration('p', 'P', place: line)));
    expect(place('Arena Sul · Brasília'), 'Arena Sul, Brasília');
    expect(
      place('Local a confirmar · Cidade a confirmar'),
      'Local a confirmar',
    );
    expect(place(''), '');
  });

  group('dia de jogo', () {
    test('sem equipe reconhecida não inventa lado nem campanha', () {
      final info = buildMyMatchDay(
        next: nextOf(quarterFinal()),
        registrations: const [],
        matches: playedToday,
        now: eventDay,
      );
      expect(info.opponents, isEmpty);
      expect(info.results, isEmpty);
      expect(info.registrationId, isNull);
    });

    test('campanha só com os jogos encerrados de hoje', () {
      final info = buildMyMatchDay(
        next: nextOf(quarterFinal()),
        registrations: [copa],
        matches: <TournamentMatch>[...playedToday, quarterFinal()],
        now: eventDay,
      );
      expect(info.results.map((r) => '${r.ours}x${r.theirs}'), [
        '6x3',
        '4x6',
        '6x2',
      ]);
      expect((info.wins, info.losses), (2, 1));
      expect(info.courtNumber, '3');
      expect(info.registrationId, 'copa');
    });

    test('partida de grupo leva o nome do grupo', () {
      final info = buildMyMatchDay(
        next: nextOf(match('g')),
        registrations: [copa],
        matches: const [],
        now: eventDay,
      );
      expect(info.phaseLabel, 'Grupo B');
      expect(info.opponents, isEmpty);
    });
  });

  group('pódio de uma inscrição', () {
    final a = enrolled(registration('a', 'A'));
    AthletePodium podium({String? category}) => AthletePodium(
      tournamentId: 't-a',
      tournamentName: 'A',
      place: 2,
      year: 2026,
      categoryId: category,
    );

    test('casa pela categoria', () {
      expect(
        myTournamentPodiumPlace(
          a,
          podiums: [podium(category: 'c-a')],
          completed: [a],
        ),
        2,
      );
      expect(
        myTournamentPodiumPlace(
          a,
          podiums: [podium(category: 'outra')],
          completed: [a],
        ),
        isNull,
      );
    });

    test('sem categoria, só quando não há dúvida', () {
      expect(
        myTournamentPodiumPlace(a, podiums: [podium()], completed: [a]),
        2,
      );
      expect(
        myTournamentPodiumPlace(a, podiums: [podium()], completed: [a, a]),
        isNull,
      );
    });
  });
}
