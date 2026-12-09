import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_agenda_labels.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final today = DateTime(2026, 12, 9); // quarta

  group('agendaDayChipLabel', () {
    test('today reads "Hoje"', () {
      expect(agendaDayChipLabel(today, today), 'Hoje');
    });

    test('other days read the capitalized weekday without the dot', () {
      expect(agendaDayChipLabel(DateTime(2026, 12, 10), today), 'Qui');
      expect(agendaDayChipLabel(DateTime(2026, 12, 12), today), 'Sáb');
    });
  });

  test('agendaDayChipNumber pads the day to two digits', () {
    expect(agendaDayChipNumber(today), '09');
    expect(agendaDayChipNumber(DateTime(2026, 12, 14)), '14');
  });

  group('agendaSelectionDayLabel', () {
    test('today and tomorrow are named', () {
      expect(agendaSelectionDayLabel(today, today), 'Hoje');
      expect(agendaSelectionDayLabel(DateTime(2026, 12, 10), today), 'Amanhã');
    });

    test('later days read weekday, day and month', () {
      expect(
        agendaSelectionDayLabel(DateTime(2026, 12, 11), today),
        'Sex, 11 dez',
      );
    });
  });

  test('agendaDurationLabel covers hours, half hours and minutes', () {
    expect(agendaDurationLabel(60), '1h');
    expect(agendaDurationLabel(90), '1h30');
    expect(agendaDurationLabel(120), '2h');
    expect(agendaDurationLabel(30), '30min');
  });
}
