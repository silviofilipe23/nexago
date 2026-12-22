import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_campaign_ended.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_athlete_focus.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_athletes.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_focus_texts.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_kob_cards.dart';

import 'kob_fixtures.dart';
import 'kob_stage_fixtures.dart';

final _names = {
  for (final id in ['s1', 's2', 's3', 's4', 's5'])
    id: 'Atleta ${id.substring(1)}',
};

KobAthletes get _athletes => KobAthletes.fromCards([
      kobCard(
        kobMatch(id: 'x', sideA: ['s1', 's2'], sideB: ['s3', 's4']),
        _names,
      ),
      kobCard(
        kobMatch(id: 'y', sideA: ['s1', 's5'], sideB: ['s3', 's4']),
        _names,
      ),
    ]);

/// Torneio de 25: 1ª fase sempre jogada; as outras entram conforme o caso.
KobCategoryState _state({
  bool second = false,
  bool third = false,
  KobFinalSnapshot? finalSnapshot,
}) =>
    KobCategoryState(
      config: kobConfigOf25,
      groups: kobFirstGroupsOf25,
      builtStages: {
        if (second) 2: kobSnapshotOf(kobSecondGroupsOf25),
        if (third) 3: kobSnapshotOf([kobThirdGroupOf25]),
      },
      finalSnapshot: finalSnapshot,
    );

KobAthleteFocus _focus(
  String me,
  KobCategoryState state,
  List<TournamentMatch> matches,
) =>
    kobAthleteFocusOf(state: state, categoryMatches: matches, myTeamIds: {me});

TournamentMatch _final({String? winner}) => kobMatch(
      id: 'f',
      isFinal: true,
      sideA: ['s1', 's3'],
      sideB: ['s2', 's4'],
      finalistA: 's1',
      finalistB: 's2',
      winner: winner,
      score: winner == null ? null : (21, 10),
    );

const _finalSnapshot = KobFinalSnapshot(
  finalists: ['s1', 's2'],
  partners: ['s3', 's4'],
  third: 's3',
);

void main() {
  final first = kobStageOf(1, kobFirstGroupsOf25);
  final second = kobStageOf(2, kobSecondGroupsOf25);
  final third = kobStageOf(3, [kobThirdGroupOf25]);

  group('situação do atleta', () {
    test('com jogo marcado está jogando e sabe quando folga', () {
      final focus = _focus(
        's1',
        _state(),
        kobStageOf(1, kobFirstGroupsOf25, played: false),
      );

      expect(focus.status, KobCampaignStatus.playing);
      expect(focus.standing!.pendingRests, [1]);
      expect(kobFocusMessage(focus, _athletes, KobWords.female), isNull);
    });

    test('terminou os seus jogos, mas a fase segue: espera', () {
      final matches = [
        for (final match in first)
          if (match.kob!.groupId == 'E')
            kobStageOf(1, [kobFirstGroupsOf25.last], played: false)
                .firstWhere((m) => m.id == match.id)
          else
            match,
      ];

      final focus = _focus('s1', _state(), matches);

      expect(focus.status, KobCampaignStatus.waiting);
      expect(focus.standing!.gamesLeft, 5);
    });

    test('dentro do corte passou; fora do corte, acabou', () {
      expect(_focus('s1', _state(), first).status, KobCampaignStatus.advanced);
      expect(_focus('s25', _state(), first).status, KobCampaignStatus.out);
    });

    test('com a fase seguinte montada, quem não entrou está fora', () {
      final matches = [...first, ...second];

      expect(
        _focus('s25', _state(second: true), matches).status,
        KobCampaignStatus.out,
      );
      expect(_focus('s1', _state(second: true), matches).standing!.stage, 2);
    });

    test('os dois primeiros da fase decisiva viram finalistas', () {
      final matches = [...first, ...second, ...third];
      final state = _state(second: true, third: true);

      expect(_focus('s1', state, matches).status, KobCampaignStatus.finalist);
      expect(_focus('s4', state, matches).status, KobCampaignStatus.out);
    });

    test('depois da final: título só para a finalista', () {
      final matches = [...first, ...second, ...third, _final(winner: 'A')];
      final state = _state(
        second: true,
        third: true,
        finalSnapshot: _finalSnapshot,
      );
      KobCampaignStatus of(String id) => _focus(id, state, matches).status;

      expect(of('s1'), KobCampaignStatus.champion);
      expect(of('s2'), KobCampaignStatus.runnerUp);
      // Jogou a final como parceira e venceu o jogo: continua em 3º.
      expect(of('s3'), KobCampaignStatus.third);
      expect(of('s4'), KobCampaignStatus.finalPartner);
      expect(of('s5'), KobCampaignStatus.out);
    });

    test('parceira escolhida volta a ter jogo pela frente', () {
      final matches = [...first, ...second, ...third, _final()];
      final state = _state(
        second: true,
        third: true,
        finalSnapshot: _finalSnapshot,
      );

      expect(_focus('s4', state, matches).status, KobCampaignStatus.playing);
    });

    test('sem grupo sorteado não há colocação', () {
      final focus = _focus(
        's1',
        const KobCategoryState(config: kobConfigOf25),
        const [],
      );

      expect(focus.status, KobCampaignStatus.notDrawn);
      expect(focus.standing, isNull);
    });
  });

  group('campanha encerrada no Focus', () {
    bool ended(
            String me, List<TournamentMatch> matches, KobCategoryState kob) =>
        athleteFocusCampaignEnded(
          matches: matches,
          myTeamIds: {me},
          categoryId: kobCategoryId,
          isDoubleElimination: false,
          kob: kob,
        );

    test('só encerra para quem ficou fora do corte', () {
      expect(ended('s25', first, _state()), isTrue);
      expect(ended('s1', first, _state()), isFalse);
    });

    test('derrota no rodízio não elimina', () {
      final open = [
        ...first.where((m) => m.round < 5),
        ...kobStageOf(1, kobFirstGroupsOf25, played: false)
            .where((m) => m.round == 5),
      ];

      expect(ended('s20', open, _state()), isFalse);
    });
  });

  group('frases', () {
    final round = kobMatch(id: 'r', sideA: ['s1', 's2'], sideB: ['s3', 's4']);

    test('com quem e contra quem, dos dois lados', () {
      expect(
        kobLineupSentence(round.kob!, {'s1'}, _athletes),
        'Você joga com Atleta 2 contra Atleta 3 e Atleta 4.',
      );
      expect(
        kobLineupSentence(round.kob!, {'s4'}, _athletes),
        'Você joga com Atleta 3 contra Atleta 1 e Atleta 2.',
      );
      expect(kobLineupSentence(round.kob!, {'s5'}, _athletes), isNull);
    });

    test('na final diz de quem é o título', () {
      final info = _final().kob!;

      expect(
        kobNextMatchSentence(info, {'s1'}, _athletes, KobWords.female),
        endsWith('Se vencer, você é a Rainha da Praia.'),
      );
      expect(
        kobNextMatchSentence(info, {'s3'}, _athletes, KobWords.female),
        endsWith('Se vocês vencerem, o título é de Atleta 1.'),
      );
    });

    test('quem passa, conforme os grupos e o gênero', () {
      String cut(int stage, int groups, KobWords words) => kobCutSentence(
            config: kobConfigOf25,
            stage: stage,
            groupCount: groups,
            words: words,
          );

      expect(
        cut(1, 5, KobWords.female),
        'Passam as 2 primeiras de cada grupo para a segunda fase.',
      );
      expect(
        cut(2, 2, KobWords.male),
        'Passam os 2 primeiros de cada grupo para a terceira fase.',
      );
      expect(
        cut(1, 4, KobWords.female),
        'Passam as 2 primeiras de cada grupo e as 2 melhores entre as 3ªs '
        'para a segunda fase.',
      );
      expect(
        cut(1, 10, KobWords.male),
        'Passa o primeiro de cada grupo para a segunda fase.',
      );
    });

    test('fora do corte ainda pode ser parceira, até a final ter elenco', () {
      String bodyOf(KobCategoryState state, List<TournamentMatch> matches) =>
          kobFocusMessage(
            _focus('s25', state, matches),
            _athletes,
            KobWords.female,
          )!
              .body;
      const chance = 'Uma finalista ainda pode escolher você para a final.';

      expect(bodyOf(_state(), first), endsWith(chance));
      expect(
        bodyOf(
          _state(second: true, third: true, finalSnapshot: _finalSnapshot),
          [...first, ...second, ...third, _final()],
        ),
        isNot(contains(chance)),
      );
    });

    test('folgas', () {
      expect(kobRestSentence(const []), isNull);
      expect(kobRestSentence(const [3]), 'Você folga na rodada 3.');
      expect(kobRestSentence(const [1, 3]), 'Você folga nas rodadas 1 e 3.');
    });

    test('nenhuma fala trata a campanha como de uma dupla ou de chave', () {
      final matches = [...first, ...second, ...third, _final(winner: 'A')];
      final state = _state(
        second: true,
        third: true,
        finalSnapshot: _finalSnapshot,
      );
      final forbidden = RegExp('dupla|mata-mata|chave|kob|vencedor do jogo|—');

      for (final id in ['s1', 's2', 's3', 's4', 's25']) {
        for (final focus in [
          _focus(id, _state(), first),
          _focus(id, state, matches),
        ]) {
          final message = kobFocusMessage(focus, _athletes, KobWords.female)!;
          expect('${message.title} ${message.body}'.toLowerCase(),
              isNot(contains(forbidden)));
        }
      }
    });
  });

  group('herói', () {
    Future<void> pump(WidgetTester tester, KobAthleteFocus focus) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: SingleChildScrollView(
                child: FocusKobHero(
                  focus: focus,
                  athletes: _athletes,
                  words: KobWords.female,
                  campaign: const FocusCampaignSummary(wins: 4, losses: 0),
                ),
              ),
            ),
          ),
        );

    testWidgets('finalista escolhe, e quem registra é o organizador',
        (tester) async {
      await pump(
        tester,
        _focus(
          's1',
          _state(second: true, third: true),
          [...first, ...second, ...third],
        ),
      );

      expect(find.text('Você está na final'), findsOneWidget);
      expect(find.textContaining('é ele quem registra'), findsOneWidget);
      expect(find.text('SUA CAMPANHA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('campeã lê Rainha da Praia', (tester) async {
      await pump(
        tester,
        _focus(
          's1',
          _state(second: true, third: true, finalSnapshot: _finalSnapshot),
          [...first, ...second, ...third, _final(winner: 'A')],
        ),
      );

      expect(find.text('Você é a Rainha da Praia!'), findsOneWidget);
      expect(find.textContaining('ao lado de Atleta 3'), findsOneWidget);
    });
  });
}
