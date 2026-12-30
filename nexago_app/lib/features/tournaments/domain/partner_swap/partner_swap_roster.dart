import 'package:flutter/foundation.dart';

import '../../../../core/profiles/app_user_profile.dart';
import '../registration_partner_seat/partner_seat_person.dart';
import '../tournament_discovery_models.dart';
import '../tournament_substitution_logic.dart';

/// Por que esta inscrição não aceita troca agora.
enum PartnerSwapBlock {
  /// As chaves já saíram.
  bracketPublished,

  /// Ainda há um lugar aberto: é convite, e não troca.
  openSeat,

  /// Na equipe, só quem a criou troca.
  notCaptain,

  /// Inscrição individual, ou de que a pessoa não faz parte.
  unavailable,
}

/// Quem está na inscrição e quem pode dar lugar a outra pessoa.
@immutable
class PartnerSwapRoster {
  const PartnerSwapRoster({
    required this.members,
    required this.myUid,
    required this.replaceable,
    required this.isTeam,
    this.teamName,
    this.captainUid,
    this.block,
  });

  factory PartnerSwapRoster.of(
    MyTournamentRegistration registration, {
    required Map<String, AppUserProfile> profiles,
    required String myUid,
    required String tournamentSport,
  }) {
    final uids = registration.participantUids;
    final replaceable = substitutionReplaceableUids(
      participantUids: uids,
      uid: myUid,
      teamSize: registration.teamSize,
      captainUid: registration.captainUid,
      partnerPending: registration.partnerPending,
      bracketPublished: registration.category?.bracketPublished ?? false,
    );
    return PartnerSwapRoster(
      members: [
        // Quem está com o aparelho vem primeiro.
        for (final uid in [
          if (uids.contains(myUid)) myUid,
          ...uids.where((uid) => uid != myUid),
        ])
          partnerSwapPerson(uid, profiles[uid], sport: tournamentSport),
      ],
      myUid: myUid,
      replaceable: replaceable,
      isTeam: (registration.teamSize ?? 2) >= 3,
      teamName: _filled(registration.teamName),
      captainUid: registration.captainUid,
      block: replaceable.isEmpty ? _block(registration, myUid) : null,
    );
  }

  final List<PartnerSeatPerson> members;
  final String myUid;
  final List<String> replaceable;
  final bool isTeam;
  final String? teamName;
  final String? captainUid;

  /// `null` quando a troca pode acontecer.
  final PartnerSwapBlock? block;

  String get unit => isTeam ? 'equipe' : 'dupla';

  /// "Areia Braba", ou "equipe" sem nome.
  String get unitName => isTeam ? teamName ?? unit : unit;

  bool isMe(PartnerSeatPerson person) => person.userId == myUid;

  PartnerSeatPerson? member(String? uid) =>
      members.where((person) => person.userId == uid).firstOrNull;

  List<PartnerSeatPerson> without(String? uid) => [
    for (final person in members)
      if (person.userId != uid) person,
  ];

  /// Quem sai quando a tela abre: na dupla, a outra pessoa. Na equipe de mais
  /// gente é preciso apontar.
  String? get firstToLeave {
    if (isTeam) return replaceable.length == 1 ? replaceable.first : null;
    return replaceable.where((uid) => uid != myUid).firstOrNull ??
        replaceable.firstOrNull;
  }

  static PartnerSwapBlock _block(MyTournamentRegistration reg, String uid) {
    if (reg.teamSize == 1 || !reg.participantUids.contains(uid)) {
      return PartnerSwapBlock.unavailable;
    }
    if (reg.category?.bracketPublished ?? false) {
      return PartnerSwapBlock.bracketPublished;
    }
    return reg.partnerPending
        ? PartnerSwapBlock.openSeat
        : PartnerSwapBlock.notCaptain;
  }

  static String? _filled(String? raw) {
    final value = raw?.trim() ?? '';
    return value.isEmpty ? null : value;
  }
}

/// Sem nome conhecido.
const String kPartnerSwapUnknownName = 'Atleta';

/// Alguém da troca. [name] vale enquanto o perfil não chega, ou sem nome nele.
PartnerSeatPerson partnerSwapPerson(
  String uid,
  AppUserProfile? profile, {
  required String sport,
  String? name,
}) {
  final known = name?.trim() ?? '';
  if (profile != null &&
      (known.isEmpty || appUserDisplayName(profile).trim().isNotEmpty)) {
    return PartnerSeatPerson.of(
      profile,
      tournamentSport: sport,
      requiredGender: null,
    );
  }
  final shown = known.isEmpty ? kPartnerSwapUnknownName : known;
  return PartnerSeatPerson(
    userId: uid,
    name: shown,
    initials: initialsFromDisplayName(shown),
    photoUrl: appUserProfilePhotoUrl(profile),
  );
}

/// Como a tela de troca começa quando vem de outra: quem sai e, se já houver,
/// quem entra.
@immutable
class PartnerSwapStart {
  const PartnerSwapStart({this.leavingUid, this.entering});

  final String? leavingUid;
  final PartnerSeatPerson? entering;
}
