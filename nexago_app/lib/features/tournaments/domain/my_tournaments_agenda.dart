import '../../athlete/domain/athlete_podiums.dart';
import 'athlete_tournament_day_logic.dart';
import 'my_tournaments_logic.dart';
import 'my_tournaments_models.dart';
import 'tournament_detail_tabs_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_group_standings_logic.dart';
import 'tournament_listing_status.dart';
import 'tournament_match.dart';
import 'tournament_match_display.dart';

/// Leitura da tela "Meus torneios": o que vai no palco, o que pede ação do
/// atleta e o que só fica na lista. Tudo sai do que a tela já carrega.

// ── Pendência e situação ────────────────────────────────────────────────────

/// O que falta o atleta fazer numa inscrição.
enum MyTournamentNeed { none, partner, payment }

/// A dupla vem antes do pagamento: com vaga de parceiro aberta, o porteiro da
/// inscrição (`resolveRegistrationStep`) leva sempre à etapa do parceiro.
MyTournamentNeed myTournamentNeedOf(MyTournamentRegistration registration) {
  if (registration.isWaitlist || registration.tournamentIsCancelled) {
    return MyTournamentNeed.none;
  }
  if (registration.partnerPending) return MyTournamentNeed.partner;
  if (myTournamentRegistrationNeedsPayment(registration)) {
    return MyTournamentNeed.payment;
  }
  return MyTournamentNeed.none;
}

/// Tom do ponto de situação; a tela traduz para a cor do tema.
enum MyTournamentTone { confirmed, pending, partner, quiet }

({String label, MyTournamentTone tone}) myTournamentStatusOf(
  MyTournamentEnrollment enrollment,
) {
  final registration = enrollment.registration;
  final need = myTournamentNeedOf(registration);
  if (need == MyTournamentNeed.partner) {
    return (
      label: myTournamentIsTeam(registration)
          ? 'Equipe incompleta'
          : 'Falta parceiro',
      tone: MyTournamentTone.partner,
    );
  }
  final tone = registration.isWaitlist
      ? MyTournamentTone.quiet
      : registration.isPaid
      ? MyTournamentTone.confirmed
      : MyTournamentTone.pending;
  return (label: enrollment.statusChipLabel, tone: tone);
}

/// Equipe nomeada (trio ou mais); o resto é dupla.
bool myTournamentIsTeam(MyTournamentRegistration registration) =>
    (registration.teamSize ?? 2) > 2;

/// "Arena Beira Lago, Brasília"; vazio quando o torneio não diz onde é.
String myTournamentPlace(MyTournamentEnrollment enrollment) {
  final t = enrollment.tournament;
  final parts = t == null
      ? (enrollment.registration.locationLine ?? '').split('·')
      : [t.location, t.city];
  final known = parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  // Torneio sem endereço vem como "Local a confirmar" + "Cidade a confirmar".
  if (known.length > 1) known.removeWhere((p) => p == 'Cidade a confirmar');
  return known.join(', ');
}

/// Nome da categoria inscrita; vazio quando o torneio não a resolve.
String myTournamentCategory(MyTournamentEnrollment enrollment) =>
    enrollment.categoryLabel ??
    enrollment.registration.category?.name.trim() ??
    '';

/// Início do torneio; `null` sem data. O mapper preenche torneio sem data com
/// o instante da leitura, e aí só o rótulo diz a verdade.
DateTime? myTournamentStart(MyTournamentEnrollment enrollment) =>
    enrollment.registration.dateLabel.trim() == 'Data a confirmar'
    ? null
    : enrollment.startDate;

// ── Datas ───────────────────────────────────────────────────────────────────

const _weekdays = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const _months = [
  'jan', 'fev', 'mar', 'abr', 'mai', 'jun', //
  'jul', 'ago', 'set', 'out', 'nov', 'dez',
];

String myTournamentMonth(DateTime day) => _months[day.month - 1];

String _weekdayDay(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day}';

String _capitalized(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Dom 24 jan", no calendário local.
String myTournamentDayLabel(DateTime instant) {
  final day = tournamentEventDateLocal(instant);
  return _capitalized('${_weekdayDay(day)} ${myTournamentMonth(day)}');
}

/// "Sáb 16 jan", "Sáb 16 e dom 17 jan", "16 a 20 jan", "30 jan a 2 fev".
/// Sem data, o rótulo que veio do torneio.
String myTournamentDateLabel(MyTournamentEnrollment enrollment) {
  final startAt = myTournamentStart(enrollment);
  if (startAt == null) return enrollment.registration.dateLabel.trim();
  final start = tournamentEventDateLocal(startAt);
  final endAt = enrollment.endDate;
  final end = endAt == null ? start : tournamentEventDateLocal(endAt);
  if (!end.isAfter(start)) {
    return _capitalized('${_weekdayDay(start)} ${myTournamentMonth(start)}');
  }
  final sameMonth = start.month == end.month && start.year == end.year;
  if (_calendarDays(start, end) == 1) {
    final first = sameMonth
        ? _weekdayDay(start)
        : '${_weekdayDay(start)} ${myTournamentMonth(start)}';
    return _capitalized(
      '$first e ${_weekdayDay(end)} ${myTournamentMonth(end)}',
    );
  }
  return sameMonth
      ? '${start.day} a ${end.day} ${myTournamentMonth(end)}'
      : '${start.day} ${myTournamentMonth(start)} a '
            '${end.day} ${myTournamentMonth(end)}';
}

/// "28 nov 2026", para o histórico.
String myTournamentPastDateLabel(MyTournamentEnrollment enrollment) {
  final startAt = myTournamentStart(enrollment);
  if (startAt == null) return enrollment.registration.dateLabel.trim();
  final day = tournamentEventDateLocal(startAt);
  return '${day.day} ${myTournamentMonth(day)} ${day.year}';
}

/// Dias de calendário entre duas datas; em UTC para o horário de verão não
/// comer um dia.
int _calendarDays(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

bool _isRunning(MyTournamentEnrollment e, DateTime now) {
  if (e.isLive) return true;
  final start = myTournamentStart(e);
  return start != null &&
      isTournamentEventDay(startAt: start, endAt: e.endDate, now: now);
}

/// Quantos dias faltam: 0 no dia do evento (ou com ele no ar), negativo se já
/// passou, `null` sem data.
int? myTournamentDaysUntil(MyTournamentEnrollment enrollment, DateTime now) {
  if (_isRunning(enrollment, now)) return 0;
  final start = myTournamentStart(enrollment);
  if (start == null) return null;
  final days = _calendarDays(
    tournamentEventDateLocal(now),
    tournamentEventDateLocal(start),
  );
  // Começou hoje e já terminou: não é mais "Hoje".
  return days == 0 ? -1 : days;
}

// ── Em andamento ────────────────────────────────────────────────────────────

/// Como as inscrições em andamento se dividem na tela.
class MyTournamentsAgenda {
  const MyTournamentsAgenda({
    this.next,
    this.needsYou = const [],
    this.later = const [],
    this.awaitingClose = const [],
  });

  /// O torneio do palco. Continua em [needsYou] quando tem pendência: é lá
  /// que mora o botão da ação.
  final MyTournamentEnrollment? next;
  final List<MyTournamentEnrollment> needsYou;
  final List<MyTournamentEnrollment> later;

  /// Data já passou e o organizador ainda não encerrou o torneio.
  final List<MyTournamentEnrollment> awaitingClose;

  bool get isEmpty => next == null;

  /// Só há o torneio do palco.
  bool get onlyNext =>
      next != null &&
      needsYou.isEmpty &&
      later.isEmpty &&
      awaitingClose.isEmpty;
}

/// [stageRegistrationId] força o torneio do palco (o que tem partida agora).
MyTournamentsAgenda buildMyTournamentsAgenda(
  List<MyTournamentEnrollment> ongoing, {
  required DateTime now,
  String? stageRegistrationId,
}) {
  final upcoming = <MyTournamentEnrollment>[];
  final undated = <MyTournamentEnrollment>[];
  final past = <MyTournamentEnrollment>[];
  for (final e in sortOngoingEnrollments(ongoing)) {
    final days = myTournamentDaysUntil(e, now);
    (days == null
            ? undated
            : days < 0
            ? past
            : upcoming)
        .add(e);
  }
  upcoming.sort((a, b) {
    final byDay = myTournamentDaysUntil(
      a,
      now,
    )!.compareTo(myTournamentDaysUntil(b, now)!);
    return byDay != 0 ? byDay : a.displayName.compareTo(b.displayName);
  });

  final open = [...upcoming, ...undated];
  final next =
      ongoing
          .where((e) => e.registration.registrationId == stageRegistrationId)
          .firstOrNull ??
      open.firstOrNull ??
      past.lastOrNull;

  bool needs(MyTournamentEnrollment e) =>
      myTournamentNeedOf(e.registration) != MyTournamentNeed.none;

  return MyTournamentsAgenda(
    next: next,
    needsYou: open.where(needs).toList(),
    later: open.where((e) => !needs(e) && !identical(e, next)).toList(),
    awaitingClose: past.where((e) => !identical(e, next)).toList(),
  );
}

// ── Dia de torneio ──────────────────────────────────────────────────────────

/// Um jogo já encerrado hoje, na ótica do atleta.
typedef MyMatchDayResult = ({bool won, int ours, int theirs});

/// A partida que o palco mostra no dia do torneio.
class MyMatchDay {
  const MyMatchDay({
    required this.tournamentId,
    required this.matchId,
    required this.tournamentName,
    required this.isCourtCall,
    required this.isPlaying,
    this.registrationId,
    this.phaseLabel = '',
    this.courtNumber,
    this.courtName = '',
    this.ownTeam = '',
    this.opponents = '',
    this.scheduledAt,
    this.results = const [],
  });

  final String tournamentId;
  final String matchId;
  final String tournamentName;
  final bool isCourtCall;

  /// Partida já começou (o placar corre).
  final bool isPlaying;

  /// Inscrição do atleta que joga esta partida.
  final String? registrationId;
  final String phaseLabel;

  /// "3" em "Quadra 3"; `null` quando a quadra tem nome próprio.
  final String? courtNumber;

  /// Rótulo inteiro da quadra ("Quadra 3", "Quadra Central"); vazio sem quadra.
  final String courtName;

  /// Como a chave descreve cada lado. Vazio quando a partida não descreve:
  /// nomear a dupla exigiria ler equipes e perfis.
  final String ownTeam;
  final String opponents;
  final DateTime? scheduledAt;

  /// Jogos encerrados hoje, do primeiro ao último.
  final List<MyMatchDayResult> results;

  int get wins => results.where((r) => r.won).length;
  int get losses => results.length - wins;
}

MyMatchDay buildMyMatchDay({
  required AthleteNextMatch next,
  required List<MyTournamentRegistration> registrations,
  required List<TournamentMatch> matches,
  required DateTime now,
}) {
  final match = next.match;
  final registration = registrations
      .where((r) => r.tournamentId == next.tournamentId)
      .where((r) => match.sideOfTeam(r.teamId ?? '') != null)
      .firstOrNull;
  final teamId = registration?.teamId?.trim() ?? '';
  final side = match.sideOfTeam(teamId);
  final a = match.teamADescription?.trim() ?? '';
  final b = match.teamBDescription?.trim() ?? '';
  final court = _courtLabel(match);

  return MyMatchDay(
    tournamentId: next.tournamentId,
    matchId: match.id,
    tournamentName: next.tournamentName,
    isCourtCall: next.isCourtCall,
    isPlaying: match.isInProgress,
    registrationId: registration?.registrationId,
    phaseLabel: _phaseLabel(match, matches),
    courtName: court,
    courtNumber: RegExp(
      r'^quadra\s+(\d{1,2})$',
      caseSensitive: false,
    ).firstMatch(court)?.group(1),
    ownTeam: side == null ? '' : (side == 'A' ? a : b),
    opponents: side == null ? '' : (side == 'A' ? b : a),
    scheduledAt: match.scheduleTime,
    results: _resultsToday(matches, teamId, now),
  );
}

String _courtLabel(TournamentMatch match) {
  final byName = matchCourtLabelForCard(match);
  if (byName.isNotEmpty) return byName;
  // Sem nome, só um id que já é o número da quadra serve para exibir.
  final id = match.courtId.trim();
  return RegExp(r'^\d{1,2}$').hasMatch(id) ? 'Quadra $id' : '';
}

/// "Grupo B", "Quartas de final", "Final".
String _phaseLabel(TournamentMatch match, List<TournamentMatch> matches) {
  if (match.isPoolMatch && !match.isKingOfBeach) {
    final pool = poolLabelForId(match.poolId);
    return pool == 'Geral' ? 'Fase de grupos' : pool;
  }
  if (match.matchType.trim().toLowerCase() != 'knockout') {
    return matchRoundLabel(match);
  }
  final label = matchPhaseDisplayLabel(
    match,
    categoryMatches: [
      for (final m in matches)
        if (m.categoryId == match.categoryId) m,
    ],
  );
  return _capitalized(label.toLowerCase());
}

List<MyMatchDayResult> _resultsToday(
  List<TournamentMatch> matches,
  String teamId,
  DateTime now,
) {
  if (teamId.isEmpty) return const [];
  final played = [
    for (final m in matches)
      if (m.isCompleted &&
          m.isDuel &&
          m.sideOfTeam(teamId) != null &&
          matchBelongsToDay(m, now, tournamentRunningToday: true))
        m,
  ]..sort((a, b) => compareMatchesChronologicallyDesc(b, a));

  final out = <MyMatchDayResult>[];
  for (final m in played) {
    final teamAWon = matchTeamAWon(m);
    final sets = matchClosedDisplaySets(m);
    if (teamAWon == null || sets.isEmpty) continue;
    // Set único: o placar dele. Mais sets: quantos cada lado venceu.
    final (a, b) = sets.length == 1
        ? (sets.single.a, sets.single.b)
        : setsWonCountForMatch(m);
    final mineIsA = m.sideOfTeam(teamId) == 'A';
    out.add((
      won: mineIsA == teamAWon,
      ours: mineIsA ? a : b,
      theirs: mineIsA ? b : a,
    ));
  }
  return out;
}

// ── Histórico ───────────────────────────────────────────────────────────────

/// Colocação de pódio de uma inscrição; `null` sem pódio (ou quando não dá
/// para dizer de qual categoria ele é).
int? myTournamentPodiumPlace(
  MyTournamentEnrollment enrollment, {
  required List<AthletePodium> podiums,
  required List<MyTournamentEnrollment> completed,
}) {
  final here = podiums
      .where((p) => p.tournamentId == enrollment.tournamentId)
      .toList();
  if (here.isEmpty) return null;
  final categoryId = enrollment.registration.categoryId.trim();
  for (final p in here) {
    if (categoryId.isNotEmpty && p.categoryId == categoryId) return p.place;
  }
  final alone =
      completed
          .where((e) => e.tournamentId == enrollment.tournamentId)
          .length ==
      1;
  final only = here.length == 1 ? here.single : null;
  return alone && only != null && (only.categoryId ?? '').isEmpty
      ? only.place
      : null;
}

String myTournamentPlaceLabel(int place) => switch (place) {
  1 => 'Campeão',
  2 => 'Vice-campeão',
  _ => '$placeº lugar',
};
