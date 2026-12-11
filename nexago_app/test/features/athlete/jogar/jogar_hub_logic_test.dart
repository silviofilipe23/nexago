import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_logic.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';

void main() {
  group('buildJogarHubLayout', () {
    test('com Bora Jogar ligado, a grade tem as quatro portas do protótipo B',
        () {
      final layout = buildJogarHubLayout(friendlyMatchEnabled: true);

      expect(layout.doors, [
        JogarDestination.courts,
        JogarDestination.clubinho,
        JogarDestination.boraJogar,
        JogarDestination.tournaments,
      ]);
      expect(layout.more.first, JogarDestination.classes);
      expect(layout.more, hasLength(5));
    });

    test('com Bora Jogar desligado, Aulas sobe para a grade sem repetir', () {
      final layout = buildJogarHubLayout(friendlyMatchEnabled: false);

      expect(layout.doors, hasLength(4));
      expect(layout.doors, isNot(contains(JogarDestination.boraJogar)));
      expect(layout.doors, contains(JogarDestination.classes));
      expect(layout.more, isNot(contains(JogarDestination.classes)));
      expect(layout.more, isNot(contains(JogarDestination.boraJogar)));
    });

    test('nenhum destino aparece duas vezes', () {
      for (final enabled in [true, false]) {
        final layout = buildJogarHubLayout(friendlyMatchEnabled: enabled);
        final all = [...layout.doors, ...layout.more];
        expect(all.toSet(), hasLength(all.length));
      }
    });
  });

  group('boraJogarBadgeLabel', () {
    test('some sem pendência', () {
      expect(boraJogarBadgeLabel(0), isNull);
      expect(boraJogarBadgeLabel(-1), isNull);
    });

    test('singular e plural', () {
      expect(boraJogarBadgeLabel(1), '1 pendente');
      expect(boraJogarBadgeLabel(3), '3 pendentes');
    });
  });

  group('openCourtBookingTab', () {
    test('abre a aba Jogar já no mapa de quadras', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(jogarTabViewProvider), JogarTabView.hub);

      openCourtBookingTab(container.read);

      expect(container.read(jogarTabViewProvider), JogarTabView.courts);
      expect(
        container.read(athleteShellTabIndexProvider),
        athleteShellJogarTabIndex,
      );
    });
  });

  test('selo do Bora Jogar conta zero quando a leitura falha', () async {
    Stream<List<FriendlyMatch>> denied() =>
        Stream<List<FriendlyMatch>>.error(Exception('permission-denied'));
    final container = ProviderContainer(
      overrides: [
        // Atleta logado: com uid vazio o contador sai 0 antes de ler nada.
        authProvider.overrideWith((ref) => Stream.value(_FakeUser('me'))),
        friendlyMatchInvitedProvider.overrideWith((ref) => denied()),
        friendlyMatchFillingProvider
            .overrideWith((ref) => Stream.value(const [])),
        friendlyMatchActiveProvider.overrideWith((ref) => denied()),
      ],
    );
    addTearDown(container.dispose);
    // Deixa os streams entregarem o erro antes de ler.
    container.listen(friendlyMatchPendingCountProvider, (_, __) {});
    container.listen(friendlyMatchInvitedProvider, (_, __) {});
    container.listen(friendlyMatchActiveProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(friendlyMatchInboxProvider).hasError, isTrue);
    expect(container.read(friendlyMatchActiveProvider).hasError, isTrue);

    expect(
      () => container.read(friendlyMatchPendingCountProvider),
      returnsNormally,
    );
    expect(container.read(friendlyMatchPendingCountProvider), 0);
  });
}

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
