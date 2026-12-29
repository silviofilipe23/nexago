import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:nexago_app/features/tournaments/data/recent_partners_quick_repository.dart';
import 'package:nexago_app/features/tournaments/domain/registration_partner_seat/recent_partners.dart';

import 'partner_seat_test_support.dart';

RecentInscription _with(String uid, {int day = 1, bool isWaitlisted = false}) =>
    RecentInscription(
      participantUids: ['bia', uid],
      createdAt: DateTime(2026, 1, day),
      isWaitlisted: isWaitlisted,
    );

void main() {
  group('recentPartnerUids', () {
    test('da mais recente para a mais antiga, sem repetir nem eu mesma', () {
      final uids = recentPartnerUids(
        [
          _with('carol'),
          _with('ju', day: 9),
          _with('carol', day: 5),
          const RecentInscription(participantUids: ['bia', 'lua']),
        ],
        uid: 'bia',
        max: 10,
      );

      expect(uids, ['ju', 'carol', 'lua']);
    });

    test('lista de espera não conta como ter jogado', () {
      expect(
        recentPartnerUids(
          [_with('carol', isWaitlisted: true)],
          uid: 'bia',
          max: 10,
        ),
        isEmpty,
      );
    });

    test('respeita o teto', () {
      final many = [for (var i = 1; i < 9; i++) _with('p$i', day: i)];

      expect(recentPartnerUids(many, uid: 'bia', max: 3), ['p8', 'p7', 'p6']);
    });
  });

  group('RecentPartnersQuickRepository', () {
    late List<int> limits;
    late List<List<String>> profileReads;

    RecentPartnersQuickRepository repository(
      List<RecentInscription> inscriptions,
      Map<String, AppUserProfile> profiles,
    ) => RecentPartnersQuickRepository(
      readInscriptions: (uid, limit) async {
        limits.add(limit);
        return inscriptions;
      },
      readProfiles: (uids) async {
        profileReads.add(uids.toList());
        return profiles;
      },
    );

    setUp(() {
      limits = [];
      profileReads = [];
    });

    test('lê com limite e busca os perfis de uma vez só', () async {
      final found = await repository(
        [
          for (var i = 1; i < 20; i++) _with('p$i', day: i),
          _with('carol', day: 25),
        ],
        {'carol': seatCarol},
      ).load('bia');

      expect(limits, [RecentPartnersQuickRepository.inscriptionsLimit]);
      expect(profileReads, hasLength(1));
      expect(
        profileReads.single,
        hasLength(RecentPartnersQuickRepository.profilesLimit),
      );
      expect(found.map((profile) => profile.uid), ['carol']);
    });

    test('quem nunca jogou em dupla não lê perfil nenhum', () async {
      expect(await repository(const [], const {}).load('bia'), isEmpty);
      expect(profileReads, isEmpty);
    });

    test('sem sessão não lê nada', () async {
      expect(await repository([_with('carol')], const {}).load(' '), isEmpty);
      expect(limits, isEmpty);
    });
  });

  group('recentPartnersQuickProvider', () {
    Future<List<AppUserProfile>> read(
      RecentInscriptionsReader readInscriptions,
    ) async {
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(
            (ref) => Stream.value(MockUser(uid: 'bia')),
          ),
          recentPartnersQuickRepositoryProvider.overrideWithValue(
            RecentPartnersQuickRepository(
              readInscriptions: readInscriptions,
              readProfiles: (_) async => {'carol': seatCarol},
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authProvider.future);
      container.listen(recentPartnersQuickProvider, (_, _) {});
      return container.read(recentPartnersQuickProvider.future);
    }

    test('entrega os perfis de quem dividiu inscrição', () async {
      final found = await read((_, _) async => [_with('carol')]);

      expect(found.single.uid, 'carol');
    });

    test('falha vira lista vazia: é atalho, não a tela', () async {
      expect(await read((_, _) => Future.error(Exception('rede'))), isEmpty);
    });
  });
}
