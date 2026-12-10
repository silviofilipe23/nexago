import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/birthday_gift/application/birthday_gift_providers.dart';
import 'package:nexago_app/features/birthday_gift/domain/birthday_gift.dart';
import 'package:nexago_app/features/birthday_gift/infrastructure/firestore_birthday_gift_repository.dart';
import 'package:nexago_app/features/birthday_gift/presentation/birthday_gift_page.dart';
import 'package:nexago_app/features/birthday_gift/presentation/widgets/birthday_gift_home_card.dart';

import 'birthday_gift_domain_test.dart' show grantMap;

class _FakeRepository implements BirthdayGiftRepository {
  _FakeRepository(this.byYear);

  final Map<int, Map<String, dynamic>> byYear;
  final opened = <int>[];

  @override
  Stream<BirthdayGift?> watch(String uid, int year) {
    final data = byYear[year];
    return Stream.value(
      data == null ? null : BirthdayGift.fromMap('${year}_$uid', data),
    );
  }

  @override
  Future<void> markOpened(String uid, int year) async => opened.add(year);
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  required _FakeRepository repository,
  DateTime? now,
}) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(body: home)),
      GoRoute(
        path: AppRoutes.birthdayGift,
        builder: (_, state) =>
            Text('ROTA:presente:${state.pathParameters['year']}'),
      ),
      GoRoute(
          path: AppRoutes.store, builder: (_, _) => const Text('ROTA:loja')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        birthdayGiftRepositoryProvider.overrideWithValue(repository),
        birthdayGiftUidProvider.overrideWith((ref) => 'u1'),
        birthdayGiftClockProvider.overrideWithValue(
          () => now ?? DateTime(2026, 12, 10, 10),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Início: card do presente leva à tela do ano', (tester) async {
    await _pump(
      tester,
      home: const BirthdayGiftHomeCard(),
      repository: _FakeRepository({2026: grantMap()}),
    );
    expect(find.text('Parabéns, Marina!'), findsOneWidget);
    expect(find.text('15% na Loja · faltam 30 dias'), findsOneWidget);
    await tester.tap(find.byKey(const Key('birthday-gift-home-card')));
    await tester.pumpAndSettle();
    expect(find.text('ROTA:presente:2026'), findsOneWidget);
  });

  testWidgets('Início: sem presente, o card não aparece', (tester) async {
    await _pump(
      tester,
      home: const BirthdayGiftHomeCard(),
      repository: _FakeRepository({}),
    );
    expect(find.byKey(const Key('birthday-gift-home-card')), findsNothing);
  });

  testWidgets('Meu presente: mostra o cupom, marca aberto e copia o código', (
    tester,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final repository = _FakeRepository({2026: grantMap()});
    await _pump(
      tester,
      home: const BirthdayGiftPage(year: 2026),
      repository: repository,
    );
    expect(find.text('15% off'), findsOneWidget);
    expect(find.text('NIVERABC234'), findsOneWidget);
    expect(
      find.text(
          'Vale até 08/01 · faltam 30 dias · um uso · pedido a partir de R\$ 80'),
      findsOneWidget,
    );
    expect(repository.opened, [2026]);

    await tester.tap(find.byKey(const Key('birthday-gift-use-store')));
    await tester.pumpAndSettle();
    expect(copied, ['NIVERABC234']);
    expect(find.text('ROTA:loja'), findsOneWidget);
  });

  testWidgets('Meu presente: cupom vencido não deixa usar', (tester) async {
    await _pump(
      tester,
      home: const BirthdayGiftPage(year: 2026),
      repository: _FakeRepository({2026: grantMap()}),
      now: DateTime(2027, 1, 20),
    );
    expect(find.text('Cupom vencido'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Cupom vencido'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('Meu presente: sem presente no ano mostra o vazio',
      (tester) async {
    await _pump(
      tester,
      home: const BirthdayGiftPage(year: 2026),
      repository: _FakeRepository({}),
    );
    expect(find.text('Nenhum presente por aqui'), findsOneWidget);
  });
}
