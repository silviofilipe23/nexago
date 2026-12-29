import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/not_going_note.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/not_going/not_going_credit_strip.dart';
import 'package:nexago_app/features/athlete_training/presentation/widgets/not_going/not_going_look.dart';

import '../../athlete/class_ticket/class_ticket_fixtures.dart';
import '../../athlete/class_ticket/class_ticket_test_support.dart';
import 'not_going_test_support.dart';

const _autoPause = Duration(milliseconds: 900);

final _sheet = notGoingKey('sheet');
final _done = notGoingKey('done');
final _pick = notGoingKey('pick-makeup');
final _makeupPage = find.text('reposição cr1');

Finder _inSheet(String text) =>
    find.descendant(of: _sheet, matching: find.text(text));

void main() {
  setUpAll(setUpClassTicketTests);

  group('o recado', () {
    testWidgets('mostra para quem vai, a frase e o crédito', (tester) async {
      await openNotGoingSheet(tester);

      expect(find.text('Para Bruno Lima'), findsOneWidget);
      expect(find.text('Bia não vai à aula\nde seg 28, 19:00'), findsOneWidget);
      expect(find.text('Você ganha 1 crédito de reposição'), findsOneWidget);
      expect(notGoingKey('notify'), findsOneWidget);
      expect(notGoingKey('makeup'), findsOneWidget);
    });

    testWidgets('sem o nome do atleta, fala com ele', (tester) async {
      await openNotGoingSheet(tester, athlete: '');

      expect(
        find.text('Você não vai à aula\nde seg 28, 19:00'),
        findsOneWidget,
      );
    });

    testWidgets('motivo e mensagem entram no cartão e no envio', (
      tester,
    ) async {
      final server = await openNotGoingSheet(tester);
      await tapNotGoing(tester, 'reason-health');
      await tester.enterText(notGoingKey('message'), 'Torci o pé');
      await settleTicket(tester);

      // No campo e no cartão; o motivo, na tecla e na etiqueta.
      expect(find.text('Torci o pé'), findsNWidgets(2));
      expect(find.text('Saúde / lesão'), findsNWidgets(2));

      await tapNotGoing(tester, 'notify');
      expect(server.sent, [(reason: 'health', message: 'Torci o pé')]);
    });

    testWidgets('a mensagem para em 280 e o contador avisa', (tester) async {
      await openNotGoingSheet(tester);
      await tester.enterText(notGoingKey('message'), 'a' * 100);
      await settleTicket(tester);
      expect(find.textContaining('/280'), findsNothing);

      await tester.enterText(notGoingKey('message'), 'a' * 400);
      await settleTicket(tester);
      expect(find.text('280/280'), findsOneWidget);
    });

    testWidgets('o prazo vence com a folha aberta', (tester) async {
      var now = ticketBefore;
      await openNotGoingSheet(tester, clock: () => now);
      expect(notGoingKey('makeup'), findsOneWidget);

      now = ticketCheckIn;
      await tester.pump(const Duration(seconds: 21));
      await settleTicket(tester);

      expect(find.text('Sem crédito de reposição'), findsOneWidget);
      expect(notGoingKey('makeup'), findsNothing);
    });
  });

  group('encaixe: sair da aula', () {
    for (final (kind, title, action, done) in [
      (
        'makeup',
        'Sair desta reposição',
        'Sair da reposição',
        'Reposição desmarcada',
      ),
      (
        'trial',
        'Sair desta aula experimental',
        'Sair da aula',
        'Aula experimental desmarcada',
      ),
    ]) {
      final credit = kind == 'makeup' ? 'returned' : null;

      testWidgets('$kind não pede motivo nem mensagem', (tester) async {
        final handle = tester.ensureSemantics();
        await openNotGoingSheet(tester, entry: ticketEntry(kind: kind));

        expect(find.text(title), findsOneWidget);
        expect(find.text(action), findsOneWidget);
        expect(notGoingKey('message'), findsNothing);
        expect(notGoingKey('makeup'), findsNothing);
        for (final (id, label) in kNotGoingReasons) {
          expect(notGoingKey('reason-$id'), findsNothing);
          expect(_inSheet(label), findsNothing);
        }
        expect(find.bySemanticsLabel(RegExp('Recado|Motivo')), findsNothing);
        handle.dispose();
      });

      testWidgets('$kind sai com a mesma chamada de antes', (tester) async {
        final server = await openNotGoingSheet(
          tester,
          entry: ticketEntry(kind: kind),
          outcome: ClassRsvpResult(credit: credit),
        );
        final gate = server.gate = Completer<void>();
        await tapNotGoing(tester, 'notify');
        expect(find.text('Saindo'), findsOneWidget);
        gate.complete();
        await settleTicket(tester);

        expect(server.sent, [(reason: 'work', message: '')]);
        expect(find.text(done), findsOneWidget);
        expect(_inSheet('Você saiu da lista desta aula'), findsOneWidget);
        expect(_inSheet('Desmarcada'), findsOneWidget);
        expect(
          find.text('O crédito voltou para você'),
          credit == null ? findsNothing : findsOneWidget,
        );
        expect(_pick, findsNothing);
        await tapNotGoing(tester, 'done');
        expect(_sheet, findsNothing);
      });

      testWidgets('$kind não deixa buraco entre o cartão e o botão', (
        tester,
      ) async {
        await openNotGoingSheet(tester, entry: ticketEntry(kind: kind));

        final frame = tester.getRect(find.byType(NotGoingStripFrame));
        final button = tester.getRect(notGoingKey('notify'));
        expect(button.top - frame.bottom, NotGoingLook.gap);
      });

      testWidgets('$kind cabe na tela baixa com fonte grande', (tester) async {
        await openNotGoingSheet(
          tester,
          entry: ticketEntry(kind: kind),
          outcome: ClassRsvpResult(credit: credit),
          size: const Size(320, 568),
          safeArea: const EdgeInsets.only(top: 20),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        await _revealAndTap(tester, notGoingKey('notify'));
        await _revealAndTap(tester, _done);
        expect(_sheet, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('falha inesperada fala em sair, não em aviso', (tester) async {
      final server = await openNotGoingSheet(
        tester,
        entry: ticketEntry(kind: 'trial'),
      );
      server.crash = const FormatException('interno');
      await tapNotGoing(tester, 'notify');

      expect(
        find.textContaining('Não foi possível sair da aula'),
        findsOneWidget,
      );
    });
  });

  group('o resultado', () {
    testWidgets('"Só avisar" fica na folha até fechar, sem snackbar', (
      tester,
    ) async {
      await openNotGoingSheet(tester);
      await tapNotGoing(tester, 'notify');
      await tester.pump(_autoPause * 3);

      expect(_sheet, findsOneWidget);
      expect(find.text('crédito de reposição'), findsOneWidget);
      expect(find.text('Vale até 27 jan'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await tapNotGoing(tester, 'done');
      expect(_sheet, findsNothing);
      expect(_makeupPage, findsNothing);
    });

    testWidgets('"Escolher horário" abre a reposição com o crédito', (
      tester,
    ) async {
      await openNotGoingSheet(tester);
      await tapNotGoing(tester, 'notify');
      await tester.tap(_pick);
      await settleTicket(tester);

      expect(_sheet, findsNothing);
      expect(_makeupPage, findsOneWidget);
    });

    testWidgets('"Avisar e repor" mostra o resultado e segue sozinho', (
      tester,
    ) async {
      await openNotGoingSheet(tester);
      await tester.tap(notGoingKey('makeup'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(_sheet, findsOneWidget);
      expect(find.text('Você avisou que não vai'), findsWidgets);

      await tester.pump(_autoPause);
      await settleTicket(tester);
      expect(_sheet, findsNothing);
      expect(_makeupPage, findsOneWidget);
    });

    testWidgets('fechar durante a pausa não derruba a tela de trás', (
      tester,
    ) async {
      await openNotGoingSheet(tester);
      await tester.tap(notGoingKey('makeup'));
      await tester.pump(const Duration(milliseconds: 800));
      // Pelo véu: a folha ainda está saindo quando a pausa vence.
      await tester.tapAt(const Offset(195, 60));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 60));
      await settleTicket(tester);

      expect(_sheet, findsNothing);
      expect(find.text('Não vou'), findsNothing);
      expect(find.text('Você avisou que não vai'), findsOneWidget);
    });

    for (final (credit, title) in [
      ('late', 'Em cima da hora não gera crédito'),
      ('limit', 'Sem crédito desta vez'),
      ('disabled', null),
      (null, null),
      ('novidade', null),
    ]) {
      testWidgets('"Avisar e repor" com $credit fica no resultado', (
        tester,
      ) async {
        await openNotGoingSheet(
          tester,
          outcome: ClassRsvpResult(credit: credit),
        );
        await tapNotGoing(tester, 'makeup');
        await tester.pump(_autoPause * 2);
        await settleTicket(tester);

        expect(_sheet, findsOneWidget);
        expect(_done, findsOneWidget);
        expect(_pick, findsNothing);
        expect(find.text('crédito de reposição'), findsNothing);
        if (title != null) expect(_inSheet(title), findsOneWidget);
      });
    }
  });

  group('enviando e erro', () {
    testWidgets('trava tudo, inclusive fechar', (tester) async {
      final server = await openNotGoingSheet(tester);
      final gate = server.gate = Completer<void>();
      await tapNotGoing(tester, 'notify');
      expect(find.text('Enviando'), findsOneWidget);

      await tester.tap(notGoingKey('makeup'), warnIfMissed: false);
      await tester.tap(notGoingKey('reason-travel'), warnIfMissed: false);
      await tester.tapAt(const Offset(195, 60));
      await tester.binding.handlePopRoute();
      await tester.fling(
        find.text('Para Bruno Lima'),
        const Offset(0, 500),
        2000,
      );
      await settleTicket(tester);
      expect(_sheet, findsOneWidget);
      expect(find.text('Viagem'), findsOneWidget);
      expect(server.sent, hasLength(1));

      gate.complete();
      await settleTicket(tester);
      expect(_done, findsOneWidget);
    });

    testWidgets('o erro aparece, destrava e some ao tentar de novo', (
      tester,
    ) async {
      const message = 'A aula já começou.';
      final server = await openNotGoingSheet(tester);
      server.failure = const ClassPresenceException(message);
      await tapNotGoing(tester, 'notify');
      expect(find.text(message), findsOneWidget);
      expect(_done, findsNothing);

      server.failure = null;
      final gate = server.gate = Completer<void>();
      await tapNotGoing(tester, 'notify');
      expect(find.text(message), findsNothing);
      gate.complete();
      await settleTicket(tester);
      expect(_done, findsOneWidget);
    });

    testWidgets('falha inesperada não prende a folha nem mostra o erro cru', (
      tester,
    ) async {
      final server = await openNotGoingSheet(tester);
      server.crash = const FormatException('interno');
      await tapNotGoing(tester, 'notify');

      expect(
        find.textContaining('Não foi possível enviar o aviso'),
        findsOneWidget,
      );
      expect(find.textContaining('interno'), findsNothing);
      await tapNotGoing(tester, 'close');
      expect(_sheet, findsNothing);
    });

    testWidgets('arrastar fecha quando não há envio', (tester) async {
      final server = await openNotGoingSheet(tester);
      await tester.fling(
        find.text('Para Bruno Lima'),
        const Offset(0, 500),
        2000,
      );
      await settleTicket(tester);

      expect(_sheet, findsNothing);
      expect(server.sent, isEmpty);
    });
  });

  group('acessibilidade', () {
    testWidgets('motivo diz o escolhido, cartão é uma frase, fechar tem nome', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openNotGoingSheet(tester);

      expect(
        tester.getSemantics(notGoingKey('reason-work')),
        isSemantics(isButton: true, isSelected: true, label: 'Trabalho'),
      );
      expect(
        tester.getSemantics(notGoingKey('reason-health')),
        isSemantics(isButton: true, isSelected: false),
      );
      expect(
        tester.getSemantics(notGoingKey('close')),
        isSemantics(isButton: true, label: 'Fechar'),
      );
      expect(
        find.bySemanticsLabel(
          'Recado para o professor. Bia não vai à aula de seg 28, 19:00. '
          'Vôlei Intermediário A · Arena CFC. Motivo: Trabalho',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('o resultado é anunciado', (tester) async {
      final spoken = <String>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        SystemChannels.accessibility,
        (message) async {
          if (message case {'type': 'announce', 'data': final Map data}) {
            spoken.add('${data['message']}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler(SystemChannels.accessibility, null),
      );
      await openNotGoingSheet(tester);
      await tapNotGoing(tester, 'notify');

      expect(spoken, hasLength(1));
      expect(spoken.single, contains('crédito'));
    });

    testWidgets('alvos de toque têm pelo menos 44', (tester) async {
      await openNotGoingSheet(
        tester,
        size: const Size(320, 568),
        safeArea: const EdgeInsets.only(top: 20),
      );
      for (final id in [
        'close',
        'reason-work',
        'reason-health',
        'reason-travel',
        'reason-other',
        'notify',
        'makeup',
      ]) {
        final size = tester.getSize(notGoingKey(id));
        expect(size.shortestSide, greaterThanOrEqualTo(44), reason: id);
      }
    });

    for (final brightness in Brightness.values) {
      test('contraste de pelo menos 4,5 no tema ${brightness.name}', () {
        final pairs = _textPairs(AppThemeColors.ofBrightness(brightness));
        for (final MapEntry(key: name, value: (text, back)) in pairs.entries) {
          expect(
            _contrast(text, back),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
      });
    }
  });

  group('cabe', () {
    const small = Size(320, 568);
    const phones = [
      (small, EdgeInsets.only(top: 20)),
      (Size(360, 640), EdgeInsets.only(top: 24)),
      (ticketPhone, ticketPhoneSafe),
      (Size(1024, 768), EdgeInsets.only(top: 24, bottom: 20)),
    ];
    for (final brightness in Brightness.values) {
      for (final (size, safeArea) in phones) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final name =
              '${size.width.toInt()}x${size.height.toInt()} fonte $scale '
              '${brightness.name}';
          testWidgets(name, (tester) async {
            await openNotGoingSheet(
              tester,
              size: size,
              safeArea: safeArea,
              brightness: brightness,
              textScale: scale,
            );
            await tester.enterText(notGoingKey('message'), 'recado ' * 40);
            await settleTicket(tester);
            expect(tester.takeException(), isNull);
            await _revealAndTap(tester, notGoingKey('notify'));
            await _revealAndTap(tester, _done);
            expect(_sheet, findsNothing);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    for (final (size, safeArea, keyboard) in [
      (small, const EdgeInsets.only(top: 20), 253.0),
      (ticketPhone, ticketPhoneSafe, 336.0),
    ]) {
      testWidgets('teclado em ${size.width.toInt()}: campo e botões à vista', (
        tester,
      ) async {
        await openNotGoingSheet(tester, size: size, safeArea: safeArea);
        await tester.tap(notGoingKey('message'));
        await raiseKeyboard(tester, keyboard);
        await tester.enterText(notGoingKey('message'), 'a b ' * 70);
        await settleTicket(tester);

        final top = size.height - keyboard;
        for (final id in ['message', 'notify', 'makeup']) {
          expect(notGoingKey(id).hitTestable(), findsOneWidget, reason: id);
          expect(tester.getRect(notGoingKey(id)).bottom, lessThan(top));
        }
        expect(tester.takeException(), isNull);

        await raiseKeyboard(tester, 0);
        expect(notGoingKey('reason-other'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final size in [small, ticketPhone]) {
      testWidgets('teclado e fonte 2 em ${size.width.toInt()}', (tester) async {
        await openNotGoingSheet(tester, size: size, textScale: 2);
        final field = notGoingKey('message');
        await _revealAndTap(tester, field);
        await raiseKeyboard(tester, 253);
        await tester.enterText(field, 'a b ' * 70);
        await settleTicket(tester);

        expect(tester.takeException(), isNull);
        expect(field.hitTestable(), findsOneWidget);
        final input = tester.widget<TextField>(field);
        expect(input.focusNode?.hasFocus, isTrue);
        await _revealAndTap(tester, notGoingKey('notify'));
        expect(_done, findsOneWidget);
      });
    }

    testWidgets('na tela baixa os motivos ficam à vista', (tester) async {
      await openNotGoingSheet(
        tester,
        size: small,
        safeArea: const EdgeInsets.only(top: 20),
      );
      await tapNotGoing(tester, 'reason-travel');
      expect(find.text('Viagem'), findsNWidgets(2));
    });
  });

  testWidgets('com movimento ligado, chega ao mesmo resultado', (tester) async {
    await openNotGoingSheet(tester, still: false);
    await tapNotGoing(tester, 'notify');
    await settleTicket(tester);

    expect(find.text('crédito de reposição'), findsOneWidget);
    await tapNotGoing(tester, 'done');
    expect(_sheet, findsNothing);
    expect(tester.takeException(), isNull);
  });
}

/// Com a letra grande em tela baixa, os botões podem estar abaixo da dobra.
Future<void> _revealAndTap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await settleTicket(tester);
}

Map<String, (Color, Color)> _textPairs(AppThemeColors c) {
  final paper = NotGoingPaper.of(c);
  final sheets = NotGoingLook.sheet(c);
  return {
    for (final (i, back) in sheets.indexed) ...{
      'título na folha $i': (c.onSurface, back),
      'apoio na folha $i': (NotGoingLook.support(c), back),
      'erro na folha $i': (NotGoingLook.error(c), back),
    },
    for (final (i, back) in paper.fill.indexed) ...{
      'frase $i': (paper.ink, back),
      'mensagem $i': (paper.body, back),
      'turma $i': (paper.soft, back),
    },
    'etiqueta': (paper.onTag, paper.tag),
    'enviado': (NotGoingPaper.onSent, NotGoingPaper.sent),
    for (final tone in NotGoingTone.values) ..._stripPairs(c, tone),
    for (final (i, back) in NotGoingLook.tile(c).indexed)
      'motivo $i': (c.onSurface, back),
    for (final (i, back) in NotGoingLook.glass(c).indexed)
      'botão neutro $i': (NotGoingLook.support(c), back),
    for (final (i, back) in NotGoingLook.brand.indexed)
      'botão laranja $i': (NotGoingLook.ink, back),
    for (final (i, back) in NotGoingLook.credit.indexed)
      'botão azul $i': (NotGoingLook.ink, back),
    'dica do campo': (NotGoingLook.support(c), NotGoingLook.field(c)),
    'contador cheio': (c.pending, NotGoingLook.field(c)),
  };
}

Map<String, (Color, Color)> _stripPairs(AppThemeColors c, NotGoingTone tone) {
  final strip = NotGoingStripPalette.of(c, tone);
  return {
    'faixa ${tone.name}: título': (strip.title, strip.fill),
    'faixa ${tone.name}: texto': (strip.text, strip.fill),
  };
}

double _contrast(Color text, Color back) {
  final a = Color.alphaBlend(text, back).computeLuminance() + 0.05;
  final b = back.computeLuminance() + 0.05;
  return a > b ? a / b : b / a;
}
