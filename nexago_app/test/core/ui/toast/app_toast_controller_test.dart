import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/ui/toast/app_toast.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';

void main() {
  late AppToastController controller;

  setUp(() => controller = AppToastController());

  group('formato', () {
    test('mensagem curta sem corpo nem ação vira cápsula de 3 s', () {
      controller.show(title: 'Em breve.');

      expect(controller.stack, isEmpty);
      expect(controller.pill?.title, 'Em breve.');
      expect(controller.pill?.duration, AppToastController.compactDuration);
    });

    test('mensagem com corpo vira cartão de 5 s', () {
      controller.show(title: 'Salvo', body: 'Seu perfil foi atualizado.');

      expect(controller.pill, isNull);
      expect(controller.stack.single.duration,
          AppToastController.plainDuration);
    });

    test('mensagem longa de uma frase só vira cartão', () {
      controller.show(title: 'Não foi possível abrir o mapa.');

      expect(controller.pill, isNull);
      expect(controller.stack, hasLength(1));
    });

    test('ação estica o tempo para 8 s e impede a cápsula', () {
      controller.show(
        title: 'Sem conexão',
        action: AppToastAction(label: 'Tentar novamente', onPressed: () {}),
      );

      expect(controller.pill, isNull);
      expect(controller.stack.single.duration,
          AppToastController.actionDuration);
      expect(controller.stack.single.hasInlineAction, isFalse);
    });

    test('ação curta cabe na linha do texto', () {
      controller.show(
        title: 'Reserva confirmada',
        action: AppToastAction(label: 'Ver reserva', onPressed: () {}),
      );

      expect(controller.stack.single.hasInlineAction, isTrue);
    });

    test('duração pedida vale mais que a do desenho', () {
      controller.show(
        title: 'Processando seu pagamento agora',
        duration: const Duration(seconds: 12),
      );

      expect(controller.stack.single.duration, const Duration(seconds: 12));
    });

    test('corpo em branco conta como sem corpo', () {
      controller.show(title: 'Copiado', body: '  ');

      expect(controller.pill?.title, 'Copiado');
    });
  });

  group('pilha', () {
    test('o mais novo fica na frente e a pilha para em três', () {
      for (var i = 1; i <= 4; i++) {
        controller.show(title: 'Aviso número $i da fila', body: 'Corpo');
      }

      expect(
        controller.stack.map((t) => t.title),
        [
          'Aviso número 4 da fila',
          'Aviso número 3 da fila',
          'Aviso número 2 da fila',
        ],
      );
    });

    test('aviso repetido volta para a frente e recomeça, sem duplicar', () {
      final first = controller.show(title: 'Sem conexão', body: 'Verifique.');
      controller.show(title: 'Outro aviso qualquer', body: 'Corpo');
      final again = controller.show(title: 'Sem conexão', body: 'Verifique.');

      expect(again, first);
      expect(controller.stack, hasLength(2));
      expect(controller.stack.first.id, first);
      expect(controller.stack.first.generation, 1);
    });

    test('tom diferente não conta como repetido', () {
      controller.show(title: 'Sem conexão', body: 'Verifique.');
      controller.show(
        title: 'Sem conexão',
        body: 'Verifique.',
        tone: AppToastTone.error,
      );

      expect(controller.stack, hasLength(2));
    });

    test('cápsula repetida recomeça; outra cápsula substitui', () {
      final a = controller.show(title: 'Em breve.');
      expect(controller.show(title: 'Em breve.'), a);
      expect(controller.pill?.generation, 1);

      final b = controller.show(title: 'Copiado');
      expect(b, isNot(a));
      expect(controller.pill?.title, 'Copiado');
    });

    test('dispensar tira só o aviso pedido', () {
      final a = controller.show(title: 'Primeiro aviso da fila', body: 'a');
      final b = controller.show(title: 'Segundo aviso da fila', body: 'b');

      controller.dismiss(a);

      expect(controller.stack.single.id, b);
      controller.dismiss(999);
      expect(controller.stack.single.id, b);
    });
  });

  group('tempo', () {
    test('só o cartão da frente conta tempo', () {
      final back = controller.show(title: 'Primeiro aviso da fila', body: 'a');
      final front = controller.show(title: 'Segundo aviso da fila', body: 'b');

      expect(controller.isRunning(front), isTrue);
      expect(controller.isRunning(back), isFalse);

      controller.dismiss(front);
      expect(controller.isRunning(back), isTrue);
    });

    test('dedo em cima pausa; soltar retoma', () {
      final id = controller.show(title: 'Primeiro aviso da fila', body: 'a');

      controller.hold(id);
      expect(controller.isRunning(id), isFalse);
      controller.release(id);
      expect(controller.isRunning(id), isTrue);
    });

    test('pilha aberta pausa todos os cartões, mas não a cápsula', () {
      controller.show(title: 'Primeiro aviso da fila', body: 'a');
      final front = controller.show(title: 'Segundo aviso da fila', body: 'b');
      final pill = controller.show(title: 'Copiado');

      controller.setExpanded(true);

      expect(controller.expanded, isTrue);
      expect(controller.isRunning(front), isFalse);
      expect(controller.isRunning(pill), isTrue);
    });

    test('pilha não abre com um cartão só e fecha quando sobra um', () {
      final a = controller.show(title: 'Primeiro aviso da fila', body: 'a');
      controller.setExpanded(true);
      expect(controller.expanded, isFalse);

      controller.show(title: 'Segundo aviso da fila', body: 'b');
      controller.setExpanded(true);
      expect(controller.expanded, isTrue);

      controller.dismiss(a);
      expect(controller.expanded, isFalse);
    });

    test('ação em andamento segura o aviso', () {
      final id = controller.show(
        title: 'Sem conexão',
        action: AppToastAction(label: 'Tentar novamente', onPressed: () {}),
      );

      controller.setBusy(id, true);
      expect(controller.isRunning(id), isFalse);
      controller.setBusy(id, false);
      expect(controller.isRunning(id), isTrue);
    });

    test('segurar aviso que já saiu não deixa resto', () {
      final id = controller.show(title: 'Primeiro aviso da fila', body: 'a');
      controller.dismiss(id);
      var notified = 0;
      controller.addListener(() => notified++);

      controller.hold(id);
      controller.setBusy(id, true);

      expect(notified, 0);
    });
  });

  test('sem host a fila é esvaziada', () {
    controller.attachHost();
    controller.show(title: 'Primeiro aviso da fila', body: 'a');
    controller.show(title: 'Copiado');
    expect(controller.hasHost, isTrue);

    controller.detachHost();

    expect(controller.hasHost, isFalse);
    expect(controller.isEmpty, isTrue);
  });
}
