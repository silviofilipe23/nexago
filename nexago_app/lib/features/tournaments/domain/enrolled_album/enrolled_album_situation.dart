/// O que uma categoria é para quem olha: uma situação só, de onde saem grupo,
/// ordem, ação do polegar, motivo e texto do trilho.
///
/// Quem pode entrar continua sendo decisão do Pôster (`PosterCategory`); aqui
/// só se dá nome ao resultado.
library;

import '../category_age_eligibility.dart';
import '../registration_eligibility_logic.dart';
import '../tournament_discovery_labels.dart';
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';
import '../tournament_poster_context.dart';
import '../tournament_poster_models.dart';
import 'enrolled_album_view.dart';
import 'enrolled_album_words.dart';

const String _closedLine = 'Inscrições encerradas';

/// Na ordem em que as categorias aparecem.
enum EnrolledAlbumSituation {
  confirmed(EnrolledAlbumGroup.mine, 0),
  incomplete(EnrolledAlbumGroup.mine, 0),
  waitlisted(EnrolledAlbumGroup.mine, 0),

  /// Aceita a inscrição dele agora.
  open(EnrolledAlbumGroup.playable, 1),

  /// Lotada, mas aceita fila.
  queue(EnrolledAlbumGroup.playable, 2),
  soldOut(EnrolledAlbumGroup.watching, 3),

  /// Gênero, idade ou nível não deixam.
  blocked(EnrolledAlbumGroup.watching, 4),
  openingSoon(EnrolledAlbumGroup.watching, 4),

  /// O organizador fechou só esta categoria.
  categoryClosed(EnrolledAlbumGroup.watching, 4),

  /// Prazo vencido ou torneio que não recebe mais inscrição.
  closed(EnrolledAlbumGroup.watching, 4),
  started(EnrolledAlbumGroup.watching, 4),
  finished(EnrolledAlbumGroup.watching, 4),
  cancelled(EnrolledAlbumGroup.watching, 4),

  /// Tem gente inscrita, mas a categoria não existe mais no torneio.
  unlisted(EnrolledAlbumGroup.watching, 5);

  const EnrolledAlbumSituation(this.group, this.rank);

  final EnrolledAlbumGroup group;
  final int rank;

  bool get isMine => group == EnrolledAlbumGroup.mine;
}

/// Inscrição nova é possível nesta categoria (sem olhar lotação nem perfil).
///
/// Como no Pôster, vale também durante o evento, enquanto o torneio seguir
/// aberto e dentro do prazo.
bool isAlbumRegistrationOpen(
  PosterContext context,
  TournamentCategoryOffer offer,
) => context.canRegister && _isWithinDeadline(context, offer);

/// Falar em vaga só faz sentido onde ainda entra gente: inscrição aberta ou por
/// abrir.
bool hasAlbumSpotsToShow(
  PosterContext context,
  TournamentCategoryOffer offer,
) => _isWithinDeadline(context, offer) && !isAlbumListingClosed(context);

bool _isWithinDeadline(PosterContext context, TournamentCategoryOffer offer) =>
    !context.isOver &&
    !context.isDeadlineOver &&
    !offer.registrationClosed &&
    !offer.isCompleted;

/// O evento está rolando e já não recebe inscrição.
bool _hasStarted(PosterContext context) =>
    context.isDuringEvent && !context.canRegister;

EnrolledAlbumSituation albumSituationOf(
  PosterContext context, {
  required TournamentCategoryOffer offer,
  required PosterCategory poster,
  required bool hasMyTile,
}) {
  if (hasMyTile) return EnrolledAlbumSituation.confirmed;
  final entry = context.entryFor(offer);
  if (entry != null) {
    if (entry.isWaitlist) return EnrolledAlbumSituation.waitlisted;
    return entry.isIncomplete
        ? EnrolledAlbumSituation.incomplete
        : EnrolledAlbumSituation.confirmed;
  }
  if (context.isCancelled) return EnrolledAlbumSituation.cancelled;
  if (context.isOver) return EnrolledAlbumSituation.finished;
  if (_hasStarted(context)) return EnrolledAlbumSituation.started;
  if (context.isDeadlineOver) return EnrolledAlbumSituation.closed;
  if (offer.registrationClosed || offer.isCompleted) {
    return EnrolledAlbumSituation.categoryClosed;
  }
  if (isAlbumListingClosed(context)) return EnrolledAlbumSituation.closed;
  if (!context.canRegister) return EnrolledAlbumSituation.openingSoon;
  if (poster.standing == PosterCategoryStanding.blocked) {
    return EnrolledAlbumSituation.blocked;
  }
  if (!poster.selectable) return EnrolledAlbumSituation.soldOut;
  return poster.action == PosterCategoryAction.waitlist
      ? EnrolledAlbumSituation.queue
      : EnrolledAlbumSituation.open;
}

/// O torneio não recebe mais inscrição (chave pronta, por exemplo), e não é
/// porque ela ainda vai abrir.
bool isAlbumListingClosed(PosterContext context) =>
    !context.canRegister && (context.isDuringEvent || !_isOpeningSoon(context));

bool _isOpeningSoon(PosterContext context) =>
    context.tournament.status == TournamentListingStatus.scheduled ||
    tournamentRegistrationNotYetOpen(
      context.tournament.registrationOpensAt,
      now: context.now,
    );

// ── Ação e motivo ───────────────────────────────────────────────────────────

EnrolledAlbumAction? albumActionOf(
  EnrolledAlbumSituation situation, {
  required PosterContext context,
  required EnrolledAlbumWords words,
  required String categoryId,
}) {
  final isResolved = context.input.registrationResolved;
  final (EnrolledAlbumActionKind, String)? action = switch (situation) {
    EnrolledAlbumSituation.confirmed || EnrolledAlbumSituation.waitlisted => (
      EnrolledAlbumActionKind.myRegistration,
      'Ver minha inscrição',
    ),
    EnrolledAlbumSituation.incomplete when !isResolved => null,
    // Como no Pôster, vence até o prazo; com o torneio andando ou encerrado
    // só resta ver como ficou.
    EnrolledAlbumSituation.incomplete when context.canRegister => (
      EnrolledAlbumActionKind.continueRegistration,
      'Continuar inscrição',
    ),
    EnrolledAlbumSituation.incomplete => (
      EnrolledAlbumActionKind.myRegistration,
      'Ver minha inscrição',
    ),
    EnrolledAlbumSituation.open when isResolved => (
      EnrolledAlbumActionKind.register,
      words.registerLabel,
    ),
    EnrolledAlbumSituation.queue when isResolved => (
      EnrolledAlbumActionKind.waitlist,
      'Entrar na fila de espera',
    ),
    _ => null,
  };
  if (action == null) return null;
  final (kind, label) = action;
  return EnrolledAlbumAction(kind: kind, label: label, categoryId: categoryId);
}

/// Por que não há ação; nulo quando há, ou quando não há o que explicar.
///
/// Enquanto a inscrição não resolve também fica calada: a frase piscaria antes
/// de virar "Ver minha inscrição".
String? albumBlockedLineOf(
  EnrolledAlbumSituation situation, {
  required PosterContext context,
  required AlbumProfileBlock? profileBlock,
}) {
  if (!context.input.registrationResolved) return null;
  return switch (situation) {
    EnrolledAlbumSituation.soldOut => 'Lotada, sem fila de espera',
    EnrolledAlbumSituation.blocked => profileBlock?.line,
    EnrolledAlbumSituation.openingSoon => _opensLine(context),
    EnrolledAlbumSituation.categoryClosed ||
    EnrolledAlbumSituation.closed => _closedLine,
    EnrolledAlbumSituation.started => 'O torneio já começou',
    EnrolledAlbumSituation.finished => 'Torneio encerrado',
    EnrolledAlbumSituation.cancelled => 'Torneio cancelado',
    _ => null,
  };
}

String _opensLine(PosterContext context) {
  final opensAt = context.tournament.registrationOpensAt;
  return opensAt != null &&
          tournamentRegistrationNotYetOpen(opensAt, now: context.now)
      ? tournamentRegistrationOpensLabel(opensAt)
      : 'As inscrições ainda não abriram';
}

/// O bloqueio de perfil em duas medidas: a do trilho e a da base.
typedef AlbumProfileBlock = ({String label, String line});

/// Nulo sem perfil resolvido ou quando nada no perfil barra. A checagem é a
/// mesma do Pôster e do wizard (`registrationEligibilityFor`), na mesma ordem.
AlbumProfileBlock? albumProfileBlockOf(
  PosterContext context,
  TournamentCategoryOffer offer,
  EnrolledAlbumWords words,
) {
  if (!context.isAthleteKnown) return null;
  final profile = context.input.profile;
  final eligibility = registrationEligibilityFor(
    offer: offer,
    profile: profile,
    tournament: context.tournament,
    now: context.now,
  );
  if (eligibility.genderBlocked) {
    return _genderBlock(words, hasGender: (profile?.gender ?? '').isNotEmpty);
  }
  switch (eligibility.ageEligibility) {
    case AgeEligibility.missingBirthDate:
      return (
        label: 'Falta seu nascimento',
        line: 'Informe seu nascimento no perfil',
      );
    case AgeEligibility.outOfRange:
      return (
        label: 'Fora da sua faixa etária',
        line: 'Sua idade não entra nesta categoria',
      );
    case AgeEligibility.eligible:
      break;
  }
  if (eligibility.belowMinLevel) {
    return (
      label: 'Pede nível mínimo',
      line: 'O nível mínimo desta categoria passa do seu',
    );
  }
  if (!eligibility.levelBlocked) return null;
  return (
    label: 'Fora do seu nível',
    line: 'Seu nível passa do teto desta categoria',
  );
}

AlbumProfileBlock _genderBlock(
  EnrolledAlbumWords words, {
  required bool hasGender,
}) {
  final label = words.onlyGenderLabel;
  final line = words.onlyGenderLine;
  if (!hasGender || label == null || line == null) {
    return (label: 'Falta seu gênero', line: 'Informe seu gênero no perfil');
  }
  return (label: label, line: line);
}
