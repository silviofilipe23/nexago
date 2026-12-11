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
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith((ref) => Stream.value(null)),
        friendlyMatchToRespondProvider.overrideWith(
          (ref) => Stream<List<FriendlyMatch>>.error(
            Exception('permission-denied'),
          ),
        ),
        friendlyMatchCountersToRespondProvider
            .overrideWith((ref) => Stream.value(const [])),
        friendlyMatchActiveProvider.overrideWith(
          (ref) => Stream<List<FriendlyMatch>>.error(
            Exception('permission-denied'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    // Deixa os streams entregarem o erro antes de ler.
    container.listen(friendlyMatchPendingCountProvider, (_, __) {});
    container.listen(friendlyMatchToRespondProvider, (_, __) {});
    container.listen(friendlyMatchActiveProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(friendlyMatchActiveProvider).hasError, isTrue);

    expect(() => container.read(friendlyMatchPendingCountProvider),
        returnsNormally);
    expect(container.read(friendlyMatchPendingCountProvider), 0);
  });
}
