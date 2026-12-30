import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/class_wallet.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

import 'wallet_fixtures.dart';

TrainingSession _t(ClassAgendaEntry e) => trainingFromClass(e, walletNow)!;

List<TrainingSession> _all() => buildTrainings(
  classes: [...walletUpcomingClasses(), ...walletHistory()],
  privateLessons: walletPrivates(),
  centers: [walletCenter()],
  now: walletNow,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await initializeNexagoEventTimezone();
  });

  group('ingresso', () {
    WalletTicket ticket(ClassAgendaEntry e, {DateTime? now}) =>
        buildWalletTicket(
          trainingFromClass(e, now ?? walletNow)!,
          now: now ?? walletNow,
          credits: const [walletCredit],
        );

    test('sem resposta pede para confirmar', () {
      final t = ticket(walletClass('2026-12-28'));
      expect(t.phase, WalletPhase.awaiting);
      expect(t.band, 'A confirmar');
      expect(t.paper, WalletPaper.arena);
      expect(t.canRespond, isTrue);
    });

    test('check-in aberto ganha da resposta', () {
      final t = ticket(
        walletClass('2026-12-28', rsvp: 'going'),
        now: walletCheckInNow,
      );
      expect(t.phase, WalletPhase.checkIn);
      expect(t.band, 'Check-in aberto');
    });

    test('avisou a tempo: leva o crédito e a validade', () {
      final t = ticket(
        walletClass('2027-01-04', rsvp: 'not_going', mark: 'excused'),
      );
      expect(t.phase, WalletPhase.notGoing);
      expect(t.creditId, 'cr1');
      expect(t.creditUntil, '3 fev');
    });

    test('particular à espera do professor é rascunho', () {
      final lesson = walletPrivates().firstWhere(
        (l) => l.status == PrivateLessonStatus.pending,
      );
      final t = buildWalletTicket(
        trainingFromPrivateLesson(lesson, walletNow),
        now: walletNow,
      );
      expect(t.paper, WalletPaper.draft);
      expect(t.band, 'Aguardando o professor');
      expect(t.canRespond, isFalse);
    });

    test('aula do centro diz quem marcou e não pede resposta', () {
      final center = walletCenter();
      final t = buildWalletTicket(
        trainingFromCenterSession(center, center.sessions[3], walletNow)!,
        now: walletNow,
      );
      expect(t.paper, WalletPaper.center);
      expect(t.phase, WalletPhase.settled);
      expect(t.note, 'Marcada pelo CT Areia Viva.');
    });
  });

  test('"Vou" ainda a caminho muda só a aula respondida', () {
    final all = [_t(walletClass('2026-12-28')), _t(walletClass('2027-01-06'))];
    final going = applyGoing(all, {'a-2026-12-28'}, walletNow);
    expect(going.first.classEntry!.myRsvp, 'going');
    expect(going.last, same(all.last));
    expect(all.first.classEntry!.myRsvp, isNull);
  });

  test('"Agora vou" desfaz a falta avisada', () {
    final away = _t(
      walletClass('2027-01-04', rsvp: 'not_going', mark: 'excused'),
    );
    final going = applyGoing([away], {away.id}, walletNow).single;
    expect(going.state, TrainingState.scheduled);
  });

  test('dia do ingresso', () {
    expect(walletDay('2026-12-28', '2026-12-28'), 'Hoje');
    expect(walletDay('2026-12-29', '2026-12-28'), 'Amanhã');
    expect(walletDay('2027-01-04', '2026-12-28'), 'Seg 4');
    expect(walletDay('2027-01-04', '2026-12-28', withMonth: true), 'Seg 4 jan');
    expect(walletDay('2026-12-30', '2026-12-28', withMonth: true), 'Qua 30');
    expect(walletDay('2026-12-23', '', withMonth: true), 'Qua 23 dez');
  });

  test('contagem até a aula', () {
    String? at(DateTime now) =>
        walletCountdown(_t(walletClass('2026-12-28')), now);
    expect(at(walletNow), 'começa em 3 h 48');
    expect(at(walletCheckInNow), 'começa em 36 min');
    expect(at(walletNow.subtract(const Duration(days: 1))), isNull);
    expect(at(walletNow.subtract(const Duration(days: 3))), 'em 3 dias');
    expect(at(walletNow.add(const Duration(hours: 4))), 'já começou');
  });

  test('semanas de segunda a domingo, com o que falta confirmar', () {
    final weeks = buildWalletWeeks([
      for (final t in upcomingTrainings(_all(), walletNow))
        buildWalletTicket(t, now: walletNow),
    ], '2026-12-28');
    expect(weeks.map((w) => (w.title, w.range, w.tickets.length)).take(3), [
      ('Esta semana', '28 dez a 3 jan', 4),
      ('Semana que vem', '4 a 10 jan', 4),
      ('11 a 17 jan', null, 4),
    ]);
    expect(weeks[1].awaiting, hasLength(2));
  });

  group('histórico', () {
    WalletHistory history(bool Function(TrainingSession) where) {
      final past = pastTrainings(_all(), walletNow);
      return buildWalletHistory(
        past.where(where).toList(),
        monthsOf: past,
        now: walletNow,
      );
    }

    test('um mês por cartela, com os carimbos e a sequência', () {
      final h = history((_) => true);
      expect(h.total, 57);
      expect(h.months.map((m) => m.short), [
        'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez', //
      ]);
      expect(h.months.last.name, 'Dezembro');
      expect(h.months.last.counts, [
        (WalletMark.present, 8),
        (WalletMark.done, 2),
        (WalletMark.excused, 1),
        (WalletMark.absent, 1),
      ]);
      expect(h.streak, hasLength(3));
      expect(h.streakSince, 'sáb 19 dez');
    });

    test('com filtro, os meses continuam no lugar', () {
      final h = history((t) => t.isPrivate);
      expect(h.months, hasLength(6));
      expect(h.months.first.classes, isEmpty);
      expect(h.total, 3);
    });

    test('contagem no singular e no plural', () {
      expect(WalletMark.excused.count(1), '1 falta avisada');
      expect(WalletMark.present.count(8), '8 presenças');
    });
  });
}
