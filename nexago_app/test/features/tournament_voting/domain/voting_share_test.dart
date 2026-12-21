import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournament_voting/domain/voting_share.dart';

VotingAward _award({
  String tournamentName = 'Copa Areia Dourada',
  String categoryName = 'Iniciante Masculino',
  String awardLabel = 'Melhor jogador da competição',
  bool sharedPrize = false,
  int? year,
  DateTime? announcedAt,
}) =>
    VotingAward(
      id: 't1_cat_u1',
      uid: 'u1',
      tournamentId: 't1',
      tournamentName: tournamentName,
      categoryId: 'cat',
      categoryName: categoryName,
      awardLabel: awardLabel,
      sharedPrize: sharedPrize,
      year: year,
      announcedAt: announcedAt,
    );

VotingStandings _announced({
  List<VotingLeader> winners = const [],
  bool sharedPrize = false,
  DateTime? announcedAt,
  String awardLabel = 'Melhor jogadora da competição',
}) =>
    VotingStandings(
      tournamentId: 't1',
      categoryId: 'cat',
      phase: VotingPhase.announced,
      awardLabel: awardLabel,
      winners: winners,
      sharedPrize: sharedPrize,
      announcedAt: announcedAt,
    );

void main() {
  group('selo do perfil (R2)', () {
    test('subtítulo: torneio · categoria · ano do campo year', () {
      expect(
        votingAwardSubtitle(
          _award(year: 2027, announcedAt: DateTime(2026, 12, 30)),
        ),
        'Copa Areia Dourada · Iniciante Masculino · 2027',
      );
    });

    test('sem year, o ano vem do announcedAt', () {
      expect(
        votingAwardSubtitle(_award(announcedAt: DateTime(2026, 11, 2))),
        'Copa Areia Dourada · Iniciante Masculino · 2026',
      );
    });

    test('sem ano nem campos vazios: segmento some sem " · " sobrando', () {
      expect(
        votingAwardSubtitle(_award()),
        'Copa Areia Dourada · Iniciante Masculino',
      );
      expect(
        votingAwardSubtitle(_award(categoryName: '', year: 2027)),
        'Copa Areia Dourada · 2027',
      );
    });

    test('título é o awardLabel do doc; vazio cai no texto neutro', () {
      expect(votingAwardTitle(_award()), 'Melhor jogador da competição');
      expect(
        votingAwardTitle(_award(awardLabel: 'Melhor jogadora da competição')),
        'Melhor jogadora da competição',
      );
      expect(
        votingAwardTitle(_award(awardLabel: '')),
        'Melhor jogador(a) da competição',
      );
    });

    test('rodapé: "Eleito por votação" e o prêmio dividido', () {
      expect(votingAwardFootnote(_award()), 'Eleito por votação');
      expect(
        votingAwardFootnote(_award(sharedPrize: true)),
        'Eleito por votação · Prêmio dividido',
      );
    });
  });

  group('card para compartilhar (R3)', () {
    const rafael = VotingLeader(
      uid: 'r',
      name: 'Rafael Moura',
      pct: 36,
      photoUrl: 'https://x/r.jpg',
    );
    const caio = VotingLeader(uid: 'c', name: 'Caio Brandão', pct: 36);

    test('tamanhos: Stories 360×640 e Feed 360×450', () {
      expect(VotingShareFormat.story.size, const Size(360, 640));
      expect(VotingShareFormat.feed.size, const Size(360, 450));
      expect(VotingShareFormat.story.label, 'Stories');
      expect(VotingShareFormat.feed.label, 'Feed');
    });

    test('só o vencedor tem card', () {
      final standings = _announced(winners: const [rafael]);
      expect(isVotingWinner(standings, 'r'), isTrue);
      expect(isVotingWinner(standings, 'c'), isFalse);
      expect(isVotingWinner(standings, ''), isFalse);
      expect(isVotingWinner(_announced(), 'r'), isFalse);
      expect(
        votingShareCardData(
          standings: standings,
          viewerUid: 'c',
          tournamentName: 'Copa',
          categoryName: 'Iniciante',
        ),
        isNull,
      );
    });

    test('dados do vencedor: nome, foto, torneio · ano, categoria', () {
      final data = votingShareCardData(
        standings: _announced(
          winners: const [rafael],
          announcedAt: DateTime(2027, 3, 13),
        ),
        viewerUid: 'r',
        tournamentName: 'Copa Areia Dourada',
        categoryName: 'Iniciante Masculino',
      )!;
      expect(data.namesText, 'Rafael Moura');
      expect(data.photoUrl, 'https://x/r.jpg');
      expect(data.kicker, 'Copa Areia Dourada · 2027');
      expect(data.categoryName, 'Iniciante Masculino');
      expect(data.awardLabel, 'Melhor jogadora da competição');
      expect(data.sharedPrize, isFalse);
    });

    test('prêmio dividido: todos os nomes, sem foto única', () {
      final data = votingShareCardData(
        standings: _announced(winners: const [rafael, caio], sharedPrize: true),
        viewerUid: 'c',
        tournamentName: 'Copa Areia Dourada',
        categoryName: 'Iniciante Masculino',
      )!;
      expect(data.namesText, 'Rafael Moura e Caio Brandão');
      expect(data.photoUrl, isNull);
      expect(data.sharedPrize, isTrue);
      expect(data.kicker, 'Copa Areia Dourada');
    });

    test('sem awardLabel, o texto neutro', () {
      final data = votingShareCardData(
        standings: _announced(winners: const [rafael], awardLabel: ''),
        viewerUid: 'r',
        tournamentName: '',
        categoryName: 'Iniciante Masculino',
      )!;
      expect(data.awardLabel, 'Melhor jogador(a) da competição');
      expect(data.kicker, '');
    });
  });
}
