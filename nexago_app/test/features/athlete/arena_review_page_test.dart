import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/data/arena_review_prompt_store.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_pulso_logic.dart';
import 'package:nexago_app/features/athlete/presentation/arena_review_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda/agenda_review_prompt_card.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review/arena_review_widgets.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review_pulso/pulso_glass.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review_pulso/pulso_look.dart';

import '../../core/theme/state_tone_contrast.dart' show contrastRatio;
import '../class_directory/class_directory_test_support.dart'
    show loadClassDirectoryFonts;
import 'arena_review_test_support.dart';

class _FakePromptStore implements ArenaReviewPromptStore {
  final dismissedIds = <String, Set<String>>{};

  @override
  Future<Set<String>> dismissed(String uid) async => {...?dismissedIds[uid]};

  @override
  Future<void> dismiss(String uid, String bookingId) async =>
      (dismissedIds[uid] ??= {}).add(bookingId);
}

const _form = ArenaReviewForm(target: reviewTarget);
const _formRated = ArenaReviewForm(target: reviewTarget, initialRating: 5);

Finder _key(String key) => find.byKey(ValueKey(key));

bool _canSubmit(WidgetTester tester) =>
    tester
        .widget<PulsoPressable>(_key('arena-review-submit'))
        .onTap !=
    null;

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await settleReview(tester);
}

/// Opções da página inteira, com a situação da reserva sob controle.
List<Override> _pageOverrides({
  PendingArenaReview? target = reviewTarget,
  ArenaBookingReviewStatus status = ArenaBookingReviewStatus.notReviewed,
}) =>
    [
      arenaReviewTargetProvider.overrideWith((ref, id) async => target),
      arenaBookingReviewStatusProvider.overrideWith(
        (ref, id) async =>
            ref.watch(locallyReviewedBookingsProvider).contains(id)
                ? ArenaBookingReviewStatus.reviewed
                : status,
      ),
    ];

void main() {
  // Letra de verdade: com a de teste, larga demais, "cabe" não diria nada.
  setUpAll(loadClassDirectoryFonts);

  group('nota', () {
    testWidgets('sem nota o botão fica desligado e as opções não aparecem',
        (tester) async {
      final service = FakeReviewService();
      await pumpReview(tester, review: _form, service: service);

      expect(find.text('Escolha uma nota'), findsOneWidget);
      expect(find.text('Toque nas estrelas ou arraste'), findsOneWidget);
      expect(
        find.text('Como foi jogar na\u00a0Arena\u00a0CFC?'),
        findsOneWidget,
      );
      expect(_canSubmit(tester), isFalse);
      expect(_key('arena-review-tags-title'), findsNothing);

      await tapReviewKey(tester, 'arena-review-submit');
      expect(service.calls, isEmpty);
    });

    testWidgets('arrastar pela trilha muda a nota e só soltar mostra as opções',
        (tester) async {
      await pumpReview(tester, review: _form);
      final buzz = _hapticsOf(tester);

      final finger = await tester.startGesture(tester.getCenter(reviewStar(1)));
      await settleReview(tester);
      expect(find.text('Péssimo'), findsOneWidget);

      await finger.moveTo(tester.getCenter(reviewStar(2)));
      await finger.moveTo(tester.getCenter(reviewStar(3)));
      await finger.moveTo(tester.getCenter(reviewStar(4)));
      await settleReview(tester);
      expect(find.text('Bom'), findsOneWidget);
      expect(_key('arena-review-tags-title'), findsNothing);
      expect(_canSubmit(tester), isFalse);
      expect(buzz, List.filled(4, 'HapticFeedbackType.selectionClick'));

      await finger.up();
      await settleReview(tester);
      expect(find.text('O que se destacou?'), findsOneWidget);
      expect(_canSubmit(tester), isTrue);
    });

    testWidgets('a trilha não anda sob o dedo antes de soltar', (tester) async {
      await pumpReview(tester, review: _form);
      final before = tester.getCenter(reviewStar(3));

      final finger = await tester.startGesture(before);
      await settleReview(tester);
      expect(tester.getCenter(reviewStar(3)).dy, closeTo(before.dy, 0.5));
      await finger.up();
      await settleReview(tester);
      expect(tester.getCenter(reviewStar(3)).dy, lessThan(before.dy));
    });

    testWidgets('mudar o tom limpa as opções; no mesmo tom elas ficam',
        (tester) async {
      await pumpReview(tester, review: _formRated);
      await _tapText(tester, 'Areia fofa e limpa');
      expect(find.text('1 marcada'), findsOneWidget);

      await tapReviewStar(tester, 4);
      expect(find.text('1 marcada'), findsOneWidget);

      await tapReviewStar(tester, 2);
      expect(find.text('O que pode melhorar?'), findsOneWidget);
      expect(find.text('Areia fofa e limpa'), findsNothing);
      expect(find.text('Opcional'), findsOneWidget);
    });

    testWidgets('passar por cima de outra nota não apaga as opções',
        (tester) async {
      await pumpReview(tester, review: _formRated);
      await _tapText(tester, 'Areia fofa e limpa');

      final finger = await tester.startGesture(tester.getCenter(reviewStar(5)));
      await finger.moveTo(tester.getCenter(reviewStar(1)));
      await settleReview(tester);
      await finger.moveTo(tester.getCenter(reviewStar(5)));
      await finger.up();
      await settleReview(tester);

      expect(find.text('1 marcada'), findsOneWidget);
    });

    testWidgets('nota tocada no cartão da Agenda já chega pronta para enviar',
        (tester) async {
      await pumpReview(tester, review: _formRated);

      expect(find.text('Excelente'), findsOneWidget);
      expect(find.text('Enviar avaliação'), findsOneWidget);
      expect(find.text('+10 XP'), findsOneWidget);
      expect(_canSubmit(tester), isTrue);
    });
  });

  group('envio', () {
    testWidgets(
        'nota 4: destaques, pontualidade e comentário viram dado e texto; '
        'o fim oferece jogar de novo', (tester) async {
      final service = FakeReviewService();
      final container =
          await pumpReview(tester, review: _form, service: service);

      await tapReviewStar(tester, 4);
      expect(find.text('Bom'), findsOneWidget);
      await _tapText(tester, 'Iluminação');
      await tapReviewKey(tester, 'arena-review-on-time-yes');
      await tapReviewKey(tester, 'arena-review-comment-toggle');
      await tester.enterText(_key('arena-review-comment'), 'Rede baixa');
      final buzz = _hapticsOf(tester);
      await tapReviewKey(tester, 'arena-review-submit');

      expect(service.calls.single, {
        'arenaId': 'a1',
        'bookingId': 'b1',
        'userId': 'uid1',
        'rating': 4,
        'comment': 'Destaques: Iluminação\nRede baixa',
        'tags': ['Iluminação'],
        'onTime': true,
      });
      expect(buzz, ['HapticFeedbackType.mediumImpact']);
      expect(container.read(locallyReviewedBookingsProvider), contains('b1'));
      expect(_key('arena-review-success'), findsOneWidget);
      expect(find.text('Avaliação enviada'), findsOneWidget);
      expect(_key('arena-review-rebook'), findsOneWidget);

      await tester.tap(_key('arena-review-rebook-open'));
      await tester.pumpAndSettle();
      expect(find.text('slots a1 c4 19:00 beach_tennis'), findsOneWidget);
    });

    testWidgets('nota baixa não oferece jogar de novo e volta para a Agenda',
        (tester) async {
      final service = FakeReviewService();
      await pumpReview(tester, review: _form, service: service);

      await tapReviewStar(tester, 2);
      await _tapText(tester, 'Iluminação fraca');
      await tapReviewKey(tester, 'arena-review-on-time-late');
      await tapReviewKey(tester, 'arena-review-submit');

      final call = service.calls.single;
      expect(call['rating'], 2);
      expect(call['tags'], ['Iluminação fraca']);
      expect(call['onTime'], false);
      expect(call['comment'], 'A melhorar: Iluminação fraca');

      expect(_key('arena-review-rebook'), findsNothing);
      await tester.tap(_key('arena-review-back'));
      await tester.pumpAndSettle();
      expect(find.text('agenda agenda'), findsOneWidget);
    });

    testWidgets('tocar de novo no horário desmarca', (tester) async {
      final service = FakeReviewService();
      await pumpReview(tester, review: _formRated, service: service);

      await tapReviewKey(tester, 'arena-review-on-time-yes');
      await tapReviewKey(tester, 'arena-review-on-time-yes');
      await tapReviewKey(tester, 'arena-review-submit');
      expect(service.calls.single['onTime'], isNull);
    });

    testWidgets('falha mantém tudo na tela e deixa tentar de novo',
        (tester) async {
      await pumpReview(
        tester,
        review: _formRated,
        service: FakeReviewService(error: StateError('interno')),
      );
      await _tapText(tester, 'Areia fofa e limpa');
      await tapReviewKey(tester, 'arena-review-submit');

      expect(_key('arena-review-success'), findsNothing);
      expect(
        find.textContaining('Não foi possível enviar a avaliação'),
        findsOneWidget,
      );
      expect(find.textContaining('interno'), findsNothing);
      expect(find.text('1 marcada'), findsOneWidget);
      expect(_canSubmit(tester), isTrue);
    });
  });

  group('comentário', () {
    testWidgets('para em 500 caracteres', (tester) async {
      await pumpReview(tester, review: _formRated);
      await tapReviewKey(tester, 'arena-review-comment-toggle');
      await tester.enterText(_key('arena-review-comment'), 'a' * 600);
      await settleReview(tester);
      expect(find.text('500/500'), findsOneWidget);
    });

    testWidgets('com o teclado, campo, aviso e enviar ficam acima dele',
        (tester) async {
      await pumpReview(tester, review: _formRated);
      await tapReviewKey(tester, 'arena-review-comment-toggle');
      setReviewKeyboard(tester, 336);
      await settleReview(tester);

      const top = 844 - 336;
      for (final finder in [
        _key('arena-review-comment'),
        find.text('0/500'),
        find.text('Tudo aparece no perfil da arena com o seu nome'),
        _key('arena-review-submit'),
      ]) {
        expect(tester.getRect(finder).bottom, lessThanOrEqualTo(top));
      }

      await tapReviewKey(tester, 'arena-review-comment-done');
      expect(_key('arena-review-comment'), findsNothing);
      expect(_key('arena-review-tags-title'), findsOneWidget);
    });

    testWidgets('voltar com o comentário aberto só fecha o comentário',
        (tester) async {
      await pumpReview(tester, review: _formRated);
      await tapReviewKey(tester, 'arena-review-comment-toggle');
      await tester.enterText(_key('arena-review-comment'), 'Rede baixa');
      await tester.binding.handlePopRoute();
      await settleReview(tester);

      expect(_key('arena-review-comment'), findsNothing);
      expect(find.text('Rede baixa'), findsOneWidget);
    });
  });

  group('página', () {
    testWidgets('enviar mantém o "Avaliação enviada" em vez do "já avaliou"',
        (tester) async {
      await pumpReview(
        tester,
        review: const ArenaReviewPage(bookingId: 'b1'),
        overrides: _pageOverrides(),
      );
      await tapReviewStar(tester, 3);
      await tapReviewKey(tester, 'arena-review-submit');

      expect(find.text('Avaliação enviada'), findsOneWidget);
      expect(find.text('Você já avaliou esta reserva'), findsNothing);
    });

    for (final (title, overrides) in [
      ('Reserva não encontrada', _pageOverrides(target: null)),
      (
        'Você já avaliou esta reserva',
        _pageOverrides(status: ArenaBookingReviewStatus.reviewed),
      ),
      (
        'Só quem reservou avalia',
        _pageOverrides(target: _targetWith(ownerUid: 'outro')),
      ),
      (
        'Ainda não dá para avaliar',
        _pageOverrides(target: _targetWith(dateRaw: '2099-01-01')),
      ),
    ]) {
      testWidgets('bloqueio: $title', (tester) async {
        await pumpReview(
          tester,
          review: const ArenaReviewPage(bookingId: 'b1'),
          overrides: overrides,
        );
        expect(find.text(title), findsOneWidget);
        expect(find.text('Avaliar a arena'), findsOneWidget);
        expect(_key('arena-review-submit'), findsNothing);
      });
    }
  });

  group('acesso', () {
    testWidgets('cada estrela é botão e a trilha também se ajusta',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpReview(tester, review: _form);
      expect(
        find.bySemanticsLabel(RegExp('^Avaliar a arena')),
        findsOneWidget,
      );
      expect(tester.getSize(reviewStar(1)).shortestSide, greaterThan(44));

      tester.semantics.tap(find.semantics.byLabel('4 de 5'));
      await settleReview(tester);
      expect(find.text('Bom'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('4 de 5')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );

      tester.semantics.increase(
        find.semantics.byLabel('Sua nota para a arena'),
      );
      await settleReview(tester);
      expect(find.text('Excelente'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('com menos movimento, tudo chega pronto num quadro só',
        (tester) async {
      await pumpReview(tester, review: _form, still: true);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.tap(reviewStar(5));
      await tester.pump();
      await tester.pump();
      expect(find.text('Excelente'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('o convite da abertura para sozinho', (tester) async {
      await pumpReview(tester, review: _form);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  test('textos do palco têm contraste de 4,5:1 no escuro fixo', () {
    // O vidro claro é o pior fundo: branco a 14% sobre o preto do palco.
    final glass = Color.alphaBlend(PulsoLook.white(0.14), PulsoLook.ground);
    for (final color in [
      PulsoLook.text,
      PulsoLook.textSoft,
      PulsoLook.textMuted,
      PulsoLook.brandText,
      for (final mood in ArenaPulsoMood.values) PulsoLook.mood(mood),
    ]) {
      expect(contrastRatio(color, glass), greaterThan(4.5), reason: '$color');
    }
    for (final fill in [PulsoLook.praiseFill, PulsoLook.improveFill]) {
      expect(contrastRatio(PulsoLook.text, fill), greaterThan(4.5));
    }
    expect(
      contrastRatio(PulsoLook.onBrand, AppColors.brand),
      greaterThan(4.5),
    );
  });

  group('cabe', () {
    for (final (name, size, scale) in const [
      ('375×667', Size(375, 667), 1.0),
      ('320×568', Size(320, 568), 1.0),
      ('fonte 1,3×', Size(390, 844), 1.3),
      ('375×667 com fonte 1,3×', Size(375, 667), 1.3),
      ('fonte 2×', Size(390, 844), 2.0),
      ('deitado', Size(844, 390), 1.0),
      ('iPad', Size(1194, 834), 1.0),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name no tema ${brightness.name}, da abertura ao fim',
            (tester) async {
          await pumpReview(
            tester,
            review: ArenaReviewForm(
              target: _targetWith(
                arenaName: 'Arena Beach Point Zona Sul de Goiânia',
                courtName: 'Quadra Central 1',
              ),
            ),
            size: size,
            safeArea: const EdgeInsets.only(top: 20),
            textScale: scale,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(reviewStar(5));
          await tapReviewStar(tester, 5);
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(_key('arena-review-comment-toggle'));
          await settleReview(tester);
          await tapReviewKey(tester, 'arena-review-comment-toggle');
          setReviewKeyboard(tester, size.height * 0.4);
          await settleReview(tester);
          expect(tester.takeException(), isNull);
          // O campo segue com o foco: o teclado não fecha sozinho.
          expect(tester.testTextInput.isVisible, isTrue);

          setReviewKeyboard(tester, 0);
          await tapReviewKey(tester, 'arena-review-submit');
          expect(_key('arena-review-rebook'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  test('a nota da query só vale de 1 a 5', () {
    expect(parseArenaReviewRatingQuery('4'), 4);
    expect(parseArenaReviewRatingQuery('0'), isNull);
    expect(parseArenaReviewRatingQuery('9'), isNull);
    expect(parseArenaReviewRatingQuery('x'), isNull);
    expect(parseArenaReviewRatingQuery(null), isNull);
  });

  testWidgets('convite da Agenda: estrela abre com a nota, fechar dispensa',
      (tester) async {
    final rated = <int>[];
    var dismissed = 0;
    await tester.binding.setSurfaceSize(const Size(375, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AgendaReviewPromptView(
              pending: reviewTarget,
              onRate: rated.add,
              onDismiss: () => dismissed++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Como foi jogar na Arena CFC?'), findsOneWidget);
    expect(find.text('Quadra 4 · 19:00 – 20:00'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agenda-review-star-5')));
    await tester.tap(find.byKey(const ValueKey('agenda-review-dismiss')));
    expect(rated, [5]);
    expect(dismissed, 1);
    expect(find.byTooltip('Agora não'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'cartão real: estrela abre a tela com ?nota= e "Agora não" grava no '
      'aparelho', (tester) async {
    final store = _FakePromptStore();
    final container = await pumpReview(
      tester,
      review: const Scaffold(body: AgendaReviewPromptCard()),
      overrides: [
        pendingReviewProvider.overrideWith((ref) async => reviewTarget),
        arenaReviewPromptStoreProvider.overrideWithValue(store),
      ],
    );

    // No app o login está sempre escutado (shell, Agenda); aqui, só o cartão.
    container.listen(authProvider, (_, _) {});
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('agenda-review-dismiss')));
    await tester.pumpAndSettle();
    expect(store.dismissedIds['uid1'], {'b1'});
    expect(container.read(dismissedArenaReviewsProvider), contains('b1'));

    await tester.tap(find.byKey(const ValueKey('agenda-review-star-3')));
    await tester.pumpAndSettle();
    expect(find.text('review b1 3'), findsOneWidget);
  });
}

PendingArenaReview _targetWith({
  String? arenaName,
  String? courtName,
  String? dateRaw,
  String ownerUid = '',
}) =>
    PendingArenaReview(
      bookingId: reviewTarget.bookingId,
      arenaId: reviewTarget.arenaId,
      arenaName: arenaName ?? reviewTarget.arenaName,
      courtName: courtName ?? reviewTarget.courtName,
      dateRaw: dateRaw ?? reviewTarget.dateRaw,
      startTime: reviewTarget.startTime,
      endTime: reviewTarget.endTime,
      ownerUid: ownerUid,
    );

/// Vibrações pedidas daqui em diante.
List<String> _hapticsOf(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      calls.add(call.arguments as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}
