import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';
import 'package:nexago_app/features/class_directory/presentation/class_trial_booking_page.dart';

import 'class_provider_palco_test_support.dart';

/// Os dados do desenho "Folha": segunda-feira, 28/12/2026, atleta
/// intermediário.
const trialToday = '2026-12-28';

ClassTrialOption trialOption(
  String id,
  String classId,
  String date,
  String start, {
  String end = '',
  String name = 'Turma',
  String level = '',
  String teacher = '',
  String place = '',
  int spots = 2,
}) =>
    ClassTrialOption(
      sessionId: id,
      classId: classId,
      className: name,
      date: date,
      startTime: start,
      endTime: end,
      level: level,
      teacherName: teacher,
      place: place,
      spotsLeft: spots,
    );

/// Aula de uma das turmas da Arena CFC; o id é "mmdd-turma".
ClassTrialOption trialCfcOption(String date, String classId, int spots) {
  final (name, level, teacher, place, start, end) = switch (classId) {
    't1' => (
        'Vôlei Iniciante',
        'iniciante',
        'Carla Souza',
        'Quadra 1',
        '18:00',
        '19:00',
      ),
    't2' => (
        'Vôlei Intermediário A',
        'intermediario',
        'Bruno Lima',
        'Quadra 2',
        '19:00',
        '20:30',
      ),
    _ => (
        'Vôlei Avançado',
        'avancado',
        'Bruno Lima',
        'Quadra 2',
        '20:00',
        '21:30',
      ),
  };
  return trialOption(
    '${date.substring(5).replaceAll('-', '')}-$classId',
    classId,
    date,
    start,
    end: end,
    name: name,
    level: level,
    teacher: teacher,
    place: place,
    spots: spots,
  );
}

final List<ClassTrialOption> trialCfcOptions = [
  trialCfcOption('2026-12-28', 't2', 3),
  trialCfcOption('2026-12-29', 't1', 5),
  trialCfcOption('2026-12-31', 't1', 5),
  trialCfcOption('2026-12-31', 't4', 1),
  trialCfcOption('2027-01-04', 't2', 2),
  trialCfcOption('2027-01-05', 't1', 5),
  trialCfcOption('2027-01-07', 't1', 4),
  trialCfcOption('2027-01-08', 't2', 3),
  trialCfcOption('2027-01-11', 't2', 3),
  trialCfcOption('2027-01-12', 't1', 5),
  trialCfcOption('2027-01-14', 't1', 5),
  trialCfcOption('2027-01-14', 't4', 1),
  trialCfcOption('2027-01-15', 't2', 3),
  trialCfcOption('2027-01-18', 't2', 3),
];

final ClassProviderDetail trialCfc = palcoCfc();

/// CT Areia Norte do desenho: pedido feito, aguardando o centro.
const ClassProviderDetail trialCt = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'norte',
  name: 'CT Areia Norte',
  city: 'Porto Alegre',
  state: 'RS',
  sports: ['Vôlei de praia'],
  contactPhone: '51977770000',
  trial: DirectoryTrial(note: 'Traga água e chegue com 10 minutos de folga.'),
  classes: [
    DirectoryClass(
      classId: 'c1',
      name: 'Funcional na areia',
      level: 'Todos os níveis',
      weekdays: [3],
      startTime: '07:00',
      endTime: '08:00',
      professorName: 'Duda Reis',
      place: 'Unidade Moinhos',
      capacity: 12,
      taken: 8,
    ),
  ],
  places: [
    DirectoryPlace(
      name: 'Unidade Moinhos',
      address: 'Rua Dona Laura, 320 · Moinhos de Vento',
      distanceKm: 2.4,
    ),
  ],
);

final ClassTrialOption trialCtBooked = trialOption(
  'ct-3012',
  'c1',
  '2026-12-30',
  '07:00',
  end: '08:00',
  name: 'Funcional na areia',
  level: 'Todos os níveis',
  teacher: 'Duda Reis',
  place: 'Unidade Moinhos',
  spots: 0,
);

/// O pior caso de nome e endereço, num CT com experimental paga.
const ClassProviderDetail palcoLongTrial = ClassProviderDetail(
  kind: ClassProviderKind.center,
  id: 'longo',
  name: 'Centro de Treinamento Elevação Beach Sports do Litoral Norte',
  city: 'São José do Vale do Rio Preto',
  contactPhone: '51977770000',
  trial: DirectoryTrial(
    priceReais: 149.9,
    note: 'Chegue 20 minutos antes para a avaliação física e traga toalha, '
        'água, protetor solar e um documento com foto.',
  ),
  places: [
    DirectoryPlace(
      name: 'Quadra central coberta',
      address: 'Avenida Governador Doutor Leonel de Moura Brizola, 12500, '
          'pavilhão 3 · Balneário dos Açores',
      distanceKm: 128.4,
    ),
  ],
);

/// Servidor de mentira da experimental: [data] é a resposta de agora; depois
/// de agendar ou desmarcar vale a de [afterBooking] ou [afterCancel].
class FakeTrialRepository implements ClassDirectoryRepository {
  FakeTrialRepository(this.data);

  ClassTrialOptions data;
  ClassTrialOptions? afterBooking;
  ClassTrialOptions? afterCancel;

  Object? loadError;
  Object? bookError;
  Object? cancelError;

  /// Seguram a resposta até completar: agendar, desmarcar e carregar a lista.
  Completer<void>? gate;
  Completer<void>? cancelGate;
  Completer<void>? reload;

  int loads = 0;
  final booked = <String>[];
  final canceled = <String>[];

  @override
  Future<ClassTrialOptions> trialOptions(
    ClassProviderKind kind,
    String id,
  ) async {
    loads++;
    await reload?.future;
    if (loadError case final error?) throw error;
    return data;
  }

  Future<void> _book(String what) async {
    await gate?.future;
    if (bookError case final error?) throw error;
    booked.add(what);
    data = afterBooking ?? data;
  }

  @override
  Future<void> bookArenaTrial(String sessionId) => _book(sessionId);

  @override
  Future<void> bookCenterTrial(String centerId, String sessionId) =>
      _book('$centerId/$sessionId');

  @override
  Future<void> cancelCenterTrial(String centerId, String bookingId) async {
    await cancelGate?.future;
    if (cancelError case final error?) throw error;
    canceled.add('$centerId/$bookingId');
    data = afterCancel ?? data;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Abre o detalhe do local e, por cima, a folha da experimental.
Future<FakeTrialRepository> pumpTrial(
  WidgetTester tester, {
  ClassProviderDetail? detail,
  ClassTrialOptions? data,
  FakeTrialRepository? repo,
  String? classId,
  String? level = 'intermediario',
  Brightness brightness = Brightness.dark,
  Size size = const Size(390, 844),
  EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
  double textScale = 1,
  bool still = false,
}) async {
  final d = detail ?? trialCfc;
  final fake = repo ??
      FakeTrialRepository(
        data ?? ClassTrialOptions(bookInApp: true, options: trialCfcOptions),
      );
  await pumpPalco(
    tester,
    detail: d,
    level: level,
    brightness: brightness,
    size: size,
    safeArea: safeArea,
    textScale: textScale,
    still: still,
    trials: fake,
  );
  await openTrial(tester, detail: d, classId: classId);
  return fake;
}

/// Abre a folha sobre o detalhe que já está na tela.
Future<void> openTrial(
  WidgetTester tester, {
  ClassProviderDetail? detail,
  String? classId,
}) async {
  final page = tester.element(find.byKey(const Key('class-provider-detail')));
  unawaited(
    openClassTrialBooking(page, detail ?? trialCfc, classId: classId),
  );
  await settlePalco(tester);
}

/// Anota os links abertos fora do app.
List<String> recordOpenedUrls(WidgetTester tester) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final opened = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') {
        opened.add((call.arguments as Map<Object?, Object?>)['url']! as String);
      }
      return true;
    });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return opened;
}

const trialSurfaceKey = Key('class-trial-surface');
const trialSheetKey = Key('class-trial-booking');

/// O detalhe atrás também diz "Experimental grátis".
final trialFreeTitle = find.descendant(
  of: find.byKey(trialSheetKey),
  matching: find.text('Experimental grátis'),
);
const trialSubmitKey = Key('class-trial-submit');
const trialBookedKey = Key('class-trial-booked');
const trialCancelKey = Key('class-trial-cancel');
const trialConfirmCancelKey = Key('class-trial-cancel-confirm');

/// Só existe quando a área que rola tem algo escondido embaixo.
final trialScrollFade = find.descendant(
  of: find.byKey(trialSheetKey),
  matching: find.byKey(const Key('class-trial-scroll-fade')),
);

Key trialDayKey(String date) => Key('class-trial-day-$date');
Key trialOptionKey(String id) => Key('class-trial-option-$id');

ClassTrialOptions trialOpen(
  List<ClassTrialOption> options, {
  bool bookInApp = true,
}) =>
    ClassTrialOptions(bookInApp: bookInApp, options: options);

ClassTrialOptions trialBooked(
  ClassTrialOption option, {
  String status = 'confirmed',
  String? bookingId,
}) =>
    ClassTrialOptions(
      bookInApp: true,
      booked: option,
      bookedStatus: status,
      bookingId: bookingId,
    );

/// Toca e espera a folha assentar.
Future<void> tap(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await settlePalco(tester);
}

SemanticsData semanticsOf(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

void expectEnabled(WidgetTester tester, String label, {bool on = true}) {
  expect(
    semanticsOf(tester, label).hasAction(SemanticsAction.tap),
    on,
    reason: label,
  );
}
