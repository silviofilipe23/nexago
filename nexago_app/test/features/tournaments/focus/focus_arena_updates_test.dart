import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_now_state.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_primary_action.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_arena_carousel.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_arena_live_card.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_arena_queue_strip.dart';

import '../kob/kob_fixtures.dart';
import 'focus_passe_arena_fixtures.dart';
import 'focus_passe_fixtures.dart';

/// A Arena com o torneio andando: jogos que entram e saem, vídeo aberto e
/// fechado, e os formatos em que o atleta não é um "Time A".

Finder _live(String id) => find.byKey(ValueKey('focus-arena-live-$id'));
Finder _dot(int i) => find.byKey(ValueKey('focus-arena-dot-$i'));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

TournamentMatchCardViewModel _court(String id, {String? courtId}) => arenaMatch(
  id,
  status: 'In Progress',
  court: id,
  courtId: courtId ?? id,
  sets: const [(5, 4)],
);

/// Quantos vídeos foram montados e desmontados.
class _Video extends StatefulWidget {
  const _Video(this.log);

  final List<String> log;

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  @override
  void initState() {
    super.initState();
    widget.log.add('abre');
  }

  @override
  void dispose() {
    widget.log.add('fecha');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 200);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadArenaFonts();
  });

  late StreamController<List<TournamentMatchCardViewModel>> updates;
  setUp(() => updates = StreamController());
  // Sem esperar: fechar um stream que ninguém ouviu nunca termina.
  tearDown(() => unawaited(updates.close()));

  Future<void> send(
    WidgetTester tester,
    List<TournamentMatchCardViewModel> cards,
  ) async {
    updates.add(cards);
    await _settle(tester);
  }

  group('carrossel com a lista mudando', () {
    Future<void> openAt(WidgetTester tester, List<String> ids, int page) async {
      await pumpPasse(
        tester,
        arenaApp(const [], updates: updates.stream, myTeams: const {}),
      );
      await send(tester, [for (final id in ids) _court(id)]);
      for (var i = 0; i < page; i++) {
        await tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
        await _settle(tester);
      }
      expect(tester.getTopLeft(_live(ids[page])).dx, lessThan(80));
    }

    void expectVisible(WidgetTester tester, String id, {required int page}) {
      final left = tester.getTopLeft(_live(id)).dx;
      expect(left, inInclusiveRange(0, 80), reason: 'cartão $id');
      expect(tester.getSize(_dot(page)).width, greaterThan(20));
    }

    for (final (name, before, page, after, seen, dot) in const [
      ('uma antes termina', ['a', 'b', 'c', 'd'], 2, ['b', 'c', 'd'], 'c', 1),
      ('outra entra antes', ['b', 'c', 'd'], 1, ['a', 'b', 'c', 'd'], 'c', 2),
      ('a própria termina', ['a', 'b', 'c', 'd'], 1, ['a', 'c', 'd'], 'c', 1),
      ('a última termina', ['a', 'b', 'c'], 2, ['a', 'b'], 'b', 1),
      ('ordem trocada', ['a', 'b', 'c'], 1, ['b', 'a', 'c'], 'b', 0),
    ]) {
      testWidgets(name, (tester) async {
        await openAt(tester, before, page);
        await send(tester, [for (final id in after) _court(id)]);
        expectVisible(tester, seen, page: dot);

        // E o arrasto continua dali, com o indicador certo.
        if (dot + 1 < after.length) {
          await tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
          await _settle(tester);
          expectVisible(tester, after[dot + 1], page: dot + 1);
        }
      });
    }

    testWidgets('sobra uma e entra outra antes: continua na mesma', (
      tester,
    ) async {
      await openAt(tester, ['a', 'b'], 1);
      await send(tester, [_court('b')]);
      expect(find.byType(PageView), findsNothing);
      await send(tester, [_court('c'), _court('b')]);
      expectVisible(tester, 'b', page: 1);
    });

    testWidgets('o vídeo entrar e sair não volta ao primeiro cartão', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp(
          const [],
          updates: updates.stream,
          stream: arenaStream,
          myTeams: const {},
        ),
      );
      final others = [_court('a'), _court('b'), _court('c')];
      await send(tester, [_court('cam', courtId: 'central'), ...others]);
      for (var i = 0; i < 2; i++) {
        await tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
        await _settle(tester);
      }
      expectVisible(tester, 'b', page: 2);

      await send(tester, others);
      expect(find.byKey(arenaVideoKey), findsOneWidget);
      expectVisible(tester, 'b', page: 1);

      await send(tester, [_court('cam', courtId: 'central'), ...others]);
      expectVisible(tester, 'b', page: 2);
    });

    testWidgets('tablet: o vizinho não é pintado fora da coluna', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp([_court('a'), _court('b')], myTeams: const {}),
        size: const Size(1024, 1366),
      );
      final clip = find.descendant(
        of: find.byType(FocusArenaCarousel),
        matching: find.byWidgetPredicate(
          (w) => w is ClipRect && w.clipBehavior != Clip.none,
        ),
      );
      expect(clip, findsOneWidget);
      expect(tester.getRect(clip).right, lessThanOrEqualTo(872));

      // No celular a ponta vai até a borda.
      await tester.pumpWidget(const SizedBox());
      await pumpPasse(
        tester,
        arenaApp([_court('a'), _court('b')], myTeams: const {}),
      );
      expect(clip, findsNothing);
      expect(
        tester
            .renderObject<RenderViewportBase>(
              find.descendant(
                of: find.byType(PageView),
                matching: find.byWidgetPredicate((w) => w is Viewport),
              ),
            )
            .clipBehavior,
        Clip.none,
      );
    });

    testWidgets('o leitor de tela sabe quantas quadras há', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPasse(
        tester,
        arenaApp([_court('a'), _court('b')], myTeams: const {}),
      );
      expect(
        tester.getSemantics(find.byType(FocusArenaLiveCard).first).label,
        contains('Quadra 1 de 2'),
      );
      semantics.dispose();
    });
  });

  group('vídeo', () {
    testWidgets('fechado pelo atleta, não reabre no intervalo da quadra', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp(const [], updates: updates.stream, stream: arenaStream),
      );
      await send(tester, [liveCentral, liveCourt1]);
      await tester.tap(find.text('Assistir'));
      await _settle(tester);
      await tester.tap(find.text('Fechar vídeo'));
      await _settle(tester);

      await send(tester, [liveCourt1]);
      expect(find.byKey(arenaVideoKey), findsNothing);
      await tester.tap(find.text('Assistir transmissão'));
      await _settle(tester);
      expect(find.byKey(arenaVideoKey), findsOneWidget);
      expect(find.text('Assistir transmissão'), findsNothing);
    });

    testWidgets('rolar a fila e voltar não recomeça o vídeo', (tester) async {
      final log = <String>[];
      await pumpPasse(
        tester,
        arenaApp(
          [
            liveCentral,
            for (var i = 0; i < 30; i++) arenaMatch('s$i', number: i + 20),
          ],
          stream: arenaStream,
          video: (_) => _Video(log),
        ),
      );
      await tester.tap(find.text('Assistir'));
      await _settle(tester);
      await tester.dragFrom(const Offset(195, 500), const Offset(0, -1800));
      await _settle(tester);
      expect(find.byType(_Video), findsNothing);
      await tester.dragFrom(const Offset(195, 300), const Offset(0, 2200));
      await _settle(tester);
      expect(log, ['abre']);

      await tester.tap(find.text('Fechar vídeo'));
      await _settle(tester);
      expect(log, ['abre', 'fecha']);
    });
  });

  group('partida do atleta', () {
    List<String> highlighted(WidgetTester tester) => [
      for (final s in tester.widgetList<FocusArenaQueueStrip>(
        find.byType(FocusArenaQueueStrip),
      ))
        if (s.highlighted) s.match.id,
    ];

    testWidgets('chamado fora de ordem: a fita laranja é a da pílula', (
      tester,
    ) async {
      final today = DateTime.now();
      DateTime at(int h) => DateTime(today.year, today.month, today.day, h);
      await pumpPasse(
        tester,
        arenaApp([
          passeMatch('j14', at: at(12), court: '1'),
          passeMatch(
            'j20',
            number: 20,
            at: at(13),
            court: '3',
            queue: kQueueStatusOnCourt,
          ),
        ]),
      );
      expect(highlighted(tester), ['j20']);
      expect(
        find.descendant(
          of: find.byKey(FocusPrimaryAction.defaultButtonKey),
          matching: find.text('Quadra 3'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('jogando agora: a fita laranja é a próxima da fila', (
      tester,
    ) async {
      await pumpPasse(
        tester,
        arenaApp([
          passeMatch('agora', status: 'In Progress', court: '3'),
          passeMatch('depois', number: 20, court: '1'),
        ]),
      );
      expect(highlighted(tester), ['depois']);
    });

    testWidgets('duas categorias: uma laranja só, com a categoria escrita', (
      tester,
    ) async {
      final now = DateTime.now();
      final mix = arenaMatch(
        'mix',
        aTeamId: 'time-misto',
        category: 'mix',
        number: 30,
        court: '2',
        at: now.add(const Duration(minutes: 50)),
      );
      await pumpPasse(
        tester,
        arenaApp(
          [mix, passeMatch('masc', at: now, court: '3')],
          myTeams: const {'cat': myTeam, 'mix': 'time-misto'},
        ),
      );
      expect(highlighted(tester), ['masc']);
      expect(
        find.text('Quadra 3 · Jogo 14 · Masculino C · Grupo B'),
        findsOneWidget,
      );
      expect(
        find.text('Quadra 2 · Jogo 30 · Misto A · Grupo A'),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<FocusArenaQueueStrip>(find.byType(FocusArenaQueueStrip))
            .map((s) => s.isMine),
        [true, true],
      );
    });

    testWidgets('Rei da Praia: a dupla da rodada pelo nome, e sem sino', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      TournamentMatchCardViewModel kob(TournamentMatch match) =>
          TournamentMatchCardViewModel(
            match: match,
            teamA: duo(const ['Ana', 'Bia']),
            teamB: duo(const ['Carla', 'Duda']),
          );
      const a = ['eu', 'k2'];
      const b = ['k3', 'k4'];
      await pumpPasse(
        tester,
        arenaApp(
          [
            kob(
              kobMatch(
                id: 'k1',
                sideA: a,
                sideB: b,
                status: 'In Progress',
                courtName: '1',
                score: (9, 7),
                matchNumber: 4,
              ),
            ),
            kob(
              kobMatch(
                id: 'k2',
                sideA: a,
                sideB: b,
                round: 2,
                matchNumber: 5,
                courtName: '1',
              ),
            ),
          ],
          myTeams: const {kobCategoryId: 'eu'},
        ),
      );
      expect(find.textContaining('Você'), findsNothing);
      expect(find.byTooltip('Seguir partida'), findsNothing);
      expect(
        tester.getSemantics(find.byType(FocusArenaLiveCard)).label,
        allOf(
          contains('Sua partida. Jogo 4.'),
          contains('Classificatória, Grupo A, Rodada 1'),
          contains('Ana & Bia contra Carla & Duda'),
        ),
      );
      expect(find.textContaining('Grupo A · Rodada 2'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('King of the Court: "Sua rodada" no cartão e na fita', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      TournamentMatchCardViewModel koc(String id, int number, String status) =>
          arenaMatch(
            id,
            a: const [],
            b: const [],
            matchType: 'koc_round',
            category: 'mix',
            number: number,
            court: '2',
            status: status,
            kocTeamIds: const ['x', 'eu'],
          );
      await pumpPasse(
        tester,
        arenaApp(
          [koc('k1', 3, 'In Progress'), koc('k2', 5, 'Scheduled')],
          myTeams: const {'mix': 'eu'},
        ),
      );
      expect(
        find.descendant(of: _live('k1'), matching: find.text('Sua rodada')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FocusArenaQueueStrip),
          matching: find.text('Sua rodada'),
        ),
        findsOneWidget,
      );
      final spoken = tester.getSemantics(find.byType(FocusArenaLiveCard)).label;
      expect(spoken, contains('Sua rodada'));
      expect(spoken, isNot(contains('Sua partida')));
      semantics.dispose();
    });
  });

  testWidgets('fonte 2x na rodada King of the Court', (tester) async {
    await pumpPasse(
      tester,
      arenaApp(
        [
          arenaMatch(
            'k',
            a: const [],
            b: const [],
            matchType: 'koc_round',
            number: 3,
            category: 'mix',
            court: '2',
            status: 'In Progress',
            kocTeamIds: const ['x', 'eu'],
          ),
        ],
        textScale: 2,
        myTeams: const {'mix': 'eu'},
      ),
      size: const Size(320, 740),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Sua rodada'), findsOneWidget);
    expect(find.text('Classificatória · Rodada 3'), findsOneWidget);
  });

  testWidgets('fonte 2x: os nomes do cartão crescem, inteiros', (tester) async {
    const a = ['Maria Eduarda', 'Ana Carolina'];
    await pumpPasse(
      tester,
      arenaApp(
        [
          arenaMatch(
            'l',
            a: a,
            status: 'In Progress',
            court: '1',
            sets: const [(21, 19), (7, 5)],
          ),
        ],
        textScale: 2,
        myTeams: const {},
      ),
      size: const Size(320, 640),
    );
    final names = find.text('Maria Eduarda & Ana Carolina');
    expect(names, findsOneWidget);
    final box = tester.renderObject<RenderParagraph>(names);
    expect(box.didExceedMaxLines, isFalse);
    // Desenhado no tamanho pedido, sem encolher: nenhum FittedBox por cima.
    expect(
      find.ancestor(of: names, matching: find.byType(FittedBox)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
