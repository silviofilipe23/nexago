import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/sports/scoring_profile.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// Dados de exemplo do redesign da "Chave e Jogos" — os mesmos do canvas de
/// design aprovado, para a tela renderizada bater com o desenho.
///
/// Open de Verão Areia Sul · beach tennis · Masculino C · 16 duplas.
/// "Agora" é domingo 10:15 (horário do evento). O atleta é Caio/Theo:
/// venceu as Oitavas (#17) e joga as Quartas (#25) às 10:40 na Quadra 2.

const bracketSampleTournamentId = 'open-verao-areia-sul';
const bracketSampleCategoryId = 'masc-c';
const bracketSampleAthleteTeamId = 'team-caio-theo';

/// Domingo 10:15 em São Paulo (os docs guardam o INSTANTE, em UTC).
final bracketSampleNow = DateTime.utc(2026, 12, 27, 13, 15);

DateTime _at(int hour, int minute) =>
    DateTime.utc(2026, 12, 27, hour + 3, minute);

const _beachTennis = SetsGamesProfile(
  bestOf: 1,
  gamesPerSet: 6,
  winByGames: 2,
  tiebreakAtGames: 6,
  tiebreakTo: 7,
  noAd: true,
  decidingSet: DecidingSet.full,
  superTiebreakTo: 10,
);

enum BracketSampleScenario {
  /// Quartas a 25 min: #25 do atleta agendada, #26 ao vivo.
  quarterUpcoming,

  /// O atleta perdeu as Quartas (#25, 4–6) e está eliminado.
  eliminated,

  /// Torneio encerrado com o atleta campeão.
  champion,
}

const _teams = <String, (String, String)>{
  bracketSampleAthleteTeamId: ('Caio Brandão', 'Theo Lima'),
  'team-nunes-farias': ('Igor Nunes', 'Davi Farias'),
  'team-rocha-vidal': ('Bruno Rocha', 'Enzo Vidal'),
  'team-paiva-sena': ('Luan Paiva', 'Hugo Sena'),
  'team-leal-duarte': ('Rafael Leal', 'Otávio Duarte'),
  'team-assis-borba': ('Túlio Assis', 'Fábio Borba'),
  'team-moura-teles': ('André Moura', 'Kauã Teles'),
  'team-reis-castro': ('Pedro Reis', 'Ivan Castro'),
  'team-matos-prates': ('Gael Matos', 'Noah Prates'),
  'team-lima-dorta': ('Samuel Lima', 'Yuri Dorta'),
  'team-cruz-barros': ('Diego Cruz', 'Marcos Barros'),
  'team-alves-zanin': ('Renan Alves', 'Vitor Zanin'),
  'team-viana-lopes': ('Caetano Viana', 'Murilo Lopes'),
  'team-brito-frade': ('Heitor Brito', 'Joaquim Frade'),
  'team-salles-pinto': ('Leandro Salles', 'Tiago Pinto'),
  'team-godoy-ramos': ('Wesley Godoy', 'Elias Ramos'),
};

String _surname(String full) => full.trim().split(' ').last;

String _initials(String full) {
  final parts = full.trim().split(' ');
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// "Brandão / Lima" — o rótulo curto de dupla que os cards usam.
String bracketSampleTeamName(String teamId) {
  final team = _teams[teamId];
  if (team == null) return '';
  return '${_surname(team.$1)} / ${_surname(team.$2)}';
}

TournamentMatch _match({
  required int number,
  required int round,
  required String type,
  String teamA = '',
  String teamB = '',
  String? descA,
  String? descB,
  String status = TournamentMatchStatus.scheduled,
  List<TournamentMatchSet> sets = const [],
  String? winner,
  DateTime? time,
  String? court,
  int? advanceTo,
  String? advanceSlot,
  String queueStatus = '',
}) {
  final completed = status == TournamentMatchStatus.completed;
  final started = status != TournamentMatchStatus.scheduled;
  return TournamentMatch(
    id: 'm$number',
    tournamentId: bracketSampleTournamentId,
    categoryId: bracketSampleCategoryId,
    round: round,
    matchType: type,
    poolId: '',
    teamAId: teamA,
    teamBId: teamB,
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: number,
    sets: sets,
    winnerId: winner,
    scheduleTime: time,
    matchStartedAt: started ? time : null,
    matchEndedAt: completed && time != null
        ? time.add(const Duration(minutes: 35))
        : null,
    teamADescription: descA ?? bracketSampleTeamName(teamA),
    teamBDescription: descB ?? bracketSampleTeamName(teamB),
    courtName: court,
    bestOf: 1,
    scoringProfile: _beachTennis,
    winnerAdvanceMatchNumber: advanceTo,
    winnerAdvanceSlot: advanceSlot,
    queueStatus: queueStatus,
  );
}

TournamentMatch _done({
  required int number,
  required int round,
  required String type,
  required String teamA,
  required String teamB,
  required int a,
  required int b,
  required DateTime time,
  required String court,
  int? advanceTo,
  String? advanceSlot,
}) => _match(
  number: number,
  round: round,
  type: type,
  teamA: teamA,
  teamB: teamB,
  status: TournamentMatchStatus.completed,
  sets: [TournamentMatchSet(a: a, b: b)],
  winner: a > b ? teamA : teamB,
  time: time,
  court: court,
  advanceTo: advanceTo,
  advanceSlot: advanceSlot,
);

/// As 16 partidas do mata-mata (#17–#32) no cenário pedido.
List<TournamentMatch> bracketSampleMatches({
  BracketSampleScenario scenario = BracketSampleScenario.quarterUpcoming,
}) {
  const me = bracketSampleAthleteTeamId;
  const k = 'knockout';

  final oitavas = [
    _done(number: 17, round: 1, type: k, teamA: me, teamB: 'team-nunes-farias', a: 6, b: 3, time: _at(8, 0), court: 'Quadra 1', advanceTo: 25, advanceSlot: 'A'),
    _done(number: 18, round: 1, type: k, teamA: 'team-rocha-vidal', teamB: 'team-paiva-sena', a: 6, b: 4, time: _at(8, 0), court: 'Quadra 2', advanceTo: 25, advanceSlot: 'B'),
    _done(number: 19, round: 1, type: k, teamA: 'team-leal-duarte', teamB: 'team-assis-borba', a: 6, b: 2, time: _at(8, 0), court: 'Quadra 3', advanceTo: 26, advanceSlot: 'A'),
    _done(number: 20, round: 1, type: k, teamA: 'team-reis-castro', teamB: 'team-moura-teles', a: 5, b: 7, time: _at(8, 40), court: 'Quadra 1', advanceTo: 26, advanceSlot: 'B'),
    _done(number: 21, round: 1, type: k, teamA: 'team-matos-prates', teamB: 'team-lima-dorta', a: 6, b: 1, time: _at(8, 40), court: 'Quadra 2', advanceTo: 27, advanceSlot: 'A'),
    _done(number: 22, round: 1, type: k, teamA: 'team-alves-zanin', teamB: 'team-cruz-barros', a: 4, b: 6, time: _at(8, 40), court: 'Quadra 3', advanceTo: 27, advanceSlot: 'B'),
    _done(number: 23, round: 1, type: k, teamA: 'team-viana-lopes', teamB: 'team-brito-frade', a: 6, b: 3, time: _at(9, 20), court: 'Quadra 1', advanceTo: 28, advanceSlot: 'A'),
    _done(number: 24, round: 1, type: k, teamA: 'team-godoy-ramos', teamB: 'team-salles-pinto', a: 4, b: 6, time: _at(9, 20), court: 'Quadra 2', advanceTo: 28, advanceSlot: 'B'),
  ];

  final q27 = _done(number: 27, round: 2, type: k, teamA: 'team-matos-prates', teamB: 'team-cruz-barros', a: 6, b: 4, time: _at(9, 30), court: 'Quadra 3', advanceTo: 30, advanceSlot: 'A');

  switch (scenario) {
    case BracketSampleScenario.quarterUpcoming:
    case BracketSampleScenario.eliminated:
      final lost = scenario == BracketSampleScenario.eliminated;
      return [
        ...oitavas,
        if (lost)
          _done(number: 25, round: 2, type: k, teamA: me, teamB: 'team-rocha-vidal', a: 4, b: 6, time: _at(10, 40), court: 'Quadra 2', advanceTo: 29, advanceSlot: 'A')
        else
          _match(number: 25, round: 2, type: k, teamA: me, teamB: 'team-rocha-vidal', time: _at(10, 40), court: 'Quadra 2', advanceTo: 29, advanceSlot: 'A'),
        _match(number: 26, round: 2, type: k, teamA: 'team-leal-duarte', teamB: 'team-moura-teles', status: TournamentMatchStatus.inProgress, sets: const [TournamentMatchSet(a: 4, b: 3)], time: _at(9, 55), court: 'Quadra 1', advanceTo: 29, advanceSlot: 'B', queueStatus: 'on_court'),
        q27,
        _match(number: 28, round: 2, type: k, teamA: 'team-viana-lopes', teamB: 'team-salles-pinto', time: _at(10, 40), court: 'Quadra 3', advanceTo: 30, advanceSlot: 'B'),
        _match(number: 29, round: 3, type: k, teamA: lost ? 'team-rocha-vidal' : '', descA: lost ? null : 'Vencedor Jogo #25', descB: 'Vencedor Jogo #26', time: _at(13, 0), court: 'Quadra 1', advanceTo: 32, advanceSlot: 'A'),
        _match(number: 30, round: 3, type: k, teamA: 'team-matos-prates', descB: 'Vencedor Jogo #28', time: _at(13, 0), court: 'Quadra 2', advanceTo: 32, advanceSlot: 'B'),
        _match(number: 31, round: 4, type: 'Third Place', descA: 'Perdedor Jogo #29', descB: 'Perdedor Jogo #30', time: _at(15, 0), court: 'Quadra 1'),
        _match(number: 32, round: 4, type: 'Final', descA: 'Vencedor Jogo #29', descB: 'Vencedor Jogo #30', time: _at(15, 30), court: 'Quadra Central'),
      ];
    case BracketSampleScenario.champion:
      return [
        ...oitavas,
        _done(number: 25, round: 2, type: k, teamA: me, teamB: 'team-rocha-vidal', a: 6, b: 4, time: _at(10, 40), court: 'Quadra 2', advanceTo: 29, advanceSlot: 'A'),
        _done(number: 26, round: 2, type: k, teamA: 'team-leal-duarte', teamB: 'team-moura-teles', a: 6, b: 4, time: _at(9, 55), court: 'Quadra 1', advanceTo: 29, advanceSlot: 'B'),
        q27,
        _done(number: 28, round: 2, type: k, teamA: 'team-viana-lopes', teamB: 'team-salles-pinto', a: 3, b: 6, time: _at(10, 40), court: 'Quadra 3', advanceTo: 30, advanceSlot: 'B'),
        _done(number: 29, round: 3, type: k, teamA: me, teamB: 'team-leal-duarte', a: 7, b: 5, time: _at(13, 0), court: 'Quadra 1', advanceTo: 32, advanceSlot: 'A'),
        _done(number: 30, round: 3, type: k, teamA: 'team-matos-prates', teamB: 'team-salles-pinto', a: 6, b: 2, time: _at(13, 0), court: 'Quadra 2', advanceTo: 32, advanceSlot: 'B'),
        _done(number: 31, round: 4, type: 'Third Place', teamA: 'team-leal-duarte', teamB: 'team-salles-pinto', a: 6, b: 4, time: _at(15, 0), court: 'Quadra 1'),
        _done(number: 32, round: 4, type: 'Final', teamA: me, teamB: 'team-matos-prates', a: 6, b: 4, time: _at(15, 30), court: 'Quadra Central'),
      ];
  }
}

const _avatarColors = [
  Color(0xFF3B5BDB),
  Color(0xFF0CA678),
  Color(0xFFAE3EC9),
  Color(0xFFE8590C),
  Color(0xFF1098AD),
  Color(0xFFD6336C),
];

TournamentMatchCardTeamViewModel _teamViewModel(
  String teamId,
  String? description,
) {
  final team = _teams[teamId];
  if (team == null) {
    return TournamentMatchCardTeamViewModel(
      displayName: (description ?? '').trim().isEmpty
          ? 'A definir'
          : description!.trim(),
      players: const [],
    );
  }
  final seed = _teams.keys.toList().indexOf(teamId);
  final names = [team.$1, team.$2];
  return TournamentMatchCardTeamViewModel(
    displayName: bracketSampleTeamName(teamId),
    players: [
      for (var i = 0; i < names.length; i++)
        TournamentMatchCardPlayerViewModel(
          initials: _initials(names[i]),
          avatarColor: _avatarColors[(seed * 2 + i) % _avatarColors.length],
          name: names[i],
        ),
    ],
    rosterNames: names,
  );
}

/// Os cards enriquecidos (dupla, atletas, avatar) que a tela recebe do
/// `tournamentMatchCardsProvider`.
List<TournamentMatchCardViewModel> bracketSampleCards({
  BracketSampleScenario scenario = BracketSampleScenario.quarterUpcoming,
}) => [
  for (final match in bracketSampleMatches(scenario: scenario))
    TournamentMatchCardViewModel(
      match: match,
      teamA: _teamViewModel(match.teamAId, match.teamADescription),
      teamB: _teamViewModel(match.teamBId, match.teamBDescription),
    ),
];

Map<String, TournamentMatchCardViewModel> bracketSampleCardsById({
  BracketSampleScenario scenario = BracketSampleScenario.quarterUpcoming,
}) => {
  for (final card in bracketSampleCards(scenario: scenario))
    card.match.id: card,
};

// ── renderização para conferência visual ────────────────────────────────────

const bracketShotKey = ValueKey('bracket-redesign-shot');

/// Tamanho do quadro do canvas de design (iPhone 390×844).
const bracketFrameSize = Size(390, 844);

/// Fontes reais + datas em pt-BR. Chamar no `setUpAll`: com a fonte de teste
/// todo glifo é um quadrado e o layout acusa estouros que não existem.
Future<void> loadBracketRedesignFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  await Future.wait([sora.load(), mono.load()]);

  // Ícones do Material: sem a fonte, cada ícone vira um quadrado na imagem.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final icons = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final bytes = icons.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  }
}

/// Monta [child] num quadro de celular 390×844 com o tema escuro do app.
Future<void> pumpBracketFrame(
  WidgetTester tester,
  Widget child, {
  Size size = bracketFrameSize,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: RepaintBoundary(
          key: bracketShotKey,
          child: Scaffold(body: SafeArea(child: child)),
        ),
      ),
    ),
  );
}

/// Grava o quadro atual em `$BRACKET_SNAPSHOT_DIR/<name>.png` (2x). Sem a
/// variável de ambiente não faz nada — o teste segue valendo só pelas
/// asserções. Uso:
///
/// ```bash
/// BRACKET_SNAPSHOT_DIR=/tmp/shots flutter test test/features/tournaments/bracket_redesign
/// ```
Future<void> saveBracketSnapshot(WidgetTester tester, String name) async {
  final dir = Platform.environment['BRACKET_SNAPSHOT_DIR'];
  if (dir == null || dir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(bracketShotKey),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}
