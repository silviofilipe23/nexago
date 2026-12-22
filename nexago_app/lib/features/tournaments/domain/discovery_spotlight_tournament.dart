/// Monta pôster, linha e card de "Seus torneios" a partir de um torneio.
library;

import '../../../core/sports/sport_catalog.dart';
import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';

SpotlightItem buildTournamentSpotlightItem(
  DiscoveryTournament t, {
  required List<MyTournamentRegistration> registrations,
  required DateTime now,
}) {
  final isEnrolled = registrations.isNotEmpty;
  final status = tournamentSpotlightStatus(t, now);
  final date = tournamentSpotlightDate(t);
  final badge = spotlightBadge(
    isEnrolled: isEnrolled,
    isLive: isSpotlightLive(t),
    isFeatured: t.featured,
  );
  return SpotlightItem(
    id: 't:${t.id}',
    kind: SpotlightItemKind.tournament,
    tournament: t,
    registration: registrations.firstOrNull,
    coverUrl: t.imageUrl,
    sport: t.sport,
    badgeLabel: badge.label,
    badgeTone: badge.tone,
    eyebrow: (SportCatalog.labelOf(t.sport) ?? 'Torneio').toUpperCase(),
    title: t.name,
    posterSubtitle: joinSpotlightParts([
      tournamentFormatLabel(t.format),
      t.categories.map(tournamentCategoryLabel).join(', '),
    ]),
    statusLabel: status.label,
    statusTone: status.tone,
    countdownLabel: tournamentSpotlightCountdown(t, now),
    dateBig: date.big,
    dateMonth: date.month,
    placeTitle: t.location,
    placeSubtitle: blankToNull(t.city),
    organizerId: blankToNull(t.managerId),
    capacity: tournamentSpotlightCapacity(t, now: now),
    note: _enrolledNote(t, registrations) ?? spotlightOpensNote(t, now),
    ctaLabel: tournamentDiscoveryCardCtaLabel(
      isEnrolled: isEnrolled,
      status: t.status,
      registrationNotYetOpen: isSpotlightOpeningSoon(t, now),
    ),
    ctaDetail: !isEnrolled && canRegisterOnSpotlight(t, now)
        ? spotlightPriceLabel(t.priceValue, prefix: 'a partir de')
        : null,
  );
}

SpotlightStatus spotlightBadge({
  required bool isEnrolled,
  required bool isLive,
  bool isFeatured = false,
}) {
  if (isEnrolled) return spotlightEnrolledStatus;
  if (isLive) return (label: 'Ao vivo', tone: SpotlightTone.live);
  return (label: isFeatured ? 'Destaque' : '', tone: SpotlightTone.neutral);
}

/// Nome da categoria da inscrição; nulo quando o id não resolve.
String? _registrationCategoryName(
  MyTournamentRegistration registration,
  DiscoveryTournament t,
) {
  final resolved = blankToNull(registration.category?.name);
  if (resolved != null) return resolved;
  final id = registration.categoryId.trim();
  if (id.isEmpty) return null;
  for (final offer in t.categoryOffers) {
    if (offer.id == id || offer.name == id) return blankToNull(offer.name);
  }
  return null;
}

/// Frase sem gênero gramatical: fala da categoria, nunca de quem joga.
String? _enrolledNote(
  DiscoveryTournament t,
  List<MyTournamentRegistration> registrations,
) {
  final confirmed = registrations.where((r) => !r.isWaitlist).toList();
  final isWaitlist = confirmed.isEmpty;
  final names = <String>{
    for (final r in isWaitlist ? registrations : confirmed)
      if (_registrationCategoryName(r, t) case final name?) name,
  };
  if (names.isEmpty) return null;
  if (isWaitlist) {
    return 'Você está na lista de espera da ${joinWithAnd(names, 'da')}.';
  }
  final verb = isTournamentTerminal(t.status) ? 'jogou' : 'joga';
  return 'Você $verb na ${joinWithAnd(names, 'na')}.';
}

/// "Fem", "Fem e na Misto", "Fem, na Misto e na Open".
String joinWithAnd(Iterable<String> values, [String preposition = '']) {
  final prefix = preposition.isEmpty ? '' : '$preposition ';
  final parts = [
    for (final (i, value) in values.indexed) i == 0 ? value : '$prefix$value',
  ];
  if (parts.length < 2) return parts.join();
  final head = parts.take(parts.length - 1).join(', ');
  return '$head e ${parts.last}';
}

SpotlightRow buildTournamentSpotlightRow(
  DiscoveryTournament t, {
  required DateTime now,
  MyTournamentRegistration? registration,
}) {
  final status = tournamentSpotlightStatus(t, now);
  final date = tournamentSpotlightDate(t);
  final isDone = isTournamentTerminal(t.status);
  final note = isDone ? _completedNote(t) : spotlightOpensNote(t, now);
  final occupancy = tournamentSpotlightOccupancy(t);
  final hasBar = !isDone && note == null && occupancy.total > 0;
  final hasLiveMatches = isSpotlightLive(t) && t.liveMatchesNow > 0;
  return SpotlightRow(
    id: 't:${t.id}',
    kind: SpotlightItemKind.tournament,
    tournament: t,
    registration: registration,
    coverUrl: t.imageUrl,
    sport: t.sport,
    dateBig: date.big,
    dateMonth: date.month,
    statusLabel: status.label,
    statusTone: status.tone,
    trailingLabel: hasLiveMatches
        ? liveMatchesLabel(t.liveMatchesNow)
        : canRegisterOnSpotlight(t, now)
            ? spotlightPriceLabel(t.priceValue, prefix: 'desde')
            : null,
    trailingTone: hasLiveMatches ? SpotlightTone.live : SpotlightTone.muted,
    title: t.name,
    subtitle: joinSpotlightParts([t.location, t.city]),
    fill: hasBar ? spotlightFill(occupancy) : null,
    fillTone: spotlightFillTone(occupancy),
    fillLabel: hasBar ? '${occupancy.used}/${occupancy.total}' : null,
    note: note,
    dimmed: isDone,
  );
}

/// Sem contagem não há nota: "Nenhuma dupla inscrita" num torneio que já
/// aconteceu seria mentira.
String? _completedNote(
  DiscoveryTournament t, {
  Map<String, int>? inscriptionCounts,
}) {
  final entries = spotlightEnrolledEntries(
    t,
    inscriptionCounts: inscriptionCounts,
  );
  return entries > 0 ? tournamentEnrolledEntriesLabel(entries, t.format) : null;
}

/// A linha com a ocupação da contagem viva por categoria no lugar dos
/// contadores do documento. Liga volta igual; status, selo, título e a nota de
/// abertura não mudam.
SpotlightRow spotlightRowWithLiveCounts(
  SpotlightRow row,
  Map<String, int> inscriptionCounts,
) {
  final t = row.tournament;
  if (t == null || row.kind == SpotlightItemKind.league) return row;
  final isDone = isTournamentTerminal(t.status);
  final hasBar = row.fill != null;
  if (!isDone && !hasBar) return row;
  final occupancy = tournamentSpotlightOccupancy(
    t,
    inscriptionCounts: inscriptionCounts,
  );
  return SpotlightRow(
    id: row.id,
    kind: row.kind,
    sport: row.sport,
    dateBig: row.dateBig,
    dateMonth: row.dateMonth,
    statusLabel: row.statusLabel,
    statusTone: row.statusTone,
    title: row.title,
    subtitle: row.subtitle,
    tournament: t,
    league: row.league,
    registration: row.registration,
    coverUrl: row.coverUrl,
    trailingLabel: row.trailingLabel,
    trailingTone: row.trailingTone,
    fill: hasBar ? spotlightFill(occupancy) : null,
    fillTone: hasBar ? spotlightFillTone(occupancy) : row.fillTone,
    fillLabel: hasBar ? '${occupancy.used}/${occupancy.total}' : row.fillLabel,
    steps: row.steps,
    note: isDone
        ? _completedNote(t, inscriptionCounts: inscriptionCounts)
        : row.note,
    dimmed: row.dimmed,
  );
}

SpotlightMyCard buildSpotlightMyCard(
  MyTournamentRegistration registration,
  DiscoveryTournament t, {
  required DateTime now,
  DiscoveryLeague? league,
  String? stageLabel,
}) {
  final status = tournamentSpotlightStatus(t, now);
  final date = tournamentSpotlightDate(t);
  return SpotlightMyCard(
    id: 'r:${registration.registrationId}',
    kind: SpotlightItemKind.tournament,
    tournament: t,
    league: league,
    registration: registration,
    coverUrl: blankToNull(t.imageUrl) ?? league?.coverUrl,
    sport: t.sport,
    statusLabel: status.label,
    statusTone: status.tone,
    dateBig: date.big,
    dateMonth: date.month,
    title:
        league == null ? t.name : joinSpotlightParts([league.name, stageLabel]),
    subtitle: _registrationCategoryName(registration, t) ??
        tournamentSpotlightCountdown(t, now) ??
        '',
  );
}
