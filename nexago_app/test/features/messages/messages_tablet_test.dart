import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/messages/presentation/conversation_page.dart';

import '../professor_mode/professor_students_test_support.dart';
import 'messages_test_support.dart';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settleProfessorStudents(tester);
}

void main() {
  FakeMessagesRepository repo() => FakeMessagesRepository(
        conversations: [directConv(), classConv()],
        messages: {
          'd_prof-1_ath-1': [msg('m1', 'ath-1', 'Consigo pagar hoje à noite')],
          'c_c1': [msg('m2', 'ath-2', 'Chego 5 min atrasada!')],
        },
      );

  group('Mensagens no tablet (lista + detalhe)', () {
    testWidgets('deitado: a conversa abre ao lado e a lista continua', (
      tester,
    ) async {
      final messages = repo();
      final router = await pumpMessagesApp(
        tester,
        messages: messages,
        location: AppRoutes.professorMessages,
        size: const Size(1366, 1024),
      );

      expect(
        find.byKey(const Key('messages-detail-empty')),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const Key('conversation-c_c1')));

      // A lista segue na tela e a rota não mudou: nada foi empilhado.
      expect(find.byKey(const Key('messages-search')), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        AppRoutes.professorMessages,
      );
      final pane = find.byType(ConversationPage);
      expect(pane, findsOneWidget);
      expect(
        find.descendant(
          of: pane,
          matching: find.text('Chego 5 min atrasada!'),
        ),
        findsOneWidget,
      );
      // Sem "voltar" no painel: a lista está ao lado.
      expect(
        find.descendant(of: pane, matching: find.bySemanticsLabel('Voltar')),
        findsNothing,
      );
      expect(messages.reads, contains('c_c1'));

      // Trocar de conversa troca o painel.
      await _tap(tester, find.byKey(const Key('conversation-d_prof-1_ath-1')));
      expect(
        find.descendant(
          of: find.byType(ConversationPage),
          matching: find.text('Consigo pagar hoje à noite'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('no celular a conversa continua empilhando por cima', (
      tester,
    ) async {
      await pumpMessagesApp(
        tester,
        messages: repo(),
        location: AppRoutes.professorMessages,
        size: const Size(390, 844),
      );

      expect(find.byKey(const Key('messages-detail-empty')), findsNothing);
      await _tap(tester, find.byKey(const Key('conversation-c_c1')));

      // Abriu a conversa em tela cheia, por cima da caixa de entrada.
      expect(find.byType(ConversationPage), findsOneWidget);
      expect(find.bySemanticsLabel('Voltar'), findsWidgets);
      expect(find.byKey(const Key('messages-search')), findsNothing);
    });
  });
}
