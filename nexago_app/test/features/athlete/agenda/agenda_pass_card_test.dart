import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pass_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_card_day_line.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_card_footer.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_card_paper.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_palette.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/weather/domain/weather_models.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';

final _deck = buildAgendaPassDeck(
  agendaPassFixtureItems(),
  now: agendaPassTestNow,
).items;

AthleteAgendaItem _item(String id) => _deck.firstWhere((i) => i.id == id);

final _eventMorning = DateTime(2027, 1, 16, 9, 25);
final _liveTournament = agendaPassTournament(
  'open-verao',
  DateTime(2027, 1, 16),
  DateTime(2027, 1, 17),
  isLive: true,
);

Future<void> _pumpCard(
  WidgetTester tester,
  AthleteAgendaItem item, {
  DateTime? now,
  double width = 334,
  double height = 366,
  double textScale = 1,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  VoidCallback? onTap,
  BookingWeatherForecast? forecast,
  void Function(String)? onForecastRead,
  AthleteNextMatch? nextMatch,
  AthleteNextMatch? courtCall,
}) async {
  setAgendaPassSurface(tester, size: size, textScale: textScale);
  await pumpAgendaPassHost(
    tester,
    Center(
      child: SizedBox(
        width: width,
        height: height,
        child: AgendaPassCard(
          item: item,
          deck: _deck,
          now: now ?? agendaPassTestNow,
          onTap: onTap,
        ),
      ),
    ),
    brightness: brightness,
    overrides: agendaPassOverrides(
      forecast: forecast,
      onForecastRead: onForecastRead,
      nextMatch: nextMatch,
      courtCall: courtCall,
    ),
  );
  await tester.pump();
}

AgendaPassPalette _paper(WidgetTester tester) =>
    tester.widget<AgendaPassPaper>(find.byType(AgendaPassPaper)).palette;

void _expectTexts(List<String> texts) {
  for (final text in texts) {
    expect(find.text(text), findsOneWidget, reason: '"$text"');
  }
}

void main() {
  setUpAll(setUpAgendaPassTests);

  group('o que cada tipo mostra', () {
    testWidgets('reserva de hoje: quanto falta, campos e linha do dia', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        _item('reserva-12'),
        forecast: agendaPassDryForecast,
      );
      _expectTexts([
        'Reserva',
        'Hoje · ter 12/01',
        'Arena Pé na Areia',
        'COMEÇA EM',
        '1h40',
        'min',
        '19:00 às 20:00',
        'Sem chuva',
        '4 confirmados',
        // A outra coisa do dia, o agora e este compromisso, na linha.
        '07:00',
        'agora',
        '19:00',
      ]);
      // A quadra já está nos campos: o subtítulo não repete.
      expect(find.text('Quadra 3'), findsOneWidget);
    });

    testWidgets('aula de quinta: dias que faltam, lugar e professor', (
      tester,
    ) async {
      await _pumpCard(tester, _item('aula-14'));
      _expectTexts([
        'Aula',
        'CT Saque Forte',
        '2',
        'dias',
        '07:00 às 08:00',
        'Quadra 2',
        'Prof. Renata',
      ]);
    });

    testWidgets('Clubinho sem Pix: a hora de amanhã e o aviso da vaga', (
      tester,
    ) async {
      await _pumpCard(tester, _item('clubinho-13'));
      _expectTexts([
        'Clubinho',
        'Arena Litoral',
        'AMANHÃ ÀS',
        'Falta o Pix',
        'A vaga só fica sua depois do Pix',
      ]);
    });

    testWidgets('Bora Jogar: com quem e as duas bolinhas', (tester) async {
      await _pumpCard(tester, _item('bora-14'));
      _expectTexts(['Bora Jogar', 'Amistoso', 'Marina Prado', 'VC', 'MP']);
    });

    testWidgets('desafio', (tester) async {
      await _pumpCard(
        tester,
        agendaPassChallenge('d1', DateTime(2027, 1, 15, 20)),
      );
      _expectTexts(['Desafio', 'Desafio com Bruno Reis', 'Ranking geral']);
    });

    testWidgets('torneio antes: um trecho por dia do evento, sem "ao vivo"', (
      tester,
    ) async {
      await _pumpCard(tester, _item('open-verao'));
      _expectTexts([
        'Torneio',
        'Open de Verão',
        '4',
        'dias',
        'sáb 16',
        'dom 17',
        'Dia todo, 2 dias',
        'Misto B',
      ]);
      expect(find.text('AO VIVO'), findsNothing);
    });
  });

  group('dados ao vivo', () {
    testWidgets('chuva na previsão aparece no campo', (tester) async {
      await _pumpCard(
        tester,
        _item('reserva-12'),
        forecast: agendaPassRainForecast,
      );
      expect(find.text('Pode chover'), findsOneWidget);
    });

    testWidgets('reserva em 7 dias nem pergunta a previsão', (tester) async {
      final reads = <String>[];
      await _pumpCard(
        tester,
        _item('reserva-19'),
        forecast: agendaPassRainForecast,
        onForecastRead: reads.add,
      );
      expect(reads, isEmpty);
      expect(find.text('PREVISÃO'), findsNothing);
    });

    testWidgets('torneio ao vivo conta para a próxima partida', (tester) async {
      await _pumpCard(
        tester,
        _liveTournament,
        now: _eventMorning,
        nextMatch: agendaPassNextMatch(
          at: _eventMorning.add(const Duration(minutes: 15)),
        ),
      );
      _expectTexts(['AO VIVO', 'Dia 1 de 2', '15', 'min', 'Quadra 1']);
    });

    testWidgets('chamada de quadra passa na frente do horário', (tester) async {
      await _pumpCard(
        tester,
        _liveTournament,
        now: _eventMorning,
        nextMatch: agendaPassNextMatch(
          at: _eventMorning.add(const Duration(hours: 3)),
        ),
        courtCall: agendaPassNextMatch(courtCall: true),
      );
      expect(find.textContaining('CHAMADA PARA A QUADRA'), findsOneWidget);
      // No número grande e no campo.
      expect(find.text('Quadra 1'), findsNWidgets(2));
    });

    testWidgets('chamada de outro torneio não entra neste passe', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        _liveTournament,
        now: _eventMorning,
        courtCall: agendaPassNextMatch(tournamentId: 'outro', courtCall: true),
      );
      expect(find.textContaining('CHAMADA'), findsNothing);
      expect(find.text('Ao vivo'), findsWidgets);
    });
  });

  group('estilo', () {
    testWidgets('por vir usa a cor cheia do tipo', (tester) async {
      await _pumpCard(tester, _item('reserva-12'));
      expect(
        _paper(tester).background,
        agendaPassKindColor(AthleteAgendaItemKind.rental),
      );
    });

    testWidgets('aula que já foi usa o passe usado', (tester) async {
      await _pumpCard(tester, _item('aula-12'));
      expect(find.text('Presente'), findsOneWidget);
      expect(
        _paper(tester).background,
        agendaPassPalette(
          agendaPassKindColor(AthleteAgendaItemKind.classSession),
          style: AgendaPassStyle.used,
          isDark: true,
        ).background,
      );
    });
  });

  testWidgets('toque abre e o leitor de tela lê o passe inteiro', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await _pumpCard(tester, _item('reserva-12'), onTap: () => taps++);
    await tester.tap(find.byType(AgendaPassCard));
    expect(taps, 1);

    final label = find.bySemanticsLabel(
      'Abrir detalhe: Reserva, Arena Pé na Areia, Hoje · ter 12/01',
    );
    expect(label, findsOneWidget);
    expect(
      tester.getSemantics(label),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(tester.getSemantics(label).value, contains('começa em 1h40 min'));
    handle.dispose();
  });

  testWidgets('sem altura, sai a linha do dia e depois o rodapé', (
    tester,
  ) async {
    final item = _item('clubinho-13');
    Future<(bool, bool)> parts(double height) async {
      await _pumpCard(tester, item, height: height);
      return (
        find.byType(AgendaPassDayLineView).evaluate().isNotEmpty,
        find.byType(AgendaPassFooterRow).evaluate().isNotEmpty,
      );
    }

    expect(await parts(366), (true, true));
    expect(await parts(300), (false, true));
    expect(await parts(250), (false, false));
    // O número e os campos ficam sempre.
    expect(find.text('18:30 às 20:00'), findsOneWidget);
    expect(find.text('AMANHÃ ÀS'), findsOneWidget);
  });

  testWidgets('nada estoura: tamanhos, fonte grande e os dois temas', (
    tester,
  ) async {
    final items = [
      ..._deck,
      agendaPassChallenge('d1', DateTime(2027, 1, 15, 20)),
      agendaPassRental(
        'longa',
        DateTime(2027, 1, 12, 20),
        arena: 'Arena Beach Sports Clube de Campo Recanto das Palmeiras',
        court: 'Quadra central coberta patrocinada',
        partnerName: 'Maria Antonieta de Albuquerque Figueiredo',
        confirmed: 1,
        needsPayment: true,
      ),
    ];
    for (final brightness in Brightness.values) {
      for (final (size, textScale) in [
        (const Size(390, 844), 1.0),
        (const Size(390, 844), 1.3),
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 1.3),
        (const Size(390, 844), 2.0),
      ]) {
        for (final height in [260.0, 300.0, 366.0, 520.0]) {
          for (final item in items) {
            await _pumpCard(
              tester,
              item,
              size: size,
              width: size.width - 56,
              height: height,
              textScale: textScale,
              brightness: brightness,
              forecast: agendaPassRainForecast,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${item.id} $size x$textScale h$height $brightness',
            );
          }
        }
      }
    }
  });
}
