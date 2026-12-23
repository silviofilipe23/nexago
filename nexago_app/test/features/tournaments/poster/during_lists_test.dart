import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_category_schedule.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_group.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_category_list.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_info_group.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_link_row.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_live_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_podium_section.dart';

import '../../../core/theme/state_tone_contrast.dart';
import 'during_poster_support.dart';
import 'tournament_poster_test_support.dart';

PosterLiveMatch _live(
  int i, {
  String a = 'Léo Antunes e Caio Braga',
  String b = 'Davi Reis e Igor Sales',
  String scoreA = '14',
  String scoreB = '12',
  String court = 'Quadra 2',
  bool isMine = false,
}) => PosterLiveMatch(
  matchId: 'l$i',
  categoryId: 'c2',
  courtLabel: court,
  phaseLine: 'Masculino Intermediário · Grupo A',
  teamA: a,
  teamB: b,
  scoreA: scoreA,
  scoreB: scoreB,
  isMine: isMine,
);

PosterCategory _category(
  String name, {
  String kindLine = 'Dupla feminina · Grupos + mata-mata',
  DateTime? startsAt,
  int live = 0,
  bool playsHere = false,
  bool completed = false,
}) => PosterCategory(
  id: name,
  name: name,
  kindLine: kindLine,
  formatLabel: 'Grupos',
  priceLabel: r'R$ 120',
  priceCaption: 'por dupla',
  spotsLabel: 'Lotada',
  action: PosterCategoryAction.none,
  startsAt: startsAt,
  liveCount: live,
  playsHere: playsHere,
  isMine: playsHere,
  isCompleted: completed,
);

Widget _list(
  List<PosterCategory> categories, {
  ValueChanged<PosterCategory>? onOpen,
  VoidCallback? onOpenAll,
}) => PosterCategoryList(
  schedule: buildPosterCategorySchedule(categories, now: eventAt(10, 40)),
  count: categories.length,
  onOpen: onOpen ?? (_) {},
  onOpenAll: onOpenAll ?? () {},
);

PosterPodiumEntry _champion(int i, {String? label, int players = 2}) =>
    PosterPodiumEntry(
      categoryId: 'c$i',
      categoryName: 'Categoria $i',
      championLabel: label ?? 'Bia Rocha e Lu Prado $i',
      players: [
        for (var p = 0; p < players; p++) const PosterAvatar(initials: 'BR'),
      ],
    );

const _venue = PosterVenue(
  title: 'Av. das Dunas, 480',
  subtitle: 'Jardim Atlântico',
  mapsQuery: 'Av. das Dunas, 480, Goiânia',
);

Widget _fullInfo({PosterOrganizer? organizer, List<String>? taps}) =>
    PosterInfoGroup(
      venue: _venue,
      onOpenRoute: () => taps?.add('rota'),
      registrationSubtitle: 'Confirmada com Bia Rocha',
      onOpenRegistration: () => taps?.add('inscrição'),
      onOpenTeams: () => taps?.add('duplas'),
      organizer:
          organizer ??
          const PosterOrganizer(
            name: 'Areia Viva Eventos',
            reputation: '★ 4,7 (86 avaliações em 5 torneios)',
          ),
      onOpenOrganizer: () => taps?.add('organizador'),
      onOpenRegulation: () => taps?.add('regulamento'),
    );

void main() async {
  // As peças abaixo são montadas fora dos testes, já com data escrita.
  await initializeDateFormatting('pt_BR');
  setUpAll(loadPosterFonts);

  group('PosterLiveRail', () {
    testWidgets('vazia some', (tester) async {
      await pumpPiece(
        tester,
        PosterLiveRail(matches: const [], onOpen: (_) {}),
      );
      expect(find.text('Ao vivo agora'), findsNothing);
    });

    testWidgets('mostra placar, marca o jogo do atleta e abre o tocado', (
      tester,
    ) async {
      final opened = <String>[];
      final handle = tester.ensureSemantics();
      await pumpPiece(
        tester,
        PosterLiveRail(
          matches: [
            _live(1, isMine: true),
            _live(2, scoreA: '–', scoreB: '–', court: ''),
          ],
          onOpen: (m) => opened.add(m.matchId),
        ),
      );

      expect(find.text('14'), findsOneWidget);
      expect(find.text('Seu jogo'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Seu jogo ao vivo, Quadra 2, Masculino Intermediário · Grupo A, '
          'Léo Antunes e Caio Braga 14, Davi Reis e Igor Sales 12',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('contra .*, sem placar')),
        findsOneWidget,
      );
      await tester.tap(find.text('14'));
      expect(opened, ['l1']);
      handle.dispose();
    });

    testWidgets('com 6 jogos, soltar o dedo alinha um cartão à margem', (
      tester,
    ) async {
      await pumpPiece(
        tester,
        PosterLiveRail(
          matches: [for (var i = 0; i < 6; i++) _live(i, court: 'Quadra $i')],
          onOpen: (_) {},
        ),
      );
      await tester.drag(find.text('Quadra 0'), const Offset(-200, 0));
      await tester.pumpAndSettle();

      final offset = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .pixels;
      expect(offset, moreOrLessEquals(292, epsilon: 0.5));
    });
  });

  testWidgets('PosterLinkRow: título, apoio e toque', (tester) async {
    var taps = 0;
    await pumpPiece(
      tester,
      PosterLinkRow(
        title: 'Palpites abertos',
        subtitle: 'Dê seus palpites e dispute o ranking da torcida',
        onTap: () => taps++,
      ),
    );
    await tester.tap(find.text('Palpites abertos'));
    expect(taps, 1);
  });

  group('PosterCategoryList', () {
    testWidgets('sem horário: linhas simples, encurta e abre a categoria', (
      tester,
    ) async {
      final opened = <String>[];
      await pumpPiece(
        tester,
        _list([
          _category('Feminino Iniciante'),
          _category('Misto Livre', kindLine: 'Eliminatória simples'),
        ], onOpen: (c) => opened.add(c.id)),
      );

      expect(find.text('Grupos + mata-mata'), findsOneWidget);
      expect(find.text('Eliminatória simples'), findsOneWidget);
      expect(find.byType(PosterCategoryGroupTitle), findsNothing);
      expect(find.text('Ver todas'), findsNothing);
      await tester.tap(find.text('Misto Livre'));
      expect(opened, ['Misto Livre']);
    });

    testWidgets('a dele em destaque, ao vivo, ainda hoje e o resumo', (
      tester,
    ) async {
      final opened = <String>[];
      var all = 0;
      await pumpPiece(
        tester,
        _list(
          [
            _category('Iniciante', startsAt: eventAt(8), live: 2),
            _category('Tarde', startsAt: eventAt(13)),
            _category('Logo', startsAt: eventAt(11)),
            for (final name in ['Dom A', 'Dom B', 'Dom C'])
              _category(name, startsAt: eventAt(9, 0, 17)),
            _category(
              'Minha',
              startsAt: eventAt(9, 30),
              live: 1,
              playsHere: true,
            ),
          ],
          onOpen: (c) => opened.add(c.id),
          onOpenAll: () => all++,
        ),
      );

      final tops = [
        for (final text in [
          'Ao vivo agora',
          'Você joga aqui',
          'Minha',
          'Iniciante',
          'Ainda hoje',
          'Logo',
          'Tarde',
          'Amanhã, a partir das 09:00',
        ])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('Grupos · desde 09:30'), findsOneWidget);
      expect(find.text('2 ao vivo'), findsOneWidget);
      expect(find.text('em 20 min'), findsOneWidget);
      expect(find.text('em 2h20'), findsOneWidget);

      await tester.tap(find.text('Minha'));
      expect(opened, ['Minha']);
      await tester.tap(find.text('Dom A, Dom B, Dom C'));
      expect(all, 1);
      await tester.tap(find.text('Ver todas'));
      expect(all, 2);
    });

    testWidgets('sem categorias some', (tester) async {
      await pumpPiece(tester, _list(const []));
      expect(find.text('Categorias'), findsNothing);
    });
  });

  group('PosterPodiumSection', () {
    testWidgets('5 categorias: mostra 3 e a linha de ver todas', (
      tester,
    ) async {
      var taps = 0;
      await pumpPiece(
        tester,
        PosterPodiumSection(
          entries: [for (var i = 1; i <= 5; i++) _champion(i)],
          onOpenPodium: () => taps++,
        ),
      );
      expect(find.text('Bia Rocha e Lu Prado 3'), findsOneWidget);
      expect(find.text('Bia Rocha e Lu Prado 4'), findsNothing);
      await tester.tap(find.text('Ver todas as categorias'));
      expect(taps, 1);
    });

    testWidgets('até 3 não tem a linha; vazio some', (tester) async {
      await pumpPiece(
        tester,
        PosterPodiumSection(entries: [_champion(1)], onOpenPodium: () {}),
      );
      expect(find.text('Ver todas as categorias'), findsNothing);
      await pumpPiece(
        tester,
        PosterPodiumSection(entries: const [], onOpenPodium: () {}),
      );
      expect(find.text('Pódio'), findsNothing);
    });
  });

  group('PosterInfoGroup', () {
    testWidgets('linhas na ordem, cada uma com o seu toque', (tester) async {
      final taps = <String>[];
      await pumpPiece(tester, _fullInfo(taps: taps));

      const titles = [
        'Sua inscrição',
        'Duplas do torneio',
        'Av. das Dunas, 480',
        'Areia Viva Eventos',
        'Regulamento',
      ];
      final tops = [for (final t in titles) tester.getTopLeft(find.text(t)).dy];
      expect(tops, [...tops]..sort());
      for (final t in titles) {
        await tester.tap(find.text(t));
      }
      expect(taps, [
        'inscrição',
        'duplas',
        'rota',
        'organizador',
        'regulamento',
      ]);
      // A estrela é desenhada, não vem no texto.
      expect(find.text('4,7 (86 avaliações em 5 torneios)'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });

    testWidgets('só o endereço quando não há mais nada', (tester) async {
      await pumpPiece(
        tester,
        PosterInfoGroup(venue: _venue, onOpenRoute: () {}),
      );
      expect(find.text('Rotas'), findsOneWidget);
      for (final t in ['Sua inscrição', 'Duplas do torneio', 'Regulamento']) {
        expect(find.text(t), findsNothing);
      }
    });

    testWidgets('organizador sem logo, sem nota e sem perfil', (tester) async {
      await pumpPiece(
        tester,
        PosterInfoGroup(
          venue: const PosterVenue(title: 'Local a confirmar', mapsQuery: ''),
          onOpenRoute: () => fail('sem endereço não abre mapa'),
          organizer: const PosterOrganizer(name: 'Areia Viva'),
        ),
      );
      expect(find.text('AV'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.text('Rotas'), findsNothing);
      await tester.tap(find.text('Local a confirmar'), warnIfMissed: false);
    });
  });

  final everything = Column(
    children: [
      PosterLiveRail(
        matches: [
          _live(1, a: '$longName e $longName', b: longName, isMine: true),
          for (var i = 2; i < 7; i++) _live(i, scoreA: '–', scoreB: '–'),
        ],
        onOpen: (_) {},
      ),
      PosterLiveRail(
        matches: [_live(1, court: longName, isMine: true)],
        onOpen: (_) {},
      ),
      PosterLinkRow(
        title: 'Palpites abertos',
        subtitle: 'Dê seus palpites e dispute o ranking da torcida',
        onTap: () {},
      ),
      _list([
        _category(longName, live: 12, playsHere: true, startsAt: eventAt(8)),
        _category('$longName 2', live: 1, startsAt: eventAt(8)),
        _category('$longName 3', startsAt: eventAt(13)),
        for (var i = 4; i < 7; i++)
          _category('$longName $i', startsAt: eventAt(9, 0, 17)),
        _category('Misto Livre', completed: true),
      ]),
      _list([
        _category(longName, playsHere: true, startsAt: eventAt(11)),
        _category('$longName 2', startsAt: eventAt(9, 0, 17)),
        _category('$longName 3', startsAt: eventAt(9, 0, 18)),
      ]),
      PosterPodiumSection(
        entries: [
          _champion(1, label: '$longName e $longName'),
          _champion(2, players: 4),
          for (var i = 3; i <= 5; i++) _champion(i, players: 0),
        ],
        onOpenPodium: () {},
      ),
      _fullInfo(
        organizer: const PosterOrganizer(
          name: '$longName Eventos Esportivos',
          reputation: '★ 4,7 (1.086 avaliações em 125 torneios)',
        ),
      ),
    ],
  );

  group('nada transborda', () {
    for (final c in layoutCases) {
      testWidgets(c.name, (tester) async {
        await pumpPiece(
          tester,
          everything,
          size: c.size,
          scale: c.scale,
          theme: c.theme,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('tons e laranja legíveis nos dois temas', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      await pumpPiece(tester, everything, theme: theme);
      await tester.pumpAndSettle();
      final scroll = find.byType(SingleChildScrollView).first;
      expect(
        expectStateTonesLegible(tester, scroll),
        containsAll(<Object>[
          'Ao vivo',
          'Seu jogo',
          '1 ao vivo',
          Icons.star_rounded,
        ]),
      );
      expect(
        expectBrandTextLegible(tester, scroll),
        containsAll(<Object>['Você joga aqui', Icons.emoji_events_rounded]),
      );
    }
  });
}
