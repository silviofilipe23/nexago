import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_competitions_logic.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf_data.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf_labels.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'home_pile_shelf_test_support.dart';

HomePileShelfMatch _match({bool live = true}) => HomePileShelfMatch(
  followed: shelfFollow('m'),
  viewModel: shelfMatchCard('m', live: live),
  tournamentName: 'Copa Litoral',
);

AthleteHomeTournamentItem _item(DiscoveryTournament tournament) =>
    AthleteHomeTournamentItem(tournament);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('abas', () {
    test('sem conteúdo, nenhuma', () {
      const content = HomePileShelfContent();
      expect(content.tabs, isEmpty);
      expect(content.isEmpty, isTrue);
    });

    test('só as que têm o que mostrar, na ordem', () {
      final content = HomePileShelfContent(
        recapYear: 2026,
        matches: [_match()],
      );
      expect(content.tabs, [HomePileShelfTab.live, HomePileShelfTab.forYou]);
    });

    test('torneios carregando ou com erro seguram a aba', () {
      for (final load in [
        HomePileShelfLoad.loading,
        HomePileShelfLoad.failed,
      ]) {
        expect(HomePileShelfContent(competitionsLoad: load).tabs, [
          HomePileShelfTab.tournaments,
        ]);
      }
    });

    test('jogo só agendado não é "Ao vivo"', () {
      String label(bool hasLive) =>
          homePileShelfTabLabel(HomePileShelfTab.live, hasLive: hasLive);
      expect(label(true), 'Ao vivo');
      expect(label(false), 'Seguindo');
    });
  });

  group('linha recolhida', () {
    test('jogo ao vivo ganha de inscrições abertas', () {
      final line = homePileShelfPeekLine(
        HomePileShelfContent(
          matches: [_match()],
          competitions: [_item(shelfTournament('a'))],
        ),
      );
      expect(line.eyebrow, 'Ao vivo, Copa Litoral, 2º set');
      expect(line.score, (
        a: 'Lia / Bia',
        pointsA: '14',
        pointsB: '12',
        b: 'Nanda / Jô',
      ));
      expect(line.tone, HomePileShelfTone.live);
    });

    test('inscrições abertas contam só os torneios abertos', () {
      final line = homePileShelfPeekLine(
        HomePileShelfContent(
          competitions: [
            _item(shelfTournament('x', status: TournamentListingStatus.live)),
            _item(shelfTournament('a')),
            _item(shelfTournament('b')),
          ],
        ),
      );
      expect(line.eyebrow, 'Inscrições abertas');
      expect(line.title, 'Open de Verão e mais 1');
    });

    test('sem os dois, cai na primeira aba que existe', () {
      expect(
        homePileShelfPeekLine(
          const HomePileShelfContent(recapYear: 2026),
        ).title,
        'Seu 2026 na areia',
      );
      expect(
        homePileShelfPeekLine(
          HomePileShelfContent(posts: [shelfPost('p')]),
        ).title,
        'Como ler o vento no saque',
      );
      expect(
        homePileShelfPeekLine(
          const HomePileShelfContent(
            competitionsLoad: HomePileShelfLoad.loading,
          ),
        ).isLoading,
        isTrue,
      );
    });

    test('os rótulos da direita não repetem o ao vivo', () {
      final content = HomePileShelfContent(
        matches: [_match()],
        competitions: [_item(shelfTournament('a'))],
        recapYear: 2026,
        posts: [shelfPost('p')],
      );
      expect(homePileShelfPeekLabels(content), ['Torneios', 'Pra você · Ler']);
    });
  });

  group('cartão de torneio', () {
    test('poucas vagas aparecem no lugar do estado', () {
      final scarce = homePileShelfCompetitionCopy(
        _item(shelfTournament('a', spotsLeft: 2)),
      );
      expect(scarce.tone, HomePileShelfTone.scarce);
      expect(scarce.status, contains('vagas'));
      expect(scarce.where, r'Goiânia, R$ 100/dupla');
    });

    test('em andamento é vermelho e sem vagas', () {
      final live = homePileShelfCompetitionCopy(
        _item(shelfTournament('a', status: TournamentListingStatus.live)),
      );
      expect(live.tone, HomePileShelfTone.live);
      expect(live.status, isNot(contains('vagas')));
    });

    test('datas', () {
      DateTime day(int month, int day) => DateTime.utc(2027, month, day, 12);
      expect(homePileShelfDates(day(1, 30), null), '30 jan');
      expect(homePileShelfDates(day(1, 23), day(1, 24)), '23 e 24 jan');
      expect(homePileShelfDates(day(1, 23), day(1, 26)), '23 a 26 jan');
      expect(homePileShelfDates(day(1, 30), day(2, 2)), '30 jan a 2 fev');
    });
  });
}
