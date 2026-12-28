import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

import 'class_ticket_fixtures.dart';
import 'class_ticket_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `CLASS_TICKET_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpClassTicketTests);

  void shot(
    String name, {
    required ClassAgendaEntry entry,
    required DateTime now,
    LessonPlanView? plan,
    List<ClassMakeupCredit> credits = const [],
    bool turned = false,
    Size size = ticketPhone,
    EdgeInsets safeArea = ticketPhoneSafe,
    Brightness brightness = Brightness.dark,
    double textScale = 1,
  }) {
    testWidgets(name, skip: classTicketShotsDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      await pumpClassTicket(
        tester,
        entry: entry,
        now: now,
        server: FakeClassTicketServer(entry, credits: credits),
        plan: plan,
        size: size,
        safeArea: safeArea,
        brightness: brightness,
        textScale: textScale,
      );
      if (turned) {
        final back = plan?.feedback == null ? 'plano' : 'feedback';
        await tester.tap(find.bySemanticsLabel('Ver $back no verso'));
      }
      await saveClassTicketShot(tester, name);
      debugDisableShadows = true;
      expect(tester.takeException(), isNull);
    });
  }

  final asked = ticketEntry();
  final going = ticketEntry(rsvp: 'going');
  final away = ticketEntry(rsvp: 'not_going', mark: 'excused');
  final canceled = ticketEntry(status: 'canceled');
  final done = ticketEntry(
    rsvp: 'going',
    checkedIn: true,
    mark: 'present',
    status: 'completed',
  );
  final plan = ticketPlan();
  final feedback = ticketPlan(feedback: true);

  shot('01-antes', entry: asked, now: ticketBefore, plan: plan);
  shot('02-vou', entry: going, now: ticketBefore, plan: plan);
  shot(
    '03-nao-vou-com-credito',
    entry: away,
    now: ticketBefore,
    plan: plan,
    credits: const [ticketCredit],
  );
  shot(
    '04-nao-vou-em-cima-da-hora',
    entry: ticketEntry(rsvp: 'not_going'),
    now: ticketLateNotice,
    plan: plan,
  );
  shot('05-check-in-aberto', entry: going, now: ticketCheckIn, plan: plan);
  shot(
    '06-check-in-feito',
    entry: ticketEntry(rsvp: 'going', checkedIn: true, mark: 'present'),
    now: ticketCheckIn,
    plan: plan,
  );
  shot('07-depois', entry: done, now: ticketAfter, plan: feedback);
  shot(
    '08-depois-com-falta',
    entry: ticketEntry(mark: 'absent', status: 'completed'),
    now: ticketAfter,
    plan: plan,
  );
  shot('09-cancelada', entry: canceled, now: ticketBefore, plan: plan);
  shot('10-sem-plano', entry: asked, now: ticketBefore);
  shot(
    '11-verso-antes',
    entry: asked,
    now: ticketBefore,
    plan: plan,
    turned: true,
  );
  shot(
    '12-verso-depois',
    entry: done,
    now: ticketAfter,
    plan: feedback,
    turned: true,
  );
  shot(
    '13-sem-esporte-nem-professor',
    entry: ticketEntry(sport: null, teacherName: ''),
    now: ticketBefore,
    plan: plan,
  );

  for (final (name, entry, now, view) in [
    ('antes', asked, ticketBefore, plan),
    ('check-in', going, ticketCheckIn, plan),
    ('depois', done, ticketAfter, feedback),
    ('nao-vou', away, ticketBefore, plan),
    ('cancelada', canceled, ticketBefore, plan),
  ]) {
    shot(
      '20-claro-$name',
      entry: entry,
      now: now,
      plan: view,
      brightness: Brightness.light,
      credits: const [ticketCredit],
    );
    shot(
      '30-baixa-$name',
      entry: entry,
      now: now,
      plan: view,
      size: const Size(375, 667),
      safeArea: const EdgeInsets.only(top: 20),
      credits: const [ticketCredit],
    );
  }
  shot(
    '21-claro-verso-antes',
    entry: asked,
    now: ticketBefore,
    plan: plan,
    turned: true,
    brightness: Brightness.light,
  );
  shot(
    '22-claro-verso-depois',
    entry: done,
    now: ticketAfter,
    plan: feedback,
    turned: true,
    brightness: Brightness.light,
  );
  shot(
    '31-baixa-verso-antes',
    entry: asked,
    now: ticketBefore,
    plan: plan,
    turned: true,
    size: const Size(375, 667),
    safeArea: const EdgeInsets.only(top: 20),
  );
  shot(
    '40-fonte-grande',
    entry: going,
    now: ticketCheckIn,
    plan: plan,
    textScale: 1.6,
  );
  shot(
    '41-android-estreito',
    entry: asked,
    now: ticketBefore,
    plan: plan,
    size: const Size(360, 800),
    safeArea: const EdgeInsets.only(top: 24),
  );
  shot(
    '42-tablet',
    entry: asked,
    now: ticketBefore,
    plan: plan,
    size: const Size(1024, 1366),
    safeArea: const EdgeInsets.only(top: 24, bottom: 20),
  );
}
