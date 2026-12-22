import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_detail_mapper.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_detail_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/match_detail_form_logic.dart';
import 'package:nexago_app/features/athlete/domain/match_history/match_share_poster_builder.dart';
import 'package:nexago_app/features/athlete/domain/match_history/match_share_poster_data.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

import 'kob_fixtures.dart';

const _people = {
  'ana': 'Ana Lima',
  'bia': 'Bia Reis',
  'carla': 'Carla Sá',
  'duda': 'Duda Paz'
};

final _soloTeams = {
  for (final id in _people.keys)
    id: TournamentTeam(id: id, player1Id: 'u-$id', player2Id: 'u-$id'),
};

final _profiles = {
  for (final entry in _people.entries)
    'u-${entry.key}': AppUserProfile(
      uid: 'u-${entry.key}',
      fullName: entry.value,
      profilePhotoUrl: 'https://foto/${entry.key}',
    ),
};

final _match = kobMatch(
  id: 'm1',
  round: 2,
  sideA: ['ana', 'bia'],
  sideB: ['carla', 'duda'],
  winner: 'A',
  score: (21, 15),
);

AthleteMatchDetail _detailFor(
  String athlete, {
  TournamentMatch? match,
  KobWords words = KobWords.female,
}) {
  final m = match ?? _match;
  return mapMatchToDetail(
    match: m,
    context: AthleteMatchDetailMapperContext(
      athleteUid: 'u-$athlete',
      perspectiveTeamId: athleteSideKey(m, {athlete}),
      tournamentName: 'Torneio',
      venueLabel: '',
      teams: _soloTeams,
      profiles: _profiles,
      kobWords: words,
    ),
  )!;
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('partida aberta', () {
    test('quem venceu vê o próprio lado, a parceira da rodada e a vitória', () {
      final detail = _detailFor('bia');

      expect(detail.isParticipantView, isTrue);
      expect(detail.isWin, isTrue);
      expect(detail.resultBadgeLabel, 'VOCÊ VENCEU');
      expect(
          detail.ourTeam.players.map((p) => p.name), ['Bia Reis', 'Ana Lima']);
      expect(detail.opponentTeam.label, 'Carla Sá / Duda Paz');
      expect(detail.sets.single.ourScore, 21);
      expect(detail.setTimelineItems.single.isWin, isTrue);
    });

    test('quem jogou do lado B lê a derrota pelo lado dela', () {
      final detail = _detailFor('duda');

      expect(detail.isWin, isFalse);
      expect(detail.resultBadgeLabel, 'VOCÊ PERDEU');
      expect(detail.sets.single.ourScore, 15);
      expect(detail.opponentTeam.label, 'Ana Lima / Bia Reis');
    });

    test('nada do que é de equipe fixa sobra: link, XP e confronto', () {
      final detail = _detailFor('ana');

      expect(detail.isKingOfBeach, isTrue);
      expect(detail.ourTeam.teamId, isNull);
      expect(detail.opponentTeam.teamId, isNull);
      expect(detail.xpInfo, isNull);
      expect(detail.headToHead, isNull);
    });

    test('quem está de fora ou de folga é espectador, com nomes e fotos', () {
      final detail = _detailFor('eva');

      expect(detail.isParticipantView, isFalse);
      expect(detail.resultBadgeLabel, 'Ana Lima / Bia Reis VENCEU');
      expect(detail.ourTeam.players, hasLength(2));
    });

    test('sem os perfis, o rótulo nunca é a chave de lado', () {
      final detail = mapMatchToDetail(
        match: kobMatch(
          id: 'm',
          sideA: ['ana', 'bia'],
          sideB: ['carla', 'duda'],
          winner: 'A',
          descriptionA: '',
          descriptionB: '',
        ),
        context: const AthleteMatchDetailMapperContext(
          athleteUid: 'x',
          perspectiveTeamId: null,
          tournamentName: 'T',
          venueLabel: '',
          teams: {},
          profiles: {},
        ),
      )!;

      for (final text in [
        detail.ourTeam.label,
        detail.opponentTeam.label,
        detail.resultBadgeLabel,
      ]) {
        expect(text, isNot(contains('kobside')));
      }
    });

    test('vaga da final fala no gênero da categoria', () {
      final detail = _detailFor(
        'ana',
        match: kobVacancy(
          id: 'v',
          isFinal: true,
          descriptionA: '1º classificado / parceiro',
          descriptionB: '2º classificado / parceiro',
        ),
      );

      expect(detail.isParticipantView, isFalse);
      expect(detail.ourTeam.label, '1ª classificada e parceira');
    });
  });

  group('forma', () {
    test('uma linha por atleta, você primeiro, só com quem já jogou', () {
      final next = kobMatch(
        id: 'm3',
        round: 3,
        sideA: ['ana', 'carla'],
        sideB: ['bia', 'eva'],
      );
      final played = _match.copyWithPlayedAt();

      final rows = buildKobFormRows(
        match: next,
        myTeamId: 'bia',
        athletesMatches: [played, next],
        names: const {
          'ana': 'Ana',
          'bia': 'Bia',
          'carla': 'Carla',
          'eva': 'Eva'
        },
      );

      expect(rows.map((r) => r.label), ['Você', 'Ana', 'Carla']);
      expect(rows.map((r) => r.results.single), [true, true, false]);
    });
  });

  group('pôster', () {
    MatchSharePosterData poster(TournamentMatch match) =>
        buildMatchSharePosterData(
          match: match,
          tournamentMatches: const [],
          teams: _soloTeams,
          profiles: _profiles,
          kobWords: KobWords.female,
        );

    test('leva foto e nome dos dois atletas de cada lado', () {
      final data = poster(_match);

      expect(data.teamA.name, 'Ana / Bia');
      expect(data.teamB.name, 'Carla / Duda');
      expect(
        data.teamB.players.map((p) => p.photoUrl),
        ['https://foto/carla', 'https://foto/duda'],
      );
      expect(data.teamA.players.map((p) => p.initial), ['AL', 'BR']);
      expect(data.winner, MatchSharePosterSide.teamA);
    });

    test('vaga sai com o rótulo no gênero da categoria', () {
      final data = poster(
        kobVacancy(
          id: 'v',
          descriptionA: '1º classificado / 4º classificado',
          descriptionB: '2º classificado / 3º classificado',
        ),
      );

      expect(data.teamA.name, '1ª e 4ª classificadas');
    });
  });
}

extension on TournamentMatch {
  /// A forma só conta jogo com data.
  TournamentMatch copyWithPlayedAt() => kobMatch(
        id: id,
        round: round,
        sideA: kob!.sideA,
        sideB: kob!.sideB,
        winner: winnerSide,
        score: (21, 15),
        scheduleTime: DateTime.utc(2026, 12, 1),
      );
}
