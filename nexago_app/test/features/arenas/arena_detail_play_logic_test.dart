import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_play_logic.dart';
import 'package:nexago_app/features/organizer_public_profile/data/organizer_event_mapper.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';

ArenaClubSession _session({
  String date = '2026-12-10',
  String start = '19:00',
  String end = '21:00',
  int capacity = 12,
  int confirmed = 8,
}) {
  return ArenaClubSession(
    id: 's1',
    clubId: 'c1',
    arenaId: 'a1',
    arenaName: 'Arena',
    clubName: 'Clubinho',
    date: date,
    startTime: start,
    endTime: end,
    courtIds: const ['q1'],
    courtNames: const ['Quadra 1'],
    capacity: capacity,
    priceReais: 35,
    cancelWindowHours: 12,
    allowOnsitePayment: true,
    confirmedCount: confirmed,
    pendingCount: 0,
    status: 'scheduled',
    source: 'manual',
  );
}

TournamentDetail _detail({DateTime? opens, DateTime? closes}) {
  return organizerEventFromMap('e1', {
    'name': 'Open de Verão',
    'listingStatus': 'open',
    'sport': 'beachTennis',
    'startAt': Timestamp.fromDate(DateTime.utc(2026, 12, 19, 12)),
    if (opens != null) 'registrationOpensAt': Timestamp.fromDate(opens),
    if (closes != null) 'registrationClosesAt': Timestamp.fromDate(closes),
    'categories': [
      {'id': 'c1', 'categoryName': 'Misto', 'maxTeams': 16},
    ],
  })!
      .detail;
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('clubHourLabel', () {
    test('whole hours drop the minutes', () {
      expect(clubHourLabel('19:00'), '19h');
      expect(clubHourLabel('08:00'), '8h');
    });

    test('half hours keep them', () {
      expect(clubHourLabel('19:30'), '19h30');
    });

    test('anything else comes back as is', () {
      expect(clubHourLabel('à noite'), 'à noite');
    });
  });

  test('clubSessionWhenLabel reads weekday, day/month and the range', () {
    expect(clubSessionWhenLabel(_session()), 'Qui 10/12 · 19h às 21h');
    expect(
      clubSessionWhenLabel(_session(date: '', start: '7:30', end: '9:00')),
      '7h30 às 9h',
    );
  });

  test('clubSessionStartLabel reads weekday, day/month and the start', () {
    expect(clubSessionStartLabel(_session()), 'Qui 10/12 · 19h');
    expect(clubSessionStartLabel(_session(date: '', start: '7:30')), '7h30');
  });

  test('clubSessionSpotsLabel counts spots or says the list is full', () {
    expect(clubSessionSpotsLabel(_session(confirmed: 8)), '4 vagas');
    expect(clubSessionSpotsLabel(_session(confirmed: 11)), '1 vaga');
    expect(clubSessionSpotsLabel(_session(confirmed: 12)), 'Lista cheia');
  });

  group('arenaEventStatusLabels', () {
    test('open registration shows the deadline', () {
      final labels = arenaEventStatusLabels(
        OrganizerEventBadge.registrationOpen,
        _detail(closes: DateTime.utc(2026, 12, 14, 23)),
      );
      expect(labels.title, 'Inscrições');
      expect(labels.caption, 'até 14/12');
    });

    test('open registration without a deadline says it is open', () {
      final labels = arenaEventStatusLabels(
        OrganizerEventBadge.registrationOpen,
        _detail(),
      );
      expect(labels.caption, 'abertas');
    });

    test('coming soon shows when it opens', () {
      final labels = arenaEventStatusLabels(
        OrganizerEventBadge.comingSoon,
        _detail(opens: DateTime.utc(2026, 12, 20, 12)),
      );
      expect(labels.title, 'Em breve');
      expect(labels.caption, 'abre 20/12');
    });

    test('closed, sold out and live have their own words', () {
      final detail = _detail();
      expect(
        arenaEventStatusLabels(OrganizerEventBadge.registrationClosed, detail)
            .caption,
        'encerradas',
      );
      expect(
        arenaEventStatusLabels(OrganizerEventBadge.soldOut, detail).title,
        'Esgotado',
      );
      expect(
        arenaEventStatusLabels(OrganizerEventBadge.live, detail).title,
        'Ao vivo',
      );
    });
  });
}
