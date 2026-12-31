// Acompanhamento da substituição com os providers de verdade por baixo: aqui
// só o que depende da FIAÇÃO deles. O desenho, os textos e cada regra estão em
// `substitution_turn/`.
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/domain/registration_spot/registration_spot_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_substitution_status_page.dart';

import 'substitution_turn/substitution_turn_test_support.dart';

void main() {
  group('sem loop de rebuild (regressão)', () {
    // A tela montava a lista de uids do elenco DENTRO do `build` e a passava
    // como argumento da family `registrationRosterProfilesProvider`. A family
    // guarda um provider por argumento comparando com `==`, e `List` compara
    // por identidade: cada frame criava um provider novo, que nascia
    // carregando, resolvia, reconstruía a tela, que montava outra lista... —
    // rebuild sem fim, com uma leitura de perfis por volta. No teste isso
    // aparecia como `pumpAndSettle timed out`; no aparelho, como bateria e
    // leituras do Firestore queimando enquanto o atleta ficasse na tela.
    testWidgets('a tela assenta e o provider de perfis é criado uma vez só', (
      tester,
    ) async {
      final espiao = _ContagemDeProvidersDeElenco();

      await tester.pumpWidget(
        ProviderScope(
          observers: [espiao],
          overrides: [
            authProvider.overrideWith(
              (ref) => Stream.value(MockUser(uid: 'bia', photoURL: '')),
            ),
            tournamentPartnerInviteProvider(
              'i1',
            ).overrideWith((ref) => Stream.value(turnInvite())),
            myTournamentRegistrationsProvider.overrideWith(
              (ref) => Stream.value([turnRegistration()]),
            ),
            tournamentRegistrationSnapshotProvider(
              'reg',
            ).overrideWith((ref) => Stream.value(turnSnapshot())),
            tournamentDetailProvider(
              't1',
            ).overrideWith((ref) => Stream.value(turnTournament())),
            registrationSpotClockProvider.overrideWithValue(() => turnNow),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            // O brilho do anel não para; sem ele, `pumpAndSettle` só estoura
            // se a tela estiver se reconstruindo.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const TournamentSubstitutionStatusPage(
              tournamentId: 't1',
              inviteId: 'i1',
            ),
          ),
        ),
      );

      // Com o loop de pé, isto estourava o timeout do `pumpAndSettle`.
      await tester.pumpAndSettle();

      expect(find.text('Mari viu'), findsOneWidget);
      expect(espiao.criados, 1);
    });
  });
}

/// Conta quantas instâncias da family `registrationRosterProfilesProvider`
/// nasceram: uma só por elenco. Mais de uma denuncia a chave voltando a ser
/// comparada por identidade (o loop de rebuild acima).
class _ContagemDeProvidersDeElenco extends ProviderObserver {
  int criados = 0;

  @override
  void didAddProvider(
    ProviderBase<Object?> provider,
    Object? value,
    ProviderContainer container,
  ) {
    if (identical(provider.from, registrationRosterProfilesProvider)) {
      criados++;
    }
  }
}
