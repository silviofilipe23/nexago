import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete_training/domain/evolution_pile.dart';

import 'evolution_fixtures.dart';

void main() {
  final camila = evolutionGroups(sixMonths).single;
  final pile = evolutionPile(camila, december);
  EvolutionCard card(String id) => pile.firstWhere((c) => c.id == id);

  group('grupos', () {
    test('separa por professor e esporte, meses em ordem', () {
      final groups = evolutionGroups([...sixMonths, footvolley]);
      expect(groups, hasLength(2));
      expect(groups.first.evaluations.first.period, '2026-07');
      expect(groups.first.latest, december);
      expect(groups.last.latest, footvolley);
    });

    test('o mesmo professor em dois esportes não se mistura', () {
      final other = evaluation(
        '2026-11',
        const [1, 1, 1, 1, 1, 1],
        1,
        sport: 'footvolley',
      );
      final groups = evolutionGroups([december, other]);
      expect(groups, hasLength(2));
      expect(evolutionOverallDelta(groups.first, december), isNull);
      expect(evolutionPile(groups.first, december).first.delta, isNull);
    });

    test(
      'sem avaliação, sem grupo',
      () => expect(evolutionGroups([]), isEmpty),
    );

    test('a nota geral compara com a avaliação anterior', () {
      expect(evolutionOverallDelta(camila, december), 0.3);
      expect(evolutionOverallDelta(camila, sixMonths.last), isNull);
    });
  });

  group('ordem da pilha', () {
    test('focos na ordem do professor, depois quem menos subiu', () {
      expect(pile.map((c) => c.id), [
        'bloqueio',
        'levantamento',
        'focus-2',
        'recepcao',
        'defesa',
        'saque',
        'ataque',
      ]);
      expect(pile.map((c) => c.focusNumber), [1, 2, 3, null, null, null, null]);
    });

    test('foco que cita dois segue a frase; repetido não duplica', () {
      final e = evaluation(
        '2026-12',
        const [5, 5, 5, 5, 5, 5],
        5,
        focus: const ['Recepção de saque', 'Saque longo'],
      );
      final cards = evolutionPile(evolutionGroups([e]).single, e);
      expect(cards.take(3).map((c) => c.id), [
        'recepcao',
        'saque',
        'levantamento',
      ]);
      expect(cards[1].focuses, ['Recepção de saque', 'Saque longo']);
      expect(cards, hasLength(6));
    });

    test('empate de subida: nenhuma é a que mais subiu', () {
      expect(card('levantamento').isTopRise, isTrue);
      expect(pile.where((c) => c.isTopRise), hasLength(1));
      final before = evaluation('2026-11', const [5, 5, 5, 5, 5, 5], 5);
      final after = evaluation('2026-12', const [6, 6, 5, 5, 5, 5], 5.3);
      final tied = evolutionPile(
        evolutionGroups([after, before]).single,
        after,
      );
      expect(tied.where((c) => c.isTopRise), isEmpty);
    });

    test('a cor diz foco, subida, igual ou queda', () {
      expect(card('bloqueio').tone, EvolutionTone.focus);
      expect(card('focus-2').tone, EvolutionTone.focus);
      expect(card('recepcao').tone, EvolutionTone.same);
      expect(card('saque').tone, EvolutionTone.rise);
    });
  });

  group('textos da carta', () {
    EvolutionCardFace face(String id, [int? step]) => evolutionCardFace(
      card(id),
      group: camila,
      evaluation: december,
      step: step,
    );

    test('no mês da pilha', () {
      final f = face('bloqueio');
      expect(f.label, 'Foco do próximo mês · 1 de 3');
      expect(f.title, 'Tempo de salto no bloqueio');
      expect((f.score, f.delta, f.since), (5.5, -0.5, 'desde nov'));
      expect(face('recepcao').label, 'Igual a novembro');
      expect(face('recepcao').since, 'a nov');
      expect(face('saque').label, 'Subiu em dezembro');
    });

    test('num mês passado, o foco daquele mês', () {
      final november = face('levantamento', 4);
      expect(november.label, 'Foco dado em novembro');
      expect(november.title, 'Levantamento de costas');
      final october = face('levantamento', 3);
      expect(october.label, 'Nota de outubro');
      expect(october.title, 'Levantamento');
      expect(october.isFocus, isFalse);
      expect(face('levantamento', 0).since, 'primeira nota');
    });

    test('uma avaliação só, sem comparação', () {
      final only = evolutionGroups([december]).single;
      final first = evolutionPile(only, december).last;
      final f = evolutionCardFace(first, group: only, evaluation: december);
      expect(f.label, 'Nota de dezembro');
      expect((f.delta, f.since), (null, 'primeira avaliação'));
    });

    test('mês pulado: compara com o último avaliado', () {
      final gap = evolutionGroups([december, sixMonths[2]]).single;
      final c = evolutionPile(gap, december).firstWhere((c) => c.id == 'saque');
      final f = evolutionCardFace(c, group: gap, evaluation: december);
      expect((f.delta, f.since), (1.0, 'desde out'));
    });

    test('foco geral não tem nota', () {
      final f = face('focus-2');
      expect(f.title, 'Comunicação com a dupla');
      expect(f.label, 'Foco do próximo mês · 3 de 3');
      expect(f.score, isNull);
    });

    test('palavra da borda', () {
      expect(evolutionEdgeWord(card('levantamento')), 'mais subiu');
      expect(evolutionEdgeWord(card('bloqueio')), 'caiu');
      expect(evolutionEdgeWord(card('focus-2')), 'sem nota');
      expect(evolutionEdgeWord(card('saque')), isNull);
    });

    test('leitor de tela', () {
      expect(
        evolutionCardSpoken(card('bloqueio')),
        'Bloqueio, nota 5,5, caiu 0,5, foco do próximo mês',
      );
      expect(
        evolutionPointSpoken(card('levantamento'), 4, wasFocus: true),
        'Novembro, nota 6,0, igual à avaliação anterior, foco do mês',
      );
    });
  });

  test('começo do comentário sem palavra partida nem solta', () {
    expect(evolutionCommentPreview('Bom mês.', 42), 'Bom mês.');
    expect(
      evolutionCommentPreview(december.comment, 42),
      'Bia, o ataque está mais solto…',
    );
  });
}
