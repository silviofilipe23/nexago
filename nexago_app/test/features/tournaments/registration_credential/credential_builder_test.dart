import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/data/tournament_registration_service.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_builder.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_models.dart';
import 'package:nexago_app/features/tournaments/domain/registration_credential/credential_next_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_uniform_selection.dart';

MyTournamentRegistration _reg({
  int? teamSize,
  String? raw = 'open',
  bool hasCategory = true,
  bool bracket = false,
  String uniform = 'full',
}) => MyTournamentRegistration(
  registrationId: 'r1',
  tournamentId: 't1',
  tournamentName: 'Copa Areia',
  dateLabel: '16–17 Jan',
  statusLabel: '',
  isPaid: false,
  categoryId: 'c1',
  teamSize: teamSize,
  listingStatusRaw: raw,
  startDate: DateTime.utc(2027, 1, 16),
  endDate: DateTime.utc(2027, 1, 17),
  category: hasCategory
      ? TournamentCategoryOffer(
          id: 'c1',
          name: 'Misto',
          entryFee: 180,
          teamSize: teamSize,
          bracketPublished: bracket,
          uniformType: uniform,
          uniformNumberOnShirt: true,
        )
      : null,
);

TournamentRegistrationSnapshot _snap({
  bool isPaid = false,
  List<String> paid = const [],
  List<String> uids = const ['bia', 'mari'],
  bool pending = false,
  int? teamSize,
  String? captain,
  DateTime? hold,
  DateTime? declaredAt,
  bool verified = false,
  TournamentUniformSelection? second,
}) => TournamentRegistrationSnapshot(
  registrationId: 'r1',
  isPaid: isPaid,
  paidAmount: 0,
  sharePaidUids: paid,
  participantUids: uids,
  partnerPending: pending,
  teamSize: teamSize,
  captainUid: captain,
  player1Id: uids.firstOrNull,
  holdExpiresAt: hold,
  declaredPaidAt: declaredAt,
  paymentVerifiedByOrganizer: verified,
  uniformPlayer2: second,
);

TournamentPartnerInvite _invite({bool isSwap = false, bool isOld = false}) =>
    TournamentPartnerInvite(
      id: isSwap ? 'troca' : 'convite',
      tournamentId: 't1',
      categoryId: 'c1',
      inviterUid: 'mari',
      inviterName: 'Mari',
      inviteeUid: 'carla',
      inviteeName: 'Carla Dias',
      status: 'pending',
      attachRegistrationId: 'r1',
      isSubstitutionInvite: isSwap,
      replacedUid: isSwap ? 'bia' : null,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(Duration(hours: isOld ? -1 : 20)),
    );

RegistrationCredential _build(
  MyTournamentRegistration reg,
  TournamentRegistrationSnapshot snap, {
  String uid = 'mari',
  List<TournamentPartnerInvite> invites = const [],
}) => buildRegistrationCredential(
  CredentialSources(
    registration: reg,
    snapshot: snap,
    uid: uid,
    invites: invites,
    profiles: const {
      'mari': AppUserProfile(uid: 'mari', fullName: 'Mari Costa'),
      'bia': AppUserProfile(uid: 'bia', fullName: 'Bia Martins'),
    },
  ),
);

TournamentMatch _match(
  String id, {
  String a = 'eq1',
  String b = 'eq2',
  String status = 'scheduled',
  String category = 'c1',
  int hour = 12,
}) => TournamentMatch(
  id: id,
  tournamentId: 't1',
  categoryId: category,
  round: 1,
  matchType: 'group',
  poolId: 'B',
  teamAId: a,
  teamBId: b,
  status: status,
  resultA: '',
  resultB: '',
  isGroupMatch: true,
  matchNumber: 1,
  courtName: '2',
  scheduleTime: DateTime.utc(2027, 1, 16, hour),
);

void main() {
  test('nomes, parcelas e uniforme de cada um', () {
    final c = _build(
      _reg(),
      _snap(
        paid: ['mari'],
        second: const TournamentUniformSelection(
          sizeTop: 'M',
          sizeShorts: 'M',
          jerseyNumber: 10,
        ),
      ),
    );
    expect(c.ordered.map((p) => p.name), ['Mari Costa', 'Bia Martins']);
    expect(c.me!.hasPaid, isTrue);
    expect(c.unpaidOthers.single.uid, 'bia');
    expect(c.share, 90);
    expect(c.me!.hasUniform, isTrue);
    expect(c.others.single.hasUniform, isFalse);
    expect(c.uniformRules!.hasNumber, isTrue);
    expect(c.start, DateTime(2027, 1, 16));
  });

  test('sem categoria ou sem uniforme a tela continua de pé', () {
    final lost = _build(_reg(hasCategory: false), _snap());
    expect(lost.categoryName, 'Categoria');
    expect(lost.uniformRules, isNull);
    expect(_build(_reg(uniform: 'none'), _snap()).uniformRules, isNull);
  });

  test('inscrição antiga sem elenco ainda mostra quem está com o aparelho', () {
    final c = _build(_reg(), _snap(uids: const []));
    expect(c.me?.uid, 'mari');
    expect(c.size, 2);
  });

  test('o prazo vira horário do evento, e some com convite no ar', () {
    final hold = DateTime.utc(2026, 12, 30, 15);
    final alone = _snap(uids: ['mari'], pending: true, hold: hold);
    expect(_build(_reg(), alone).holdExpiresAt, DateTime(2026, 12, 30, 12));

    final invited = _build(_reg(), alone, invites: [_invite()]);
    expect(invited.holdExpiresAt, isNull);
    expect(invited.canExpire, isTrue);
    expect(invited.invite!.name, 'Carla Dias');

    final lapsed = _build(_reg(), alone, invites: [_invite(isOld: true)]);
    expect(lapsed.invite, isNull);
    expect(lapsed.holdExpiresAt, isNotNull);
  });

  test('a troca pendente diz quem entra e quem sai', () {
    final c = _build(
      _reg(),
      _snap(isPaid: true),
      invites: [_invite(isSwap: true)],
    );
    expect(c.swap!.inName, 'Carla Dias');
    expect(c.swap!.outName, 'Bia Martins');
    expect(c.invite, isNull);
  });

  test('chave publicada fecha a troca de atleta', () {
    expect(_build(_reg(), _snap(isPaid: true)).canSwap, isTrue);
    expect(_build(_reg(bracket: true), _snap(isPaid: true)).canSwap, isFalse);
  });

  test('na equipe, só a capitania cancela; os outros saem', () {
    final reg = _reg(teamSize: 3);
    TournamentRegistrationSnapshot team({List<String> paid = const []}) =>
        _snap(
          uids: ['bia', 'mari', 'lia'],
          teamSize: 3,
          captain: 'bia',
          paid: paid,
        );
    final captain = _build(reg, team(), uid: 'bia');
    expect((captain.canCancel, captain.canLeaveTeam), (true, false));

    final member = _build(reg, team());
    expect((member.canCancel, member.canLeaveTeam), (false, true));
    expect(member.canSwap, isFalse);

    // Com a própria parte paga, o caminho é pedir ao organizador.
    final paid = _build(reg, team(paid: ['mari']));
    expect((paid.canCancel, paid.canLeaveTeam), (true, false));
  });

  test('pagamento direto espera a conferência do organizador', () {
    final at = DateTime.utc(2026, 12, 29);
    bool waits({DateTime? at, bool verified = false}) => _build(
      _reg(),
      _snap(isPaid: true, declaredAt: at, verified: verified),
    ).awaitsOrganizerCheck;
    expect(waits(at: at), isTrue);
    expect(waits(at: at, verified: true), isFalse);
    expect(waits(), isFalse);
  });

  test('encerrado só pelo estado gravado do torneio', () {
    expect(_build(_reg(), _snap()).isTournamentOver, isFalse);
    expect(_build(_reg(raw: 'completed'), _snap()).isTournamentOver, isTrue);
  });

  group('próximo jogo', () {
    ({TournamentMatch match, bool isFirst})? next(List<TournamentMatch> all) =>
        credentialNextMatch(
          all,
          categoryId: 'c1',
          categoryName: 'Misto',
          teamId: 'eq1',
        );

    test('é o meu, na minha categoria, e o mais cedo', () {
      final found = next([
        _match('tarde', hour: 18),
        _match('de-outros', a: 'eq8', hour: 9),
        _match('outra-categoria', category: 'c2', hour: 9),
        _match('cancelado', status: 'canceled', hour: 9),
        _match('meu', hour: 11),
      ]);
      expect(found!.match.id, 'meu');
      expect(found.isFirst, isTrue);
    });

    test('depois de jogar, já não é o primeiro; no fim, não há jogo', () {
      final done = _match('feito', status: 'completed', hour: 9);
      expect(next([done, _match('meu')])!.isFirst, isFalse);
      expect(next([done]), isNull);
      expect(next(const []), isNull);
    });

    test('fala a hora do evento, a quadra e o outro lado', () {
      const rival = TournamentMatchCardTeamViewModel(
        displayName: 'Lia e Duda',
        rosterUids: ['lia', 'duda'],
        players: [
          TournamentMatchCardPlayerViewModel(
            initials: 'LR',
            avatarColor: Colors.blue,
            name: 'Lia Rocha',
          ),
          TournamentMatchCardPlayerViewModel(
            initials: 'DN',
            avatarColor: Colors.blue,
            name: 'Duda Nunes',
          ),
        ],
      );
      const mine = TournamentMatchCardTeamViewModel(
        displayName: 'Mari e Bia',
        players: [],
      );
      final raw = _match('m', a: 'eq2', b: 'eq1');
      final match = credentialMatchFrom(
        raw,
        teamId: 'eq1',
        isFirst: true,
        card: TournamentMatchCardViewModel(
          match: raw,
          teamA: rival,
          teamB: mine,
        ),
      );
      expect(match.at, DateTime(2027, 1, 16, 9));
      expect(match.court, 'Quadra 2');
      expect(match.phase, 'Fase de grupos · Grupo B');
      expect(match.opponents.map((p) => p.uid), ['lia', 'duda']);
    });

    test('sem o outro lado definido, não inventa adversário', () {
      final match = credentialMatchFrom(
        _match('m', b: ''),
        teamId: 'eq1',
        isFirst: true,
      );
      expect(match.opponents, isEmpty);
    });
  });
}
