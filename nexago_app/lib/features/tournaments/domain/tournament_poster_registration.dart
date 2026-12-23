/// Vagas do torneio inteiro e situação da inscrição do atleta.
library;

import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_detail_logic.dart';
import 'tournament_detail_model.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';
import 'tournament_poster_context.dart';
import 'tournament_poster_format.dart';
import 'tournament_poster_models.dart';

const String _closedNote = 'Inscrições encerradas';
const String _deadlineLead = 'Inscrições ';
const String _deadlinePrefix = '${_deadlineLead}até ';

TournamentDetailStats posterStats(PosterContext context) =>
    tournamentDetailStats(
      context.tournament,
      enrollmentByCategoryId: context.input.enrollmentByCategoryId,
      enrollmentCountsResolved: context.input.enrollmentCountsResolved,
    );

/// Só antes do evento e só para quem não está inscrito.
PosterCapacity? buildPosterCapacity(PosterContext context) {
  if (context.moment != TournamentPosterMoment.upcoming ||
      context.entries.isNotEmpty) {
    return null;
  }
  final stats = posterStats(context);
  final total = stats.spotsTotal;
  final enrolled = stats.spotsEnrolled.clamp(0, total < 0 ? 0 : total);
  final hasTotal = total > 0;
  return PosterCapacity(
    label: _spotsLabel(stats),
    counter: hasTotal
        ? '$enrolled/$total ${_unitLabel(context.tournament, total)}'
        : null,
    fill: hasTotal ? tournamentSpotsProgress(stats) : null,
    tone: posterFillTone(enrolled: enrolled, total: total),
    note: _registrationNote(context),
  );
}

String _spotsLabel(TournamentDetailStats stats) {
  if (stats.spotsTotal <= 0) return tournamentSpotsRemainingLabel(stats);
  return switch (tournamentSpotsRemaining(stats)) {
    0 => 'Lotado',
    1 => 'Última vaga',
    _ => tournamentSpotsRemainingLabel(stats),
  };
}

/// A unidade das categorias; "inscrições" quando elas misturam.
String _unitLabel(TournamentDetail tournament, int count) {
  final offers = tournament.categoryOffers;
  final isOne = count == 1;
  if (offers.isEmpty) {
    if (tournament.format == TournamentFormat.individual) {
      return isOne ? 'atleta' : 'atletas';
    }
    return isOne ? 'dupla' : 'duplas';
  }
  final first = offers.first;
  if (offers.every((o) => o.unitLabel == first.unitLabel)) {
    return isOne ? first.unitSingular : first.unitLabel;
  }
  return isOne ? 'inscrição' : 'inscrições';
}

String? _registrationNote(PosterContext context) {
  final tournament = context.tournament;
  final isScheduled = tournament.status == TournamentListingStatus.scheduled;
  if (!canRegisterForTournament(tournament.status) && !isScheduled) {
    return _closedNote;
  }
  final opensAt = tournament.registrationOpensAt;
  if (opensAt != null &&
      tournamentRegistrationNotYetOpen(opensAt, now: context.now)) {
    return tournamentRegistrationOpensLabel(opensAt);
  }
  if (context.isDeadlineOver) return _closedNote;
  final closesAt = tournament.registrationClosesAt;
  if (isScheduled || closesAt == null) return null;
  return '$_deadlinePrefix${_deadlineLabel(closesAt)}';
}

/// "até qui 14 jan, 23:59"; nulo quando a nota das vagas não é o prazo
/// (abertura futura ou inscrições encerradas).
String? posterRegistrationDeadline(PosterCapacity? capacity) {
  final note = capacity?.note;
  if (note == null || !note.startsWith(_deadlinePrefix)) return null;
  return note.substring(_deadlineLead.length);
}

/// "qui 14 jan, 23:59" a partir de "qui, 14 jan · 23h59": a mesma hora que a
/// tela de inscrição mostra.
String _deadlineLabel(DateTime closesAt) =>
    tournamentRegistrationClosesLabel(closesAt)
        .replaceFirst(',', '')
        .replaceFirst(' · ', ', ')
        .replaceFirstMapped(
          RegExp(r'(\d{2})h(\d{2})$'),
          (match) => '${match[1]}:${match[2]}',
        );

// ── Minha inscrição ─────────────────────────────────────────────────────────

/// Da mais urgente para a menos: primeiro o que depende do atleta.
enum _EntryState { partnerPending, unpaid, waitlist, confirmed }

_EntryState _stateOf(PosterEntry entry) {
  if (entry.isWaitlist) return _EntryState.waitlist;
  final registration = entry.registration;
  if (registration == null || registration.partnerPending) {
    return _EntryState.partnerPending;
  }
  return registration.isPaid ? _EntryState.confirmed : _EntryState.unpaid;
}

PosterMyStatus? buildPosterMyStatus(PosterContext context) {
  final entries = context.entries;
  if (entries.isEmpty) return null;
  final urgent = entries.reduce(
    (a, b) => _stateOf(b).index < _stateOf(a).index ? b : a,
  );
  final isSingle = entries.length == 1;
  final (title, tone) = context.isOver
      // Torneio encerrado não cobra pagamento nem aceite de ninguém.
      ? ('Sua inscrição', SpotlightTone.muted)
      : _statusText(urgent);
  return PosterMyStatus(
    title: title,
    tone: tone,
    detail: isSingle
        ? blankToNull(urgent.offer?.name)
        : '${entries.length} categorias',
    categoryId: isSingle ? urgent.offer?.id ?? urgent.categoryId : null,
  );
}

(String, SpotlightTone) _statusText(PosterEntry entry) =>
    switch (_stateOf(entry)) {
      _EntryState.waitlist => (
        'Você está na fila de espera',
        SpotlightTone.pending,
      ),
      _EntryState.partnerPending => (
        (entry.offer?.isTeamCategory ?? false)
            ? 'Falta completar a equipe'
            : 'Falta sua dupla aceitar o convite',
        SpotlightTone.pending,
      ),
      _EntryState.unpaid => ('Falta pagar a inscrição', SpotlightTone.pending),
      _EntryState.confirmed => ('Inscrição confirmada', SpotlightTone.win),
    };
