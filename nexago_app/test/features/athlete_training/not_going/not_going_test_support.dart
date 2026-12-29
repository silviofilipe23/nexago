import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';

import '../../athlete/class_ticket/class_ticket_fixtures.dart';
import '../../athlete/class_ticket/class_ticket_test_support.dart';

/// Pasta das capturas: `NOT_GOING_SHOTS=/caminho flutter test <arquivo>`.
/// Sem a variável, os testes de captura são pulados.
final notGoingShotsDir = Platform.environment['NOT_GOING_SHOTS'];

const grantedOutcome = ClassRsvpResult(
  credit: 'granted',
  creditId: 'cr1',
  expiresOn: '2027-01-27',
);

/// Responde com [outcome] e guarda o que a folha mandou.
class FakeNotGoingServer extends FakeClassTicketServer {
  FakeNotGoingServer(super.entry, {this.outcome = grantedOutcome});

  final ClassRsvpResult outcome;
  late final bool isExtra = switch (entry?.kind) {
    'makeup' || 'trial' => true,
    _ => false,
  };
  final sent = <({String? reason, String? message})>[];

  /// Com ela, a resposta espera.
  Completer<void>? gate;

  /// Uma falha que não é a do repositório.
  Exception? crash;

  @override
  Future<ClassRsvpResult> respond({
    required String sessionId,
    required bool going,
    String? reason,
    String? message,
  }) async {
    sent.add((reason: reason, message: message));
    await gate?.future;
    final error = failure ?? crash;
    if (error != null) throw error;
    // No encaixe, o servidor tira o aluno da aula: ela some da agenda.
    entry = isExtra
        ? null
        : ticketEntry(
            rsvp: 'not_going',
            mark: outcome.credit == 'late' ? null : 'excused',
          );
    credits = outcome.granted ? const [ticketCredit] : const [];
    return outcome;
  }
}

AthleteProfile notGoingAthlete(String name) =>
    AthleteProfile(id: 'me', name: name, sport: '', level: '', city: '');

Finder notGoingKey(String id) => find.byKey(Key('training-not-going-$id'));

/// Abre o detalhe da aula e, nele, a folha.
Future<FakeNotGoingServer> openNotGoingSheet(
  WidgetTester tester, {
  ClassAgendaEntry? entry,
  DateTime? now,
  ClassRsvpResult outcome = grantedOutcome,
  String athlete = 'Bia Martins',
  Size size = ticketPhone,
  EdgeInsets safeArea = ticketPhoneSafe,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool still = true,
  DateTime Function()? clock,
}) async {
  final lesson = entry ?? ticketEntry();
  final server = FakeNotGoingServer(lesson, outcome: outcome);
  tester.view.viewPadding = FakeViewPadding(
    top: safeArea.top,
    bottom: safeArea.bottom,
  );
  await pumpClassTicket(
    tester,
    entry: lesson,
    now: now ?? ticketBefore,
    server: server,
    plan: ticketPlan(),
    size: size,
    safeArea: safeArea,
    brightness: brightness,
    textScale: textScale,
    still: still,
    clock: clock,
    athlete: notGoingAthlete(athlete),
  );
  final open = find.text('Não vou');
  await tester.ensureVisible(open);
  await tester.pump();
  await tester.tap(open);
  await settleTicket(tester);
  expect(notGoingKey('sheet'), findsOneWidget);
  return server;
}

Future<void> tapNotGoing(WidgetTester tester, String id) async {
  await tester.tap(notGoingKey(id));
  await settleTicket(tester);
}

/// Sobe o teclado de [height] por baixo da folha.
Future<void> raiseKeyboard(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  await settleTicket(tester);
}
