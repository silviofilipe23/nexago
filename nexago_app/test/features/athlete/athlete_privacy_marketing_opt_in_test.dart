import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/data/athlete_profile_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_active_sessions_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_privacy_security_page.dart';

class _FakeRepository extends AthleteProfileRepository {
  _FakeRepository(this.onSave)
    : super(_UnusedFirestore(), functions: _UnusedFunctions());

  final Future<void> Function() onSave;
  final List<(String, bool)> saved = [];

  @override
  Future<void> saveMarketingOptIn({
    required String uid,
    required bool optIn,
  }) async {
    saved.add((uid, optIn));
    await onSave();
  }
}

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedFunctions implements FirebaseFunctions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoSessions extends AthleteActiveSessionsNotifier {
  @override
  Future<AthleteActiveSessionsState> build() async =>
      const AthleteActiveSessionsState(isLoading: false);
}

/// O opt-in de marketing em Privacidade e segurança: é aqui que se cumpre o
/// "Pode desativar quando quiser" da inscrição em torneio.
void main() {
  const title = 'Avisos de novos torneios';
  final toggle = find.byKey(const ValueKey(title));

  Future<_FakeRepository> open(
    WidgetTester tester, {
    bool saved = false,
    Future<void> Function()? onSave,
  }) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository(onSave ?? () async {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          athleteProfileRepositoryProvider.overrideWithValue(repository),
          athleteActiveSessionsProvider.overrideWith(_NoSessions.new),
          athleteProfileProvider.overrideWith(
            (ref) => Stream.value(
              AthleteProfile(
                id: 'a1',
                name: 'Beatriz Martins',
                sport: '',
                level: '',
                city: '',
                marketingOptIn: saved,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const AthletePrivacySecurityPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  bool isOn(WidgetTester tester) => tester.widget<Switch>(toggle).value;

  testWidgets('mostra o valor salvo e grava o novo', (tester) async {
    final repository = await open(tester, saved: true);
    expect(find.text(title), findsOneWidget);
    expect(isOn(tester), isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(repository.saved, [('a1', false)]);
    expect(isOn(tester), isFalse);
  });

  testWidgets('falha ao gravar volta ao salvo e avisa', (tester) async {
    await open(tester, onSave: () => Future.error(Exception('rede')));
    await tester.tap(toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(isOn(tester), isFalse);
    expect(
      find.text('Não foi possível salvar. Tente novamente.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  testWidgets('sem rede a escrita fica na fila e o item não trava', (
    tester,
  ) async {
    final repository = await open(
      tester,
      onSave: () => Completer<void>().future,
    );
    await tester.tap(toggle);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(isOn(tester), isTrue);

    await tester.tap(toggle);
    await tester.pump(const Duration(seconds: 6));
    expect(repository.saved, [('a1', true), ('a1', false)]);
  });
}
