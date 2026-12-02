import 'package:nexago_app/features/year_recap/domain/year_recap.dart';

const kRecapUid = 'me';

/// Resposta da callable para um atleta com o ano cheio (dados fictícios).
Map<String, dynamic> fullRecapResponse() => {
      'recap': {
        'year': 2026,
        'tier': 'full',
        'time': {
          'hours': 186,
          'daysPlayed': 94,
          'bookings': 61,
          'peladas': 22,
          'classes': 0,
          'hoursByMonth': [9, 12, 14, 11, 16, 13, 18, 26, 21, 17, 19, 10],
          'peakMonth': 7,
        },
        'arena': {
          'arenaId': 'arena-1',
          'name': 'Arena Pé na Areia',
          'visits': 47,
          'weekdayCounts': [3, 6, 5, 14, 4, 9, 6],
          'topWeekday': 3,
          'topHour': 19,
          'otherArenas': 5,
        },
        'tournaments': {
          'count': 9,
          'cities': 4,
          'titles': 2,
          'podiums': 3,
          'sportCodes': ['VOLEI_PRAIA'],
          'highlights': [
            {
              'id': 'a',
              'name': 'Open de Verão',
              'city': 'Goiânia',
              'month': 2,
              'placement': 1
            },
            {
              'id': 'b',
              'name': 'Copa do Cerrado',
              'city': 'Anápolis',
              'month': 7,
              'placement': 1
            },
            {
              'id': 'c',
              'name': 'Circuito das Águas',
              'city': 'Caldas Novas',
              'month': null,
              'placement': null
            },
          ],
        },
        'matches': {
          'played': 55,
          'wins': 38,
          'losses': 17,
          'winRate': 69,
          'bestStreak': 7,
          'setsWon': 82,
          'pointsFor': 1942,
          'tightestSet': {'mine': 22, 'theirs': 20},
        },
        'partner': {'uid': 'bia', 'matches': 21, 'wins': 15, 'tournaments': 4},
        'rival': {
          'uid': 'carol',
          'matches': 6,
          'wins': 4,
          'losses': 2,
          'results': [true, false, true, true, false, true],
        },
        'evolution': {
          'sportCode': 'VOLEI_PRAIA',
          'ratingStart': 1412,
          'ratingEnd': 1587,
          'delta': 175,
          'series': [1412, 1420, 1405, 1460, 1490, 1530, 1587],
          'levelFrom': 'intermediario_2',
          'levelTo': 'avancado_1',
          'sandRankFrom': 'Competidor II',
          'sandRankTo': 'Desafiante III',
          'rankingPoints': 1240,
        },
        'style': {
          'code': 'rato_de_quadra',
          'consistency': 94,
          'competition': 71,
          'social': 58,
        },
      },
      'people': {
        kRecapUid: {
          'uid': kRecapUid,
          'name': 'Marina Duarte',
          'photoUrl': null,
          'city': 'Goiânia',
        },
        'bia': {
          'uid': 'bia',
          'name': 'Bia Rocha',
          'photoUrl': null,
          'city': ''
        },
        'carol': {
          'uid': 'carol',
          'name': 'Carolina Albuquerque Prates de Vasconcelos',
          'photoUrl': null,
          'city': '',
        },
      },
    };

/// Atleta que só reservou quadra: sem torneio, partida, parceria ou rating.
Map<String, dynamic> lightRecapResponse() => {
      'recap': {
        'year': 2026,
        'tier': 'light',
        'time': {
          'hours': 4,
          'daysPlayed': 3,
          'bookings': 3,
          'peladas': 0,
          'classes': 0,
          'hoursByMonth': [0, 0, 4],
          'peakMonth': 2,
        },
        'arena': null,
        'tournaments': null,
        'matches': null,
        'partner': null,
        'rival': null,
        'evolution': null,
        'style': {
          'code': 'alma_da_resenha',
          'consistency': 3,
          'competition': 0,
          'social': 0,
        },
      },
      'people': {
        kRecapUid: {
          'uid': kRecapUid,
          'name': 'Marina',
          'photoUrl': null,
          'city': ''
        },
      },
    };

Map<String, dynamic> emptyRecapResponse() => {
      'recap': {
        'year': 2026,
        'tier': 'empty',
        'time': <String, dynamic>{},
        'style': <String, dynamic>{},
      },
      'people': <String, dynamic>{},
    };

YearRecapBundle bundleOf(Map<String, dynamic> response) =>
    YearRecapBundle.fromResponse(response, uid: kRecapUid);
