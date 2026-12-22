import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

TournamentCategoryOffer _offer({
  String genderType = 'female',
  String bracketFormat = 'king_of_beach',
}) =>
    TournamentCategoryOffer(
      id: 'c1',
      name: 'Open',
      entryFee: 80,
      genderType: genderType,
      bracketFormat: bracketFormat,
      teamSize: 1,
    );

void main() {
  group('palavras no gênero da categoria', () {
    test('feminina vira Rainha, com ordinal e parceira no feminino', () {
      const words = KobWords.female;
      expect(words.fullTitle, 'Rainha da Praia');
      expect(words.ordinal(2), '2ª');
      expect(words.slotText('1º classificado'), '1ª classificada');
      expect(words.slotText('parceiro'), 'parceira');
      expect(words.slotText('2º da 2ª fase'), '2ª da 2ª fase');
    });

    test('masculina mantém o que o servidor gravou', () {
      const words = KobWords.male;
      expect(words.fullTitle, 'Rei da Praia');
      expect(words.slotText('1º classificado'), '1º classificado');
    });

    test('lado de vaga cabe numa linha', () {
      expect(
        KobWords.female.sideText('1º classificado / 4º classificado'),
        '1ª e 4ª classificadas',
      );
      expect(
        KobWords.male.sideText('2º classificado / 3º classificado'),
        '2º e 3º classificados',
      );
      expect(
        KobWords.female.sideText('1º da 2ª fase / parceiro'),
        '1ª da 2ª fase e parceira',
      );
    });

    test('nome de atleta passa intacto', () {
      expect(KobWords.female.sideText('Ana / Bia'), 'Ana / Bia');
    });
  });

  group('nome do formato para o atleta', () {
    test('concorda com o gênero da categoria', () {
      expect(tournamentCategoryFormatName(_offer()), 'Rainha da Praia');
      expect(
        tournamentCategoryFormatName(_offer(genderType: 'male')),
        'Rei da Praia',
      );
      expect(tournamentCategoryFormatTag(_offer()), 'RAINHA DA PRAIA');
      expect(tournamentCategoryShortFormatTag(_offer()), 'Rainha da Praia');
    });

    test('sem a categoria, o rótulo cobre os dois', () {
      expect(bracketFormatLabel('king_of_beach'), 'Rei/Rainha da Praia');
    });

    test('nunca mostra o valor cru do formato', () {
      for (final label in [
        tournamentCategoryFormatName(_offer()),
        tournamentCategorySubtitle(_offer()),
        bracketFormatLabel('king_of_beach'),
      ]) {
        expect(label.toLowerCase(), isNot(contains('king')));
      }
    });

    test('outros formatos seguem como eram', () {
      expect(
        tournamentCategoryFormatName(_offer(bracketFormat: 'round_robin')),
        'Todos contra todos',
      );
    });

    test('a categoria conta atletas, não duplas', () {
      expect(_offer().isKingOfBeach, isTrue);
      expect(_offer().unitLabel, 'atletas');
    });
  });

  group('KobCategoryState.fromRaw', () {
    test('a config da geração vence o plano do cadastro', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: {
          'kobConfig': {'groupCount': 2, 'groupSize': 4, 'qualifiers': 4},
        },
        opsRaw: {
          'bracketConfig': {
            'groupCount': 1,
            'groupSize': 5,
            'qualifiers': 0,
            'pointsPerWin': 2,
          },
          'groupsPreview': [
            {
              'id': 'A',
              'teamIds': ['a', 'b', 'c', 'd', 'e'],
            },
          ],
        },
      );

      expect(state.config.groupCount, 1);
      expect(state.config.hasSecondStage, isFalse);
      expect(state.config.pointsPerWin, 2);
      expect(state.groups.single.teamIds, ['a', 'b', 'c', 'd', 'e']);
      expect(state.builtStages, isEmpty);
      expect(state.finalSnapshot, isNull);
    });

    test('antes da geração vale o plano do cadastro', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: {
          'kobConfig': {'groupCount': 3, 'groupSize': 4, 'qualifiers': 6},
        },
        opsRaw: null,
      );

      expect(state.config.groupCount, 3);
      expect(state.config.qualifiers, 6);
      expect(state.config.pointsPerWin, 3);
      expect(state.groups, isEmpty);
    });

    test('lê o retrato da segunda fase e da final', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: const <String, dynamic>{},
        opsRaw: {
          'kobStage2': {
            'qualified': ['a', 'd', 'b', 'c'],
          },
          'kobFinal': {
            'finalists': ['a', 'd'],
            'partners': ['c', 'b'],
            'third': 'b',
          },
        },
      );

      expect(state.builtStages[2]!.qualified, ['a', 'd', 'b', 'c']);
      expect(state.finalSnapshot!.finalists, ['a', 'd']);
      expect(state.finalSnapshot!.partners, ['c', 'b']);
      expect(state.finalSnapshot!.third, 'b');
    });

    test('retrato torto da final é ignorado', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: null,
        opsRaw: {
          'kobFinal': {
            'finalists': ['a'],
            'partners': ['c', 'b'],
          },
        },
      );

      expect(state.finalSnapshot, isNull);
    });
  });

  test('reconhece o formato com variações de escrita', () {
    expect(isKingOfBeachBracketFormat('king_of_beach'), isTrue);
    expect(isKingOfBeachBracketFormat('King of Beach'), isTrue);
    expect(isKingOfBeachBracketFormat('king-of-beach'), isTrue);
    expect(isKingOfBeachBracketFormat('king_of_court'), isFalse);
    expect(isKingOfBeachBracketFormat(null), isFalse);
  });
}
