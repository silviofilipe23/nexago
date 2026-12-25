import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_duo.dart';

import 'focus_passe_fixtures.dart';

void main() {
  test('dois nomes: uma linha até 16 letras, depois um por linha', () {
    expect(focusNameLines('Lucas', 'Caio'), ['Lucas\u00A0& Caio']);
    expect(focusNameLines('Fernanda', 'Bruna'), ['Fernanda\u00A0& Bruna']);
    expect(focusNameLines('Fernanda', 'Brunna'), ['Fernanda\u00A0&', 'Brunna']);
    expect(focusDuoLines(duo(['Lucas', 'Caio']).players, fallback: 'x'), [
      'Lucas\u00A0& Caio',
    ]);
    expect(focusDuoLines(const [], fallback: 'Equipe Sol'), ['Equipe Sol']);
  });

  testWidgets('elenco com um só: o confronto não guarda o lugar do segundo, a '
      'lista guarda', (tester) async {
    final one = duo(['Lucas']).players;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            FocusDuo(players: one, name: 'Lucas', isMe: false),
            FocusDuoAvatars(key: const Key('list'), players: one),
          ],
        ),
      ),
    );
    final inDuo = find.descendant(
      of: find.byType(FocusDuo),
      matching: find.byType(FocusDuoAvatars),
    );
    expect(tester.getSize(inDuo).width, 32);
    expect(tester.getSize(find.byKey(const Key('list'))).width, 60);
  });
}
