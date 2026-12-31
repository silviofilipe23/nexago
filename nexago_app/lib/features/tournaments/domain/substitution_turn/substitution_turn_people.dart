import '../../../../core/profiles/app_user_profile.dart';
import '../registration_partner_seat/partner_seat_person.dart';
import '../registration_spot/registration_spot.dart';
import '../tournament_partner_invite.dart';

/// Alguém da troca. Sem nome conhecido, [name] fica `null` e a tela usa um
/// texto neutro.
class SubstitutionTurnPerson {
  const SubstitutionTurnPerson({
    this.uid = '',
    this.name,
    this.photoUrl,
    this.isViewer = false,
  });

  factory SubstitutionTurnPerson.of({
    required String uid,
    required String? name,
    required Map<String, AppUserProfile> profiles,
    required String viewerUid,
    String? viewerPhotoUrl,
  }) {
    final id = uid.trim();
    final known = _known(name);
    final profile = _profileOf(profiles, uid: id, name: known);
    final isViewer = id.isNotEmpty && id == viewerUid;
    return SubstitutionTurnPerson(
      uid: id,
      name:
          known ??
          (profile == null ? null : _known(appUserDisplayName(profile))),
      photoUrl:
          appUserProfilePhotoUrl(profile) ??
          (isViewer ? _trimmed(viewerPhotoUrl) : null),
      isViewer: isViewer,
    );
  }

  final String uid;
  final String? name;
  final String? photoUrl;

  /// Quem está com o aparelho.
  final bool isViewer;

  String? get firstName => switch (name) {
    final name? => partnerSeatFirstName(name),
    null => null,
  };

  RegistrationSpotSeat get seat => RegistrationSpotSeat(
    name: firstName ?? '',
    initials: initialsFromDisplayName(name ?? ''),
    photoUrl: photoUrl,
  );

  /// O texto que o backend grava quando não sabe o nome.
  static const String _placeholder = 'atleta';

  static String? _known(String? raw) {
    final name = _trimmed(raw);
    return name?.toLowerCase() == _placeholder ? null : name;
  }

  static String? _trimmed(String? raw) {
    final value = raw?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  /// O perfil pelo uid ou, em convite antigo sem ele, pelo nome.
  static AppUserProfile? _profileOf(
    Map<String, AppUserProfile> profiles, {
    required String uid,
    required String? name,
  }) {
    if (uid.isNotEmpty) return profiles[uid];
    final target = name?.toLowerCase();
    if (target == null) return null;
    for (final profile in profiles.values) {
      final names = [appUserDisplayName(profile), profile.nickname];
      if (names.any((n) => n?.trim().toLowerCase() == target)) return profile;
    }
    return null;
  }
}

/// Quem sai, quem entra, quem fica e quem está olhando.
class SubstitutionTurnCast {
  const SubstitutionTurnCast({
    required this.leaving,
    required this.incoming,
    required this.staying,
    this.canAct = false,
    this.isTeam = false,
    this.teamName,
  });

  /// [roster] pode ser o de antes ou o de depois do aceite: quem fica é o
  /// mesmo nos dois.
  factory SubstitutionTurnCast.of(
    TournamentPartnerInvite invite, {
    required List<String> roster,
    required Map<String, AppUserProfile> profiles,
    required String viewerUid,
    String? viewerPhotoUrl,
    int? teamSize,
    String? teamName,
  }) {
    SubstitutionTurnPerson person(String uid, String? name) =>
        SubstitutionTurnPerson.of(
          uid: uid,
          name: name,
          profiles: profiles,
          viewerUid: viewerUid,
          viewerPhotoUrl: viewerPhotoUrl,
        );
    final leaving = person(invite.replacedUid ?? '', invite.replacedName);
    final incoming = person(invite.inviteeUid, invite.inviteeName);
    final inviterUid = invite.inviterUid.trim();
    final stayingUids = {
      for (final uid in roster)
        if (uid.trim().isNotEmpty) uid.trim(),
    }.difference({leaving.uid, incoming.uid});
    final name = teamName ?? invite.teamName;
    return SubstitutionTurnCast(
      leaving: leaving,
      incoming: incoming,
      staying: [
        // Quem convidou vem primeiro.
        for (final uid in [
          if (stayingUids.contains(inviterUid)) inviterUid,
          ...stayingUids.where((uid) => uid != inviterUid),
        ])
          person(uid, uid == inviterUid ? invite.inviterName : null),
      ],
      canAct: viewerUid.isNotEmpty && viewerUid == inviterUid,
      isTeam: _isTeam(
        teamSize: teamSize,
        teamName: name,
        isTeamInvite: invite.isTeamInvite,
        stayingCount: stayingUids.length,
      ),
      teamName: name,
    );
  }

  final SubstitutionTurnPerson leaving;
  final SubstitutionTurnPerson incoming;

  /// Vazio quando a inscrição não diz quem está nela.
  final List<SubstitutionTurnPerson> staying;

  /// O servidor só deixa quem convidou lembrar e cancelar.
  final bool canAct;
  final bool isTeam;
  final String? teamName;

  static const int _teamSize = 3;

  /// O tamanho manda; sem ele, o que o convite de equipe traz.
  static bool _isTeam({
    required int? teamSize,
    required String? teamName,
    required bool isTeamInvite,
    required int stayingCount,
  }) => teamSize != null
      ? teamSize >= _teamSize
      : isTeamInvite || teamName != null || stayingCount > 1;

  String get unit => isTeam ? 'equipe' : 'dupla';

  /// Quem fica na dupla.
  SubstitutionTurnPerson get partner =>
      staying.firstOrNull ?? const SubstitutionTurnPerson();
}
