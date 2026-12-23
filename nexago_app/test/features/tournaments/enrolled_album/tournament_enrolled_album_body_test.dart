import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_logic.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_mode_toggle.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_open_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_people_grid.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_search_results.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_team_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_top_bar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/tournament_enrolled_album_body.dart';

import 'album_chrome_test_support.dart'
    show albumApp, loadAlbumFonts, useScreen;
import 'enrolled_album_fixtures.dart';
import 'enrolled_album_page_test_support.dart';

/// O corpo com a tela do torneio de exemplo e o registro de cada toque.
class _Host extends StatefulWidget {
  const _Host({super.key, required this.view});

  final EnrolledAlbumView view;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late EnrolledAlbumView view = widget.view;
  final log = <String>[];

  void update(EnrolledAlbumView next) => setState(() => view = next);

  @override
  Widget build(BuildContext context) => TournamentEnrolledAlbumBody(
    view: view,
    onBack: () => log.add('voltar'),
    onOpenPerson: (uid) => log.add('atleta $uid'),
    onOpenTeam: (teamId) => log.add('equipe $teamId'),
    onAction: (action) => log.add('${action.kind.name} ${action.categoryId}'),
    onInvite: (message) => log.add('convite $message'),
  );
}

void main() {
  setUpAll(loadAlbumFonts);

  late GlobalKey<_HostState> host;
  setUp(() => host = GlobalKey());

  List<String> log() => host.currentState!.log;

  Future<void> open(
    WidgetTester tester, {
    AlbumFixtureViewer viewer = AlbumFixtureViewer.bia,
    EnrolledAlbumView? view,
    double height = 844,
    double width = 390,
    bool reduceMotion = false,
  }) async {
    useScreen(tester, width: width, height: height);
    await tester.pumpWidget(
      albumApp(
        _Host(
          key: host,
          view: view ?? albumFixtureView(viewer: viewer),
        ),
        reduceMotion: reduceMotion,
      ),
    );
    await settleAlbum(tester);
  }

  Future<void> update(WidgetTester tester, EnrolledAlbumView view) async {
    host.currentState!.update(view);
    await settleAlbum(tester);
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settleAlbum(tester);
  }

  Finder inDock(String text) =>
      find.descendant(of: find.byType(AlbumDock), matching: find.text(text));

  Future<void> selectInRail(WidgetTester tester, String name) async {
    await tester.ensureVisible(inDock(name));
    await tester.pump();
    await tapOn(tester, inDock(name));
  }

  String categoryOnScreen(WidgetTester tester) =>
      tester.widget<AlbumTopBar>(find.byType(AlbumTopBar)).category!.id;

  /// Misto com mais 200 duplas: a lista leva muitos quadros até a última.
  EnrolledAlbumView hugeView({int last = 299}) => buildEnrolledAlbumView(
    albumFixtureInput(
      rows: [
        ...albumRows,
        for (var i = 100; i <= last; i++)
          albumRow(
            id: 'grande-$i',
            categoryId: 'misto',
            athletes: ['Zeca $i', 'Zilda $i'],
          ),
      ],
    ),
  );

  ScrollPosition scroll(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  double collapse(WidgetTester tester) =>
      tester.widget<AlbumTopBar>(find.byType(AlbumTopBar)).collapse;

  Future<void> openSearch(WidgetTester tester, [String query = '']) async {
    await tapOn(tester, find.bySemanticsLabel('Buscar atleta ou equipe'));
    if (query.isEmpty) return;
    await tester.enterText(find.byType(TextField), query);
    await settleAlbum(tester);
  }

  Finder inResults(String text) => find.descendant(
    of: find.byType(AlbumSearchResults),
    matching: find.text(text),
  );

  group('abrir', () {
    testWidgets('na categoria de quem olha, com a dupla dele primeiro', (
      tester,
    ) async {
      await open(tester);

      expect(categoryOnScreen(tester), 'fem-ini');
      final first = tester.widget<AlbumTeamTile>(
        find.byType(AlbumTeamTile).first,
      );
      expect(first.tile.isMine, isTrue);
      expect(tester.getSize(find.byType(AlbumTeamTile).first).width, 350);
    });

    testWidgets('cabeçalho, grade e base com a mesma margem', (tester) async {
      for (final width in const [360.0, 390.0, 820.0]) {
        await open(tester, width: width);
        final tile = tester.getRect(find.byType(AlbumTeamTile).first);
        final toggle = tester.getRect(find.byType(AlbumModeToggle));
        final button = tester.getRect(
          find.bySemanticsLabel('Ver minha inscrição'),
        );

        expect(tile.right, closeTo(toggle.right, 0.1), reason: '$width');
        expect(tile.left, closeTo(button.left, 0.1), reason: '$width');
        expect(tile.right, closeTo(button.right, 0.1), reason: '$width');
      }
    });

    testWidgets('no fim da rolagem a base não cobre a última vaga', (
      tester,
    ) async {
      await open(tester);
      scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
      await settleAlbum(tester);

      final lastSlot = tester.getRect(find.text('Vaga livre').last);
      expect(
        lastSlot.bottom,
        lessThan(tester.getRect(find.byType(AlbumDock)).top),
      );
    });

    testWidgets('o leitor de tela começa pela barra e termina na base', (
      tester,
    ) async {
      await open(tester);

      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      final order = [
        for (final label in [
          'Voltar',
          'Feminino Iniciante, trocar de categoria',
          'Ver minha inscrição',
        ])
          labels.indexOf(label),
      ];
      expect(order, isNot(contains(-1)));
      expect(order, orderedEquals([...order]..sort()));
    });
  });

  group('barra do topo', () {
    testWidgets('vira a categoria quando o título some, e volta', (
      tester,
    ) async {
      await open(tester);
      expect(collapse(tester), 0);

      scroll(tester).jumpTo(20);
      await settleAlbum(tester);
      expect(collapse(tester), 0);

      scroll(tester).jumpTo(40);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(collapse(tester), inExclusiveRange(0, 1));
      await settleAlbum(tester);
      expect(collapse(tester), 1);

      scroll(tester).jumpTo(0);
      await settleAlbum(tester);
      expect(collapse(tester), 0);
    });

    testWidgets('com "reduzir movimento" troca seco', (tester) async {
      await open(tester, reduceMotion: true);
      scroll(tester).jumpTo(40);
      await tester.pump();
      expect(collapse(tester), 1);
    });

    testWidgets('rolar não refaz os blocos', (tester) async {
      await open(tester);
      final before = tester.widget(find.byType(AlbumHeader));

      scroll(tester).jumpTo(40);
      await settleAlbum(tester);

      expect(tester.widget(find.byType(AlbumHeader)), same(before));
    });

    testWidgets('a lista é a que o toque na barra de status (iOS) procura', (
      tester,
    ) async {
      await open(tester);
      expect(
        PrimaryScrollController.of(
          tester.element(find.byType(AlbumDock)),
        ).position,
        same(scroll(tester)),
      );
    });
  });

  group('trocar de categoria', () {
    testWidgets('pelo trilho: volta ao topo e fecha o bloco', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Carol Nunes'));
      expect(find.byType(AlbumOpenTile), findsOneWidget);
      scroll(tester).jumpTo(200);
      await settleAlbum(tester);

      await selectInRail(tester, 'Quarteto Misto 4x4');

      expect(categoryOnScreen(tester), 'quarteto');
      expect(scroll(tester).pixels, 0);
      expect(collapse(tester), 0);
      expect(find.byType(AlbumOpenTile), findsNothing);
    });

    testWidgets('pela folha', (tester) async {
      await open(tester);
      await tapOn(
        tester,
        find.bySemanticsLabel('Feminino Iniciante, trocar de categoria'),
      );
      expect(find.text('Você pode jogar'), findsOneWidget);

      await tapOn(tester, find.text('Rainha da Praia').last);

      expect(categoryOnScreen(tester), 'rainha');
      expect(find.text('Você pode jogar'), findsNothing);
    });

    testWidgets('mantém "Atletas" onde há modos, senão volta às equipes', (
      tester,
    ) async {
      await open(tester);
      await tapOn(tester, find.text('Atletas'));
      expect(find.byType(AlbumPeopleGrid), findsOneWidget);
      expect(find.byType(AlbumTeamTile), findsNothing);

      await selectInRail(tester, 'Quarteto Misto 4x4');
      expect(find.byType(AlbumPeopleGrid), findsOneWidget);

      await selectInRail(tester, 'Rainha da Praia');
      expect(find.byType(AlbumPeopleGrid), findsNothing);

      await selectInRail(tester, 'Misto Livre');
      expect(find.byType(AlbumPeopleGrid), findsNothing);
    });
  });

  group('bloco aberto', () {
    testWidgets('um por vez, e o X fecha', (tester) async {
      await open(tester, height: 1600);
      await tapOn(tester, find.text('Carol Nunes'));
      expect(find.text('Carol e Dani'), findsOneWidget);

      await tapOn(tester, find.text('As Sacadoras'));
      expect(find.byType(AlbumOpenTile), findsOneWidget);
      expect(find.text('Carol e Dani'), findsNothing);

      await tapOn(tester, find.bySemanticsLabel('Fechar'));
      expect(find.byType(AlbumOpenTile), findsNothing);
      expect(log(), isEmpty);
    });

    testWidgets('leva ao atleta e à equipe', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Carol Nunes'));
      await tapOn(tester, find.text('Dani Farias'));
      await tapOn(tester, find.text('Ver perfil da dupla'));

      expect(log(), ['atleta uid-Dani Farias', 'equipe team-fem-ini-2']);
    });

    testWidgets('aberto no pé da tela, aparece inteiro acima da base', (
      tester,
    ) async {
      await open(tester);
      await tapOn(tester, find.text('Rebeca Lins'));

      final tile = tester.getRect(find.byType(AlbumOpenTile));
      expect(
        tile.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(AlbumTopBar)).bottom),
      );
      expect(
        tile.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(AlbumDock)).top),
      );
    });

    testWidgets('os vizinhos seguem montados enquanto deslizam', (
      tester,
    ) async {
      // Quartetos: é o bloco que mais cresce ao abrir.
      final view = buildEnrolledAlbumView(
        albumFixtureInput(
          rows: [
            ...albumRows,
            for (final n in ['1', '2', '3'])
              albumRow(
                id: 'extra-$n',
                categoryId: 'quarteto',
                teamName: 'Vento $n',
                athletes: ['Ana $n', 'Beto $n', 'Cris $n', 'Duda $n'],
              ),
          ],
        ),
      );
      await open(tester, view: view);
      await selectInRail(tester, 'Quarteto Misto 4x4');
      // Fora da área visível o finder os trata como escondidos.
      Set<String> mounted() => {
        for (final tile in tester.widgetList<AlbumTeamTile>(
          find.byType(AlbumTeamTile, skipOffstage: false),
        ))
          tile.tile.registrationId,
      };
      final visible = {
        for (final element in find.byType(AlbumTeamTile).evaluate())
          if (tester.getRect(find.byWidget(element.widget)).top < 844)
            (element.widget as AlbumTeamTile).tile.registrationId,
      };

      await tester.tap(find.text('Areia Movediça'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      expect(mounted(), containsAll({...visible}..remove('quarteto-2')));
      await settleAlbum(tester);
    });

    testWidgets('individual vai direto ao perfil', (tester) async {
      await open(tester);
      await selectInRail(tester, 'Rainha da Praia');
      await tapOn(tester, find.text('Camila Faria'));

      expect(log(), ['atleta uid-Camila Faria']);
      expect(find.byType(AlbumOpenTile), findsNothing);
    });
  });

  group('vagas e ação', () {
    testWidgets('quem já está dentro chama uma dupla com o convite', (
      tester,
    ) async {
      await open(tester, height: 1600);
      await tapOn(tester, find.text('Chamar uma dupla'));

      final message = albumFixtureView().categoryById('fem-ini')!.inviteMessage;
      expect(message, isNotEmpty);
      expect(log(), ['convite $message']);
    });

    testWidgets('visitante entra pela vaga ou pelo botão', (tester) async {
      await open(tester, viewer: AlbumFixtureViewer.enzo, height: 2200);
      await tapOn(tester, find.text('Entrar nesta vaga').first);
      await tapOn(tester, inDock('Inscrever minha dupla'));

      expect(log(), ['register masc-int', 'register masc-int']);
    });

    testWidgets('categoria bloqueada mostra o motivo e nenhum botão', (
      tester,
    ) async {
      await open(tester);
      await selectInRail(tester, 'Masculino Iniciante');

      expect(inDock('Aqui só entram duplas masculinas'), findsOneWidget);
      expect(inDock('Ver minha inscrição'), findsNothing);
      await tapOn(tester, find.text('Nenhuma dupla confirmada ainda'));
      expect(log(), isEmpty);
    });
  });

  group('busca', () {
    testWidgets('abre com todo mundo e filtra', (tester) async {
      await open(tester);
      await openSearch(tester);
      expect(inResults('Todos os atletas'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'nina');
      await settleAlbum(tester);
      expect(inResults('Inscrições'), findsOneWidget);
      expect(inResults('Areia Movediça'), findsOneWidget);
      expect(inResults('As Sacadoras'), findsNothing);
    });

    testWidgets('inscrição leva à categoria com o bloco aberto', (
      tester,
    ) async {
      await open(tester);
      await tapOn(tester, find.text('Atletas'));
      await openSearch(tester, 'nina');
      await tapOn(tester, inResults('Areia Movediça'));

      expect(find.byType(AlbumSearchResults), findsNothing);
      expect(categoryOnScreen(tester), 'quarteto');
      expect(
        find.descendant(
          of: find.byType(AlbumOpenTile),
          matching: find.text('Areia Movediça'),
        ),
        findsOneWidget,
      );
      expect(log(), isEmpty);
    });

    testWidgets('inscrição longe do topo é achada e mostrada', (tester) async {
      await open(tester);
      await openSearch(tester, 'yuri');
      await tapOn(tester, inResults('Alan Miranda'));
      await settleAlbum(tester);

      expect(categoryOnScreen(tester), 'masc-int');
      expect(find.text('Yuri e Alan').hitTestable(), findsOneWidget);
    });

    for (final (what, target) in const [
      ('atleta', 'Em 3 categorias'),
      ('inscrição individual', 'Rainha da Praia'),
    ]) {
      testWidgets('$what abre o perfil; a busca fica, sem teclado', (
        tester,
      ) async {
        await open(tester);
        await openSearch(tester, 'nina');
        FocusNode focus() =>
            tester.widget<TextField>(find.byType(TextField)).focusNode!;
        expect(focus().hasFocus, isTrue);

        await tapOn(tester, inResults(target));

        expect(log(), ['atleta uid-Nina Costa']);
        expect(find.byType(AlbumSearchResults), findsOneWidget);
        expect(focus().hasFocus, isFalse);
      });
    }

    group('procurando um bloco lá embaixo', () {
      Future<void> openLast(WidgetTester tester) async {
        await open(tester, view: hugeView());
        await openSearch(tester, 'zeca 299');
        await tester.tap(inResults('Zilda 299'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(find.byType(AlbumOpenTile), findsNothing);
        expect(scroll(tester).pixels, greaterThan(0));
      }

      testWidgets('trocar de categoria no meio deixa a nova no topo', (
        tester,
      ) async {
        await openLast(tester);
        // Direto no callback: a busca ainda está saindo de cima do trilho.
        tester
            .widget<AlbumDock>(find.byType(AlbumDock))
            .onSelectCategory('masc-int');
        await settleAlbum(tester);
        await settleAlbum(tester);

        expect(categoryOnScreen(tester), 'masc-int');
        expect(scroll(tester).pixels, 0);
      });

      testWidgets('o bloco sumir por atualização para a procura', (
        tester,
      ) async {
        await openLast(tester);
        host.currentState!.update(hugeView(last: 298));
        await tester.pump();
        final stoppedAt = scroll(tester).pixels;
        await settleAlbum(tester);
        await settleAlbum(tester);

        expect(categoryOnScreen(tester), 'misto');
        expect(scroll(tester).pixels, stoppedAt);
      });

      testWidgets('sem interrupção, chega ao bloco', (tester) async {
        await openLast(tester);
        for (var i = 0; i < 4; i++) {
          await settleAlbum(tester);
        }
        final tile = tester.getRect(find.byType(AlbumOpenTile));
        expect(
          tile.top,
          greaterThanOrEqualTo(tester.getRect(find.byType(AlbumTopBar)).bottom),
        );
        expect(
          tile.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(AlbumDock)).top),
        );
      });
    });

    testWidgets('cancelar fecha, e a próxima abre limpa', (tester) async {
      await open(tester);
      await openSearch(tester, 'zuleica');
      expect(inResults('Nada com “zuleica”'), findsOneWidget);

      await tapOn(tester, find.text('Cancelar'));
      expect(find.byType(AlbumSearchResults), findsNothing);
      expect(categoryOnScreen(tester), 'fem-ini');

      await openSearch(tester);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(inResults('Todos os atletas'), findsOneWidget);
    });

    testWidgets('digitar volta os resultados ao topo', (tester) async {
      await open(tester);
      await openSearch(tester);
      final results = tester.widget<AlbumSearchResults>(
        find.byType(AlbumSearchResults),
      );
      results.controller!.jumpTo(400);
      await tester.enterText(find.byType(TextField), 'a');
      await settleAlbum(tester);

      expect(results.controller!.offset, 0);
    });
  });

  group('atualização com a tela aberta', () {
    testWidgets('mantém categoria, bloco e rolagem', (tester) async {
      await open(tester);
      await selectInRail(tester, 'Misto Livre');
      await tapOn(tester, find.text('Gabi Torres'));
      scroll(tester).jumpTo(120);
      await settleAlbum(tester);

      await update(
        tester,
        albumViewWithout(withoutRegistrations: {'misto-12', 'fem-ini-1'}),
      );

      expect(categoryOnScreen(tester), 'misto');
      expect(find.text('Gabi e Vini'), findsOneWidget);
      expect(scroll(tester).pixels, 120);
    });

    testWidgets('mantém o modo', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Atletas'));
      await update(
        tester,
        albumViewWithout(withoutRegistrations: {'fem-ini-9'}),
      );
      expect(find.byType(AlbumPeopleGrid), findsOneWidget);
    });

    testWidgets('bloco aberto que sumiu fecha', (tester) async {
      await open(tester);
      await tapOn(tester, find.text('Carol Nunes'));
      await update(
        tester,
        albumViewWithout(withoutRegistrations: {'fem-ini-2'}),
      );

      expect(categoryOnScreen(tester), 'fem-ini');
      expect(find.byType(AlbumOpenTile), findsNothing);
    });

    testWidgets('categoria que sumiu cai na inicial, do topo', (tester) async {
      await open(tester);
      await selectInRail(tester, 'Misto Livre');
      scroll(tester).jumpTo(200);
      await settleAlbum(tester);

      await update(tester, albumViewWithout(withoutCategories: {'misto'}));

      expect(categoryOnScreen(tester), 'fem-ini');
      expect(scroll(tester).pixels, 0);
      expect(collapse(tester), 0);
    });

    // Sem sessão resolvida a primeira da lista é outra: vira a dele ao chegar.
    EnrolledAlbumView beforeViewer() {
      final view = albumFixtureView(viewer: AlbumFixtureViewer.enzo);
      expect(view.initialCategoryId, isNot('fem-ini'));
      return view;
    }

    testWidgets('atleta reconhecido depois: abre na categoria dele', (
      tester,
    ) async {
      await open(tester, view: beforeViewer());
      await update(tester, albumFixtureView());
      expect(categoryOnScreen(tester), 'fem-ini');
    });

    testWidgets('mas não tira do lugar quem já mexeu', (tester) async {
      await open(tester, view: beforeViewer());
      await selectInRail(tester, 'Misto Livre');
      await update(tester, albumFixtureView());
      expect(categoryOnScreen(tester), 'misto');
    });
  });

  testWidgets('não estoura em 360, com fonte grande, nos dois modos', (
    tester,
  ) async {
    useScreen(tester, width: 360, height: 640, textScale: 1.3);
    await tester.pumpWidget(
      albumApp(_Host(key: host, view: albumFixtureView())),
    );
    await settleAlbum(tester);
    await tapOn(tester, find.text('Atletas'));
    await selectInRail(tester, 'Quarteto Misto 4x4');
    await openSearch(tester, 'nina');
    expect(tester.takeException(), isNull);
  });
}
