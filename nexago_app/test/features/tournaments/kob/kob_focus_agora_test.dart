import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_announcements_repository.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_agora_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_kob_cards.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_live_pass.dart';

import 'kob_fixtures.dart';
import 'kob_stage_fixtures.dart';

final _names = {for (var n = 1; n <= 25; n++) 's$n': 'Atleta $n'};

/// O "Agora" inteiro, com o torneio de 25 no estado [kob]: cobre a fiação entre
/// a categoria, os jogos e os textos, que os testes de função não pegam.
Future<void> _pumpAgora(
  WidgetTester tester, {
  required String me,
  required List<TournamentMatch> matches,
  required KobCategoryState kob,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final tournament = TournamentDetail(
    id: 't1',
    name: 'Rainha do Verão',
    location: 'Arena Sol',
    city: 'Goiânia',
    dateLabel: '20 Dez',
    startDate: DateTime(2026, 12, 20),
    endDate: DateTime(2026, 12, 22),
    categories: const [],
    format: TournamentFormat.individual,
    priceLabel: '',
    priceValue: 0,
    spotsLeft: 0,
    spotsTotal: 25,
    status: TournamentListingStatus.live,
    featured: false,
    enrolledCount: 25,
    liveMatchesNow: 0,
    categoryOffers: [
      TournamentCategoryOffer(
        id: kobCategoryId,
        name: 'Feminino Open',
        entryFee: 0,
        genderType: 'Feminino',
        bracketFormat: 'king_of_beach',
        kob: kob,
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tournamentMatchCardsProvider('t1').overrideWith(
          (ref) => Stream.value([for (final m in matches) kobCard(m, _names)]),
        ),
        tournamentAnnouncementsProvider('t1')
            .overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(
          body: FocusAgoraSection(
            tournament: tournament,
            categoryId: kobCategoryId,
            athleteTeamIds: {me},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final state = KobCategoryState(
    config: kobConfigOf25,
    groups: kobFirstGroupsOf25,
  );
  final scheduled = kobStageOf(1, kobFirstGroupsOf25, played: false);
  final played = kobStageOf(1, kobFirstGroupsOf25);

  testWidgets('próximo jogo: com quem, contra quem, folga e quem passa',
      (tester) async {
    await _pumpAgora(tester, me: 's1', matches: scheduled, kob: state);

    expect(
      find.text('Você joga com Atleta 11 contra Atleta 20 e Atleta 21.'),
      findsOneWidget,
    );
    expect(find.text('com Atleta 11'), findsWidgets);
    expect(find.byType(FocusKobStandingCard), findsOneWidget);
    expect(find.byType(FocusKobHero), findsNothing);
    expect(find.text('Você folga na rodada 1.'), findsOneWidget);
    expect(
      find.text('Passam as 2 primeiras de cada grupo para a segunda fase.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ao vivo: o placar continua dizendo com quem e contra quem',
      (tester) async {
    final kob = scheduled.first.kob!;
    await _pumpAgora(
      tester,
      me: kob.sideA.first,
      matches: [
        kobMatch(
          id: scheduled.first.id,
          sideA: kob.sideA,
          sideB: kob.sideB,
          sitsOut: kob.sitsOut,
          status: 'In Progress',
        ),
        ...scheduled.skip(1),
      ],
      kob: state,
    );

    expect(
      find.descendant(
        of: find.byType(FocusLivePass),
        matching: find.textContaining('Você joga com Atleta'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('fora do corte: a campanha terminou, sem "sua dupla"',
      (tester) async {
    await _pumpAgora(tester, me: 's25', matches: played, kob: state);

    expect(find.byType(FocusKobHero), findsOneWidget);
    expect(find.byType(FocusKobStandingCard), findsNothing);
    expect(find.text('Sua campanha terminou'), findsOneWidget);
    expect(find.textContaining('em 3º lugar no Grupo E'), findsOneWidget);
    expect(find.textContaining('SUA DUPLA'), findsNothing);
    expect(find.text('NOSSA CAMPANHA'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dentro do corte: passou de fase, também no tema claro',
      (tester) async {
    await _pumpAgora(
      tester,
      me: 's1',
      matches: played,
      kob: state,
      theme: AppTheme.light,
    );

    expect(find.text('Você passou de fase'), findsOneWidget);
    expect(find.text('Sua campanha terminou'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
