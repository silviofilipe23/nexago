import '../tournament_category_spots.dart';
import '../tournament_discovery_models.dart';
import '../tournament_invite_announcer.dart' show inviteInitials;
import '../tournament_partner_invite.dart';
import '../tournament_registration_logic.dart' show formatRegistrationMoney;
import 'registration_spot_athlete.dart';
import 'registration_spot_deadline.dart';

/// Um lugar ocupado: o disco e o que se escreve embaixo dele.
class RegistrationSpotSeat {
  const RegistrationSpotSeat({
    required this.name,
    required this.initials,
    this.note,
    this.isMatch = false,
    this.photoUrl,
  });

  final String name;
  final String initials;
  final String? note;

  /// [note] diz que o nível cabe na categoria.
  final bool isMatch;
  final String? photoUrl;
}

/// O que falta preencher na vaga.
class RegistrationSpotOpening {
  const RegistrationSpotOpening({
    required this.count,
    required this.title,
    this.note,
    this.isMatch = false,
    this.occupant,
  });

  final int count;
  final String title;
  final String? note;
  final bool isMatch;

  /// No convite o lugar aceso já tem dono: o próprio atleta.
  final RegistrationSpotAthlete? occupant;
}

/// As duas partes do dinheiro.
class RegistrationSpotPrice {
  const RegistrationSpotPrice({
    required this.share,
    required this.total,
    required this.totalName,
    this.otherLabel,
    this.otherValue,
    this.wholeNote,
    this.splitAction,
  });

  /// O que o atleta paga.
  final String share;
  final String total;
  final String totalName;

  /// O outro lado. Nulos na individual, que não divide.
  final String? otherLabel;
  final String? otherValue;

  /// O que acontece com o outro lado quando ele paga tudo.
  final String? wholeNote;

  /// Volta de "tudo por você" para as partes.
  final String? splitAction;

  bool get isSplit => otherValue != null;
}

/// A inscrição como uma vaga com lugares.
class RegistrationSpot {
  const RegistrationSpot({
    required this.categoryName,
    required this.size,
    required this.seated,
    required this.price,
    this.spotsLabel,
    this.opening,
  });

  final String categoryName;

  /// "5 de 16 vagas livres"; `null` na categoria sem limite.
  final String? spotsLabel;

  /// Lugares da vaga: 1 na individual, 2 na dupla, 3 ou mais na equipe.
  final int size;

  /// Quem já está dentro: o atleta ou, no convite, quem convidou.
  final RegistrationSpotSeat seated;

  /// `null` na individual.
  final RegistrationSpotOpening? opening;
  final RegistrationSpotPrice price;

  bool get isInvite => opening?.occupant != null;
}

RegistrationSpot buildRegistrationSpot({
  required TournamentCategoryOffer category,
  required RegistrationSpotAthlete athlete,
  required DateTime now,
  TournamentPartnerInvite? invite,
  int? inscriptionCount,
}) {
  final size = category.rosterSize;
  return RegistrationSpot(
    categoryName: category.name,
    spotsLabel: _spotsLabel(category, inscriptionCount),
    size: size,
    seated: invite == null
        ? _athleteSeat(athlete, isAlone: size == 1)
        : _inviterSeat(invite, now),
    opening: invite == null ? _openPlaces(size - 1) : _ownPlace(athlete),
    price: _price(category, invite),
  );
}

String? _spotsLabel(TournamentCategoryOffer category, int? inscriptionCount) {
  final total = categoryMaxTeams(category);
  if (total <= 0) return null;
  final left = categorySpotsLeft(category, inscriptionCount: inscriptionCount);
  return left == 0 ? 'Sem vagas livres' : '$left de $total vagas livres';
}

RegistrationSpotSeat _athleteSeat(
  RegistrationSpotAthlete athlete, {
  required bool isAlone,
}) {
  final level = _levelNote(athlete);
  return RegistrationSpotSeat(
    name: athlete.name,
    initials: athlete.initials,
    note: isAlone && athlete.fitsCategory ? '$level cabe na categoria' : level,
    isMatch: athlete.fitsCategory,
    photoUrl: athlete.photoUrl,
  );
}

String? _levelNote(RegistrationSpotAthlete athlete) {
  final level = athlete.levelLabel;
  return level == null ? null : 'Nível $level';
}

/// De quem convidou o convite só traz o nome.
RegistrationSpotSeat _inviterSeat(
  TournamentPartnerInvite invite,
  DateTime now,
) {
  final name = invite.inviterName.trim();
  return RegistrationSpotSeat(
    name: name.isEmpty ? 'Quem convidou' : name,
    initials: inviteInitials(name),
    note: invite.hasCreatedAt
        ? 'convidou ${inviteSentLabel(invite.createdAt, now)}'
        : 'convidou você',
  );
}

RegistrationSpotOpening? _openPlaces(int count) => count < 1
    ? null
    : RegistrationSpotOpening(
        count: count,
        title: count == 1 ? 'Lugar aberto' : '$count lugares abertos',
        note: 'O nível precisa caber',
      );

/// O convite de equipe não diz quem mais já aceitou: só o lugar dele aparece.
RegistrationSpotOpening _ownPlace(RegistrationSpotAthlete athlete) =>
    RegistrationSpotOpening(
      count: 1,
      title: 'Seu lugar',
      note: _levelNote(athlete),
      isMatch: athlete.fitsCategory,
      occupant: athlete,
    );

RegistrationSpotPrice _price(
  TournamentCategoryOffer category,
  TournamentPartnerInvite? invite,
) {
  final size = category.rosterSize;
  final share = formatRegistrationMoney(category.entryFee / size);
  final total = formatRegistrationMoney(category.entryFee);
  if (category.isIndividualCategory) {
    return RegistrationSpotPrice(
      share: share,
      total: total,
      totalName: 'Inscrição individual',
    );
  }
  final isTeam = category.isTeamCategory || (invite?.isTeamInvite ?? false);
  final others = size - 1;
  return RegistrationSpotPrice(
    share: share,
    total: total,
    totalName: isTeam ? 'Inscrição da equipe' : 'Inscrição da dupla',
    otherLabel: isTeam ? 'RESTO DO ELENCO' : _otherHalfLabel(invite),
    otherValue: others == 1 ? share : '$others × $share',
    wholeNote: isTeam
        ? 'o restante vocês\nacertam direto'
        : 'a outra metade\nvocês acertam direto',
    splitAction: isTeam ? 'Ver dividido' : 'Ver metade',
  );
}

String _otherHalfLabel(TournamentPartnerInvite? invite) {
  final first = invite?.inviterName.trim().split(RegExp(r'\s+')).first ?? '';
  return first.isEmpty ? 'A OUTRA METADE' : '${first.toUpperCase()} PAGA';
}
