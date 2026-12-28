import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';

import 'class_directory_test_support.dart';

/// Onde os filtros encostam no iPhone do desenho (barra de status de 59) e o
/// quanto a tela rola até lá.
const double _pinnedTop = 111;
const double _collapse = 111;
const double _pinnedBottom = 251;

Finder _key(String key) => find.byKey(Key(key));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  classDirectoryScroll(tester).jumpTo(offset);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

double _barCountOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(_key('class-directory-bar-count')).opacity;

String? _count(WidgetTester tester) =>
    tester.widget<Text>(_key('class-directory-count')).data;

Finder _litFooterOf(String card) => find.descendant(
      of: _key(card),
      matching: _key('class-directory-footer-lit'),
    );

void main() {
  setUpAll(loadClassDirectoryFonts);

  testWidgets('no topo: título grande sobre a foto e sem barra de vidro',
      (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);

    final title = tester.getRect(find.text('Aulas e treinos'));
    expect(title.top, closeTo(142, 1));
    expect(title.height, closeTo(46, 1));
    expect(
        find.text('PORTO ALEGRE · 5 LOCAIS · 2 PROFESSORES'), findsOneWidget);
    expect(_key('class-directory-bar'), findsNothing);
    expect(_barCountOpacity(tester), 0);
    expect(_count(tester), '7 resultados');
    expect(find.text('Mais perto'), findsOneWidget);
  });

  testWidgets('ao rolar, o título vai para a barra e os filtros ficam presos',
      (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);
    await _scrollTo(tester, 400);

    final title = tester.getRect(find.text('Aulas e treinos'));
    final back = tester.getRect(_key('class-directory-back'));
    expect(title.height, lessThan(22));
    expect(title.center.dy, closeTo(back.center.dy, 1));
    expect(title.left, greaterThan(back.right));

    expect(_key('class-directory-bar'), findsOneWidget);
    expect(tester.getRect(_key('class-directory-bar')).bottom, _pinnedBottom);
    expect(
      tester.getCenter(find.text('Todos')).dy,
      closeTo(_pinnedTop + 23, 1),
    );
    expect(_key('class-directory-filters').hitTestable(), findsOneWidget);

    // Rolar mais não move o que está preso.
    await _scrollTo(tester, 600);
    expect(
      tester.getCenter(find.text('Todos')).dy,
      closeTo(_pinnedTop + 23, 1),
    );
  });

  testWidgets('a contagem sobe para a barra quando a da lista some',
      (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);

    await _scrollTo(tester, 150);
    expect(_barCountOpacity(tester), 0);
    await _scrollTo(tester, 220);
    expect(_barCountOpacity(tester), 1);
    expect(
      find.descendant(
        of: _key('class-directory-bar-count'),
        matching: find.text('7 resultados'),
      ),
      findsOneWidget,
    );
    await _scrollTo(tester, 0);
    expect(_barCountOpacity(tester), 0);
  });

  testWidgets('o card que passa por baixo do vidro não abre', (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);
    await _scrollTo(tester, 400);

    // Entre o título e a contagem, com o card da Arena CFC por baixo.
    await tester.tapAt(const Offset(240, 81));
    await _settle(tester);
    expect(find.textContaining('abriu'), findsNothing);
  });

  testWidgets('trocar de filtro começa a lista nova com os filtros presos',
      (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);
    await _scrollTo(tester, 700);

    await tester.tap(find.text('CTs'));
    await _settle(tester);
    expect(classDirectoryScroll(tester).pixels, _collapse);
    expect(_count(tester), '2 resultados');
    expect(
      tester.getCenter(find.text('CTs')).dy,
      closeTo(_pinnedTop + 23, 1),
    );

    // Sem rolar até a barra, a tela não se mexe.
    await _scrollTo(tester, 40);
    await tester.tap(find.text('Todos'));
    await _settle(tester);
    expect(classDirectoryScroll(tester).pixels, 40);
  });

  testWidgets('o pé acende só com turma do nível do atleta', (tester) async {
    await pumpClassDirectory(tester, size: const Size(390, 2400));
    await _settle(tester);

    for (final lit in ['arena-cfc', 'arena-sul', 'center-elevacao']) {
      expect(_litFooterOf('class-directory-$lit'), findsOneWidget, reason: lit);
    }
    // Iniciante em destaque, e professor (que não tem turma).
    expect(_litFooterOf('class-directory-arena-norte'), findsNothing);
    expect(_litFooterOf('class-directory-professor-duda'), findsNothing);
  });

  testWidgets('sem nível no perfil, nenhum pé acende nem há "Meu nível"',
      (tester) async {
    await pumpClassDirectory(
      tester,
      size: const Size(390, 2400),
      hasLevel: false,
      hasLocation: false,
    );
    await _settle(tester);
    expect(_key('class-directory-footer-lit'), findsNothing);
    expect(_key('class-directory-my-level'), findsNothing);
    expect(find.textContaining('Libere a localização'), findsOneWidget);
    expect(find.text('Por nome'), findsOneWidget);
  });

  testWidgets('experimental paga mantém o "R\$" maiúsculo', (tester) async {
    await pumpClassDirectory(tester, size: const Size(390, 2400));
    await _settle(tester);
    expect(find.text(r'2 vagas · experimental R$ 30'), findsOneWidget);
    expect(find.text('3 vagas · experimental grátis'), findsOneWidget);
    expect(find.textContaining(r'r$'), findsNothing);
  });

  testWidgets('as chaves da tela seguem as mesmas', (tester) async {
    await pumpClassDirectory(tester, size: const Size(390, 2400));
    await _settle(tester);
    for (final key in [
      'class-directory-list',
      'class-directory-sport-Vôlei de praia',
      'class-directory-sport-Beach tennis',
      'class-directory-sport-Futevôlei',
      'class-directory-filters',
      'class-directory-opening',
      'class-directory-free-trial',
      'class-directory-my-level',
      'class-directory-note',
      'class-directory-arena-cfc',
      'class-directory-professor-duda',
      'class-directory-center-saque',
    ]) {
      expect(_key(key), findsOneWidget, reason: key);
    }
  });

  testWidgets('chips ligam e desligam; "Meu nível" conta em Filtros',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final container = await pumpClassDirectory(tester);
    await _settle(tester);
    DirectoryFilters filters() => container.read(classDirectoryFiltersProvider);

    await tester.tap(_key('class-directory-sport-Futevôlei'));
    await _settle(tester);
    expect(filters().sport, 'Futevôlei');
    expect(_count(tester), '3 resultados');
    await tester.tap(_key('class-directory-sport-Futevôlei'));
    await _settle(tester);
    expect(filters().sport, isNull);

    await tester.ensureVisible(_key('class-directory-my-level'));
    await _settle(tester);
    await tester.tap(_key('class-directory-my-level'));
    await _settle(tester);
    expect(filters().levels, {'intermediario'});
    expect(find.bySemanticsLabel('Filtros, 1 ligado'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('folha: aplicar vale, fechar não, e Limpar mantém os rápidos',
      (tester) async {
    final container = await pumpClassDirectory(tester);
    await _settle(tester);
    DirectoryFilters filters() => container.read(classDirectoryFiltersProvider);
    await tester.tap(_key('class-directory-opening'));
    await _settle(tester);

    Future<void> open() async {
      await tester.ensureVisible(_key('class-directory-filters'));
      await _settle(tester);
      await tester.tap(_key('class-directory-filters'));
      await _settle(tester);
    }

    await open();
    await tester.tap(find.text('7 km'));
    await _settle(tester);
    expect(find.textContaining('eles saem da lista'), findsOneWidget);
    // Toque fora: o rascunho se perde.
    await tester.tapAt(const Offset(200, 20));
    await _settle(tester);
    expect(filters().maxKm, isNull);

    await open();
    await tester.tap(find.text('7 km'));
    await tester.pump();
    await tester.tap(_key('class-directory-filters-apply'));
    await _settle(tester);
    expect(filters().maxKm, 7);

    await open();
    await tester.tap(_key('class-directory-filters-clear'));
    await tester.pump();
    await tester.tap(_key('class-directory-filters-apply'));
    await _settle(tester);
    expect(filters().maxKm, isNull);
    expect(filters().withOpening, isTrue);
  });

  testWidgets('voltar cai na aba Jogar quando não há pilha', (tester) async {
    await pumpClassDirectory(tester);
    await _settle(tester);
    await tester.tap(_key('class-directory-back'));
    await _settle(tester);
    expect(find.text('aba Jogar'), findsOneWidget);
  });

  testWidgets('cards abrem arena, CT e professor', (tester) async {
    for (final (key, path) in [
      ('class-directory-arena-cfc', '/competir/aulas/arena/cfc'),
      ('class-directory-professor-duda', '/treinos/professor/duda'),
    ]) {
      await pumpClassDirectory(tester, size: const Size(390, 2400));
      await _settle(tester);
      await tester.tap(_key(key));
      await _settle(tester);
      expect(find.textContaining('abriu $path'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
      'carregando, erro com nova tentativa, vazio e puxar para '
      'atualizar', (tester) async {
    var calls = 0;
    Future<List<ClassProvider>> load() async {
      calls++;
      if (calls == 1) throw Exception('sem rede');
      return const [];
    }

    await pumpClassDirectory(tester, load: load);
    await _settle(tester);
    expect(find.textContaining('Não foi possível carregar'), findsOneWidget);
    expect(find.text('PORTO ALEGRE'), findsOneWidget);

    await tester.tap(find.textContaining('Não foi possível carregar'));
    await _settle(tester);
    expect(calls, 2);
    expect(_key('class-directory-empty'), findsOneWidget);
    expect(find.textContaining('Ainda não há arenas'), findsOneWidget);

    await tester.fling(
      _key('class-directory-empty'),
      const Offset(0, 400),
      1000,
    );
    await _settle(tester);
    await _settle(tester);
    expect(calls, 3);
  });

  testWidgets('leitor de tela: o card numa frase, com o nível em destaque',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpClassDirectory(tester);
    await _settle(tester);
    expect(
      find.bySemanticsLabel(
        r'Arena CFC, Arena. 1,2 km. Porto Alegre. Vôlei de praia · Futevôlei. '
        r'3 professores · 6 turmas. Intermediário · Seg 19:00, do seu nível. '
        r'3 vagas · experimental grátis. A partir de R$ 180/mês',
      ),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('com movimento reduzido, a troca de filtro é imediata',
      (tester) async {
    await pumpClassDirectory(tester, disableAnimations: true);
    await _settle(tester);
    await tester.tap(find.text('CTs'));
    await tester.pump();
    await tester.pump();
    final fade = tester.widget<SliverFadeTransition>(
      find.byType(SliverFadeTransition),
    );
    expect(fade.opacity.value, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (name, size, scale) in [
    ('tela 320 com fonte 200%', const Size(320, 568), 2.0),
    ('fonte 130%', const Size(390, 844), 1.3),
    ('tablet', const Size(834, 1194), 1.0),
    ('celular deitado', const Size(844, 390), 1.0),
  ]) {
    testWidgets('$name: nada estoura, do topo ao fim nem na folha',
        (tester) async {
      await pumpClassDirectory(tester, size: size, textScale: scale);
      await _settle(tester);
      for (var y = 0.0; y <= 1600; y += 200) {
        await _scrollTo(
          tester,
          y.clamp(0, classDirectoryScroll(tester).maxScrollExtent),
        );
      }
      await tester.tap(_key('class-directory-filters'), warnIfMissed: false);
      await _settle(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no tablet, os cards ficam na coluna de leitura', (tester) async {
    await pumpClassDirectory(tester, size: const Size(834, 1194));
    await _settle(tester);
    final card = tester.getRect(_key('class-directory-arena-cfc'));
    expect(card.width, 720 - 32);
    expect(card.center.dx, 417);
  });
}
