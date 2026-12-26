import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/training_centers_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/athlete_training_add_page.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/training_add_deck.dart';
import 'package:nexago_app/features/professor_links/application/professor_links_providers.dart';

/// O deck de "Adicionar treino": ordem dos cartões, o botão fixo, o código e
/// as respostas ao convite.

class _Repo implements TrainingCentersRepository {
  _Repo(this.data);

  MyTrainingCentersData data;
  final calls = <String>[];
  int fetches = 0;
  bool refuse = false;

  /// Segura a resposta do servidor até o teste soltar.
  Completer<void>? gate;

  @override
  Future<MyTrainingCentersData> fetch() async {
    fetches++;
    return data;
  }

  @override
  Future<void> answerInvite({
    required String centerId,
    required String studentId,
    required bool accept,
  }) async {
    calls.add('invite $studentId $accept');
    await gate?.future;
    if (refuse) throw const ClassPresenceException('Convite vencido.');
    data = MyTrainingCentersData(
      invites: [
        for (final i in data.invites)
          if (i.studentId != studentId) i,
      ],
    );
  }

  @override
  Future<({String centerId, String centerName, bool already})> joinByCode(
    String code,
  ) async {
    calls.add('join $code');
    await gate?.future;
    if (code != 'XK7-Q2M') {
      throw const ClassPresenceException('Código não encontrado.');
    }
    return (centerId: 'ct1', centerName: 'CT Maré Alta', already: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _enrollment = CenterEnrollment(
  enrollmentId: '',
  classId: 'k1',
  className: 'Turma Intermediário B',
  status: 'pending',
  priceCents: 28000,
  weekdays: [2, 4],
  startTime: '19:00',
);

const _pack = CenterEnrollment(
  enrollmentId: '',
  classId: 'k2',
  className: 'Avançado',
  status: 'pending',
  planType: 'class_pack',
  priceCents: 45000,
  weekdays: [6],
  startTime: '09:00',
);

const _one = CenterInvite(
  centerId: 'c1',
  studentId: 's1',
  centerName: 'CT Areia Forte',
  invitedAt: '2027-01-12',
  enrollments: [_enrollment],
);

const _two = CenterInvite(
  centerId: 'c2',
  studentId: 's2',
  centerName: 'Centro de Treinamento Vôlei Rio',
  enrollments: [_enrollment, _pack],
);

const _bare = CenterInvite(
  centerId: 'c3',
  studentId: 's3',
  centerName: 'CT Maré Alta',
);

Widget _stub(String label) => Scaffold(body: Center(child: Text(label)));

Future<(GoRouter, _Repo)> _pump(
  WidgetTester tester, {
  MyTrainingCentersData data = const MyTrainingCentersData(),
  Size size = const Size(390, 844),
  double textScale = 1,
  bool still = false,
  bool light = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _Repo(data);
  final router = GoRouter(
    initialLocation: '/treinos/adicionar',
    routes: [
      GoRoute(
        path: '/treinos',
        builder: (_, _) => _stub('hub'),
        routes: [
          GoRoute(
            path: 'adicionar',
            builder: (_, _) => const AthleteTrainingAddPage(),
          ),
          GoRoute(
            path: 'encontrar',
            name: AppRouteNames.athleteTrainingFindProfessor,
            builder: (_, _) => _stub('encontrar'),
          ),
          GoRoute(
            path: 'centro/:centerId',
            name: AppRouteNames.athleteTrainingCenter,
            builder: (_, s) => _stub('centro ${s.pathParameters['centerId']}'),
          ),
        ],
      ),
      GoRoute(path: AppRoutes.discover, builder: (_, _) => _stub('descobrir')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        professorLinksUidProvider.overrideWithValue('me'),
        trainingCentersRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp.router(
        theme: light ? AppTheme.light : AppTheme.dark,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: still,
          ),
          child: child!,
        ),
      ),
    ),
  );
  await _settle(tester, 14);
  return (router, repo);
}

Future<void> _settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Finder _key(String k) => find.byKey(Key(k));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await _settle(tester);
}

Future<void> _pill(WidgetTester tester, String id) async {
  await tester.ensureVisible(_key('training-add-pill-$id'));
  await _settle(tester, 4); // a fileira parada: rolando, ela não ouve toque
  await _tap(tester, 'training-add-pill-$id');
}

Future<void> _type(WidgetTester tester, String code) async {
  await tester.enterText(_key('training-add-code-field'), code);
  await tester.pump();
}

Future<void> _openCode(WidgetTester tester) async {
  await _pill(tester, 'center');
  await _tap(tester, 'training-add-code-toggle');
}

/// Rótulos das pílulas, na ordem.
List<String> _pills(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(
      of: _key('training-add-pills'),
      matching: find.byType(Text),
    ),
  ))
    t.data!,
];

String _button(WidgetTester tester) =>
    tester.widget<TrainingAddDock>(find.byType(TrainingAddDock)).action.label;

bool _buttonOn(WidgetTester tester) =>
    tester.widget<TrainingAddDock>(find.byType(TrainingAddDock)).action.onTap !=
    null;

String _fieldText(WidgetTester tester) =>
    tester.widget<TextField>(_key('training-add-code-field')).controller!.text;

void main() {
  group('ordem dos cartões', () {
    testWidgets('sem convite: três origens, abre no particular', (
      tester,
    ) async {
      await _pump(tester);
      expect(_pills(tester), ['Particular', 'Arena', 'Centro']);
      expect(_button(tester), 'Encontrar professor');
      expect(_key('center-invite-unverified'), findsNothing);
    });

    testWidgets('com convite: ele vem primeiro, com turma, hora e valor', (
      tester,
    ) async {
      await _pump(tester, data: const MyTrainingCentersData(invites: [_one]));
      expect(_pills(tester), ['Convite', 'Particular', 'Arena', 'Centro']);
      expect(_button(tester), 'Aceitar convite');
      expect(_key('center-invite-decline-s1'), findsOneWidget);
      for (final t in [
        'CT Areia Forte',
        'Turma Intermediário B',
        'Ter e qui',
        '19:00',
        '12 JAN',
      ]) {
        expect(
          find.descendant(of: _key('center-invite-s1'), matching: find.text(t)),
          findsOneWidget,
          reason: t,
        );
      }
      expect(
        find.text(
          'Ao aceitar, o centro passa a ver sua conta NexaGO e você concorda '
          'com o uso dos seus dados para as aulas e cobranças (LGPD).',
        ),
        findsOneWidget,
      );
    });

    testWidgets('vários convites: numerados; várias turmas e nenhuma', (
      tester,
    ) async {
      await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one, _two, _bare]),
      );
      expect(_pills(tester), [
        'Convite 1',
        'Convite 2',
        'Convite 3',
        'Particular',
        'Arena',
        'Centro',
      ]);
      await _pill(tester, 'invite-s2');
      expect(find.text('2 turmas'), findsOneWidget);
      expect(find.textContaining('Ter e qui · 19:00 · R\$'), findsOneWidget);
      expect(_key('center-invite-accept-s2'), findsOneWidget);
      await _pill(tester, 'invite-s3');
      expect(
        find.text('O centro cadastrou você pelo seu e-mail.'),
        findsOneWidget,
      );

      // A pílula em foco fica visível mesmo com a fileira rolando.
      await _pill(tester, 'center');
      final pill = tester.getRect(_key('training-add-pill-center'));
      expect(pill.right, lessThanOrEqualTo(390));
    });

    testWidgets('e-mail não confirmado vem antes de tudo; Entendi avança', (
      tester,
    ) async {
      await _pump(
        tester,
        data: const MyTrainingCentersData(
          invites: [_one],
          unverifiedInvites: 1,
        ),
      );
      expect(_pills(tester).take(2), ['E-mail', 'Convite']);
      expect(_key('center-invite-unverified'), findsOneWidget);
      expect(_button(tester), 'Entendi');
      await _tap(tester, 'training-add-email-ok');
      expect(_button(tester), 'Aceitar convite');
    });

    testWidgets('convite que chega depois não recebe o toque a caminho', (
      tester,
    ) async {
      final (_, repo) = await _pump(tester);
      repo.data = const MyTrainingCentersData(invites: [_one]);
      await tester.fling(
        _key('training-add-private'),
        const Offset(0, 400),
        1000,
      );
      // Até o convite aparecer.
      for (var i = 0; i < 40 && _button(tester) != 'Aceitar convite'; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(repo.fetches, 2);
      expect(_button(tester), 'Aceitar convite');
      await tester.tap(_key('center-invite-accept-s1'), warnIfMissed: false);
      await tester.pump();
      expect(repo.calls, isEmpty);
      await _settle(tester);
      await _tap(tester, 'center-invite-accept-s1');
      expect(repo.calls, ['invite s1 true']);
      await _settle(tester, 20);
    });
  });

  group('navegação', () {
    testWidgets('pílula leva ao cartão e o botão acompanha', (tester) async {
      final (router, _) = await _pump(tester);
      await _pill(tester, 'arena');
      expect(_button(tester), 'Ver arenas perto de mim');
      expect(tester.getTopLeft(_key('training-add-arena')).dx, 20);
      await _pill(tester, 'center');
      expect(_button(tester), 'Entrar com código');
      // O último cartão encosta na margem direita.
      expect(tester.getTopRight(_key('training-add-center')).dx, 370);
      await _pill(tester, 'arena');
      await _tap(tester, 'training-add-arena-go');
      expect(router.state.uri.path, AppRoutes.discover);
    });

    testWidgets('deslizar anda um cartão por gesto', (tester) async {
      final (router, _) = await _pump(tester);
      final deck = _key('training-add-deck');
      await tester.fling(deck, const Offset(-120, 0), 1500);
      await _settle(tester, 25);
      expect(_button(tester), 'Ver arenas perto de mim');
      await tester.fling(deck, const Offset(-120, 0), 1500);
      await _settle(tester, 25);
      expect(_button(tester), 'Entrar com código');
      await tester.fling(deck, const Offset(120, 0), 1500);
      await _settle(tester, 25);
      expect(_button(tester), 'Ver arenas perto de mim');
      await tester.fling(deck, const Offset(120, 0), 1500);
      await _settle(tester, 25);
      await _tap(tester, 'training-add-private-go');
      expect(router.state.uri.path, '/treinos/encontrar');
    });

    testWidgets(
      'com mais cartões depois de abrir, cada gesto ainda para certo',
      (tester) async {
        // A lista chega depois do primeiro quadro (três origens) e cresce.
        await _pump(
          tester,
          data: const MyTrainingCentersData(invites: [_one, _two, _bare]),
        );
        final deck = _key('training-add-deck');
        for (final label in [
          'Aceitar convite',
          'Aceitar convite',
          'Encontrar professor',
          'Ver arenas perto de mim',
          'Entrar com código',
        ]) {
          await tester.fling(deck, const Offset(-120, 0), 1500);
          await _settle(tester, 25);
          expect(_button(tester), label);
        }
        expect(tester.getTopRight(_key('training-add-center')).dx, 370);

        // Mudou a largura da tela: o cartão em foco continua encostado.
        await _pill(tester, 'arena');
        tester.view.physicalSize = const Size(430, 932);
        await _settle(tester);
        expect(
          tester.getTopLeft(_key('training-add-arena')).dx,
          moreOrLessEquals(20),
        );
        await tester.fling(deck, const Offset(120, 0), 1500);
        await _settle(tester, 25);
        expect(
          tester.getTopLeft(_key('training-add-private')).dx,
          moreOrLessEquals(20, epsilon: 1),
        );
      },
    );

    testWidgets('tocar no vizinho que espia traz ele para o foco', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tapAt(const Offset(380, 400));
      await _settle(tester);
      expect(_button(tester), 'Ver arenas perto de mim');
    });

    testWidgets('puxar o cartão para baixo atualiza', (tester) async {
      final (_, repo) = await _pump(tester);
      expect(repo.fetches, 1);
      await tester.fling(
        _key('training-add-private'),
        const Offset(0, 400),
        1000,
      );
      await _settle(tester, 25);
      expect(repo.fetches, 2);
    });

    testWidgets('voltar fecha o código antes de sair da tela', (tester) async {
      final (router, _) = await _pump(tester);
      await _openCode(tester);
      await _tap(tester, 'training-add-back');
      expect(router.state.uri.path, '/treinos/adicionar');
      expect(_button(tester), 'Entrar com código');
      await _tap(tester, 'training-add-back');
      expect(router.state.uri.path, '/treinos');
    });
  });

  group('código', () {
    test('formata: maiúsculas, hífen depois do 3º, seis caracteres', () {
      expect(formatTrainingAddCode('xk7'), 'XK7');
      expect(formatTrainingAddCode('xk7q'), 'XK7-Q');
      expect(formatTrainingAddCode(' xk7-q2m99 '), 'XK7-Q2M');
      expect(formatTrainingAddCode('XK7-'), 'XK7');
    });

    testWidgets('hífen sozinho e Entrar apagado até completar', (tester) async {
      final (_, repo) = await _pump(tester);
      await _openCode(tester);
      expect(find.text('São 6 letras e números.'), findsOneWidget);
      expect(_buttonOn(tester), isFalse);
      await _type(tester, 'xk7q');
      expect(_fieldText(tester), 'XK7-Q');
      expect(find.text('Faltam 2 caracteres.'), findsOneWidget);
      expect(_buttonOn(tester), isFalse);
      await _tap(tester, 'training-add-code-join');
      expect(repo.calls, isEmpty);
      await _type(tester, 'xk7q2m');
      expect(find.text('Código completo.'), findsOneWidget);
      expect(_buttonOn(tester), isTrue);
    });

    testWidgets('erro do servidor, some ao digitar, e depois entra', (
      tester,
    ) async {
      final (router, repo) = await _pump(tester);
      await _openCode(tester);
      await _type(tester, 'aaabbb');
      await _tap(tester, 'training-add-code-join');
      expect(find.text('Código não encontrado.'), findsOneWidget);
      expect(_buttonOn(tester), isFalse);
      await _type(tester, 'AAA-BB');
      expect(find.text('Código não encontrado.'), findsNothing);
      expect(find.text('Falta 1 caractere.'), findsOneWidget);

      await _type(tester, 'xk7q2m');
      repo.gate = Completer<void>();
      await _tap(tester, 'training-add-code-join');
      expect(_button(tester), 'Entrando…');
      expect(find.text('Conferindo o código…'), findsOneWidget);
      // Enquanto confere, o código não muda e não sai de novo.
      await _type(tester, 'ZZZ');
      expect(_fieldText(tester), 'XK7-Q2M');
      repo.gate!.complete();
      await _settle(tester, 4);
      expect(find.text('Pronto!'), findsOneWidget);
      expect(find.text('Você agora é aluno do CT Maré Alta.'), findsOneWidget);
      expect(_button(tester), 'Abrir o centro');
      await _settle(tester, 20);
      expect(repo.calls, ['join AAA-BBB', 'join XK7-Q2M']);
      expect(router.state.uri.path, '/treinos/centro/ct1');
      expect(
        find.text('Pronto! Você agora é aluno do CT Maré Alta.'),
        findsOneWidget,
      );

      // De volta, o cartão está no começo.
      router.pop();
      await _settle(tester, 20);
      expect(_button(tester), 'Entrar com código');
    });
  });

  group('convite', () {
    testWidgets('aceitar: enviando, Pronto! e abre o centro', (tester) async {
      final (router, repo) = await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one]),
      );
      repo.gate = Completer<void>();
      await _tap(tester, 'center-invite-accept-s1');
      expect(_button(tester), 'Aceitando…');
      // Um envio só, e nada de recusar no meio.
      await tester.tap(_key('center-invite-accept-s1'));
      await tester.tap(_key('center-invite-decline-s1'));
      repo.gate!.complete();
      await _settle(tester, 6);
      expect(repo.calls, ['invite s1 true']);
      expect(
        find.text('Você agora é aluno do CT Areia Forte.'),
        findsOneWidget,
      );
      await _settle(tester, 20);
      expect(router.state.uri.path, '/treinos/centro/c1');

      router.pop();
      await _settle(tester, 20);
      expect(_pills(tester), ['Particular', 'Arena', 'Centro']);
      expect(_button(tester), 'Encontrar professor');
    });

    testWidgets('recusar: o cartão sai e o foco vai para o seguinte', (
      tester,
    ) async {
      final (router, repo) = await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one, _two]),
      );
      await _tap(tester, 'center-invite-decline-s1');
      expect(repo.calls, ['invite s1 false']);
      expect(find.text('Convite recusado'), findsOneWidget);
      expect(_key('center-invite-s1'), findsNothing);
      expect(_pills(tester).first, 'Convite');
      expect(_key('center-invite-accept-s2'), findsOneWidget);
      expect(tester.getTopLeft(_key('center-invite-s2')).dx, 20);

      await _tap(tester, 'center-invite-decline-s2');
      expect(_pills(tester), ['Particular', 'Arena', 'Centro']);
      expect(_button(tester), 'Encontrar professor');
      expect(tester.getTopLeft(_key('training-add-private')).dx, 20);
      expect(router.state.uri.path, '/treinos/adicionar');
      await _settle(tester, 50);
      expect(find.text('Convite recusado'), findsNothing);
    });

    testWidgets('erro do servidor: avisa e o convite continua', (tester) async {
      final (_, repo) = await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one]),
      );
      repo.refuse = true;
      await _tap(tester, 'center-invite-decline-s1');
      expect(find.text('Convite vencido.'), findsOneWidget);
      expect(_button(tester), 'Aceitar convite');
      expect(_buttonOn(tester), isTrue);
      await _settle(tester, 50);
    });

    testWidgets('sair da tela no meio do envio não quebra', (tester) async {
      final (router, repo) = await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one]),
      );
      repo.gate = Completer<void>();
      await _tap(tester, 'center-invite-accept-s1');
      router.go('/treinos');
      await _settle(tester);
      repo.gate!.complete();
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, '/treinos');
    });
  });

  group('telas difíceis', () {
    const data = MyTrainingCentersData(
      invites: [_one, _two, _bare],
      unverifiedInvites: 1,
    );
    for (final (name, size, scale) in [
      ('360×640', const Size(360, 640), 1.0),
      ('360×640 com letra 1.3', const Size(360, 640), 1.3),
      ('390×844 com letra 1.3', const Size(390, 844), 1.3),
      ('tablet', const Size(1024, 1366), 1.0),
    ]) {
      testWidgets('$name: nada estoura e o botão não some', (tester) async {
        await _pump(tester, data: data, size: size, textScale: scale);
        for (final id in [
          'email',
          'invite-s1',
          'invite-s2',
          'invite-s3',
          'private',
          'arena',
          'center',
        ]) {
          await _pill(tester, id);
          expect(tester.takeException(), isNull, reason: id);
          expect(
            tester
                .widget<TrainingAddPills>(find.byType(TrainingAddPills))
                .active,
            id,
          );
          final dock = tester.getRect(find.byType(TrainingAddDock));
          expect(dock.height, 56, reason: id);
          expect(dock.bottom, lessThanOrEqualTo(size.height), reason: id);
        }
      });
    }

    for (final scale in [1.0, 1.3]) {
      testWidgets('teclado em 360×640, letra $scale: código, recado e Entrar '
          'acima dele', (tester) async {
        await _pump(tester, size: const Size(360, 640), textScale: scale);
        await _openCode(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await _type(tester, 'aaabbb');
        await _tap(tester, 'training-add-code-join');
        expect(tester.takeException(), isNull);
        final message = tester.getRect(_key('training-add-code-message'));
        final dock = tester.getRect(find.byType(TrainingAddDock));
        final card = tester.getRect(_key('training-add-code'));
        expect(find.text('Código não encontrado.'), findsOneWidget);
        expect(message.bottom, lessThanOrEqualTo(card.bottom));
        expect(card.bottom, lessThan(dock.top));
        expect(dock.bottom, lessThanOrEqualTo(360));
      });
    }

    testWidgets('menos movimento: troca direta, sem quadro pendente', (
      tester,
    ) async {
      final (_, repo) = await _pump(
        tester,
        data: const MyTrainingCentersData(invites: [_one]),
        still: true,
      );
      await tester.ensureVisible(_key('training-add-pill-center'));
      await tester.pump();
      await tester.tap(_key('training-add-pill-center'));
      await tester.pump();
      await tester.pump();
      expect(tester.getTopRight(_key('training-add-center')).dx, 370);
      await tester.tap(_key('training-add-code-toggle'));
      await tester.pump();
      expect(_key('training-add-code'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 10));
      await _type(tester, 'aaabbb');
      await tester.tap(_key('training-add-code-join'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Código não encontrado.'), findsOneWidget);
      await _pill(tester, 'invite-s1');
      await _tap(tester, 'center-invite-decline-s1');
      expect(repo.calls.last, 'invite s1 false');
      expect(_key('center-invite-s1'), findsNothing);
      expect(tester.takeException(), isNull);
      await _settle(tester, 50);
    });

    testWidgets('tema claro monta todos os cartões', (tester) async {
      await _pump(tester, data: data, light: true);
      await _openCode(tester);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('leitor de tela: pílula selecionada, voltar e fechar', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Particular').first),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Arena').first),
      isSemantics(isButton: true, isSelected: false),
    );
    expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    await _openCode(tester);
    expect(find.bySemanticsLabel('Fechar código'), findsOneWidget);
    expect(
      tester.getSemantics(_key('training-add-code-field')),
      isSemantics(isTextField: true, label: 'Código de entrada do centro'),
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
