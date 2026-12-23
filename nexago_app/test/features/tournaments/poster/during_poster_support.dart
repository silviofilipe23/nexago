import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

/// Apoio dos testes `during_*`: fontes reais, casca com MediaQuery e os dados
/// do protótipo do dia do jogo.

const longName = 'Maria Eduarda Albuquerque de Vasconcelos'; // 40 caracteres

/// Tamanhos, escalas de texto e temas em que nenhuma peça pode transbordar.
final layoutCases = <({String name, Size size, double scale, ThemeData theme})>[
  for (final (themeName, theme) in [
    ('escuro', AppTheme.dark),
    ('claro', AppTheme.light),
  ])
    for (final size in const [Size(320, 568), Size(390, 844)])
      for (final scale in const [1.0, 1.3])
        (
          name: '$themeName ${size.width.toInt()} texto $scale',
          size: size,
          scale: scale,
          theme: theme,
        ),
];

Future<void> loadPosterFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono')
    ..addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
    );
  await Future.wait([sora.load(), mono.load()]);
}

void usePhone(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// [child] numa página rolável, sem animação por padrão.
Future<void> pumpPiece(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  double scale = 1,
  ThemeData? theme,
  bool disableAnimations = true,
}) async {
  usePhone(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      themeAnimationDuration: Duration.zero,
      theme: theme ?? AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: const EdgeInsets.only(top: 47),
          textScaler: TextScaler.linear(scale),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pump();
}

const header = PosterHeader(
  title: 'Open de Verão Areia Viva',
  sport: 'beachVolleyball',
  statusLabel: 'Em andamento',
  statusTone: SpotlightTone.live,
);

const opponents = [PosterAvatar(initials: 'CN'), PosterAvatar(initials: 'DF')];

const lastResult = PosterTicketResult(
  matchId: 'm0',
  title: 'Vitória às 13:20',
  tone: SpotlightTone.win,
  score: '21 × 17',
  opponentsLabel: 'Rafa Lima e Ju Paes',
);

const poolGroup = PosterTicketGroup(
  categoryId: 'c1',
  poolId: 'b',
  title: 'Grupo B',
  rankLabel: '1º lugar',
  caption: 'passam 2 por grupo',
);

const nextMatch = PosterTicketNext(
  matchId: 'm2',
  timeLabel: '17:00',
  detail: 'Quadra 2 · Tati Melo e Nina Costa',
);

PosterTicket ticketOf({
  String eyebrow = 'Você joga',
  String timeLabel = '15:40',
  String? countdown = 'em 30 min',
  String? courtLabel = 'Quadra 3',
  String versusLead = 'você e Bia Rocha contra',
  String opponentsLabel = 'Carol Nunes e Dani Farias',
  List<PosterAvatar> players = opponents,
  bool isLive = false,
  PosterTicketResult? result = lastResult,
  PosterTicketGroup? pool = poolGroup,
  PosterTicketNext? following = nextMatch,
}) => PosterTicket(
  matchId: 'm1',
  categoryId: 'c1',
  eyebrow: eyebrow,
  timeLabel: timeLabel,
  countdown: countdown,
  courtLabel: courtLabel,
  versusLead: versusLead,
  opponentsLabel: opponentsLabel,
  opponents: players,
  isLive: isLive,
  lastResult: result,
  group: pool,
  next: following,
);
