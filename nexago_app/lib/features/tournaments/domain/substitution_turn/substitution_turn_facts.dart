import '../../data/tournament_registration_service.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_models.dart';
import '../tournament_partner_invite.dart';

/// Como está o pagamento da inscrição.
enum SubstitutionTurnMoney {
  /// Categoria gratuita ou valor desconhecido: a tela não fala de pagamento.
  silent,
  paid,

  /// Alguém já pagou a parte dele; ainda falta.
  partial,
  unpaid,
}

/// O que a tela sabe da inscrição e do torneio. `null` é o que ainda não
/// chegou ou não existe.
class SubstitutionTurnFacts {
  const SubstitutionTurnFacts({
    this.registrationId,
    this.isMine = false,
    this.roster = const [],
    this.teamSize,
    this.teamName,
    this.tournamentName,
    this.dateLabel,
    this.place,
    this.coverUrl,
    this.sport,
    this.categoryName,
    this.entryFee,
    this.isPaid,
    this.paidUids = const [],
    this.hasPartialPayment = false,
    this.isWaitlist = false,
    this.isTournamentCancelled = false,
    this.isBracketPublished = false,
    this.isHoldKnown = false,
    this.holdExpiresAt,
  });

  /// [registration] é a da lista de quem está olhando: some para quem saiu.
  /// [snapshot] é o próprio documento, que continua lá.
  factory SubstitutionTurnFacts.of(
    TournamentPartnerInvite invite, {
    MyTournamentRegistration? registration,
    TournamentRegistrationSnapshot? snapshot,
    TournamentDetail? tournament,
  }) {
    final category =
        registration?.category ??
        tournament?.categoryOffers
            .where((offer) => offer.id == invite.categoryId)
            .firstOrNull;
    final listed = registration?.participantUids ?? const <String>[];
    final paidUids = snapshot?.sharePaidUids ?? const <String>[];
    return SubstitutionTurnFacts(
      registrationId:
          _filled(invite.attachRegistrationId) ??
          _filled(registration?.registrationId) ??
          _filled(invite.registrationId),
      isMine: registration != null,
      roster: listed.isNotEmpty
          ? listed
          : snapshot?.participantUids ?? const <String>[],
      teamSize:
          registration?.teamSize ?? snapshot?.teamSize ?? category?.teamSize,
      teamName: _filled(registration?.teamName) ?? _filled(snapshot?.teamName),
      tournamentName:
          _filled(registration?.tournamentName) ?? _filled(tournament?.name),
      dateLabel:
          _filled(registration?.dateLabel) ?? _filled(tournament?.dateLabel),
      place:
          _filled(tournament?.location) ?? _filled(registration?.locationLine),
      coverUrl: _filled(tournament?.imageUrl),
      sport: _filled(tournament?.sport),
      categoryName: _filled(category?.name),
      entryFee: category?.entryFee,
      isPaid: registration?.isPaid ?? snapshot?.isPaid,
      paidUids: paidUids,
      hasPartialPayment:
          (registration?.hasPartialPayment ?? false) || paidUids.isNotEmpty,
      isWaitlist: registration?.isWaitlist ?? false,
      isTournamentCancelled: registration?.tournamentIsCancelled ?? false,
      isBracketPublished: category?.bracketPublished ?? false,
      isHoldKnown: snapshot != null,
      holdExpiresAt: snapshot?.holdExpiresAt,
    );
  }

  final String? registrationId;

  /// A inscrição está na lista de quem está olhando.
  final bool isMine;
  final List<String> roster;
  final int? teamSize;
  final String? teamName;
  final String? tournamentName;
  final String? dateLabel;
  final String? place;
  final String? coverUrl;
  final String? sport;
  final String? categoryName;
  final double? entryFee;
  final bool? isPaid;

  /// Quem já pagou a própria parte.
  final List<String> paidUids;
  final bool hasPartialPayment;
  final bool isWaitlist;
  final bool isTournamentCancelled;
  final bool isBracketPublished;

  /// O documento da inscrição chegou: sem [holdExpiresAt] nele, a vaga não
  /// tem prazo.
  final bool isHoldKnown;
  final DateTime? holdExpiresAt;

  static String? _filled(String? raw) {
    final value = raw?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  bool get _isFree => (entryFee ?? 0) <= 0;

  SubstitutionTurnMoney get money {
    if (isPaid == null) return SubstitutionTurnMoney.silent;
    // Valor que não carregou não apaga um pagamento feito.
    if (isPaid! && (entryFee == null || !_isFree)) {
      return SubstitutionTurnMoney.paid;
    }
    if (_isFree) return SubstitutionTurnMoney.silent;
    return hasPartialPayment
        ? SubstitutionTurnMoney.partial
        : SubstitutionTurnMoney.unpaid;
  }

  /// Completa o que falta aqui com o que já se sabia: quem sai perde a
  /// inscrição da lista no meio da cena, e a tela não pode esquecer dela.
  SubstitutionTurnFacts keeping(SubstitutionTurnFacts? before) {
    if (before == null) return this;
    return SubstitutionTurnFacts(
      registrationId: registrationId ?? before.registrationId,
      isMine: isMine,
      roster: roster.isEmpty ? before.roster : roster,
      teamSize: teamSize ?? before.teamSize,
      teamName: teamName ?? before.teamName,
      tournamentName: tournamentName ?? before.tournamentName,
      dateLabel: dateLabel ?? before.dateLabel,
      place: place ?? before.place,
      coverUrl: coverUrl ?? before.coverUrl,
      sport: sport ?? before.sport,
      categoryName: categoryName ?? before.categoryName,
      entryFee: entryFee ?? before.entryFee,
      isPaid: isPaid ?? before.isPaid,
      paidUids: paidUids.isEmpty ? before.paidUids : paidUids,
      hasPartialPayment: isPaid == null
          ? before.hasPartialPayment
          : hasPartialPayment,
      isWaitlist: isMine ? isWaitlist : before.isWaitlist,
      isTournamentCancelled: isMine
          ? isTournamentCancelled
          : before.isTournamentCancelled,
      isBracketPublished: isBracketPublished || before.isBracketPublished,
      isHoldKnown: isHoldKnown || before.isHoldKnown,
      holdExpiresAt: isHoldKnown ? holdExpiresAt : before.holdExpiresAt,
    );
  }
}
