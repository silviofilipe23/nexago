import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/messages/domain/messages.dart';
import 'package:nexago_app/features/messages/presentation/messages_widgets.dart';
import 'package:nexago_app/features/messages/presentation/widgets/roda_conversation.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

import '../professor_links/professor_links_test_support.dart'
    show loadProfessorLinksFonts;
import '../professor_mode/professor_availability_test_support.dart'
    show FakeProfessorAvailabilityRepository;
import '../professor_mode/professor_students_test_support.dart'
    show settleProfessorStudents;
import 'messages_test_support.dart'
    show FakeMessagesRepository, directConv, msg, pumpMessagesApp;
import 'roda_test_support.dart';

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_k(key));
  await settleProfessorStudents(tester, 24);
}

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(_k('composer-field'), text);
  await tester.pump();
}

/// Servidor que só responde quando o teste manda.
class _SlowRepository extends FakeMessagesRepository {
  _SlowRepository()
      : super(
          conversations: rodaConversations(),
          messages: {brunoId: brunoMessages()},
        );
  final answer = Completer<void>();

  @override
  Future<String> send(String conversationId, String text) async {
    final id = await super.send(conversationId, text);
    await answer.future;
    return id;
  }
}

class _FlakyMessages extends FakeMessagesRepository {
  _FlakyMessages()
      : super(
          conversations: rodaConversations(),
          messages: {brunoId: brunoMessages()},
        );
  bool fail = true;

  @override
  Stream<List<ChatMessage>> watchMessages(String id) =>
      fail ? Stream.error(Exception('sem rede')) : super.watchMessages(id);
}

void main() {
  setUpAll(loadProfessorLinksFonts);
  final path = conversationPath(brunoId);

  testWidgets('cabeçalho, faixa da particular e mensagens', (tester) async {
    final repo = rodaRepo();
    await pumpRoda(tester, messages: repo, location: path);
    expect(repo.reads, contains(brunoId));
    expect(find.byType(RodaConversation), findsOneWidget);
    expect(find.text('Bruno Almeida'), findsOneWidget);
    expect(find.text('Particular · mudança pedida'), findsOneWidget);
    expect(
      find.descendant(
          of: _k('chat-actions'), matching: find.text('Sáb, 14 mar · 09:00')),
      findsOneWidget,
    );
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('17:32'), findsOneWidget);
  });

  testWidgets('sem particular não há faixa', (tester) async {
    await pumpRoda(tester,
        location: path, availability: FakeProfessorAvailabilityRepository());
    expect(_k('chat-actions'), findsNothing);
  });

  testWidgets('enviar só acende com texto; a bolha aparece e o campo limpa', (
    tester,
  ) async {
    final repo = _SlowRepository();
    await pumpRoda(tester, messages: repo, location: path);
    await _tap(tester, 'composer-send');
    await _write(tester, '   ');
    await _tap(tester, 'composer-send');
    expect(repo.sent, isEmpty);

    await _write(tester, 'Combinado!');
    await _tap(tester, 'composer-send');
    expect(repo.sent.single, (conversationId: brunoId, text: 'Combinado!'));
    expect(find.text('Combinado!'), findsOneWidget);
    expect(find.text('enviando…'), findsOneWidget);
    expect(tester.widget<TextField>(_k('composer-field')).controller!.text,
        isEmpty);

    // Voltou do servidor: uma bolha só, com a hora.
    repo.messages[brunoId] = [
      ...brunoMessages(),
      msg('m5', leo, 'Combinado!', at: rodaNow),
    ];
    repo.answer.complete();
    repo.emit();
    await settleProfessorStudents(tester);
    expect(find.text('Combinado!'), findsOneWidget);
    expect(find.text('enviando…'), findsNothing);
  });

  testWidgets('falha ao enviar devolve o texto', (tester) async {
    final repo = rodaRepo()..sendError = 'Sem conexão';
    await pumpRoda(tester, messages: repo, location: path);
    await _write(tester, 'Oi');
    await _tap(tester, 'composer-send');
    expect(find.text('Sem conexão'), findsOneWidget);
    expect(tester.widget<TextField>(_k('composer-field')).controller!.text,
        'Oi');
  });

  for (final (key, accept, status, label) in const [
    ('accept', true, LessonRescheduleStatus.accepted, 'Remarcada'),
    ('decline', false, LessonRescheduleStatus.declined, 'Recusada'),
  ]) {
    testWidgets('remarcação: $label sem mudar a altura do cartão', (
      tester,
    ) async {
      final repo = rodaRepo();
      final availability =
          FakeProfessorAvailabilityRepository(lessons: [rodaLesson()]);
      await pumpRoda(tester,
          messages: repo, availability: availability, location: path);
      final before = tester.getSize(_k('reschedule-card-c1'));
      await _tap(tester, 'reschedule-$key-c1');
      expect(availability.rescheduleResponses, hasLength(1));
      expect(availability.rescheduleResponses.single.toString(),
          contains('$accept'));

      repo.messages[brunoId] = brunoMessages(status);
      repo.emit();
      await settleProfessorStudents(tester, 24);
      expect(
        find.descendant(
            of: _k('reschedule-status-c1'), matching: find.text(label)),
        findsOneWidget,
      );
      expect(_k('reschedule-accept-c1'), findsNothing);
      expect(tester.getSize(_k('reschedule-card-c1')), before);
    });
  }

  testWidgets('aceita: a faixa mostra o novo horário', (tester) async {
    await pumpRoda(
      tester,
      location: path,
      availability: FakeProfessorAvailabilityRepository(
          lessons: [rodaLesson(reschedule: LessonRescheduleStatus.accepted)]),
    );
    expect(find.text('Particular remarcada'), findsOneWidget);
    expect(
      find.descendant(
          of: _k('chat-actions'), matching: find.text('Dom, 15 mar · 10:00')),
      findsOneWidget,
    );
  });

  testWidgets('encerrada: avisa e tira o compositor', (tester) async {
    await pumpRoda(tester, location: conversationPath(closedId));
    expect(_k('conversation-closed'), findsOneWidget);
    expect(_k('composer-field'), findsNothing);
    expect(find.text('Professor · encerrada'), findsOneWidget);
  });

  testWidgets('avatar encolhe no histórico e ao digitar', (tester) async {
    await pumpRoda(tester, location: path);
    double size() =>
        tester.getSize(_k('conversation-avatar-$brunoId')).width;
    expect(size(), 88);
    await tester.drag(_k('conversation-messages'), const Offset(0, 300));
    await settleProfessorStudents(tester);
    expect(size(), 44);
    await _tap(tester, 'composer-field');
    expect(size(), 44);
  });

  testWidgets('teclado aberto: compositor acima dele', (tester) async {
    await pumpRoda(tester, location: path);
    await _tap(tester, 'composer-field');
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    addTearDown(tester.view.resetViewInsets);
    await settleProfessorStudents(tester, 24);
    expect(tester.getRect(_k('composer-field')).bottom,
        lessThanOrEqualTo(844 - 336));
    expect(tester.takeException(), isNull);
  });

  testWidgets('conversa que não existe, vazia e erro com nova tentativa', (
    tester,
  ) async {
    final repo = _FlakyMessages();
    final router = await pumpRoda(tester, messages: repo, location: path);
    expect(_k('conversation-error'), findsOneWidget);
    repo.fail = false;
    await _tap(tester, 'conversation-retry');
    expect(_k('message-m4'), findsOneWidget);

    router.go(conversationPath(carlaId));
    await settleProfessorStudents(tester, 24);
    expect(_k('conversation-empty'), findsOneWidget);

    router.go(conversationPath('nada'));
    await settleProfessorStudents(tester, 24);
    expect(find.text('Esta conversa não está disponível para você.'),
        findsOneWidget);
  });

  testWidgets('professor segue com a conversa de antes', (tester) async {
    await pumpMessagesApp(
      tester,
      messages: FakeMessagesRepository(
        conversations: [directConv()],
        messages: {
          'd_prof-1_ath-1': [msg('m1', 'ath-1', 'Oi, prof')],
        },
      ),
      location: '/professor/mensagens/d_prof-1_ath-1',
    );
    expect(find.byType(RodaConversation), findsNothing);
    expect(find.byType(ChatBubble), findsOneWidget);
    expect(_k('composer-field'), findsOneWidget);
  });

  for (final (size, scale) in const [
    (Size(375, 667), 1.0),
    (Size(320, 568), 1.0),
    (Size(375, 667), 1.3),
    (Size(320, 568), 1.3),
    (Size(390, 844), 2.0),
    (Size(844, 390), 1.0),
    (Size(820, 1180), 1.0),
  ]) {
    for (final light in [false, true]) {
      testWidgets(
          'sem estouro em ${size.width}×${size.height}, texto $scale, '
          '${light ? 'claro' : 'escuro'}', (tester) async {
        for (final id in [brunoId, closedId]) {
          await pumpRoda(tester,
              location: conversationPath(id),
              size: size,
              textScale: scale,
              light: light);
          await tester.drag(_k('conversation-messages'), const Offset(0, 250));
          await settleProfessorStudents(tester);
          expect(tester.takeException(), isNull, reason: id);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }
}
