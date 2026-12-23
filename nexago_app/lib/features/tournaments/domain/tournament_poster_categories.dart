/// Cartões de categoria e seção Premiação do Pôster.
library;

import 'category_age_eligibility.dart';
import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'registration_eligibility_logic.dart';
import 'registration_shell_logic.dart';
import 'tournament_category_spots.dart';
import 'tournament_detail_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_format.dart';
import 'tournament_poster_models.dart';

typedef _Badge = ({String? label, SpotlightTone tone});

const _Badge _noBadge = (label: null, tone: SpotlightTone.muted);

List<PosterCategory> buildPosterCategories(PosterContext context) => [
  for (final offer in context.tournament.categoryOffers)
    _buildCategory(context, offer),
];

PosterCategory _buildCategory(
  PosterContext context,
  TournamentCategoryOffer offer,
) {
  final facts = _CategoryFacts(context, offer);
  final chip = _chipOf(facts);
  final row = _rowBadgeOf(facts);
  final prizeTotal = tournamentCategoryPrizesTotal(offer);
  final hasFee = offer.entryFee > 0;
  final blockedMessage = facts.blockedMessage;
  final action = facts.action;
  return PosterCategory(
    id: offer.id,
    name: offer.name,
    kindLine: joinSpotlightParts([
      _composition(offer),
      posterFormatName(offer),
    ]),
    priceLabel: hasFee ? posterMoney(offer.entryFee) : 'Gratuita',
    priceCaption: hasFee ? 'por ${offer.unitSingular}' : '',
    prizeLabel: prizeTotal > 0 ? posterMoney(prizeTotal) : null,
    enrolled: facts.enrolled,
    total: facts.total,
    spotsLabel: _spotsLabel(facts),
    spotsCounter: facts.total > 0 ? '${facts.enrolled}/${facts.total}' : null,
    spotsTone: posterFillTone(enrolled: facts.enrolled, total: facts.total),
    chipLabel: chip.label,
    chipTone: chip.tone,
    action: action,
    selected:
        offer.id == context.input.selectedCategoryId &&
        blockedMessage == null &&
        _isRegistrationAction(action),
    blockedMessage: blockedMessage,
    prizes: _prizeLines(offer),
    rowBadge: row.label,
    rowBadgeTone: row.tone,
    isMine: facts.entry != null,
  );
}

bool _isRegistrationAction(PosterCategoryAction action) =>
    action == PosterCategoryAction.register ||
    action == PosterCategoryAction.waitlist;

/// O que decide selo, ação e bloqueio de uma categoria.
class _CategoryFacts {
  _CategoryFacts(this.context, this.offer);

  final PosterContext context;
  final TournamentCategoryOffer offer;

  late final PosterEntry? entry = context.entryFor(offer);

  /// Nulo enquanto a contagem viva não chega (valem os números do documento).
  late final int? _liveCount = resolveInscriptionCountForOffer(
    context.input.enrollmentByCategoryId,
    offer,
    countsResolved: context.input.enrollmentCountsResolved,
  );
  late final int total = categoryMaxTeams(offer);
  late final int enrolled = categoryEnrolledCount(
    offer,
    inscriptionCount: _liveCount,
  );
  late final int spotsLeft = categorySpotsLeft(
    offer,
    inscriptionCount: _liveCount,
  );

  bool get isFull => total > 0 && spotsLeft <= 0;

  /// O organizador liberou uma vaga para o atleta: só a lotação deixa de valer.
  late final bool hasSpotPass = context.input.spotPassCategoryIds.contains(
    offer.id,
  );

  /// Passe que o servidor aceita: prazo, categoria e perfil não barram.
  bool get hasUsablePass =>
      hasSpotPass && entry == null && blockedMessage == null;

  bool get isOpeningSoon =>
      !context.isOver &&
      (context.tournament.status == TournamentListingStatus.scheduled ||
          isSpotlightOpeningSoon(context.discovery, context.now));

  bool get isClosed =>
      offer.registrationClosed ||
      offer.isCompleted ||
      context.isDeadlineOver ||
      (!context.canRegister && !isOpeningSoon);

  /// Sem perfil resolvido ninguém é dado como apto nem como bloqueado.
  late final RegistrationEligibilityInput? eligibility =
      context.input.profileResolved && context.input.profile != null
      ? registrationEligibilityFor(
          offer: offer,
          profile: context.input.profile,
          tournament: context.tournament,
          now: context.now,
        )
      : null;

  late final PosterCategoryAction action = _actionOf(this);
  late final String? blockedMessage = _blockedMessageOf(this);
}

PosterCategoryAction _actionOf(_CategoryFacts facts) {
  if (facts.hasUsablePass) return PosterCategoryAction.register;
  final context = facts.context;
  final kind = tournamentCategoryCtaKindForAthlete(
    offer: facts.offer,
    tournamentStatus: context.tournament.status,
    // Qualquer inscrição própria, mesmo por pagar ou na fila: oferecer outra
    // na mesma categoria levaria a uma recusa.
    isRegistrationPaid: facts.entry != null,
    inscriptionCount: facts._liveCount,
    registrationNotYetOpen: tournamentRegistrationNotYetOpen(
      context.tournament.registrationOpensAt,
      now: context.now,
    ),
  );
  return switch (kind) {
    TournamentCategoryCtaKind.register => PosterCategoryAction.register,
    TournamentCategoryCtaKind.waitlist => PosterCategoryAction.waitlist,
    TournamentCategoryCtaKind.viewRegistration =>
      PosterCategoryAction.viewRegistration,
    TournamentCategoryCtaKind.viewCategory ||
    TournamentCategoryCtaKind.disabled => PosterCategoryAction.none,
  };
}

String? _blockedMessageOf(_CategoryFacts facts) {
  if (facts.entry != null) return null;
  final context = facts.context;
  if (!context.canRegister && !facts.isOpeningSoon) {
    return 'As inscrições deste torneio estão encerradas.';
  }
  // Antes da abertura o perfil ainda não importa: o selo diz "Em breve".
  final eligibility =
      (facts.isOpeningSoon ? null : facts.eligibility) ??
      const RegistrationEligibilityInput();
  RegistrationCategoryStatus statusWith({required int? spotsLeft}) =>
      registrationCategoryStatus(
        offer: facts.offer,
        alreadyRegistered: false,
        spotsLeft: spotsLeft,
        hasSpotPass: facts.hasSpotPass,
        eligibility: eligibility,
        registrationOpensAt: context.tournament.registrationOpensAt,
        registrationClosesAt: context.tournament.registrationClosesAt,
        now: context.now,
      );
  // Primeiro sem a lotação: o bloqueio de perfil vem antes dela no selo, e
  // lotada COM fila não bloqueia ninguém.
  final personal = statusWith(spotsLeft: null);
  if (personal.blocked) return personal.message;
  if (facts.isOpeningSoon) return 'As inscrições ainda não abriram.';
  if (!facts.isFull || categoryAcceptsWaitlist(facts.offer)) return null;
  final full = statusWith(spotsLeft: facts.spotsLeft);
  return full.blocked ? full.message : null;
}

// ── Selos ───────────────────────────────────────────────────────────────────

_Badge _chipOf(_CategoryFacts facts) {
  final entry = facts.entry;
  if (entry != null) {
    return entry.isWaitlist
        ? (label: 'Na fila de espera', tone: SpotlightTone.pending)
        : (label: 'Sua categoria', tone: SpotlightTone.brand);
  }
  if (facts.hasUsablePass) {
    return (label: 'Vaga liberada para você', tone: SpotlightTone.win);
  }
  if (facts.isClosed) return (label: 'Encerrada', tone: SpotlightTone.muted);
  if (facts.isOpeningSoon)
    return (label: 'Em breve', tone: SpotlightTone.muted);
  final eligibility = facts.eligibility;
  final block = eligibility == null
      ? null
      : _profileBlock(facts.offer, eligibility);
  if (block != null) return (label: block, tone: SpotlightTone.muted);
  if (facts.isFull) {
    return categoryAcceptsWaitlist(facts.offer)
        ? (label: 'Lista de espera', tone: SpotlightTone.pending)
        : (label: 'Lotada', tone: SpotlightTone.muted);
  }
  if (eligibility == null) return _noBadge;
  return (label: 'Você pode jogar', tone: SpotlightTone.win);
}

/// Motivo curto, na mesma ordem de [registrationCategoryStatus].
String? _profileBlock(
  TournamentCategoryOffer offer,
  RegistrationEligibilityInput eligibility,
) {
  if (eligibility.genderBlocked) return _genderBlock(offer);
  switch (eligibility.ageEligibility) {
    case AgeEligibility.missingBirthDate:
      return 'Informe seu nascimento';
    case AgeEligibility.outOfRange:
      return 'Fora da faixa etária';
    case AgeEligibility.eligible:
      break;
  }
  if (eligibility.belowMinLevel) return 'Pede nível mínimo';
  return eligibility.levelBlocked ? 'Abaixo do seu nível' : null;
}

String _genderBlock(TournamentCategoryOffer offer) {
  // Equipe grava a composição exata; o `genderType` dela pode ser só legado.
  if (offer.isTeamCategory) {
    if (offer.genderCompositionWomen == 0) return 'Só masculino';
    if (offer.genderCompositionMen == 0) return 'Só feminino';
  }
  return tournamentCategoryGenderTag(offer) == 'FEMININO'
      ? 'Só feminino'
      : 'Só masculino';
}

_Badge _rowBadgeOf(_CategoryFacts facts) {
  final context = facts.context;
  if (!context.isDuringEvent) return _noBadge;
  final entry = facts.entry;
  if (entry != null && !entry.isWaitlist) {
    return (label: 'Você joga aqui', tone: SpotlightTone.brand);
  }
  final live = context.liveMatches
      .where((match) => categoryHasInProgressMatch([match], facts.offer))
      .length;
  if (live > 0) return (label: '$live ao vivo', tone: SpotlightTone.live);
  return facts.offer.isCompleted
      ? (label: 'Encerrada', tone: SpotlightTone.muted)
      : _noBadge;
}

// ── Textos ──────────────────────────────────────────────────────────────────

/// "Dupla feminina", "Trio misto", "Quarteto livre"; só a composição quando a
/// categoria não declara gênero.
String _composition(TournamentCategoryOffer offer) {
  final isPair = !offer.isTeamCategory && !offer.isIndividualCategory;
  final gender = switch (tournamentCategoryGenderTag(offer)) {
    'MASCULINO' => isPair ? 'masculina' : 'masculino',
    'FEMININO' => isPair ? 'feminina' : 'feminino',
    'MISTO' => isPair ? 'mista' : 'misto',
    'LIVRE' => 'livre',
    _ => '',
  };
  return '${offer.formatLabel} $gender'.trim();
}

String _spotsLabel(_CategoryFacts facts) {
  if (facts.total <= 0) return 'Vagas a confirmar';
  return switch (facts.spotsLeft) {
    <= 0 => 'Lotada',
    1 => 'Última vaga',
    final left => '$left vagas restantes',
  };
}

// ── Prêmios ─────────────────────────────────────────────────────────────────

/// "1º" e "R$ 900" a partir de "1º lugar" e "R$ 900,00".
List<PosterPrizeLine> _prizeLines(TournamentCategoryOffer offer) {
  final nothing = formatMoney(0);
  return [
    for (final row in categoryPrizeRows(offer))
      if (row.amountLabel != nothing)
        PosterPrizeLine(
          positionLabel: row.positionLabel.replaceFirst(' lugar', ''),
          amountLabel: row.amountLabel
              .replaceAll('\u00A0', ' ')
              .replaceFirst(RegExp(r',00$'), ''),
          highlight: row.highlight,
        ),
  ];
}

PosterPrizes? buildPosterPrizes(PosterContext context) {
  final tournament = context.tournament;
  final total = tournamentPrizeTotalValue(tournament);
  if (total <= 0) return null;
  final rows = [
    for (final offer in tournament.categoryOffers)
      if (_prizeLines(offer) case final lines when lines.isNotEmpty)
        _prizeRow(offer, lines),
  ];
  final isOnlyByCategory = tournament.tournamentPrizes.every(
    (prize) => prize.value <= 0,
  );
  return PosterPrizes(
    totalLabel: posterMoney(total),
    caption: rows.length > 1 && isOnlyByCategory
        ? 'em prêmios, divididos por categoria'
        : 'em prêmios',
    rows: rows,
  );
}

PosterPrizeRow _prizeRow(
  TournamentCategoryOffer offer,
  List<PosterPrizeLine> lines,
) {
  String? amountOf(String position) => lines
      .where((line) => line.positionLabel == position)
      .firstOrNull
      ?.amountLabel;
  return PosterPrizeRow(
    categoryId: offer.id,
    title: offer.name,
    subtitle: blankToNull(posterFormatName(offer)),
    first: amountOf('1º'),
    second: amountOf('2º'),
    third: amountOf('3º'),
  );
}
