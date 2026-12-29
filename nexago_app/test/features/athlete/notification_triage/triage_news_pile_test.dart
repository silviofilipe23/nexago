import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

import 'notification_triage_test_support.dart';
import 'triage_news_test_support.dart';

const _open = NotificationTriageSession(openPiles: {'copa'});

/// Tudo à vista: a lista só monta o que cabe na tela.
const _tall = Size(390, 1600);

void main() {
  setUpAll(loadTriageFonts);

  testWidgets(
    'recolhida mostra total, não lidas, as duas mais novas e o resto',
    (tester) async {
      await pumpNews(tester, tournamentPile());

      expect(find.textContaining('Copa Verão', findRichText: true), findsOne);
      expect(find.textContaining('6', findRichText: true), findsOne);
      expect(find.text('4 não lidas'), findsWidgets);
      expect(find.text('Recado do organizador'), findsOne);
      expect(find.text('Chave atualizada'), findsOne);
      expect(find.text('Resultado lançado'), findsNothing);
      expect(find.text('Mais 4'), findsOne);
      expect(find.text('Limpar pilha'), findsNothing);
    },
  );

  testWidgets('tira do corpo o nome do torneio que já está no cabeçalho', (
    tester,
  ) async {
    await pumpNews(tester, tournamentPile());

    expect(
      find.text('Quadra 2 parada por 15 min. Jogos seguem nas quadras 1 e 3.'),
      findsOne,
    );
  });

  testWidgets('tocar abre no lugar e tocar de novo recolhe', (tester) async {
    final host = await pumpNews(tester, tournamentPile(), size: _tall);

    await tester.tap(find.text('Mais 4'));
    await tester.pumpAndSettle();

    expect(host.calls, ['toggle:copa']);
    expect(find.text('Tabela publicada'), findsOne);
    expect(find.text('Mais 4'), findsNothing);

    await tester.tap(find.byIcon(Icons.emoji_events_outlined));
    await tester.pumpAndSettle();

    expect(host.calls, ['toggle:copa', 'toggle:copa']);
    expect(find.text('Tabela publicada'), findsNothing);
  });

  testWidgets('"Marcar lidas" some depois de usada', (tester) async {
    final host = await pumpNews(
      tester,
      tournamentPile(),
      session: _open,
      size: _tall,
    );

    await tester.tap(find.text('Marcar lidas'));
    await tester.pumpAndSettle();

    expect(host.calls, ['readPile:copa']);
    expect(find.text('Marcar lidas'), findsNothing);
    expect(find.text('Todas lidas'), findsOne);
  });

  testWidgets('"Limpar pilha" leva a pilha inteira', (tester) async {
    final host = await pumpNews(
      tester,
      tournamentPile(),
      session: _open,
      size: _tall,
    );

    await tester.tap(find.text('Limpar pilha'));
    await tester.pumpAndSettle();

    expect(host.calls, ['dismissPile:copa']);
    expect(find.textContaining('Copa Verão', findRichText: true), findsNothing);
    expect(find.text('Novidades'), findsNothing);
  });

  testWidgets('linha de dentro abre ao tocar e mostra o menu ao segurar', (
    tester,
  ) async {
    final host = await pumpNews(
      tester,
      tournamentPile(),
      session: _open,
      size: _tall,
    );

    await tester.tap(find.text('Resultado lançado'));
    await tester.longPress(find.text('Check-in feito'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dispensar'));
    await tester.pumpAndSettle();

    expect(host.calls, ['open:p3', 'dismiss:p5']);
    expect(find.text('Check-in feito'), findsNothing);
    expect(find.text('Tabela publicada'), findsOne);
  });

  testWidgets('pagamento lido dentro da pilha mantém o botão', (tester) async {
    final host = await pumpNews(
      tester,
      [
        for (final id in ['a', 'b'])
          tournamentNews(id, tournamentId: 'open', read: true),
        paymentReminder('conta', read: true),
      ],
      session: const NotificationTriageSession(openPiles: {'open'}),
      size: _tall,
    );

    expect(find.text('Ver torneio'), findsNothing);
    await tester.tap(find.text('Pagar agora'));

    expect(host.calls, ['action:conta']);
  });

  testWidgets('leitor de tela sabe se a pilha está aberta', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpNews(tester, tournamentPile());

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Copa Verão, 6'))),
      isSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
