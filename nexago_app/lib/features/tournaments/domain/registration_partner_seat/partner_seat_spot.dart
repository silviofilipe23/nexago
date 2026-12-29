import '../../../../core/profiles/app_user_profile.dart';
import '../registration_spot/registration_spot_athlete.dart';
import '../tournament_detail_logic.dart';
import '../tournament_discovery_models.dart';
import '../tournament_registration_logic.dart';
import '../tournament_team_roster_logic.dart';
import 'partner_seat_person.dart';

enum PartnerSeatKind {
  /// Já está na inscrição.
  taken,

  /// Recebeu convite e ainda não respondeu.
  pending,

  /// Lugar aceso, por preencher.
  open,

  /// A escolhida de agora, ainda sem convite.
  chosen,

  /// O convite dela acabou de sair.
  sent,
}

/// Um lugar da vaga e a legenda embaixo dele.
class PartnerSeat {
  const PartnerSeat({
    required this.kind,
    required this.name,
    this.initials = '',
    this.photoUrl,
    this.note,
  });

  final PartnerSeatKind kind;
  final String name;
  final String initials;
  final String? photoUrl;

  /// "Capitã", "Pendente", "1 vaga". Sem nota, a legenda mostra o valor.
  final String? note;

  bool get isWarm => kind == PartnerSeatKind.open || isMine;
  bool get isMine =>
      kind == PartnerSeatKind.chosen || kind == PartnerSeatKind.sent;
}

/// A vaga: quem já está nela, os lugares abertos e o preço de cada um.
class PartnerSeatSpot {
  const PartnerSeatSpot({
    required this.name,
    required this.isTeam,
    required this.occupied,
    required this.openCount,
    required this.memberCount,
    this.shareLabel,
    this.totalLabel,
  });

  /// A dupla: a atleta e o lugar aberto.
  factory PartnerSeatSpot.pair({
    required TournamentCategoryOffer category,
    required RegistrationSpotAthlete athlete,
    bool isPaid = false,
  }) => PartnerSeatSpot(
    name: category.name,
    isTeam: false,
    occupied: [
      PartnerSeat(
        kind: PartnerSeatKind.taken,
        name: athlete.name,
        initials: athlete.initials,
        photoUrl: athlete.photoUrl,
      ),
    ],
    openCount: 1,
    memberCount: 1,
    // Já paga por inteiro: ninguém deve mais nada nesta vaga.
    shareLabel: isPaid ? null : _share(category),
    totalLabel: _total(category),
  );

  /// A equipe já inscrita: o elenco, os convites sem resposta e o que falta.
  factory PartnerSeatSpot.team({
    required TournamentCategoryOffer category,
    required String? teamName,
    required RegistrationSpotAthlete athlete,
    required List<TournamentRosterMember> members,
    required Map<String, String?> genderByUid,
    required List<String> pendingNames,
    required int openCount,
  }) {
    final name = teamName?.trim() ?? '';
    return PartnerSeatSpot(
      name: name.isEmpty ? category.name : name,
      isTeam: true,
      occupied: [
        for (final member in members)
          _memberSeat(member, athlete, genderByUid[member.uid]),
        for (final name in pendingNames)
          PartnerSeat(
            kind: PartnerSeatKind.pending,
            name: partnerSeatFirstName(name),
            initials: initialsFromDisplayName(name),
            note: 'Pendente',
          ),
      ],
      openCount: openCount,
      memberCount: members.length,
      shareLabel: _share(category),
      totalLabel: _total(category),
    );
  }

  /// A categoria, ou o nome da equipe.
  final String name;
  final bool isTeam;
  final List<PartnerSeat> occupied;
  final int openCount;

  /// Quem já aceitou, sem contar convites pendentes.
  final int memberCount;

  /// "R$ 90,00": a parte de cada um. `null` quando não há o que pagar.
  final String? shareLabel;

  /// "R$ 180,00": a inscrição inteira.
  final String? totalLabel;

  int get size => occupied.length + openCount;

  /// "Elenco 2/4".
  String get rosterLabel => 'Elenco $memberCount/$size';

  /// Onde quem for escolhido senta.
  int get targetIndex => occupied.length;

  /// Os lugares da esquerda para a direita, com [chosen] já sentada.
  List<PartnerSeat> seats({PartnerSeatPerson? chosen, bool isSent = false}) {
    final open = chosen == null ? openCount : openCount - 1;
    return [
      ...occupied,
      if (chosen != null) _chosenSeat(chosen, isSent: isSent),
      for (var i = 0; i < open; i++)
        PartnerSeat(
          kind: PartnerSeatKind.open,
          name: isTeam ? 'Aberto' : 'Lugar aberto',
          note: isTeam ? '1 vaga' : null,
        ),
    ];
  }

  PartnerSeat _chosenSeat(PartnerSeatPerson person, {required bool isSent}) =>
      PartnerSeat(
        kind: isSent ? PartnerSeatKind.sent : PartnerSeatKind.chosen,
        name: isTeam ? person.firstName : person.name,
        initials: person.initials,
        photoUrl: person.photoUrl,
        note: isSent
            ? (isTeam ? 'A caminho' : 'Convite a caminho')
            : (isTeam ? 'No lugar' : null),
      );

  static PartnerSeat _memberSeat(
    TournamentRosterMember member,
    RegistrationSpotAthlete athlete,
    String? gender,
  ) => PartnerSeat(
    kind: PartnerSeatKind.taken,
    name: member.isMe ? athlete.name : partnerSeatFirstName(member.name),
    initials: member.isMe
        ? athlete.initials
        : initialsFromDisplayName(member.name),
    photoUrl: member.isMe ? athlete.photoUrl : member.photoUrl,
    note: member.isCaptain ? captainLabel(gender) : 'No elenco',
  );

  static String? _share(TournamentCategoryOffer category) {
    final share = buildRegistrationQuote(
      entryFee: category.entryFee,
      teamSize: category.rosterSize,
    ).shareAmount;
    return share <= 0 ? null : formatRegistrationMoney(share);
  }

  static String? _total(TournamentCategoryOffer category) =>
      category.entryFee <= 0
      ? null
      : formatRegistrationMoney(category.entryFee);
}

/// "Capitã" quando o perfil diz que é mulher; sem o dado, como sempre foi.
String captainLabel(String? gender) =>
    genderTagFromText(gender?.trim() ?? '') == 'FEMININO'
    ? 'Capitã'
    : 'Capitão';
