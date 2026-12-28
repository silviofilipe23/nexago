import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/booking_result.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record.dart';
import 'package:nexago_app/features/arenas/domain/booking_result_record_providers.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/booking_story/booking_result_card.dart';

import 'fake_booking_result_repository.dart';

/// Quem está vendo, nos testes da súmula.
const sumulaMe = 'me';

final int sumulaYear = DateTime.now().year;

/// Sobrenome (as iniciais) e a cor de cada um no desenho.
const Map<String, (String, double)> _people = {
  'Léo': ('Martins', 130),
  'Duda': ('Rocha', 330),
  'Caio': ('Santos', 25),
  'Nanda': ('Ferreira', 280),
  'Bia': ('Alves', 130),
  'Rafa': ('Teixeira', 25),
  'Teo': ('Vieira', 280),
};

ResultPlayer sumulaPlayer(String name) {
  final person = _people[name];
  if (person == null) {
    return const ResultPlayer(id: sumulaMe, name: 'Marina Costa');
  }
  // A cor sai do id: procura um que dê a do desenho.
  var n = 0;
  while (resultPlayerHue('$name$n') != person.$2) {
    n++;
  }
  return ResultPlayer(id: '$name$n', name: '$name ${person.$1}');
}

SavedBookingResult _pelada(
  String id,
  int month,
  int day,
  String start,
  String end,
  String arena,
  String court,
  String sport,
  List<List<String>> teams,
  List<(int, int, int, int)> games, {
  BookingResultStatus status = BookingResultStatus.confirmed,
}) {
  final result = BookingResult(
    teams: [
      for (final (i, names) in teams.indexed)
        ResultTeam(id: i, players: [for (final n in names) sumulaPlayer(n)]),
    ],
    games: [
      for (final (a, b, scoreA, scoreB) in games)
        ResultGame(teamA: a, teamB: b, scoreA: scoreA, scoreB: scoreB),
    ],
  );
  final others = [
    for (final t in result.teams)
      for (final p in t.players)
        if (p.id != sumulaMe) p.id,
  ];
  return SavedBookingResult(
    bookingId: id,
    arenaName: arena,
    courtName: court,
    sport: sport,
    dateKey: '$sumulaYear-${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}',
    startTime: start,
    endTime: end,
    createdBy: others.first,
    createdByName: 'Léo Martins',
    result: result,
    status: status,
    version: 1,
    confirmations: {
      for (final uid in [sumulaMe, ...others])
        uid: ResultConfirmation(
          state: status == BookingResultStatus.confirmed || uid == others.first
              ? ResultConfirmationState.confirmed
              : ResultConfirmationState.pending,
        ),
    },
  );
}

/// As doze peladas do protótipo: mesma classificação e mesmos jogos de quem
/// vê. Os jogos entre os outros foram completados para as contas fecharem.
List<SavedBookingResult> sumulaPeladas() => [
      _pelada(
        '1',
        12,
        19,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 2',
        'beachVolleyball',
        const [
          ['Você', 'Léo'],
          ['Duda', 'Caio'],
          ['Nanda', 'Bia'],
          ['Rafa', 'Teo']
        ],
        const [
          (0, 1, 18, 15),
          (0, 2, 18, 11),
          (0, 3, 18, 9),
          (0, 1, 14, 18),
          (1, 2, 18, 16),
          (1, 3, 18, 16),
          (0, 2, 18, 13),
          (0, 3, 18, 12),
          (0, 1, 10, 18),
          (2, 1, 18, 16),
          (2, 1, 18, 13),
          (3, 2, 18, 16)
        ],
      ),
      _pelada(
        '2',
        12,
        15,
        '19:30',
        '21:00',
        'Areia Norte',
        'Quadra 1',
        'beachTennis',
        const [
          ['Você', 'Nanda'],
          ['Caio', 'Bia']
        ],
        const [(0, 1, 21, 15), (0, 1, 18, 21), (0, 1, 21, 17)],
      ),
      _pelada(
        '3',
        12,
        12,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 2',
        'beachVolleyball',
        const [
          ['Léo', 'Caio'],
          ['Você', 'Duda'],
          ['Nanda', 'Rafa'],
          ['Bia', 'Teo']
        ],
        const [
          (1, 3, 18, 16),
          (1, 2, 18, 10),
          (1, 0, 18, 15),
          (1, 3, 12, 18),
          (0, 2, 18, 16),
          (0, 3, 18, 16),
          (1, 2, 14, 18),
          (0, 3, 18, 13),
          (2, 0, 18, 16),
          (1, 0, 13, 18),
          (2, 3, 18, 15),
          (3, 2, 18, 16)
        ],
      ),
      _pelada(
        '4',
        12,
        6,
        '17:00',
        '18:00',
        'Arena Cerrado',
        'Quadra 3',
        'footvolley',
        const [
          ['Caio', 'Léo'],
          ['Bia', 'Teo'],
          ['Você', 'Rafa']
        ],
        const [
          (2, 1, 18, 15),
          (2, 0, 12, 18),
          (0, 1, 18, 16),
          (2, 0, 14, 18),
          (1, 0, 18, 16),
          (2, 1, 16, 18)
        ],
      ),
      _pelada(
        '5',
        11,
        28,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 2',
        'beachVolleyball',
        const [
          ['Você', 'Léo'],
          ['Duda', 'Nanda'],
          ['Caio', 'Bia'],
          ['Rafa', 'Teo']
        ],
        const [
          (1, 3, 18, 16),
          (1, 3, 18, 15),
          (0, 3, 18, 13),
          (0, 1, 18, 12),
          (0, 2, 18, 15),
          (0, 3, 18, 12),
          (0, 1, 11, 18),
          (2, 1, 18, 16),
          (2, 1, 18, 16),
          (0, 2, 16, 18),
          (3, 2, 18, 16),
          (3, 2, 18, 13)
        ],
      ),
      _pelada(
        '6',
        11,
        24,
        '19:30',
        '21:00',
        'Areia Norte',
        'Quadra 1',
        'beachTennis',
        const [
          ['Nanda', 'Caio'],
          ['Você', 'Bia']
        ],
        const [(1, 0, 21, 18), (1, 0, 17, 21), (1, 0, 17, 21)],
      ),
      _pelada(
        '7',
        11,
        14,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 1',
        'beachVolleyball',
        const [
          ['Léo', 'Duda'],
          ['Você', 'Caio'],
          ['Nanda', 'Bia'],
          ['Rafa', 'Teo']
        ],
        const [
          (1, 2, 15, 18),
          (0, 2, 18, 16),
          (0, 3, 18, 16),
          (1, 0, 12, 18),
          (0, 3, 18, 12),
          (2, 0, 18, 16),
          (1, 2, 18, 12),
          (1, 0, 15, 18),
          (2, 3, 18, 14),
          (3, 2, 18, 16),
          (1, 0, 18, 14),
          (1, 3, 18, 14),
          (1, 2, 18, 14)
        ],
      ),
      _pelada(
        '8',
        11,
        8,
        '17:00',
        '18:30',
        'Arena Cerrado',
        'Quadra 3',
        'footvolley',
        const [
          ['Você', 'Rafa'],
          ['Léo', 'Teo'],
          ['Caio', 'Bia']
        ],
        const [
          (1, 2, 18, 16),
          (0, 1, 18, 12),
          (0, 2, 18, 11),
          (0, 1, 14, 18),
          (2, 1, 18, 16),
          (0, 2, 18, 15)
        ],
      ),
      _pelada(
        '9',
        10,
        31,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 2',
        'beachVolleyball',
        const [
          ['Você', 'Léo'],
          ['Duda', 'Caio'],
          ['Nanda', 'Bia'],
          ['Rafa', 'Teo']
        ],
        const [
          (1, 2, 18, 16),
          (0, 3, 18, 15),
          (0, 1, 18, 13),
          (0, 3, 18, 14),
          (0, 2, 15, 18),
          (1, 3, 18, 16),
          (1, 3, 18, 8),
          (2, 1, 18, 16),
          (3, 2, 18, 14),
          (0, 1, 18, 12),
          (0, 2, 18, 12)
        ],
      ),
      _pelada(
        '10',
        10,
        20,
        '19:30',
        '21:00',
        'Areia Norte',
        'Quadra 1',
        'beachTennis',
        const [
          ['Você', 'Nanda'],
          ['Bia', 'Caio']
        ],
        const [(0, 1, 21, 17), (0, 1, 19, 21), (0, 1, 21, 19)],
      ),
      _pelada(
        '11',
        10,
        10,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 2',
        'beachVolleyball',
        const [
          ['Léo', 'Caio'],
          ['Nanda', 'Rafa'],
          ['Você', 'Duda'],
          ['Bia', 'Teo']
        ],
        const [
          (2, 1, 18, 16),
          (2, 3, 13, 18),
          (0, 1, 18, 16),
          (2, 0, 18, 12),
          (2, 1, 13, 18),
          (0, 1, 18, 11),
          (2, 1, 15, 18),
          (0, 3, 18, 16),
          (0, 3, 18, 10),
          (1, 3, 18, 16),
          (2, 0, 15, 18)
        ],
      ),
      _pelada(
        '12',
        9,
        26,
        '08:00',
        '10:00',
        'Arena Beira Lago',
        'Quadra 1',
        'beachVolleyball',
        const [
          ['Léo', 'Duda'],
          ['Você', 'Caio'],
          ['Nanda', 'Bia'],
          ['Rafa', 'Teo']
        ],
        const [
          (0, 3, 18, 16),
          (1, 2, 18, 15),
          (1, 0, 16, 18),
          (2, 0, 18, 16),
          (2, 3, 18, 16),
          (1, 3, 18, 16),
          (1, 0, 14, 18),
          (2, 3, 18, 10),
          (3, 0, 18, 13),
          (1, 2, 18, 9),
          (1, 0, 11, 18),
          (3, 2, 18, 16)
        ],
      ),
    ];

/// Placar de Léo que ainda espera a minha confirmação.
SavedBookingResult sumulaPending() => _pelada(
      'pendente',
      12,
      23,
      '19:30',
      '21:00',
      'Areia Norte',
      'Quadra 1',
      'beachTennis',
      const [
        ['Você', 'Bia'],
        ['Léo', 'Caio']
      ],
      const [(0, 1, 21, 18), (0, 1, 21, 16)],
      status: BookingResultStatus.pending,
    );

Future<void> pumpSumula(
  WidgetTester tester,
  Widget home, {
  required List<SavedBookingResult> peladas,
  String viewer = sumulaMe,
  List<Override> overrides = const [],
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  EdgeInsets insets = const EdgeInsets.only(top: 59, bottom: 34),
  double textScale = 1,
  bool still = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final padding = FakeViewPadding(top: insets.top, bottom: insets.bottom);
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  if (still) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  }
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bookingResultRepositoryProvider.overrideWithValue(
          FakeBookingResultRepository(peladas),
        ),
        bookingResultUidProvider.overrideWithValue(viewer),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        // A escala de texto do app, para conferir o tamanho que sai na tela.
        builder: (_, child) => AppTextScale(child: child!),
        initialRoute: '/peladas',
        routes: {
          '/': (_) => const Scaffold(body: Text('antes')),
          '/peladas': (_) => home,
        },
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

ScrollPosition sumulaScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .firstWhere((s) => s.position.axis == Axis.vertical)
    .position;

/// Traz a linha para o meio da tela, livre do vidro do filtro, e toca.
Future<void> tapSumula(WidgetTester tester, String id) async {
  final row = find.byKey(Key('pelada-row-$id'));
  final y = tester.getTopLeft(row).dy + 50;
  final height = tester.view.physicalSize.height;
  if (y < 220 || y > height - 60) {
    final position = sumulaScroll(tester);
    position.jumpTo(
      (position.pixels + y - height / 2)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pump();
  }
  await tester.tapAt(tester.getTopLeft(row) + const Offset(120, 50));
  await tester.pump();
}

/// Quadro a quadro, como na tela: a rolagem acompanha a altura.
Future<void> settleSumula(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Sem elas o teste desenha retângulos no lugar das letras.
Future<void> loadSumulaFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(rootBundle
        .load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'));
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}
