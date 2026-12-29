import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/registration_partner_seat/partner_seat_search.dart';

import 'partner_seat_test_support.dart';

void main() {
  late List<String> asked;
  late Map<String, Completer<List<AppUserProfile>>> answers;
  late PartnerSeatSearch search;

  setUp(() {
    asked = [];
    answers = {};
    search = PartnerSeatSearch((query) {
      asked.add(query);
      return (answers[query] = Completer()).future;
    });
  });

  // `testWidgets` pelo relógio de mentira.
  Future<void> pause(WidgetTester tester) =>
      tester.pump(PartnerSeatSearch.debounce);

  testWidgets('abaixo de 3 letras não pergunta nada', (tester) async {
    search.type('ma');
    await pause(tester);

    expect(asked, isEmpty);
    expect(search.value.isActive, isFalse);
    search.dispose();
  });

  testWidgets('espera a pausa e faz uma pergunta só', (tester) async {
    search.type('mar');
    await tester.pump(const Duration(milliseconds: 200));
    search.type('mari');
    await tester.pump(const Duration(milliseconds: 200));
    expect(asked, isEmpty);

    await pause(tester);
    expect(asked, ['mari']);
    search.dispose();
  });

  testWidgets('desde a tecla até a resposta está carregando', (tester) async {
    search.type('mar');
    expect(search.value.isLoading, isTrue);
    expect(search.value.answered, isNull);

    await pause(tester);
    expect(search.value.isLoading, isTrue);

    answers['mar']!.complete([seatMari]);
    await tester.pump();
    expect(search.value.isLoading, isFalse);
    expect(search.value.results, [seatMari]);
    search.dispose();
  });

  testWidgets('resposta atrasada não passa na frente da nova', (tester) async {
    search.type('mar');
    await pause(tester);
    search.type('caro');
    await pause(tester);

    answers['caro']!.complete([seatCarol]);
    await tester.pump();
    answers['mar']!.complete([seatMari]);
    await tester.pump();

    expect(search.value.answered, 'caro');
    expect(search.value.results, [seatCarol]);
    search.dispose();
  });

  testWidgets('apagar a busca descarta a que estava no ar', (tester) async {
    search.type('mar');
    await pause(tester);
    search.type('');
    answers['mar']!.complete([seatMari]);
    await tester.pump();

    expect(search.value.isActive, isFalse);
    expect(search.value.results, isEmpty);
    search.dispose();
  });

  testWidgets('falha não é "ninguém encontrado", e dá para repetir', (
    tester,
  ) async {
    search.type('mar');
    await pause(tester);
    answers['mar']!.completeError(Exception('rede'));
    await tester.pump();
    expect(search.value.hasFailed, isTrue);
    expect(search.value.answered, isNull);

    search.retry();
    answers['mar']!.complete([seatMari]);
    await tester.pump();
    expect(asked, ['mar', 'mar']);
    expect(search.value.results, [seatMari]);
    search.dispose();
  });

  testWidgets('resposta depois de fechar a tela é ignorada', (tester) async {
    search.type('mar');
    await pause(tester);
    search.dispose();
    answers['mar']!.complete([seatMari]);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
