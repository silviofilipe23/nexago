import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/messages/domain/inbox_sections.dart';
import 'package:nexago_app/features/messages/domain/messages.dart';
import 'package:nexago_app/features/messages/presentation/conversation_page.dart';
import 'package:nexago_app/features/messages/presentation/widgets/roda_inbox.dart';
import 'package:nexago_app/features/messages/presentation/widgets/roda_style.dart';
import 'package:nexago_app/features/messages/presentation/widgets/roda_wheel.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_availability.dart';

import '../professor_links/professor_links_test_support.dart'
    show loadProfessorLinksFonts;
import '../professor_mode/professor_availability_test_support.dart'
    show FakeProfessorAvailabilityRepository;
import '../professor_mode/professor_students_test_support.dart'
    show settleProfessorStudents;
import 'messages_test_support.dart'
    show FakeMessagesRepository, classConv, directConv, pumpMessagesApp;
import 'roda_test_support.dart';

/// Caixa que falha até [fail] virar falso.
class _FlakyRepository extends FakeMessagesRepository {
  _FlakyRepository() : super(conversations: rodaConversations());
  bool fail = true;
  int watches = 0;

  @override
  Stream<List<Conversation>> watchInbox(String uid) {
    watches++;
    return fail ? Stream.error(Exception('sem rede')) : super.watchInbox(uid);
  }
}

Finder _k(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_k(key));
  await settleProfessorStudents(tester, 24);
}

/// Linha visível de verdade: as filtradas seguem montadas com altura zero.
bool _shown(WidgetTester tester, String id) {
  final f = _k('conversation-$id').hitTestable();
  return f.evaluate().isNotEmpty;
}

String _openId(WidgetTester tester) =>
    tester.widget<ConversationPage>(find.byType(ConversationPage))
        .conversationId;

double _contrast(Color ink, Color paper) {
  final a = ink.computeLuminance(), b = paper.computeLuminance();
  final hi = a > b ? a : b, lo = a > b ? b : a;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  setUpAll(loadProfessorLinksFonts);

  group('regras', () {
    test('agrupa por contexto, mais recente primeiro, encerrada no fim', () {
      final groups = groupInbox(rodaConversations());
      expect(
        [for (final g in groups) (g.section, [for (final c in g.items) c.id])]
            .toString(),
        [
          (InboxSection.professors, [brunoId, carlaId]),
          (InboxSection.classes, [classId, advancedId]),
          (InboxSection.places, [centerDeskId, arenaId]),
          (InboxSection.closed, [closedId]),
        ].toString(),
      );
    });

    test('grupo vazio não aparece; centro com professor é Professores', () {
      const center = Conversation(
        id: 't1',
        kind: ConversationKind.center,
        professorUid: 'p',
        memberIds: ['p', leo],
      );
      final groups = groupInbox([center]);
      expect(groups.single.section, InboxSection.professors);
    });

    test('roda: só as abertas, na ordem da caixa', () {
      // Encerrada fica fora mesmo com a mensagem mais recente de todas.
      final list = [
        for (final c in rodaConversations())
          if (c.id != closedId) c,
        directConv(id: 'fim', closed: true, lastAt: rodaNow),
      ];
      expect(
        [for (final c in wheelOrder(list)) c.id],
        [brunoId, classId, centerDeskId, arenaId, carlaId, advancedId],
      );
    });

    test('nome, papel e nome curto', () {
      Conversation of(String id) =>
          rodaConversations().firstWhere((c) => c.id == id);
      expect(conversationNameParts(of(classId), leo),
          (name: 'Intermediário', detail: 'Ter e Qui 19h'));
      expect(conversationSubtitle(of(classId), leo),
          'Ter e Qui 19h · 8 alunos · Arena Beira-Mar');
      expect(conversationSubtitle(of(closedId), leo), 'Professor · encerrada');
      expect(conversationShortName(of(brunoId), leo), 'Bruno');
      expect(conversationShortName(of(centerDeskId), leo), 'Areia Viva');
      expect(conversationShortName(of(arenaId), leo), 'Beira-Mar');
      expect(conversationInitials('Bruno Almeida'), 'BA');
      expect(conversationInitials('Intermediário'), 'IN');
      expect(conversationInitials(' '), '?');
    });

    test('horários da remarcação: a data só entra se o dia da semana repete',
        () {
      expect(rescheduleShortLabels(lessonBefore, lessonAfter),
          (from: 'Sáb 09:00', to: 'Dom 10:00'));
      expect(rescheduleShortLabels(lessonBefore, marchAt(21, 9)),
          (from: 'Sáb 14 09:00', to: 'Sáb 21 09:00'));
    });

    test('faixa: pendente ganha da mais próxima; sem particular, nada', () {
      expect(lessonStrip(const []), isNull);
      expect(lessonStrip([rodaLesson()])!.state,
          LessonStripState.changeRequested);
      expect(
        lessonStrip([rodaLesson(reschedule: LessonRescheduleStatus.accepted)])!
            .state,
        LessonStripState.rescheduled,
      );
      expect(
        lessonStrip([rodaLesson(reschedule: LessonRescheduleStatus.declined)])!
            .state,
        LessonStripState.upcoming,
      );
      final bruno = rodaConversations().firstWhere((c) => c.id == brunoId);
      final carla = rodaConversations().firstWhere((c) => c.id == carlaId);
      expect(conversationLessons(bruno, [rodaLesson()], rodaNow), hasLength(1));
      expect(conversationLessons(carla, [rodaLesson()], rodaNow), isEmpty);
    });

    test('contraste dos textos ≥ 4,5:1 nos dois temas', () {
      for (final brightness in Brightness.values) {
        final c = AppThemeColors.ofBrightness(brightness);
        Color on(Color color, Color under) => Color.alphaBlend(color, under);
        final pairs = {
          'apoio/fundo': (c.onSurfaceMuted, c.canvas),
          'apoio/bloco': (c.onSurfaceMuted, on(c.rodaBlock, c.canvas)),
          'suave/fundo': (c.rodaSoft, c.canvas),
          'suave/trilho': (c.rodaSoft, on(c.rodaTrack, c.canvas)),
          'suave/doca': (c.rodaSoft, on(c.rodaDock, c.canvas)),
          'suave/folha': (c.rodaSoft, on(c.rodaSheet, c.canvas)),
          'pendente/faixa': (
            c.pending,
            on(AppColors.pending.withValues(alpha: 0.18), on(c.rodaBlock, c.canvas)),
          ),
          'pendente/controle': (c.pending, on(c.rodaControl, c.canvas)),
          'verde/controle': (c.win, on(c.rodaControl, c.canvas)),
        };
        for (final MapEntry(:key, :value) in pairs.entries) {
          expect(_contrast(value.$1, value.$2), greaterThanOrEqualTo(4.5),
              reason: '$key ($brightness)');
        }
      }
    });
  });

  group('caixa', () {
    testWidgets('blocos na ordem, contadores e remarcação pendente', (
      tester,
    ) async {
      await pumpRoda(tester, size: const Size(390, 1600));
      // O último: "Turmas" também é um filtro, acima dos blocos.
      double y(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(y('Professores'), lessThan(y('Turmas')));
      expect(y('Turmas'), lessThan(y('Arena e centro')));
      expect(y('Arena e centro'), lessThan(y('Encerrada')));
      expect(find.text('2 não lidas'), findsOneWidget);
      expect(
        find.descendant(
            of: _k('conversation-unread-$classId'), matching: find.text('5')),
        findsOneWidget,
      );
      expect(_k('conversation-unread-$carlaId'), findsNothing);
      final strip = _k('conversation-pending-$brunoId');
      for (final text in ['Remarcação pendente', 'Sáb 09:00', 'Dom 10:00']) {
        expect(find.descendant(of: strip, matching: find.text(text)),
            findsOneWidget);
      }
      expect(_k('conversation-pending-$carlaId'), findsNothing);
    });

    testWidgets('sem pedido pendente não há faixa nem relógio', (tester) async {
      await pumpRoda(
        tester,
        availability: FakeProfessorAvailabilityRepository(
            lessons: [rodaLesson(reschedule: null)]),
      );
      expect(find.text('Remarcação pendente'), findsNothing);
      expect(_k('roda-pending-$brunoId'), findsNothing);
    });

    testWidgets('filtros: não lidas e turmas', (tester) async {
      await pumpRoda(tester, size: const Size(390, 1600));
      await _tap(tester, 'messages-filter-unread');
      expect(_shown(tester, brunoId), isTrue);
      expect(_shown(tester, classId), isTrue);
      expect(_shown(tester, carlaId), isFalse);
      expect(_shown(tester, arenaId), isFalse);
      await _tap(tester, 'messages-filter-classes');
      expect(_shown(tester, brunoId), isFalse);
      expect(_shown(tester, advancedId), isTrue);
      expect(_k('messages-filter-arenas'), findsNothing);
      await _tap(tester, 'messages-filter-all');
      expect(_shown(tester, closedId), isTrue);
    });

    testWidgets('busca pela doca: conta, recolhe a roda e "×" limpa', (
      tester,
    ) async {
      await pumpRoda(tester);
      final low = tester.getRect(_k('messages-dock'));
      await _tap(tester, 'messages-search');
      expect(tester.getRect(_k('messages-dock')).height,
          greaterThan(low.height));
      expect(_k('messages-new'), findsNothing);
      expect(_k('roda-$brunoId').hitTestable(), findsNothing);

      await tester.enterText(_k('messages-search'), 'ár');
      await settleProfessorStudents(tester, 24);
      expect(find.text('4 conversas'), findsOneWidget);
      expect(_shown(tester, brunoId), isFalse);
      expect(_shown(tester, carlaId), isTrue);

      await tester.enterText(_k('messages-search'), 'zzz');
      await settleProfessorStudents(tester, 24);
      expect(find.text('Nenhuma conversa'), findsOneWidget);
      expect(_k('messages-nothing'), findsOneWidget);

      await _tap(tester, 'messages-search-close');
      expect(
        tester.widget<TextField>(_k('messages-search')).controller!.text,
        isEmpty,
      );
      expect(_k('messages-new'), findsOneWidget);
      expect(_k('roda-$brunoId').hitTestable(), findsOneWidget);
    });

    testWidgets('teclado aberto: a doca fica acima dele', (tester) async {
      await pumpRoda(tester);
      await _tap(tester, 'messages-search');
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.resetViewInsets);
      await settleProfessorStudents(tester, 24);
      expect(tester.getRect(_k('messages-dock')).bottom,
          lessThanOrEqualTo(844 - 336));
      expect(tester.takeException(), isNull);
    });

    testWidgets('puxar atualiza: refaz a consulta e a roda volta ao lugar', (
      tester,
    ) async {
      final repo = _FlakyRepository()..fail = false;
      await pumpRoda(tester, messages: repo);
      expect(repo.watches, 1);
      await tester.drag(_k('messages-scroll'), const Offset(0, 320));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.watches, 2);
      expect(find.text('Atualizando…'), findsOneWidget);
      await settleProfessorStudents(tester, 60);
      expect(find.text('2 não lidas'), findsOneWidget);
      expect(tester.state<RodaWheelState>(find.byType(RodaWheel)).centered, 0);
    });

    testWidgets('sair no meio da volta não quebra', (tester) async {
      await pumpRoda(tester);
      await tester.drag(_k('messages-scroll'), const Offset(0, 320));
      await settleProfessorStudents(tester, 6);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('vazia: roda fantasma e o convite', (tester) async {
      await pumpRoda(tester, messages: rodaRepo(conversations: []));
      expect(find.byType(RodaGhostWheel), findsOneWidget);
      expect(find.text('Nenhuma conversa ainda'), findsOneWidget);
      expect(find.text('Toque em "+" para falar com seu professor.'),
          findsOneWidget);
      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(_k('messages-filter-all'), findsNothing);
    });

    testWidgets('erro: "Tentar de novo" recarrega', (tester) async {
      final repo = _FlakyRepository();
      await pumpRoda(tester, messages: repo);
      expect(_k('messages-error'), findsOneWidget);
      repo.fail = false;
      await _tap(tester, 'messages-retry');
      expect(_k('messages-error'), findsNothing);
      expect(_shown(tester, brunoId), isTrue);
    });

    testWidgets('voltar vai para o início', (tester) async {
      await pumpRoda(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await settleProfessorStudents(tester, 24);
      expect(find.text('início'), findsOneWidget);
    });
  });

  group('roda', () {
    testWidgets('uma entrada por conversa aberta, com contador e pendência', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpRoda(tester);
      final wheel = tester.widget<RodaWheel>(find.byType(RodaWheel));
      expect([for (final e in wheel.entries) e.id], [
        brunoId,
        classId,
        centerDeskId,
        arenaId,
        carlaId,
        advancedId,
      ]);
      expect(_k('roda-$closedId'), findsNothing);
      expect(
        find.descendant(
            of: _k('roda-unread-$brunoId'), matching: find.text('2')),
        findsOneWidget,
      );
      expect(_k('roda-pending-$brunoId'), findsOneWidget);
      expect(_k('roda-ring-$centerDeskId'), findsNothing);
      expect(
        find.bySemanticsLabel('Bruno Almeida, Professor, 2 não lidas, '
            'remarcação pendente: de Sáb 09:00 para Dom 10:00'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('tocar no centro e no vizinho abre a conversa de cada um', (
      tester,
    ) async {
      final router = await pumpRoda(tester);
      await _tap(tester, 'roda-$brunoId');
      expect(_openId(tester), brunoId);
      router.pop();
      await settleProfessorStudents(tester, 24);
      await _tap(tester, 'roda-$classId');
      expect(_openId(tester), classId);
    });

    testWidgets('leitor de tela abre a conversa pela ação de toque', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpRoda(tester);
      final node = tester.getSemantics(
          find.bySemanticsLabel(RegExp('^Bruno Almeida, Professor, 2')).first);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await settleProfessorStudents(tester, 24);
      expect(_openId(tester), brunoId);
      semantics.dispose();
    });

    testWidgets('arrastar gira e encaixa com um toque háptico', (tester) async {
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await pumpRoda(tester);
      await tester.drag(_k('roda-gesture'), const Offset(-124, 0));
      await settleProfessorStudents(tester, 40);
      final state = tester.state<RodaWheelState>(find.byType(RodaWheel));
      expect(state.centered, 1);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(
        find.descendant(
            of: _k('roda-caption'), matching: find.text('Intermediário')),
        findsOneWidget,
      );
      // Para trás passa do começo: a roda dá a volta e chega à última.
      await tester.drag(_k('roda-gesture'), const Offset(228, 0));
      await settleProfessorStudents(tester, 40);
      expect(state.centered, 5);
    });

    testWidgets('um peteleco leva mais longe que o dedo', (tester) async {
      await pumpRoda(tester);
      await tester.fling(_k('roda-gesture'), const Offset(-110, 0), 1400);
      await settleProfessorStudents(tester, 60);
      expect(tester.state<RodaWheelState>(find.byType(RodaWheel)).centered,
          greaterThan(1));
    });

    testWidgets('quem está no centro continua quando a caixa reordena', (
      tester,
    ) async {
      final repo = rodaRepo();
      await pumpRoda(tester, messages: repo);
      await tester.drag(_k('roda-gesture'), const Offset(-124, 0));
      await settleProfessorStudents(tester, 40);
      repo.conversations = [
        ...rodaConversations(),
        Conversation(
          id: 'novo',
          kind: ConversationKind.direct,
          professorUid: 'x',
          memberIds: const ['x', leo],
          memberNames: const {'x': 'Xavier Dias'},
          lastAt: rodaNow,
        ),
      ];
      repo.emit();
      await settleProfessorStudents(tester);
      final wheel = tester.widget<RodaWheel>(find.byType(RodaWheel));
      final state = tester.state<RodaWheelState>(find.byType(RodaWheel));
      expect(wheel.entries.first.id, 'novo');
      expect(wheel.entries[state.centered].id, classId);
    });

    testWidgets('com uma conversa não há giro; com duas há fim', (
      tester,
    ) async {
      final all = rodaConversations();
      final repo = rodaRepo(
          conversations: [for (final c in all) if (c.id == brunoId) c]);
      await pumpRoda(tester, messages: repo);
      expect(_k('roda-gesture'), findsNothing);
      expect(_k('roda-$brunoId'), findsOneWidget);

      repo.conversations = [
        for (final c in all)
          if (c.id == brunoId || c.id == classId) c,
      ];
      repo.emit();
      await settleProfessorStudents(tester);
      await tester.fling(_k('roda-gesture'), const Offset(-300, 0), 3000);
      await settleProfessorStudents(tester, 60);
      expect(
          tester.state<RodaWheelState>(find.byType(RodaWheel)).centered, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('só encerradas: sem roda nem discos vazios, a lista sobe', (
      tester,
    ) async {
      final repo = rodaRepo(conversations: [
        for (final c in rodaConversations())
          if (c.closed) c,
      ]);
      await pumpRoda(tester, messages: repo);
      expect(find.byType(RodaWheel), findsNothing);
      expect(find.byType(RodaGhostWheel), findsNothing);
      expect(_k('messages-empty'), findsNothing);
      expect(tester.getTopLeft(_k('messages-filter-all')).dy, lessThan(100));
      expect(_shown(tester, closedId), isTrue);
      // Puxar sem a roda também atualiza.
      await tester.drag(_k('messages-scroll'), const Offset(0, 320));
      await settleProfessorStudents(tester, 24);
      expect(tester.takeException(), isNull);
    });

    for (final n in [3, 4, 5]) {
      testWidgets('com $n conversas ninguém aparece dos dois lados', (
        tester,
      ) async {
        final open = wheelOrder(rodaConversations()).take(n).toList();
        await pumpRoda(tester, messages: rodaRepo(conversations: open));
        final gesture = await tester.startGesture(const Offset(195, 170));
        // Meia volta em passos curtos: nem parada nem no meio do giro repete.
        for (var i = 0; i < 30; i++) {
          await gesture.moveBy(const Offset(-10, 0));
          await tester.pump();
          for (final c in open) {
            expect(_k('roda-${c.id}').evaluate().length, lessThan(2));
          }
        }
        await gesture.up();
        await settleProfessorStudents(tester, 40);
        // Parada: uma de cada lado do centro, conversas diferentes.
        final state = tester.state<RodaWheelState>(find.byType(RodaWheel));
        final left = open[(state.centered - 1) % n].id;
        final right = open[(state.centered + 1) % n].id;
        expect(left, isNot(right));
        expect(tester.getCenter(_k('roda-$left')).dx, lessThan(195));
        expect(tester.getCenter(_k('roda-$right')).dx, greaterThan(195));
      });
    }

    for (final (size, scale, compact) in const [
      (Size(320, 568), 1.3, true),
      (Size(320, 568), 1.0, true),
      (Size(390, 844), 1.0, false),
      (Size(390, 844), 1.3, false),
      (Size(375, 667), 1.0, false),
    ]) {
      testWidgets('roda ${compact ? 'compacta' : 'inteira'} em '
          '${size.width}×${size.height}, texto $scale', (tester) async {
        await pumpRoda(tester,
            size: size,
            textScale: scale,
            padding: const EdgeInsets.only(top: 20));
        final wheel = tester.getSize(find.byType(RodaWheel)).height;
        expect(wheel, compact ? lessThan(120) : greaterThan(190));
        // Vizinho com alvo de toque de pelo menos 44.
        expect(tester.getRect(_k('roda-$classId')).width,
            greaterThanOrEqualTo(44));
        final row = tester.getRect(_k('conversation-$brunoId'));
        expect(row.bottom, lessThan(tester.getRect(_k('messages-dock')).top));
      });
    }

    testWidgets('sem animações o encaixe é imediato', (tester) async {
      await pumpRoda(tester, reducedMotion: true);
      await tester.drag(_k('roda-gesture'), const Offset(-124, 0));
      await tester.pump();
      expect(
          tester.state<RodaWheelState>(find.byType(RodaWheel)).centered, 1);
    });
  });

  group('Nova mensagem', () {
    testWidgets('centro, professores e conversa aberta', (tester) async {
      final repo = rodaRepo();
      await pumpRoda(tester, messages: repo);
      await _tap(tester, 'messages-new');
      expect(find.text('Nova mensagem'), findsOneWidget);
      expect(_k('new-message-center-areia'), findsOneWidget);
      await _tap(tester, 'new-message-professor-bruno');
      expect(repo.opened, ['professor:bruno']);
      expect(_k('new-message-sheet'), findsNothing);
    });

    testWidgets('"Agendar particular" abre o agendamento do professor', (
      tester,
    ) async {
      await pumpRoda(tester);
      await _tap(tester, 'messages-new');
      await _tap(tester, 'new-message-book-carla');
      expect(find.text('agendar carla'), findsOneWidget);
    });

    testWidgets('arrastar para baixo fecha', (tester) async {
      await pumpRoda(tester);
      await _tap(tester, 'messages-new');
      await tester.fling(
          find.text('Nova mensagem'), const Offset(0, 400), 1500);
      await settleProfessorStudents(tester, 24);
      expect(_k('new-message-sheet'), findsNothing);
    });

    testWidgets('sem professor nem centro', (tester) async {
      final repo = rodaRepo()..professors = const [];
      await pumpRoda(tester, messages: repo, centers: const []);
      await _tap(tester, 'messages-new');
      expect(find.text('Para um professor das suas aulas'), findsOneWidget);
      expect(find.textContaining('Você ainda não tem professor'),
          findsOneWidget);
    });
  });

  group('modos e tamanhos', () {
    testWidgets('modo Professor segue com o layout de antes', (tester) async {
      await pumpMessagesApp(
        tester,
        messages: FakeMessagesRepository(
            conversations: [directConv(unread: 1), classConv(unread: 2)]),
        location: '/professor/mensagens',
      );
      expect(find.byType(RodaInbox), findsNothing);
      expect(find.byType(RodaWheel), findsNothing);
      expect(find.text('2 NÃO LIDAS'), findsOneWidget);
      expect(_k('messages-menu'), findsOneWidget);
      expect(_k('messages-filter-arenas'), findsOneWidget);
    });

    testWidgets('tablet: a conversa abre ao lado, sem voltar', (tester) async {
      await pumpRoda(tester, size: const Size(1180, 820));
      expect(_k('messages-detail-empty'), findsOneWidget);
      await _tap(tester, 'roda-$brunoId');
      expect(find.byType(RodaInbox), findsOneWidget);
      expect(_openId(tester), brunoId);
      expect(
        find.descendant(
          of: find.byType(ConversationPage),
          matching: find.bySemanticsLabel('Voltar'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    for (final (size, scale) in const [
      (Size(375, 667), 1.0),
      (Size(320, 568), 1.0),
      (Size(375, 667), 1.3),
      (Size(320, 568), 1.3),
      (Size(390, 844), 2.0),
      (Size(844, 390), 1.0),
      (Size(820, 1180), 1.0),
      (Size(1180, 820), 1.3),
    ]) {
      for (final light in [false, true]) {
        testWidgets(
            'sem estouro em ${size.width}×${size.height}, texto $scale, '
            '${light ? 'claro' : 'escuro'}', (tester) async {
          await pumpRoda(tester, size: size, textScale: scale, light: light);
          expect(tester.takeException(), isNull);
          await tester.drag(_k('messages-scroll'), const Offset(0, -500));
          await settleProfessorStudents(tester);
          await _tap(tester, 'messages-search');
          await tester.enterText(_k('messages-search'), 'zz');
          await settleProfessorStudents(tester, 24);
          expect(tester.takeException(), isNull);
          await _tap(tester, 'messages-search-close');
          await _tap(tester, 'messages-new');
          expect(_k('new-message-sheet'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
