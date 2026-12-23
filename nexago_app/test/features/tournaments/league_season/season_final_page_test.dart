import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_final_seats.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_page_frame.dart';

import 'season_stage_fixtures.dart';

void main() {
  setUpAll(loadSeasonFonts);

  testWidgets('desenha o título, as vagas, o corte e o cartão do pé', (
    tester,
  ) async {
    await pumpPage(tester, finalPage());

    for (final text in [
      'Grande Final',
      'Em março · 8 duplas por categoria',
      'Dentro hoje no Feminino Intermediário',
      'Marina e Jú',
      'Aline e Teca',
      'Corte hoje: 640\u00A0pts',
      'Sua dupla, 560\u00A0pts',
      'Fora por 80\u00A0pts. Falta a Etapa 6.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.bySemanticsLabel('5º, Paula e Isa'), findsOneWidget);
  });

  testWidgets('as vagas descem pela primeira coluna', (tester) async {
    await pumpPage(tester, finalPage());

    Offset at(String name) => tester.getTopLeft(find.text(name));
    expect(at('Carol e Rafa').dx, at('Marina e Jú').dx);
    expect(at('Carol e Rafa').dy, greaterThan(at('Marina e Jú').dy));
    expect(at('Paula e Isa').dy, at('Marina e Jú').dy);
    expect(at('Paula e Isa').dx, greaterThan(at('Marina e Jú').dx));
  });

  testWidgets('quem olha aparece em verde', (tester) async {
    await pumpPage(tester, finalPage(viewerSeat: 2));

    Color? inkOf(String name) =>
        tester.widget<Text>(find.text(name)).style?.color;
    expect(inkOf('Thaís e Gabi'), AppColors.win);
    expect(inkOf('Marina e Jú'), isNot(AppColors.win));
  });

  testWidgets('o cartão do pé abre o ranking', (tester) async {
    final taps = await pumpPage(tester, finalPage());
    const label = 'Ver o ranking completo. 9º, sua dupla, 560 pts';

    expectTapTargets(tester, [label]);
    await tester.tap(find.bySemanticsLabel(label));
    expect(taps.log, ['ranking']);
  });

  testWidgets('com torneio publicado o pé também abre o torneio', (
    tester,
  ) async {
    final taps = await pumpPage(tester, finalPage(tournamentId: 'tf'));

    expectTapTargets(tester, ['Abrir torneio']);
    await tester.tap(find.bySemanticsLabel('Abrir torneio'));
    await tester.tap(find.text('Sua dupla, 560\u00A0pts'));
    expect(taps.log, ['tournament:tf', 'ranking']);
    // O botão não pode empurrar as vagas para a rolagem no aparelho comum.
    expect(find.byType(SeasonScrollCue), findsNothing);
  });

  testWidgets('sem torneio não há botão', (tester) async {
    await pumpPage(tester, finalPage());

    expect(find.text('Abrir torneio'), findsNothing);
  });

  testWidgets('torneio publicado e ninguém no ranking: só o botão', (
    tester,
  ) async {
    await pumpPage(
      tester,
      finalPage(seats: 0, standing: null, tournamentId: 'tf'),
    );

    expect(find.text('Abrir torneio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem ninguém mostra a mensagem, sem vagas nem cartão', (
    tester,
  ) async {
    const message = 'Ninguém pontuou nesta categoria ainda.';
    await pumpPage(
      tester,
      finalPage(seats: 0, standing: null, emptyMessage: message),
    );

    expect(find.text(message), findsOneWidget);
    expect(find.byType(SeasonFinalSeats), findsNothing);
    expect(find.text('Vagas abertas'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('15 vagas com letra grande em 360×640, ${brightness.name}', (
      tester,
    ) async {
      await pumpPage(
        tester,
        finalPage(seats: 15, tournamentId: 'tf'),
        size: const Size(360, 640),
        textScale: 1.3,
        brightness: brightness,
      );

      expect(tester.takeException(), isNull);
    });
  }
}
