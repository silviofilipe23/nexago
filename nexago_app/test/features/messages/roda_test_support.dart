import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart'
    show athleteTrainingCentersProvider;
import 'package:nexago_app/features/athlete_training/domain/training_center.dart'
    show TrainingCenterLink;
import 'package:nexago_app/features/messages/domain/messages.dart';
import 'package:nexago_app/features/messages/infrastructure/messages_repository.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';
import 'package:nexago_app/features/professor_mode/infrastructure/professor_availability_repository.dart';

import '../professor_mode/professor_availability_test_support.dart'
    show FakeProfessorAvailabilityRepository, privateLesson;
import '../professor_mode/professor_students_test_support.dart'
    show settleProfessorStudents;
import 'messages_test_support.dart' show FakeMessagesRepository, messagesRoutes;

/// Apoio dos testes do atleta ("Roda"): os mesmos dados do desenho aprovado.
/// Léo é o aluno; agora = Qui 12/03/2026 17:40 (parede SP).
const leo = 'leo';
final rodaNow = marchAt(12, 17, 40);

/// Instante de um horário de parede de março de 2026 em SP (UTC-3).
DateTime marchAt(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 3, day, hour + 3, minute);

final lessonBefore = marchAt(14, 9);
final lessonAfter = marchAt(15, 10);

const brunoId = 'd_bruno_leo';
const classId = 'c_inter';
const centerDeskId = 'cd_areia_leo';
const arenaId = 's_beira_ana_leo';
const carlaId = 'd_carla_leo';
const advancedId = 'c_avancado';
const closedId = 'd_rafael_leo';

Conversation _direct(
  String id,
  String professorUid,
  String name,
  String text,
  DateTime at, {
  int unread = 0,
  bool closed = false,
}) =>
    Conversation(
      id: id,
      kind: ConversationKind.direct,
      professorUid: professorUid,
      athleteUid: leo,
      memberIds: [professorUid, leo],
      memberNames: {professorUid: name, leo: 'Léo'},
      lastMessage: ConversationPreview(text: text, senderUid: professorUid),
      lastAt: at,
      unread: {leo: unread},
      closed: closed,
    );

Conversation _group(
  String id,
  String title,
  String arena,
  int students,
  String from,
  String text,
  DateTime at, {
  int unread = 0,
}) =>
    Conversation(
      id: id,
      kind: ConversationKind.classGroup,
      professorUid: 'bruno',
      classId: id.substring(2),
      arenaName: arena,
      title: title,
      memberIds: ['bruno', leo, for (var i = 1; i < students; i++) 'a$i'],
      memberNames: {'bruno': 'Bruno Almeida', leo: 'Léo', 'a1': from},
      lastMessage:
          ConversationPreview(text: text, senderUid: 'a1', senderName: from),
      lastAt: at,
      unread: {leo: unread},
    );

/// A caixa do desenho, de propósito fora de ordem.
List<Conversation> rodaConversations() => [
      _direct(closedId, 'rafael', 'Rafael Teixeira', 'Obrigado pelas aulas!',
          DateTime.utc(2026, 2, 20, 18),
          closed: true),
      _direct(carlaId, 'carla', 'Carla Menezes',
          'Boa! O vídeo do saque ficou ótimo.', marchAt(9, 11)),
      _direct(brunoId, 'bruno', 'Bruno Almeida',
          'Se topar, consegue chegar 10 min antes pra aquecer?',
          marchAt(12, 17, 32),
          unread: 2),
      _group(advancedId, 'Avançado · Sáb 8h', 'CT Areia Viva', 6, 'Paulo Reis',
          'Treino mantido, quadra 3.', marchAt(5, 9)),
      Conversation(
        id: arenaId,
        kind: ConversationKind.arenaStudent,
        professorUid: 'ana',
        athleteUid: leo,
        arenaId: 'beira',
        arenaName: 'Arena Beira-Mar',
        title: 'Arena Beira-Mar',
        memberIds: const ['ana', leo],
        memberNames: const {'ana': 'Ana Souza', leo: 'Léo'},
        lastMessage: const ConversationPreview(
          text: 'Sua mensalidade de março vence dia 15.',
          senderUid: 'ana',
        ),
        lastAt: marchAt(10, 10),
      ),
      Conversation(
        id: centerDeskId,
        kind: ConversationKind.centerDesk,
        professorUid: '',
        athleteUid: leo,
        centerId: 'areia',
        studentId: leo,
        title: 'CT Areia Viva',
        memberIds: const [leo, 'recepcao'],
        memberNames: const {leo: 'Léo', 'recepcao': 'Recepção'},
        lastMessage: const ConversationPreview(
          text: 'Posso trocar para o horário das 7h?',
          senderUid: leo,
        ),
        lastAt: marchAt(11, 19),
      ),
      _group(classId, 'Intermediário · Ter e Qui 19h', 'Arena Beira-Mar', 8,
          'Marina Teles', 'Alguém leva a bola extra hoje?',
          marchAt(12, 16, 58),
          unread: 5),
    ];

ChatMessage _msg(String id, String from, String text, DateTime at,
        [ChatMessageCard? card]) =>
    ChatMessage(
      id: id,
      senderUid: from,
      senderName: '',
      text: text,
      createdAt: at,
      card: card,
    );

RescheduleCard rodaCard(LessonRescheduleStatus status) => RescheduleCard(
      lessonId: 'pl1',
      status: status,
      requestedBy: 'bruno',
      fromStartAt: lessonBefore,
      toStartAt: lessonAfter,
    );

/// A conversa do desenho. [card] nulo = sem o cartão (a encerrada).
List<ChatMessage> brunoMessages([
  LessonRescheduleStatus? card = LessonRescheduleStatus.pending,
]) =>
    [
      _msg('m1', 'bruno', 'Boa, Léo! Evoluiu muito no saque hoje.',
          marchAt(11, 18, 5)),
      _msg('m2', leo, 'Valeu, prof! Sábado mantido às 9h?',
          marchAt(11, 18, 12)),
      _msg('m3', 'bruno', 'Sábado vou precisar mexer no horário, tudo bem?',
          marchAt(12, 17, 28)),
      if (card != null)
        _msg('c1', 'bruno', 'Pedido de remarcação', marchAt(12, 17, 30),
            rodaCard(card)),
      _msg('m4', 'bruno', 'Se topar, consegue chegar 10 min antes pra aquecer?',
          marchAt(12, 17, 32)),
    ];

/// Particular com o Bruno, com o pedido de Sáb 09:00 → Dom 10:00.
PrivateLesson rodaLesson({
  LessonRescheduleStatus? reschedule = LessonRescheduleStatus.pending,
}) =>
    privateLesson(
      professorUid: 'bruno',
      professorName: 'Bruno Almeida',
      athleteId: leo,
      athleteName: 'Léo',
      startAt: reschedule == LessonRescheduleStatus.accepted
          ? lessonAfter
          : lessonBefore,
      reschedule: reschedule == null
          ? null
          : {
              'requestedBy': 'bruno',
              'startAt': lessonAfter,
              'endAt': lessonAfter.add(const Duration(hours: 1)),
              'status': reschedule.name,
              'messageId': 'c1',
              'conversationId': brunoId,
            },
    );

FakeMessagesRepository rodaRepo({List<Conversation>? conversations}) =>
    FakeMessagesRepository(
      conversations: conversations ?? rodaConversations(),
      messages: {
        brunoId: brunoMessages(),
        closedId: brunoMessages(null),
      },
      professors: const [
        MyProfessor(professorUid: 'bruno', name: 'Bruno Almeida'),
        MyProfessor(professorUid: 'carla', name: 'Carla Menezes'),
      ],
    );

const rodaCenter = TrainingCenterLink(centerId: 'areia', name: 'CT Areia Viva');

/// App com as rotas de mensagens. [textScale], [theme] e [keyboard] cobrem o
/// que `pumpMessagesApp` não varia.
Future<GoRouter> pumpRoda(
  WidgetTester tester, {
  MessagesRepository? messages,
  FakeProfessorAvailabilityRepository? availability,
  String location = AppRoutes.athleteMessages,
  List<TrainingCenterLink> centers = const [rodaCenter],
  Size size = const Size(390, 844),
  double textScale = 1,
  double pixelRatio = 1,
  EdgeInsets padding = EdgeInsets.zero,
  bool light = false,
  bool reducedMotion = false,
}) async {
  FakeViewPadding view(EdgeInsets e) => FakeViewPadding(
        top: e.top * pixelRatio,
        bottom: e.bottom * pixelRatio,
      );
  tester.view
    ..devicePixelRatio = pixelRatio
    ..physicalSize = size * pixelRatio
    ..padding = view(padding)
    ..viewPadding = view(padding);
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) => const Scaffold(body: Text('início')),
      ),
      GoRoute(
        path: AppRoutes.athletePrivateLessonBook,
        name: AppRouteNames.athletePrivateLessonBook,
        builder: (_, state) => Scaffold(
          body: Text('agendar ${state.pathParameters['professorUid']}'),
        ),
      ),
      ...messagesRoutes,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        messagesRepositoryProvider
            .overrideWithValue(messages ?? rodaRepo()),
        professorAvailabilityRepositoryProvider.overrideWithValue(
            availability ??
                FakeProfessorAvailabilityRepository(lessons: [rodaLesson()])),
        professorLinksUidProvider.overrideWithValue(leo),
        professorLinksClockProvider.overrideWithValue(() => rodaNow),
        athleteTrainingCentersProvider.overrideWith((ref) async => centers),
      ],
      child: RepaintBoundary(
        key: const Key('roda-app'),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: light ? AppTheme.light : AppTheme.dark,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reducedMotion,
            ),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await settleProfessorStudents(tester);
  return router;
}

String conversationPath(String id) =>
    AppRoutes.athleteConversation.replaceFirst(':conversationId', id);
