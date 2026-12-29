import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_logic.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';

/// Apoio dos testes da Agenda "B · Próximo": relógio fixo, os compromissos do
/// desenho aprovado, fontes reais e captura de tela.

/// Terça, 12/01/2027, 17:20: o "agora" do desenho.
final agendaPassTestNow = DateTime(2027, 1, 12, 17, 20);

/// Pasta das capturas: `AGENDA_PASS_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final agendaPassShotsDir = Platform.environment['AGENDA_PASS_SHOTS'];

/// Fontes reais (a de teste é mais larga e acusa estouro que não existe no
/// aparelho) e datas em português. Chamar no `setUpAll`.
Future<void> setUpAgendaPassTests() async {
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
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

DateTime _at(
  int day,
  int hour, [
  int minute = 0,
  int month = 1,
  int year = 2027,
]) => DateTime(year, month, day, hour, minute);

AthleteAgendaItem agendaPassRental(
  String id,
  DateTime start, {
  String arena = 'Arena Pé na Areia',
  String court = 'Quadra 3',
  String rawStatus = 'confirmed',
  int confirmed = 4,
  bool needsPayment = false,
  double? amountReais,
  String? partnerName,
  DateTime? now,
}) {
  final end = start.add(const Duration(hours: 1));
  final stage = bookingStage(now ?? agendaPassTestNow, start, end, rawStatus);
  return AthleteAgendaItem(
    id: id,
    kind: AthleteAgendaItemKind.rental,
    startsAt: start,
    endsAt: end,
    title: arena,
    subtitle: court,
    statusLabel: bookingStatusLabel(stage, start),
    accentColor: athleteAgendaRentalAccent,
    rental: AthleteAgendaRentalPayload(
      bookingId: id,
      arenaId: 'arena-$id',
      arenaName: arena,
      courtName: court,
      startAt: start,
      endAt: end,
      rawStatus: rawStatus,
      confirmedParticipants: confirmed,
      amountReais: amountReais,
      stage: stage,
      needsPayment: needsPayment,
      partnerName: partnerName,
    ),
  );
}

AthleteAgendaItem agendaPassClass(
  String id,
  DateTime start, {
  String? myMark,
  bool isTeacher = false,
  String statusLabel = 'CONFIRMADA',
}) => AthleteAgendaItem(
  id: id,
  kind: AthleteAgendaItemKind.classSession,
  startsAt: start,
  endsAt: start.add(const Duration(hours: 1)),
  title: 'Vôlei de praia · Intermediário',
  subtitle: 'Aula · CT Saque Forte',
  statusLabel: myMark == 'present' ? 'PRESENTE' : statusLabel,
  accentColor: athleteAgendaClassSessionAccent,
  classSession: AthleteAgendaClassPayload(
    sessionId: id,
    arenaName: 'CT Saque Forte',
    className: 'Vôlei de praia · Intermediário',
    teacherName: 'Renata',
    courtName: 'Quadra 2',
    isTeacher: isTeacher,
    kind: 'regular',
    myMark: myMark,
    studentCount: isTeacher ? 8 : null,
  ),
);

AthleteAgendaItem agendaPassClub(
  String id,
  DateTime start, {
  bool pendingPayment = true,
}) => AthleteAgendaItem(
  id: id,
  kind: AthleteAgendaItemKind.clubSession,
  startsAt: start,
  endsAt: start.add(const Duration(minutes: 90)),
  title: 'Clubinho das Quartas',
  subtitle: 'Clubinho · Arena Litoral',
  statusLabel: pendingPayment ? 'PAGAR PIX' : 'CONFIRMADO',
  accentColor: athleteAgendaClubSessionAccent,
  clubSession: AthleteAgendaClubSessionPayload(
    sessionId: id,
    arenaName: 'Arena Litoral',
    clubName: 'Clubinho das Quartas',
    pendingPayment: pendingPayment,
  ),
);

AthleteAgendaItem agendaPassFriendly(String id, DateTime start) =>
    AthleteAgendaItem(
      id: id,
      kind: AthleteAgendaItemKind.friendlyMatch,
      startsAt: start,
      endsAt: start.add(const Duration(hours: 1)),
      title: 'Jogo com Marina Prado',
      subtitle: 'Bora Jogar · Amistoso',
      statusLabel: 'CONFIRMADO',
      accentColor: athleteAgendaFriendlyMatchAccent,
      friendlyMatch: AthleteAgendaFriendlyMatchPayload(
        matchId: id,
        otherName: 'Marina Prado',
      ),
    );

/// Torneio de dia inteiro, de [firstDay] a [lastDay] (inclusive).
AthleteAgendaItem agendaPassTournament(
  String id,
  DateTime firstDay,
  DateTime lastDay, {
  bool isLive = false,
  bool isCompleted = false,
  String title = 'Open de Verão',
  String categoryId = 'misto-b',
}) => AthleteAgendaItem(
  id: id,
  kind: AthleteAgendaItemKind.tournament,
  startsAt: DateTime(firstDay.year, firstDay.month, firstDay.day),
  endsAt: DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59),
  title: title,
  subtitle: 'Misto B · Arena Litoral',
  statusLabel: isCompleted ? 'ENCERRADO' : (isLive ? 'AO VIVO' : 'INSCRITO'),
  accentColor: athleteAgendaTournamentAccent,
  tournament: AthleteAgendaTournamentPayload(
    tournamentId: id,
    registrationId: 'reg-$id',
    isLive: isLive,
    isCompleted: isCompleted,
    categoryId: categoryId,
    categoryLabel: 'Misto B',
  ),
);

/// Os compromissos do desenho aprovado, vistos de [now] (padrão: terça 12/01
/// às 17:20): 7 em Próximos (5 dias) e 8 no Histórico (janeiro e dezembro).
List<AthleteAgendaItem> agendaPassFixtureItems({DateTime? now}) {
  final clock = now ?? agendaPassTestNow;
  return [
    // Próximos
    agendaPassClass('aula-12', _at(12, 7), myMark: 'present'),
    agendaPassRental('reserva-12', _at(12, 19), now: clock),
    agendaPassClub('clubinho-13', _at(13, 18, 30)),
    agendaPassClass('aula-14', _at(14, 7)),
    agendaPassFriendly('bora-14', _at(14, 20)),
    agendaPassTournament('open-verao', _at(16, 0), _at(17, 0)),
    agendaPassRental('reserva-19', _at(19, 19), now: clock),
    // Histórico
    agendaPassRental(
      'reserva-09',
      _at(9, 9),
      arena: 'Arena Litoral',
      court: 'Quadra 1',
      now: clock,
    ),
    agendaPassClass('aula-07', _at(7, 7), myMark: 'present'),
    agendaPassRental('reserva-05', _at(5, 19), now: clock),
    agendaPassTournament(
      'copa-natal',
      _at(19, 0, 0, 12, 2026),
      _at(20, 0, 0, 12, 2026),
      isCompleted: true,
      title: 'Copa de Natal',
    ),
    agendaPassClass(
      'aula-17-12',
      _at(17, 7, 0, 12, 2026),
      myMark: 'absent',
      statusLabel: 'FALTA',
    ),
    agendaPassRental('reserva-15-12', _at(15, 19, 0, 12, 2026), now: clock),
    agendaPassRental(
      'reserva-10-12',
      _at(10, 20, 0, 12, 2026),
      arena: 'Arena Litoral',
      court: 'Quadra 2',
      rawStatus: 'canceled',
      now: clock,
    ),
    agendaPassRental('reserva-08-12', _at(8, 19, 0, 12, 2026), now: clock),
  ];
}

/// Tela de celular com as margens do aparelho (entalhe e barra de gestos).
void setAgendaPassSurface(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  const insets = FakeViewPadding(top: 50, bottom: 34);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Monta [child] com o tema e a escala de texto do app. [overrides] são os
/// providers do cenário.
Future<void> pumpAgendaPassHost(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.dark,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (_, app) => AppTextScale(child: app ?? const SizedBox()),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
}

/// Grava a tela em `$AGENDA_PASS_SHOTS/<name>.png`, para comparar a olho com
/// o desenho.
Future<void> saveAgendaPassShot(WidgetTester tester, String name) async {
  if (agendaPassShotsDir == null) return;
  await tester.pump(const Duration(milliseconds: 400));
  await saveAgendaPassShotNow(tester, name);
}

/// O quadro que está na tela, sem deixar o tempo andar: para o meio de uma
/// animação.
Future<void> saveAgendaPassShotNow(WidgetTester tester, String name) async {
  final dir = agendaPassShotsDir;
  if (dir == null) return;
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  if (layer is! OffsetLayer) return;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    if (bytes != null) {
      await File('$dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
