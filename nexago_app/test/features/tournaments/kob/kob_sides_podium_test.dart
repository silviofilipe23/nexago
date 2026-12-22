import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_athletes.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_match_card_side.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_podium_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

import 'kob_fixtures.dart';

const _names = {'a': 'Ana', 'b': 'Bia', 'c': 'Carla', 'd': 'Duda'};

TournamentTeam _soloTeam(String id) =>
    TournamentTeam(id: id, player1Id: 'uid-$id', player2Id: 'uid-$id');

Map<String, AppUserProfile> _profiles(Iterable<String> ids) => {
      for (final id in ids)
        'uid-$id': AppUserProfile(uid: 'uid-$id', fullName: _names[id]),
    };

TournamentCategoryOffer _offer({KobFinalSnapshot? finalSnapshot}) =>
    TournamentCategoryOffer(
      id: kobCategoryId,
      name: 'Feminino Open',
      entryFee: 80,
      genderType: 'female',
      bracketFormat: 'king_of_beach',
      teamSize: 1,
      kob: KobCategoryState(
        config: const KobConfig(groupCount: 1, groupSize: 4, qualifiers: 0),
        finalSnapshot: finalSnapshot,
      ),
    );

void main() {
  group('lado da partida', () {
    test('junta os dois atletas da rodada, cada um da sua inscrição', () {
      final side = kobSideViewModel(
        soloTeamIds: const ['a', 'b'],
        description: 'Ana / Bia',
        fallback: 'Dupla A',
        teams: {'a': _soloTeam('a'), 'b': _soloTeam('b')},
        profiles: _profiles(['a', 'b']),
      );

      expect(side.displayName, 'Ana / Bia');
      expect([for (final p in side.players) p.name], ['Ana', 'Bia']);
      expect(side.rosterUids, ['uid-a', 'uid-b']);
      expect(side.rosterSize, 2);
    });

    test('vaga mostra o rótulo e não inventa atleta', () {
      final side = kobSideViewModel(
        soloTeamIds: const [],
        description: '1º classificado / parceiro',
        fallback: 'Dupla A',
        teams: const {},
        profiles: const {},
      );

      expect(side.displayName, '1º classificado / parceiro');
      expect([for (final p in side.players) p.initials], ['?', '?']);
      expect(side.players.every((p) => p.name.isEmpty), isTrue);
    });

    test('sem a inscrição carregada, usa o nome que veio na partida', () {
      final side = kobSideViewModel(
        soloTeamIds: const ['a', 'b'],
        description: 'Ana / Bia',
        fallback: 'Dupla A',
        teams: {'a': _soloTeam('a')},
        profiles: _profiles(['a']),
      );

      expect(side.displayName, 'Ana / Bia');
      expect(side.displayName, isNot(isEmpty));
    });

    test('sem nada, cai no rótulo neutro em vez de nome vazio', () {
      final side = kobSideViewModel(
        soloTeamIds: const [],
        description: null,
        fallback: 'Dupla A',
        teams: const {},
        profiles: const {},
      );

      expect(side.displayName, 'Dupla A');
    });
  });

  group('atletas por inscrição', () {
    final match = kobMatch(
      id: 'm1',
      sideA: ['a', 'b'],
      sideB: ['c', 'd'],
    );

    test('devolve o nome de cada atleta a partir dos cards', () {
      final athletes = KobAthletes.fromCards([kobCard(match, _names)]);

      expect(athletes.nameOf('a'), 'Ana');
      expect(athletes.nameOf('d'), 'Duda');
      expect(athletes.namesOf(['c', 'd']), 'Carla / Duda');
    });

    test('atleta desconhecido nunca vira nome vazio', () {
      final athletes = KobAthletes.fromCards(const []);

      expect(athletes.nameOf('x'), 'Atleta');
      expect(athletes.playerOf('x'), isNull);
    });

    test('vaga não vira atleta', () {
      final vacancy = kobVacancy(
        id: 'v',
        descriptionA: '1º classificado / 4º classificado',
        descriptionB: '2º classificado / 3º classificado',
      );

      final athletes = KobAthletes.fromCards([kobCard(vacancy, const {})]);

      expect(athletes.playerOf('1º classificado'), isNull);
    });
  });

  group('pódio da categoria', () {
    final finalMatch = kobMatch(
      id: 'f',
      isFinal: true,
      matchNumber: 4,
      sideA: ['a', 'c'],
      sideB: ['d', 'b'],
      finalistA: 'a',
      finalistB: 'd',
      winner: 'B',
      score: (18, 21),
    );

    test('são três atletas: finalista campeã, vice e 3º da tabela', () {
      final cards = [
        for (final match in [...kobGroupOfFour(), finalMatch])
          kobCard(match, _names),
      ];

      final podium = tournamentPodiumsByCategory(
        categories: [
          _offer(
            finalSnapshot: const KobFinalSnapshot(
              finalists: ['a', 'd'],
              partners: ['c', 'b'],
              third: 'b',
            ),
          ),
        ],
        cards: cards,
      ).single;

      expect([for (final p in podium.places) p.place], [1, 2, 3]);
      expect([
        for (final p in podium.places) p.teamName
      ], [
        'Duda',
        'Ana',
        'Bia',
      ]);
      // Cada lugar é UM atleta: a parceira da final não sobe junto.
      expect(podium.places.every((p) => p.players.length == 1), isTrue);
    });

    test('sem final encerrada não há pódio', () {
      final cards = [
        for (final match in kobGroupOfFour()) kobCard(match, _names),
      ];

      final podium = tournamentPodiumsByCategory(
        categories: [_offer()],
        cards: cards,
      ).single;

      expect(podium.places, isEmpty);
    });
  });
}
