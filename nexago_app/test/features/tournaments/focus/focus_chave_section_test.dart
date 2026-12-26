import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_chave_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_bracket_hero.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_bracket_path.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_shell_page.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_bracket_preview.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_lives_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket/double_elimination_bracket_canvas.dart';

import 'focus_chave_fixtures.dart';
import 'focus_passe_fixtures.dart';

const _pill = Key('focus-primary-action');
const _open = Key('focus-chave-completa');

Future<void> _pumpChave(
  WidgetTester tester,
  List<TournamentMatchCardViewModel> cards, {
  String format = '',
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await pumpPasse(
    tester,
    passeApp(
      cards,
      tournament: passeTournament(bracketFormat: format),
      textScale: textScale,
    ),
    size: size,
  );
  await tester.tap(find.byKey(const ValueKey('focus-dock-chave')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Widget _sectionOnly(Stream<List<TournamentMatchCardViewModel>> cards) =>
    ProviderScope(
      overrides: [
        tournamentMatchCardsProvider('t1').overrideWith((ref) => cards),
        tournamentUserTeamIdsByCategoryProvider(
          't1',
        ).overrideWith((ref) => Stream.value(const {'cat': myTeam})),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: FocusChaveSection(
            tournament: passeTournament(),
            categoryId: 'cat',
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    // As fontes do app: com a do teste, quadrada, os textos quebram e a medida
    // da prévia contra a pílula não diria nada.
    for (final (family, folder) in [
      ('Sora', 'assets/fonts/Sora'),
      ('JetBrains Mono', 'assets/fonts/JetBrainsMono'),
    ]) {
      final loader = FontLoader(family);
      for (final file in Directory(folder).listSync().whereType<File>()) {
        if (!file.path.endsWith('.ttf')) continue;
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
      await loader.load();
    }
  });

  testWidgets('quartas: número, passe com hora e quadra, fases bloqueadas', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpChave(tester, [...chaveGrupo(), ...chaveSimples()]);

    expect(find.bySemanticsLabel('3 vitórias do título'), findsOneWidget);
    expect(find.text('QUARTAS DE FINAL'), findsOneWidget);
    expect(find.text('15:30'), findsOneWidget);
    expect(find.byType(FocusBracketLockedStep), findsNWidgets(2));
    expect(find.text('Vença para desbloquear'), findsOneWidget);
    expect(find.text('17:00'), findsOneWidget);
    expect(find.text('Quadra Central'), findsOneWidget);
    // A prévia traz a rodada inteira, com as sementes dos grupos.
    expect(find.text('2ºB'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Marcos & Tito, contra Lucas & Caio, sua dupla'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.byKey(_pill)),
      isSemantics(
        label: 'Como chegar na quadra 1',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('sem quadra não há pílula; adversário diz de onde vem', (
    tester,
  ) async {
    await _pumpChave(
      tester,
      chaveSimples(quarters: const [null, null, myTeam, null]),
    );
    expect(find.text('SEMIFINAL'), findsOneWidget);
    expect(find.text('Vencedor do Jogo\u00A028'), findsOneWidget);
    expect(find.byKey(_pill), findsNothing);
  });

  testWidgets('sem horário: "A definir"', (tester) async {
    await _pumpChave(tester, [
      chaveMatch(1, type: 'Final', a: myTeam, b: 't-pedro', court: '2'),
    ], format: 'double_elimination');
    expect(find.text('A definir'), findsOneWidget);
    expect(find.text('Quadra 2'), findsOneWidget);
  });

  testWidgets('eliminado: passe apagado, sem vitórias do título', (
    tester,
  ) async {
    await _pumpChave(tester, [
      ...chaveGrupo(),
      ...chaveSimples(quarters: const [null, null, 't-marcos', null]),
    ]);
    expect(find.byType(FocusBracketHero), findsNothing);
    expect(find.byType(FocusBracketPass), findsNothing);
    expect(find.text('O caminho parou aqui'), findsOneWidget);
    expect(find.text('15-21 · 18-21'), findsOneWidget);
    expect(find.byKey(_open), findsOneWidget);
    expect(find.byKey(_pill), findsNothing);
  });

  testWidgets('campeão', (tester) async {
    await _pumpChave(
      tester,
      chaveSimples(
        quarters: const ['t-pedro', 't-bruno', myTeam, 't-zeca'],
        semis: const ['t-pedro', myTeam],
        finalWinner: myTeam,
      ),
    );
    expect(find.text('O título é seu'), findsOneWidget);
    expect(find.byType(FocusBracketHero), findsNothing);
  });

  testWidgets('dupla eliminação: repescagem no passe e no card de vidas', (
    tester,
  ) async {
    await _pumpChave(
      tester,
      chaveDupla(lostFirst: true),
      format: 'double_elimination',
    );
    expect(find.text('REPESCAGEM · RODADA 1'), findsOneWidget);
    expect(find.byType(FocusBracketHero), findsOneWidget);
    expect(find.byType(FocusBracketSideCards), findsOneWidget);
    expect(find.text('Última vida'), findsOneWidget);
  });

  testWidgets('a chave inteira abre e fecha dentro da casca', (tester) async {
    // O ponto da seção: ver a chave não pode empurrar outra rota e tirar o
    // atleta do Focus.
    await _pumpChave(tester, chaveSimples());
    expect(find.byType(DoubleEliminationBracketCanvas), findsNothing);

    Future<void> open() async {
      await tester.ensureVisible(find.byKey(_open));
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await open();
    expect(find.byType(DoubleEliminationBracketCanvas), findsOneWidget);
    expect(find.byKey(const ValueKey('focus-dock-chave')), findsOneWidget);
    expect(find.byKey(_pill), findsNothing);

    await tester.tap(find.byKey(const Key('focus-chave-voltar')));
    await tester.pump();
    expect(find.byType(FocusBracketPass), findsOneWidget);

    // O voltar do sistema também fecha a chave, em vez de sair do Focus.
    await open();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(DoubleEliminationBracketCanvas), findsNothing);
    expect(find.byType(FocusBracketPass), findsOneWidget);
  });

  testWidgets(
    'trocar de aba guarda a chave aberta; o voltar não sai do Focus',
    (tester) async {
      var exits = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      Future<void> goTo(String tab) async {
        await tester.tap(find.byKey(ValueKey('focus-dock-$tab')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      final canvas = find.byType(DoubleEliminationBracketCanvas);
      await _pumpChave(tester, chaveSimples());
      await tester.ensureVisible(find.byKey(_open));
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      expect(canvas, findsOneWidget);

      await goTo('arena');
      expect(canvas, findsNothing);
      await goTo('chave');
      expect(canvas, findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(exits, 0);
      expect(find.byType(FocusShellPage), findsOneWidget);
      expect(canvas, findsNothing);
      expect(find.byType(FocusBracketPass), findsOneWidget);

      // Fechada, continua fechada na volta.
      await goTo('arena');
      await goTo('chave');
      expect(find.byType(FocusBracketPass), findsOneWidget);

      // Aberta atrás de outra aba, a chave não pode engolir o voltar de lá.
      await tester.ensureVisible(find.byKey(_open));
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      await goTo('arena');
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(exits, 1);
    },
  );

  testWidgets('em 390×844 a prévia das quartas fica acima da pílula', (
    tester,
  ) async {
    await _pumpChave(tester, [...chaveGrupo(), ...chaveSimples()]);
    expect(
      tester.getBottomLeft(find.byType(FocusBracketPreview)).dy,
      // 6 é o anel preto em volta da pílula.
      lessThanOrEqualTo(tester.getTopLeft(find.byKey(_pill)).dy - 6),
    );
    expect(tester.getSize(find.byKey(_open)).height, greaterThanOrEqualTo(48));
  });

  for (final (name, semis, finalWinner, thirdWinner, label) in [
    (
      'vice',
      const ['t-pedro', myTeam],
      't-pedro',
      null,
      'Pedro & Iago, sets 21, 21, contra '
          'Lucas & Caio, sua dupla, eliminada, sets 15, 18',
    ),
    (
      'campeão',
      const ['t-pedro', myTeam],
      myTeam,
      null,
      'Pedro & Iago, eliminada, sets 15, 18, contra '
          'Lucas & Caio, sua dupla, sets 21, 21',
    ),
    (
      '3º lugar',
      const ['t-pedro', 't-zeca'],
      null,
      myTeam,
      'Bruno & Dudu, eliminada, sets 15, 18, contra '
          'Lucas & Caio, sua dupla, sets 21, 21',
    ),
  ]) {
    testWidgets('campanha encerrada: a prévia é a partida do atleta ($name)', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpChave(tester, [
        ...chaveGrupo(),
        ...chaveSimples(
          quarters: const ['t-pedro', 't-bruno', myTeam, 't-zeca'],
          semis: semis,
          finalWinner: finalWinner,
          thirdWinner: thirdWinner,
        ),
      ]);
      expect(
        tester
            .widget<FocusBracketPreview>(find.byType(FocusBracketPreview))
            .caption,
        thirdWinner == null ? 'Final' : 'Disputa do 3º lugar',
      );
      expect(find.bySemanticsLabel(label), findsOneWidget);
      semantics.dispose();
    });
  }

  group('vaga que sai do grupo', () {
    testWidgets('meu grupo ainda joga: "Classifique-se"', (tester) async {
      await _pumpChave(tester, chaveDoisGrupos(myOpen: true));
      expect(find.text('Sua vaga sai do grupo'), findsOneWidget);
      expect(find.textContaining('Classifique-se para'), findsOneWidget);
    });

    testWidgets('meu grupo fechou, estou dentro e outro ainda joga', (
      tester,
    ) async {
      for (final place in [1, 2]) {
        await tester.pumpWidget(const SizedBox());
        await _pumpChave(tester, chaveDoisGrupos(myPlace: place));
        expect(find.text('Você está classificado'), findsOneWidget);
        expect(
          find.text('O confronto sai quando os outros grupos fecharem.'),
          findsOneWidget,
        );
        expect(find.textContaining('Classifique-se'), findsNothing);
        expect(find.bySemanticsLabel('2 vitórias do título'), findsOneWidget);
      }
    });

    testWidgets('todos fecharam e o servidor ainda não preencheu', (
      tester,
    ) async {
      await _pumpChave(tester, chaveDoisGrupos(othersOpen: false));
      expect(find.text('Você está classificado'), findsOneWidget);
      expect(find.textContaining('outros grupos'), findsNothing);
    });

    testWidgets('meu grupo fechou e estou fora', (tester) async {
      await _pumpChave(tester, chaveDoisGrupos(myPlace: 3));
      expect(find.text('A campanha parou nos grupos'), findsOneWidget);
      expect(find.byType(FocusBracketHero), findsNothing);
      expect(find.byType(FocusBracketLockedStep), findsNothing);
    });

    testWidgets('com folga na chave, o herói não afirma o número', (
      tester,
    ) async {
      await _pumpChave(tester, chaveDeGruposComBye());
      expect(find.byType(FocusBracketHero), findsNothing);
      expect(find.byType(FocusBracketLockedStep), findsNWidgets(3));
      expect(
        find.textContaining('Quem folga entra na fase seguinte'),
        findsOneWidget,
      );
    });
  });

  group('todos contra todos', () {
    const others = ['t-pedro', 't-bruno', 't-vini'];
    List<String> orderWithMeIn(int place, [List<String> rivals = others]) => [
      ...rivals.take(place - 1),
      myTeam,
      ...rivals.skip(place - 1),
    ];

    testWidgets('3º e 4º ainda disputam o 3º lugar', (tester) async {
      for (final place in [3, 4]) {
        await tester.pumpWidget(const SizedBox());
        await _pumpChave(
          tester,
          chaveTodosContraTodos(order: orderWithMeIn(place)),
        );
        expect(find.text('Você disputa o 3º lugar'), findsOneWidget);
        expect(find.text('A campanha parou nos grupos'), findsNothing);
        expect(find.byType(FocusBracketHero), findsNothing);
        expect(find.text('18:00'), findsOneWidget);
      }
    });

    testWidgets('preenchida a vaga, o passe laranja sem número do título', (
      tester,
    ) async {
      await _pumpChave(
        tester,
        chaveTodosContraTodos(order: orderWithMeIn(3), filled: true),
      );
      expect(find.text('DISPUTA DO 3º LUGAR'), findsOneWidget);
      expect(find.byType(FocusBracketPass), findsOneWidget);
      expect(find.byType(FocusBracketHero), findsNothing);
      expect(find.text('Quadra 3'), findsOneWidget);
    });

    testWidgets('fora do título com a tabela aberta não é fim de campanha', (
      tester,
    ) async {
      await _pumpChave(
        tester,
        chaveTodosContraTodos(order: orderWithMeIn(4), open: true),
      );
      expect(find.text('A campanha parou nos grupos'), findsNothing);
      expect(find.textContaining('disputa do 3º lugar'), findsOneWidget);
      expect(find.textContaining('Classifique-se'), findsNothing);
      expect(find.byType(FocusBracketHero), findsNothing);
    });

    testWidgets('5º, ou 3º de três duplas, encerra', (tester) async {
      for (final order in [
        orderWithMeIn(5, const [...others, 't-zeca']),
        orderWithMeIn(3, const ['t-pedro', 't-bruno']),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await _pumpChave(tester, chaveTodosContraTodos(order: order));
        expect(find.text('A campanha parou nos grupos'), findsOneWidget);
      }
    });

    testWidgets('1º espera a final', (tester) async {
      await _pumpChave(tester, chaveTodosContraTodos(order: orderWithMeIn(1)));
      expect(find.text('Você está classificado'), findsOneWidget);
      expect(find.bySemanticsLabel('1 vitória do título'), findsOneWidget);
    });
  });

  testWidgets('super tie-break aparece com os pontos dele', (tester) async {
    await _pumpChave(tester, chaveSuperTiebreak());
    expect(find.text('6-4 · 3-6 · 10-7'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Pedro & Iago, eliminada, sets 4, 6, 7, contra '
        'Lucas & Caio, sua dupla, sets 6, 3, 10',
      ),
      findsOneWidget,
    );
  });

  testWidgets('na prévia, o vencedor não se distingue só pela cor', (
    tester,
  ) async {
    await _pumpChave(
      tester,
      chaveSimples(quarters: const ['t-pedro', null, 't-marcos', null]),
    );
    FontWeight? weightOf(String name) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(FocusBracketPreview),
            matching: find.text(name),
          ),
        )
        .single
        .style
        ?.fontWeight;
    // O nome da dupla não quebra na linha.
    expect(weightOf('Pedro\u00A0& Iago'), FontWeight.w700);
    expect(weightOf('Vini\u00A0& Otto'), FontWeight.w400);
    // Um check por partida decidida.
    expect(
      find.descendant(
        of: find.byType(FocusBracketPreview),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('falha do stream depois dos dados mantém a chave', (
    tester,
  ) async {
    final stream = StreamController<List<TournamentMatchCardViewModel>>();
    addTearDown(stream.close);
    await tester.pumpWidget(_sectionOnly(stream.stream));
    stream.add(chaveSimples());
    await tester.pump();
    await tester.pump();
    expect(find.byType(FocusBracketPass), findsOneWidget);

    stream.addError('negado');
    await tester.pump();
    await tester.pump();
    expect(find.byType(FocusBracketPass), findsOneWidget);
    expect(find.text('Não foi possível carregar a chave.'), findsNothing);
  });

  testWidgets('herói com mais de cinco vitórias no caminho', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FocusBracketHero(wins: 3, done: 3)),
      ),
    );
    // As três conquistadas viram um marcador só, com a conta; as que faltam
    // seguem a numeração.
    expect(
      find.bySemanticsLabel('3 vitórias do título, 3 já conquistadas'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    for (final number in ['4', '5', '6']) {
      expect(find.text(number), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('grupos em andamento e chave por gerar', (tester) async {
    await tester.pumpWidget(_sectionOnly(Stream.value(chaveGrupo(open: true))));
    await tester.pump();
    expect(find.text('A chave abre quando os grupos fecharem'), findsOneWidget);
    expect(find.byKey(_open), findsNothing);
  });

  testWidgets('sem chave gerada mostra o aviso, não um canvas vazio', (
    tester,
  ) async {
    await tester.pumpWidget(_sectionOnly(Stream.value(const [])));
    await tester.pump();
    expect(find.text('Chave ainda não publicada'), findsOneWidget);
    expect(find.byKey(_open), findsNothing);
  });

  testWidgets('carregando e erro', (tester) async {
    await tester.pumpWidget(_sectionOnly(const Stream.empty()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_sectionOnly(Stream.error('negado')));
    await tester.pump();
    expect(find.text('Não foi possível carregar a chave.'), findsOneWidget);
  });

  for (final (name, cards, format) in [
    ('quartas', [...chaveGrupo(), ...chaveSimples(duos: _longDuos)], ''),
    (
      'semifinal',
      chaveSimples(quarters: const [null, null, myTeam, null], duos: _longDuos),
      '',
    ),
    (
      'eliminado',
      chaveSimples(
        quarters: const [null, null, 't-marcos', null],
        duos: _longDuos,
      ),
      '',
    ),
    (
      'vaga do grupo',
      [...chaveGrupo(open: true), ...chaveSimples(seated: false)],
      '',
    ),
    ('classificado', chaveDoisGrupos(), ''),
    ('folga', chaveDeGruposComBye(), ''),
    ('repescagem', chaveDupla(lostFirst: true), 'double_elimination'),
  ]) {
    testWidgets('sem overflow em 320 px com fonte 1.3: $name', (tester) async {
      await _pumpChave(
        tester,
        cards,
        format: format,
        size: const Size(320, 640),
        textScale: 1.3,
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byKey(_open), findsOneWidget);
    });
  }
}

final _longDuos = {
  ...chaveDuos,
  myTeam: ['Maria Eduarda', 'Ana Carolina'],
  't-marcos': ['Anna Beatriz', 'Maria Fernanda'],
};
