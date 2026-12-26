import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/data/predictions/tournament_predictions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';

import '../ranking/ranking_test_support.dart';
import 'duel_domain_fixtures.dart';
import 'section_support.dart';

const _a = PredictionDuelSide.a;
const _b = PredictionDuelSide.b;

/// O que a Bia já tinha nos jogos abertos.
const _openPicks = {'j17': 'j17-B', 'j19': 'j19-A'};

void main() {
  setUpAll(loadRankingFonts);

  Object refusal(String message, String code) =>
      TournamentPredictionsRepositoryException(message, code: code);

  FakeDuelRepository repositoryOf({
    Map<String, String>? saved,
    Object? failure,
  }) =>
      FakeDuelRepository(saved: saved, entries: duelEntries())
        ..failure = failure;

  /// Um jogo só, "um", sem nada a palpitar depois dele.
  final single = [duelCard('um')];

  testWidgets('tocar num lado grava os palpites dos jogos abertos', (
    tester,
  ) async {
    final page = await pumpDuelPage(tester);
    expect(page.current, 'j18');

    await page.tap(_a);

    expect(page.pickOn('j18'), _a);
    // Os jogos que já travaram ficam de fora: o servidor recusaria tudo.
    final sent = page.repository.submissions.single;
    expect(sent.picks, {..._openPicks, 'j18': 'j18-A'});
    expect(sent.championPick, isNull);
    await page.rest();
  });

  testWidgets('o palpite na final vai também como campeão', (tester) async {
    final page = await pumpDuelPage(tester);
    await page.tap(_a);
    await page.rest();
    expect(page.current, 'j20');

    await page.tap(_b);

    final sent = page.repository.submissions.last;
    expect(sent.picks, {..._openPicks, 'j18': 'j18-A', 'j20': 'j20-B'});
    expect(sent.championPick, 'j20-B');
  });

  testWidgets('A, B, A grava três vezes e termina em A', (tester) async {
    final page = await pumpDuelPage(
      tester,
      repository: repositoryOf(),
      cards: single,
    );

    await page.tap(_a);
    await page.tap(_b);
    await page.tap(_a);

    expect(
      [for (final sent in page.repository.submissions) sent.picks['um']],
      ['um-A', 'um-B', 'um-A'],
    );
    expect(page.pickOn('um'), _a);
  });

  testWidgets('voltar ao palpite com que a tela abriu grava de novo', (
    tester,
  ) async {
    final page = await pumpDuelPage(
      tester,
      repository: repositoryOf(saved: {'um': 'um-A'}),
      cards: single,
    );

    await page.tap(_b);
    await page.tap(_a);

    expect(
      [for (final sent in page.repository.submissions) sent.picks['um']],
      ['um-B', 'um-A'],
    );
  });

  testWidgets('tocar no lado que já está marcado não grava', (tester) async {
    final page = await pumpDuelPage(
      tester,
      repository: repositoryOf(saved: {'um': 'um-A'}),
      cards: single,
    );

    await page.tap(_a);

    expect(page.repository.submissions, isEmpty);
  });

  testWidgets('as gravações andam em fila, e a última leva o rascunho final', (
    tester,
  ) async {
    final repository = repositoryOf()..gate = Completer();
    final page = await pumpDuelPage(
      tester,
      repository: repository,
      cards: single,
    );
    await page.tap(_a);
    await page.tap(_b);
    expect(repository.submissions, hasLength(1));

    repository.gate!.complete();
    await page.settle();

    expect(
      [for (final sent in repository.submissions) sent.picks['um']],
      ['um-A', 'um-B'],
    );
  });

  testWidgets('a fila continua gravando depois de a tela fechar', (
    tester,
  ) async {
    final repository = repositoryOf()..gate = Completer();
    final page = await pumpDuelPage(
      tester,
      repository: repository,
      cards: single,
    );
    await page.tap(_a);
    await page.tap(_b);

    await tester.pumpWidget(const SizedBox());
    repository.gate!.complete();
    await tester.pump();

    expect(repository.submissions.last.picks, {'um': 'um-B'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('palpite em equipe que saiu do jogo não trava os outros', (
    tester,
  ) async {
    final page = await pumpDuelPage(
      tester,
      repository: repositoryOf(saved: {'j17': 'equipe-que-saiu'}),
      cards: [
        duelCard('j17'),
        duelCard('j18', time: '16:00'),
      ],
    );
    expect(page.pickOn('j17'), isNull);
    await page.tapText('Pular');
    await page.rest();

    await page.tap(_a);

    expect(page.repository.submissions.single.picks, {'j18': 'j18-A'});
    await page.rest();
  });

  group('recusa', () {
    testWidgets('desfaz o palpite novo e diz o motivo', (tester) async {
      final page = await pumpDuelPage(
        tester,
        repository: repositoryOf(
          saved: biaPicks,
          failure: refusal(
            'Palpite só é permitido enquanto a partida está agendada',
            'failed-precondition',
          ),
        ),
      );

      await page.tap(_a);

      expect(page.pickOn('j18'), isNull);
      expect(find.text('Faltam 2 palpites'), findsOneWidget);
      expect(
        find.text(
          'Não foi possível salvar o palpite. '
          'Palpite só é permitido enquanto a partida está agendada.',
        ),
        findsOneWidget,
      );
      // Sem palpite, o palco não segue sozinho.
      await page.rest();
      expect(page.current, 'j18');
    });

    testWidgets('na troca, volta ao lado que estava gravado', (tester) async {
      final page = await pumpDuelPage(
        tester,
        repository: repositoryOf(
          saved: {'um': 'um-A'},
          failure: refusal('UNAVAILABLE', 'unavailable'),
        ),
        cards: single,
      );

      await page.tap(_b);

      expect(page.pickOn('um'), _a);
      expect(
        find.textContaining('Não foi possível salvar o palpite. Sem conexão'),
        findsOneWidget,
      );
    });

    testWidgets('de um toque já trocado não desfaz o toque seguinte', (
      tester,
    ) async {
      final repository = repositoryOf()
        ..gate = Completer()
        ..failure = refusal('UNAVAILABLE', 'unavailable');
      final page = await pumpDuelPage(
        tester,
        repository: repository,
        cards: single,
      );
      await page.tap(_a);
      await page.tap(_b);

      final first = repository.gate!;
      repository.gate = Completer();
      first.complete();
      await page.settle();
      expect(page.pickOn('um'), _b);

      repository.failure = null;
      repository.gate!.complete();
      await page.settle();

      expect(page.pickOn('um'), _b);
      expect(repository.submissions.last.picks, {'um': 'um-B'});
      expect(find.textContaining('Não foi possível'), findsNothing);
    });

    testWidgets('com o palco já no jogo seguinte, o palpite some da fila', (
      tester,
    ) async {
      final repository = repositoryOf(
        saved: biaPicks,
        failure: refusal('UNAVAILABLE', 'unavailable'),
      )..gate = Completer();
      final page = await pumpDuelPage(tester, repository: repository);
      await page.tap(_a);
      await page.rest();
      expect(page.current, 'j20');
      expect(page.view.footer.undoMatchId, 'j18');

      repository.gate!.complete();
      await page.settle();

      expect(page.pickOn('j18'), isNull);
      expect(page.current, 'j20');
      expect(page.view.footer.undoMatchId, isNull);
      expect(find.text('Faltam 2 palpites'), findsOneWidget);
    });

    testWidgets('erro interno não mostra texto técnico', (tester) async {
      final page = await pumpDuelPage(
        tester,
        repository: repositoryOf(failure: refusal('INTERNAL', 'internal')),
        cards: single,
      );

      await page.tap(_a);

      expect(
        find.text(
          'Não foi possível salvar o palpite. Tente de novo em instantes.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sem entrar na conta, pede o login e não marca nada', (
      tester,
    ) async {
      final page = await pumpDuelPage(
        tester,
        repository: repositoryOf(),
        cards: single,
        signedIn: false,
      );

      await page.tap(_a);

      expect(
        find.text('Faça login para enviar seus palpites.'),
        findsOneWidget,
      );
      expect(page.pickOn('um'), isNull);
      expect(page.repository.submissions, isEmpty);
    });
  });
}
