import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'builder_test_support.dart';

/// Dia e hora do canhoto, com "agora" em sábado, 26 dez 2026, 14h40.
void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  InviteTicketView at(DateTime time, {DateTime? now}) =>
      ticketOf(caioCalls(at: time), now: now);

  test('hoje, amanhã e ontem seguem o dia do calendário', () {
    expect(at(DateTime(2026, 12, 26)).dayLabel, 'Hoje');
    expect(at(DateTime(2026, 12, 26, 23, 59)).dayLabel, 'Hoje');
    expect(at(DateTime(2026, 12, 27, 0, 5)).dayLabel, 'Amanhã');
    expect(at(DateTime(2026, 12, 27, 23, 59)).dayLabel, 'Amanhã');
    expect(at(DateTime(2026, 12, 25, 23)).dayLabel, 'Ontem');
  });

  test('de 2 a 6 dias à frente, o dia da semana sem "-feira"', () {
    expect(at(DateTime(2026, 12, 28, 8)).dayLabel, 'Segunda');
    expect(at(DateTime(2026, 12, 29, 8)).dayLabel, 'Terça');
    expect(at(DateTime(2026, 12, 30, 8)).dayLabel, 'Quarta');
    expect(at(DateTime(2026, 12, 31, 8)).dayLabel, 'Quinta');
    expect(at(DateTime(2027, 1, 1, 8)).dayLabel, 'Sexta');
  });

  test('sábado e domingo também levam maiúscula', () {
    final wednesday = DateTime(2026, 12, 23, 9);

    expect(at(DateTime(2026, 12, 26, 8), now: wednesday).dayLabel, 'Sábado');
    expect(at(DateTime(2026, 12, 27, 8), now: wednesday).dayLabel, 'Domingo');
  });

  test('a partir de 7 dias, a data', () {
    expect(at(DateTime(2027, 1, 2, 8)).dayLabel, '2 jan');
    expect(at(DateTime(2027, 1, 12, 8)).dayLabel, '12 jan');
  });

  test('de 2 a 6 dias atrás, o dia da semana', () {
    expect(at(DateTime(2026, 12, 24, 18)).dayLabel, 'Quinta');
    expect(at(DateTime(2026, 12, 20, 18)).dayLabel, 'Domingo');
  });

  test('7 dias ou mais para trás, a data', () {
    expect(at(DateTime(2026, 12, 19, 18)).dayLabel, '19 dez');
    expect(at(DateTime(2026, 3, 5, 18)).dayLabel, '5 mar');
  });

  test('a virada do ano não quebra amanhã nem ontem', () {
    final newYearsEve = DateTime(2026, 12, 31, 22);
    final newYearsDay = DateTime(2027, 1, 1, 9);

    expect(at(DateTime(2027, 1, 1, 9), now: newYearsEve).dayLabel, 'Amanhã');
    expect(at(DateTime(2026, 12, 31, 9), now: newYearsDay).dayLabel, 'Ontem');
  });

  test('data curta e partes do histórico saem sem ponto', () {
    final ticket = at(DateTime(2027, 1, 2, 7, 5));

    expect(ticket.dateLabel, 'sáb, 2 jan');
    expect(ticket.timeLabel, '07:05');
    expect(ticket.weekdayShort, 'sáb');
    expect(ticket.dayNumber, '2');
    expect(ticket.monthShort, 'jan');
  });

  test('horário guardado em UTC aparece na hora local', () {
    final local = DateTime(2026, 12, 27, 8);

    final ticket = at(local.toUtc());

    expect(ticket.dayLabel, 'Amanhã');
    expect(ticket.timeLabel, '08:00');
    expect(ticket.dateLabel, 'dom, 27 dez');
  });
}
