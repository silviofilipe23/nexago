import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/match_history/match_share_poster_builder.dart';
import 'package:nexago_app/features/athlete/domain/match_history/match_share_poster_data.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_now_state.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_match_info.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_tabs_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_row.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_type.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';

import 'kob_fixtures.dart';

void main() {
  group('KobMatchInfo.fromMatchData', () {
    test('lê o elenco da rodada do documento da partida', () {
      final info = KobMatchInfo.fromMatchData('kob_round', {
        'kobStage': 1,
        'kobGroupId': 'B',
        'kobSideA': ['ana', 'bia'],
        'kobSideB': ['carla', ' duda '],
        'kobSitsOut': ['eva'],
      });

      expect(info, isNotNull);
      expect(info!.stage, 1);
      expect(info.groupId, 'B');
      expect(info.sideA, ['ana', 'bia']);
      expect(info.sideB, ['carla', 'duda']);
      expect(info.sitsOut, ['eva']);
      expect(info.isFinal, isFalse);
      expect(info.isVacant, isFalse);
    });

    test('vaga traz os rótulos e nenhum atleta', () {
      final info = KobMatchInfo.fromMatchData('kob_round', {
        'kobStage': 2,
        'kobGroupId': '2',
        'kobSideA': <String>[],
        'kobSideB': <String>[],
        'kobSlots': {
          'A': ['1º classificado', '4º classificado'],
          'B': ['2º classificado', '3º classificado'],
        },
      });

      expect(info!.isVacant, isTrue);
      expect(info.slotsA, ['1º classificado', '4º classificado']);
      expect(info.teamIds, isEmpty);
    });

    test('final guarda quem é a finalista de cada lado', () {
      final info = KobMatchInfo.fromMatchData('kob_final', {
        'kobGroupId': 'F',
        'kobSideA': ['ana', 'eva'],
        'kobSideB': ['bia', 'duda'],
        'kobFinalists': {'A': 'ana', 'B': 'bia'},
      });

      expect(info!.isFinal, isTrue);
      expect(info.stage, isNull);
      expect(info.finalistA, 'ana');
      expect(info.finalistB, 'bia');
    });

    test('partida de outro formato não tem elenco do formato', () {
      expect(KobMatchInfo.fromMatchData('knockout', const {}), isNull);
      expect(KobMatchInfo.fromMatchData('koc_round', const {}), isNull);
    });
  });

  group('tipo da partida', () {
    test('reconhece rodada e final com _ ou espaço', () {
      expect(TournamentMatchType.isKingOfBeach('kob_round'), isTrue);
      expect(TournamentMatchType.isKingOfBeach('KOB FINAL'), isTrue);
      expect(TournamentMatchType.isKingOfBeachFinal('kob_final'), isTrue);
      expect(TournamentMatchType.isKingOfBeachFinal('kob_round'), isFalse);
      expect(TournamentMatchType.isKingOfBeach('koc_round'), isFalse);
    });

    test('continua sendo um duelo', () {
      expect(TournamentMatchType.isDuel('kob_round'), isTrue);
    });
  });

  group('parceiro, adversários e folga', () {
    final match = kobMatch(
      id: 'm1',
      sideA: ['ana', 'bia'],
      sideB: ['carla', 'duda'],
      sitsOut: ['eva'],
    );
    final info = match.kob!;

    test('diz com quem e contra quem o atleta joga', () {
      expect(info.partnerOf('bia'), 'ana');
      expect(info.opponentsOf('bia'), ['carla', 'duda']);
      expect(info.partnerOf('duda'), 'carla');
    });

    test('quem folga não tem lado', () {
      expect(info.sideOf('eva'), isNull);
      expect(info.partnerOf('eva'), isNull);
      expect(info.sitsOutThisRound('eva'), isTrue);
    });
  });

  group('"esta partida é minha"', () {
    final match = kobMatch(
      id: 'm1',
      sideA: ['ana', 'bia'],
      sideB: ['carla', 'duda'],
      winner: 'B',
      score: (15, 21),
    );

    test('reconhece o atleta pelo elenco, não pela chave de lado', () {
      expect(matchInvolvesTeam(match, 'ana'), isTrue);
      expect(matchInvolvesTeam(match, 'duda'), isTrue);
      expect(matchInvolvesTeam(match, 'eva'), isFalse);
      expect(matchInvolvesTeam(match, match.teamAId), isFalse);
    });

    test('lado e vitória saem do elenco', () {
      expect(matchSideOfAnyTeam(match, {'bia'}), 'A');
      expect(matchSideOfAnyTeam(match, {'carla'}), 'B');
      expect(matchSideOfAnyTeam(match, {'eva'}), isNull);
      expect(matchWonByAnyTeam(match, {'carla'}), isTrue);
      expect(matchWonByAnyTeam(match, {'bia'}), isFalse);
      expect(match.athleteTeamWon('duda'), isTrue);
    });

    test('vaga não é de ninguém', () {
      final vacancy = kobVacancy(
        id: 'v1',
        descriptionA: '1º classificado / 4º classificado',
        descriptionB: '2º classificado / 3º classificado',
      );
      expect(vacancy.isVacantKingOfBeach, isTrue);
      expect(matchInvolvesTeam(vacancy, 'ana'), isFalse);
    });

    test('a agenda usa os atletas, não a chave de lado', () {
      expect(match.scheduleTeamIds, ['ana', 'bia', 'carla', 'duda']);
    });

    test('a próxima partida do atleta é a rodada em que ele joga', () {
      final played = kobMatch(
        id: 'r1',
        round: 1,
        matchNumber: 1,
        sideA: ['ana', 'bia'],
        sideB: ['carla', 'duda'],
        winner: 'A',
        score: (21, 10),
      );
      final next = kobMatch(
        id: 'r2',
        round: 2,
        matchNumber: 2,
        sideA: ['ana', 'carla'],
        sideB: ['bia', 'duda'],
        scheduleTime: DateTime.utc(2027, 3, 13, 15),
      );

      final picked = pickAthleteNextMatch(
        matches: [played, next],
        teamId: 'bia',
        tournamentId: 't1',
        tournamentName: 'Torneio',
        today: DateTime.utc(2027, 3, 13, 12),
      );

      expect(picked?.match.id, 'r2');
    });
  });

  group('card da partida', () {
    final match = kobMatch(
      id: 'm1',
      sideA: ['ana', 'bia'],
      sideB: ['carla', 'duda'],
    );
    final card = kobCard(match, const {});

    test('marca o lado do atleta pelo elenco da rodada', () {
      final row = buildTournamentMatchRow(
        viewModel: card,
        athleteTeamIds: {'duda'},
      );

      expect(row.sideA.mine, isFalse);
      expect(row.sideB.mine, isTrue);
      expect(row.isMine, isTrue);
    });

    test('quem não joga a rodada não tem lado marcado', () {
      final row = buildTournamentMatchRow(
        viewModel: card,
        athleteTeamIds: {'eva'},
      );

      expect(row.isMine, isFalse);
    });
  });

  group('pôster de compartilhar', () {
    test('a fase sai escrita, nunca o tipo cru da partida', () {
      final round = kobMatch(
        id: 'm1',
        groupId: 'B',
        round: 2,
        sideA: ['ana', 'bia'],
        sideB: ['carla', 'duda'],
      );
      final finalMatch = kobMatch(
        id: 'f',
        isFinal: true,
        sideA: ['ana', 'eva'],
        sideB: ['bia', 'duda'],
      );

      final poster = buildMatchSharePosterData(
        match: round,
        tournamentMatches: [round, finalMatch],
        tournamentName: 'Torneio',
        categoryName: 'Open',
      );
      final finalPoster = buildMatchSharePosterData(
        match: finalMatch,
        tournamentMatches: [round, finalMatch],
        tournamentName: 'Torneio',
        categoryName: 'Open',
      );

      expect(poster.phaseLabel, 'Classificatória · Grupo B · Rodada 2');
      expect(finalPoster.phaseLabel, 'Final');
      expect(finalPoster.stage, MatchSharePosterStage.finalMatch);
    });
  });

  group('o rodízio não é mata-mata nem grupo de duplas', () {
    final round = kobMatch(
      id: 'm1',
      sideA: ['ana', 'bia'],
      sideB: ['carla', 'duda'],
      winner: 'B',
      score: (15, 21),
    );

    test('fica fora da chave eliminatória e da tabela de grupos', () {
      expect(round.isBracketMatch, isFalse);
      expect(round.isPoolMatch, isFalse);
      expect(bracketMatchesForCategory([round], kobCategoryId), isEmpty);
    });

    test('perder um jogo não elimina ninguém', () {
      expect(
        eliminatedFromKnockout([round], kobCategoryId, {'ana'}),
        isFalse,
      );
    });

    test('jogo pendente não vira "aguardando a chave"', () {
      final pending = kobMatch(
        id: 'm2',
        round: 2,
        sideA: ['ana', 'carla'],
        sideB: ['bia', 'duda'],
      );
      expect(hasPendingKnockoutInCategory([pending], kobCategoryId), isFalse);
    });

    test('não aceita palpite', () {
      final pending = kobMatch(
        id: 'm2',
        sideA: ['ana', 'carla'],
        sideB: ['bia', 'duda'],
      );
      expect(canPredictMatch(pending), isFalse);
      expect(tournamentHasDefinedMatchups([pending]), isFalse);
      expect(predictableMatchCards([kobCard(pending, const {})]), isEmpty);
    });
  });

  group('rótulo da fase', () {
    test('classificatória mostra grupo e rodada', () {
      final match = kobMatch(
        id: 'm1',
        groupId: 'B',
        round: 2,
        sideA: ['ana', 'bia'],
        sideB: ['carla', 'duda'],
      );
      expect(matchRoundLabel(match), 'Classificatória · Grupo B · Rodada 2');
      expect(
        matchPhaseDisplayLabel(match),
        'CLASSIFICATÓRIA · GRUPO B · RODADA 2',
      );
    });

    test('segunda fase não repete o grupo', () {
      final match = kobMatch(
        id: 'm1',
        stage: 2,
        groupId: '2',
        round: 3,
        sideA: ['ana', 'bia'],
        sideB: ['carla', 'duda'],
      );
      expect(matchRoundLabel(match), 'Segunda fase · Rodada 3');
    });

    test('final é só "Final"', () {
      final match = kobMatch(
        id: 'f',
        isFinal: true,
        sideA: ['ana', 'eva'],
        sideB: ['bia', 'duda'],
      );
      expect(matchRoundLabel(match), 'Final');
    });

    test('o nome de código nunca vai para a tela', () {
      final match = kobMatch(
        id: 'm1',
        sideA: ['ana', 'bia'],
        sideB: ['carla', 'duda'],
      );
      for (final label in [
        matchRoundLabel(match),
        matchPhaseDisplayLabel(match),
      ]) {
        expect(label.toLowerCase(), isNot(contains('kob')));
      }
    });
  });
}
