import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_registration_providers.dart';

const swapNames = {
  'bia': 'Bia Martins',
  'mari': 'Mari Costa',
  'carol': 'Carol Duarte',
  'ju': 'Ju Teles',
  'lu': 'Luana Prado',
};

MyTournamentRegistration swapRegistration({
  List<String> uids = const ['bia', 'mari'],
  bool isPaid = true,
  bool hasPartialPayment = false,
  double entryFee = 180,
  int? teamSize,
  String? teamName,
}) => MyTournamentRegistration(
  registrationId: 'reg',
  tournamentId: 't1',
  tournamentName: 'Open de Verão Areia Viva',
  dateLabel: '16 jan',
  statusLabel: 'Confirmada',
  isPaid: isPaid,
  hasPartialPayment: hasPartialPayment,
  categoryId: 'c1',
  participantUids: uids,
  captainUid: 'bia',
  teamSize: teamSize,
  teamName: teamName,
  category: TournamentCategoryOffer(
    id: 'c1',
    name: 'Feminino Intermediário',
    entryFee: entryFee,
  ),
);

MyTournamentRegistration swapTeam(List<String> uids) =>
    swapRegistration(uids: uids, teamSize: 4, teamName: 'Areia Braba');

/// O servidor da troca: guarda o que recebeu e responde quando mandado.
class FakeSwapServer implements TournamentPartnerInviteService {
  FakeSwapServer({this.error, this.pending});

  Object? error;
  final Completer<void>? pending;

  final sent = <Map<String, String?>>[];

  Future<void> _answer() async {
    await pending?.future;
    if (error case final error?) throw error;
  }

  @override
  Future<String> sendSubstitutionInvite({
    required String registrationId,
    required String replacedUid,
    required String replacedName,
    required String inviteeUid,
    required String inviteeName,
    required String inviterName,
    String? reason,
    String? reasonNote,
  }) async {
    sent.add({
      'registrationId': registrationId,
      'replacedUid': replacedUid,
      'replacedName': replacedName,
      'inviteeUid': inviteeUid,
      'inviteeName': inviteeName,
      'inviterName': inviterName,
      'reason': reason,
      'reasonNote': reasonNote,
    });
    await _answer();
    return 'i2';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Conta quantas vezes a busca de perfis nasceu: mais de uma por elenco é o
/// laço de reconstrução voltando.
class RosterProviderCount extends ProviderObserver {
  int created = 0;

  @override
  void didAddProvider(
    ProviderBase<Object?> provider,
    Object? value,
    ProviderContainer container,
  ) {
    if (identical(provider.from, registrationRosterProfilesProvider)) created++;
  }
}
