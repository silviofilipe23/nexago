import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/app_currency_format.dart';
import '../../../core/theme/app_colors.dart';
import 'kob/kob_words.dart';
import 'tournament_detail_model.dart';
import 'tournament_category_spots.dart';
import 'tournament_discovery_labels.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';
import 'tournament_match.dart';

class TournamentDetailStats {
  const TournamentDetailStats({
    required this.categoryCount,
    required this.openCategories,
    required this.spotsTotal,
    required this.spotsEnrolled,
    required this.prizeTotalLabel,
  });

  final int categoryCount;
  final int openCategories;
  final int spotsTotal;
  final int spotsEnrolled;
  final String prizeTotalLabel;
}

class TournamentCategoryRowStatus {
  const TournamentCategoryRowStatus({
    required this.label,
    required this.color,
    required this.isClosed,
    this.isLive = false,
  });

  final String label;
  final Color color;
  final bool isClosed;

  /// Primeira partida da categoria já em quadra — selo "AO VIVO".
  final bool isLive;
}

final _longDateFmt = DateFormat("d 'de' MMMM 'de' y", 'pt_BR');

const _defaultAboutText =
    'Informações completas do evento serão publicadas pela organização em breve.';

/// Rótulo `TORNEIO · 1 ETAPA`.
String tournamentStageEyebrow(TournamentDetail detail) {
  final order = detail.leagueStageOrder ?? 1;
  if (detail.leagueStageName != null && detail.leagueStageName!.isNotEmpty) {
    return 'TORNEIO · ${detail.leagueStageName!.toUpperCase()}';
  }
  return 'TORNEIO · $order ETAPA';
}

String tournamentDetailLongDate(TournamentDetail detail) {
  final start = detail.startDate;
  final end = detail.endDate;
  if (end != null &&
      (end.year != start.year ||
          end.month != start.month ||
          end.day != start.day)) {
    return '${_longDateFmt.format(start)} – ${_longDateFmt.format(end)}';
  }
  return _longDateFmt.format(start);
}

String tournamentDetailAboutText(TournamentDetail detail) {
  final t = detail.regulationsText?.trim();
  if (t != null && t.isNotEmpty) return t;
  return _defaultAboutText;
}

String tournamentDetailFormatSummary(TournamentDetail detail) {
  final formats = detail.categoryOffers
      .map(tournamentCategoryFormatName)
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();
  if (formats.isEmpty) return 'A confirmar';
  if (formats.length == 1) return formats.first;
  return formats.first;
}

String tournamentDetailLocationSummary(TournamentDetail detail) {
  return detail.location;
}

String tournamentDetailEntrySummary(TournamentDetail detail) {
  if (detail.priceValue <= 0) return 'A confirmar';
  return 'A partir de ${detail.priceLabel}';
}

/// Valor da linha "Inscrição" na seção O torneio.
String tournamentDetailInscriptionInfoValue(TournamentDetail detail) {
  if (detail.priceValue <= 0) return 'A confirmar';
  // Torneio com categoria de equipe (trio+): "/ dupla" mentiria — o preço é
  // por inscrição, seja dupla ou equipe.
  final hasTeamCategory = detail.categoryOffers.any((c) => c.isTeamCategory);
  return 'A partir de ${detail.priceLabel} / ${hasTeamCategory ? 'inscrição' : 'dupla'}';
}

TournamentDetailStats tournamentDetailStats(
  TournamentDetail detail, {
  Map<String, int>? enrollmentByCategoryId,
  bool enrollmentCountsResolved = false,
}) {
  final counts = enrollmentByCategoryId ?? const <String, int>{};
  final offers = detail.categoryOffers;
  if (offers.isEmpty) {
    final total = detail.spotsTotal;
    final legacyEnrolled = (total - detail.spotsLeft).clamp(0, total);
    final enrolled = enrollmentCountsResolved
        ? counts.values.fold<int>(0, (sum, n) => sum + n)
        : (legacyEnrolled > 0 ? legacyEnrolled : detail.enrolledCount);
    return TournamentDetailStats(
      categoryCount: 0,
      openCategories: 0,
      spotsTotal: total,
      spotsEnrolled: enrolled,
      prizeTotalLabel: _prizeTotalLabel(detail),
    );
  }

  var spotsTotal = 0;
  var spotsEnrolled = 0;
  var openCategories = 0;
  for (final o in offers) {
    final total = categoryMaxTeams(o);
    spotsTotal += total;
    if (total > 0) {
      spotsEnrolled += categoryEnrolledCount(
        o,
        inscriptionCount: resolveInscriptionCountForOffer(
          counts,
          o,
          countsResolved: enrollmentCountsResolved,
        ),
      );
    }
    if (!o.registrationClosed && !o.isCompleted) openCategories++;
  }

  final legacyEnrolled = spotsEnrolled > 0
      ? spotsEnrolled
      : detail.enrolledCount;
  return TournamentDetailStats(
    categoryCount: offers.length,
    openCategories: openCategories,
    spotsTotal: spotsTotal > 0 ? spotsTotal : detail.spotsTotal,
    spotsEnrolled: enrollmentCountsResolved ? spotsEnrolled : legacyEnrolled,
    prizeTotalLabel: _prizeTotalLabel(detail),
  );
}

String _prizeTotalLabel(TournamentDetail detail) {
  var total = 0.0;
  for (final p in detail.tournamentPrizes) {
    total += p.value;
  }
  for (final o in detail.categoryOffers) {
    for (final p in o.prizes) {
      total += p.value;
    }
  }
  if (total <= 0) return '—';
  return formatBRL(total);
}

double _prizeTotalValue(TournamentDetail detail) {
  var total = 0.0;
  for (final p in detail.tournamentPrizes) {
    total += p.value;
  }
  for (final o in detail.categoryOffers) {
    for (final p in o.prizes) {
      total += p.value;
    }
  }
  return total;
}

TournamentCategoryRowStatus tournamentCategoryRowStatus(
  TournamentCategoryOffer offer, {
  int? inscriptionCount,
  TournamentListingStatus? tournamentStatus,
  bool hasLiveMatch = false,
}) {
  // Torneio finalizado: o selo nunca anuncia vaga, mesmo que o organizador não
  // tenha fechado o doc da categoria.
  if (tournamentStatus != null && isTournamentTerminal(tournamentStatus)) {
    return const TournamentCategoryRowStatus(
      label: 'ENCERRADA',
      color: AppColors.live,
      isClosed: true,
    );
  }
  if (offer.isCompleted) {
    return const TournamentCategoryRowStatus(
      label: 'ENCERRADA',
      color: AppColors.live,
      isClosed: true,
    );
  }
  // Primeira partida em andamento: status esportivo sobrescreve vaga/fila —
  // inscrição já fechou na prática quando a categoria está jogando.
  if (hasLiveMatch) {
    return const TournamentCategoryRowStatus(
      label: 'AO VIVO',
      color: AppColors.live,
      isClosed: false,
      isLive: true,
    );
  }
  if (offer.registrationClosed) {
    return const TournamentCategoryRowStatus(
      label: 'ENCERRADA',
      color: AppColors.live,
      isClosed: true,
    );
  }
  if (categoryMaxTeams(offer) > 0 &&
      categorySpotsLeft(offer, inscriptionCount: inscriptionCount) <= 0) {
    if (categoryAcceptsWaitlist(offer)) {
      return const TournamentCategoryRowStatus(
        label: 'LISTA ESP.',
        color: AppColors.pending,
        isClosed: false,
      );
    }
    return const TournamentCategoryRowStatus(
      label: 'LOTADA',
      color: AppColors.live,
      isClosed: true,
    );
  }
  final left = categorySpotsLeft(offer, inscriptionCount: inscriptionCount);
  if (left == 1) {
    return const TournamentCategoryRowStatus(
      label: '1 vaga',
      color: AppColors.win,
      isClosed: false,
    );
  }
  return TournamentCategoryRowStatus(
    label: '$left vagas',
    color: AppColors.win,
    isClosed: false,
  );
}

/// Há partida `In Progress` nesta categoria.
///
/// `matches.categoryId` às vezes guarda o **nome** (legado) em vez de
/// `categories[].id` — aceita os dois, igual ao resolve de inscrição.
bool categoryHasInProgressMatch(
  Iterable<TournamentMatch> matches,
  TournamentCategoryOffer offer,
) {
  final id = offer.id.trim();
  final name = offer.name.trim();
  if (id.isEmpty && name.isEmpty) return false;
  return matches.any((m) {
    if (!m.isInProgress) return false;
    final cid = m.categoryId.trim();
    if (cid.isEmpty) return false;
    return cid == id || cid == name;
  });
}

String bracketFormatLabel(String raw) {
  final n = raw.trim().toLowerCase().replaceAll('_', ' ');
  if (n.isEmpty) return '';
  return switch (n) {
    'single elimination' => 'Eliminatória simples',
    'double elimination' => 'Dupla eliminatória',
    'pool play + se' => 'Fase de Grupos + Mata-mata',
    'group cross + play-in' => 'Grupos cruzados + Mata-mata',
    'groups knockout' => 'Fase de Grupos + Mata-mata',
    'groups repechage' => 'Grupos + repescagem',
    'round robin' => 'Todos contra todos',
    // Sem a categoria na mão não dá para concordar o gênero: quem tem a oferta
    // usa [tournamentCategoryFormatName].
    'king of beach' => 'Rei/Rainha da Praia',
    _ when n.contains('pool') && n.contains('se') =>
      'Fase de Grupos + Mata-mata',
    _ when n.contains('grupos') || n.contains('grupo') =>
      'Fase de Grupos + Mata-mata',
    _ => raw,
  };
}

/// Palavras do Rei/Rainha da Praia no gênero da categoria.
KobWords kobWordsForCategory(TournamentCategoryOffer offer) =>
    KobWords.of(female: tournamentCategoryGenderTag(offer) == 'FEMININO');

/// Nome do formato da categoria como o atleta lê. No Rei/Rainha da Praia o
/// nome concorda com o gênero: "Rainha da Praia" na feminina.
String tournamentCategoryFormatName(TournamentCategoryOffer offer) {
  if (offer.isKingOfBeach) return kobWordsForCategory(offer).fullTitle;
  return bracketFormatLabel(offer.bracketFormat);
}

/// O formato que VALE para a categoria.
///
/// São dois campos no Firestore, e eles discordam com frequência:
///
///  - `categories[].bracketFormat` — o que o organizador DECLAROU ao criar a
///    categoria (vazio nos torneios de seed, que nem chegam a declarar);
///  - `tournaments/{id}.categoryOps[categoryId].bracketFormatOverride` — o
///    formato com que a chave foi de fato GERADA
///    (`functions/src/organizer-category-ops.ts`).
///
/// O override é escrito na hora de publicar a chave, então é ele que descreve
/// as partidas que existem. O declarado é intenção; o override é o que
/// aconteceu — e por isso ganha.
///
/// Sem isto o lado do ATLETA lia só o declarado: uma categoria gerada como
/// dupla eliminação continuava se apresentando como fase de grupos, e o Modo
/// Focus mostrava a aba GRUPO no lugar de CHAVE.
String effectiveBracketFormat({
  required String declared,
  required String override,
}) {
  final chosen = override.trim();
  return chosen.isNotEmpty ? chosen : declared;
}

/// Formato de chave dupla eliminatória (sem fase de grupos).
bool isDoubleEliminationBracketFormat(String raw) {
  final n = raw.trim().toLowerCase().replaceAll('_', ' ');
  if (n.isEmpty) return false;
  return n == 'double elimination' ||
      n.contains('double elim') ||
      (n.contains('dupla') && n.contains('elim'));
}

/// Categorias King of the Court: a unidade é uma RODADA com 3 a 5 duplas, não
/// uma partida de dois lados (`docs/business-rules/king-of-court.md`).
bool isKingOfCourtBracketFormat(String raw) {
  final n = raw.trim().toLowerCase().replaceAll('_', ' ');
  if (n.isEmpty) return false;
  return n == 'king of court' || n == 'kotc' || n.startsWith('king of court');
}

/// Categorias com fase de grupos/pools (ex.: Pool Play + SE).
bool bracketFormatHasGroupsPhase(String raw) {
  final n = raw.trim().toLowerCase().replaceAll('_', ' ');
  if (n.isEmpty) return false;
  if (isDoubleEliminationBracketFormat(raw)) return false;
  if (n == 'single elimination') return false;
  return n.contains('pool') ||
      n.contains('grupo') ||
      n.contains('group cross') ||
      n.contains('play-in') ||
      n.contains('groups knockout') ||
      n.contains('groups repechage') ||
      n == 'round robin';
}

bool categoryHasGroupsPhase(TournamentCategoryOffer offer) =>
    bracketFormatHasGroupsPhase(offer.bracketFormat);

/// Exibe a aba Grupos quando ao menos uma categoria tem fase de grupos.
bool tournamentShouldShowGroupsTab(TournamentDetail tournament) {
  return tournament.categoryOffers.any(categoryHasGroupsPhase);
}

/// Exibe o card Chave em Explorar quando o organizador já gerou jogos.
bool tournamentShouldShowBracketExploreCard(List<TournamentMatch> matches) {
  return matches.isNotEmpty;
}

String tournamentCategorySubtitle(TournamentCategoryOffer offer) {
  final fee = offer.entryFee;
  final feeLabel = fee > 0
      ? 'R\$ ${fee.toStringAsFixed(fee.truncateToDouble() == fee ? 0 : 2)}'
      : 'Grátis';
  final format = tournamentCategoryFormatName(offer);
  if (format.isEmpty) return feeLabel;
  return '$feeLabel · $format';
}

String tournamentOrganizerDisplayName({String? profileName, String? email}) {
  final name = profileName?.trim();
  if (name != null && name.isNotEmpty) return name;
  final mail = email?.trim();
  if (mail != null && mail.isNotEmpty) return mail;
  return 'A confirmar';
}

/// Expõe valor numérico do prêmio para testes.
double tournamentPrizeTotalValue(TournamentDetail detail) =>
    _prizeTotalValue(detail);

/// Valor numérico do prêmio total do torneio em disputa (torneio + categorias).
///
/// Mantido como alias semântico para uso na tela de premiação.
double tournamentEventPrizesTotalValue(TournamentDetail detail) =>
    tournamentPrizeTotalValue(detail);

/// Soma de prêmios de uma categoria.
double tournamentCategoryPrizesTotal(TournamentCategoryOffer offer) {
  double total = 0;
  for (final p in offer.prizes) {
    total += p.value;
  }
  return total;
}

/// Soma de prêmios de todas as categorias (somente categorias com `prizes`).
double tournamentCategoryPrizesTotalAll(List<TournamentCategoryOffer> offers) {
  double total = 0;
  for (final o in offers) {
    total += tournamentCategoryPrizesTotal(o);
  }
  return total;
}

/// Quantidade de categorias que possuem `prizes` configurados.
int tournamentCategoryPrizesCategoriesCount(
  List<TournamentCategoryOffer> offers,
) {
  var count = 0;
  for (final o in offers) {
    if (o.prizes.isNotEmpty) count++;
  }
  return count;
}

String formatMoney(double value) {
  final v = value <= 0 ? 0 : value;
  return formatBRL(v);
}

/// Subtítulo da categoria na aba de premiação (ex.: `Masculino · Fase de Grupos + SE`).
String tournamentCategoryPrizeSubtitle(TournamentCategoryOffer offer) {
  final parts = <String>[];
  final gender = offer.genderType.trim();
  if (gender.isNotEmpty) {
    parts.add(_titleCaseWords(gender));
  } else {
    final tag = tournamentCategoryGenderTag(offer);
    if (tag != 'ABERTO') {
      parts.add(_titleCaseWords(tag));
    }
  }
  final format = tournamentCategoryFormatName(offer);
  if (format.isNotEmpty) parts.add(format);
  return parts.join(' · ');
}

double tournamentCategoryFirstPlaceValue(TournamentCategoryOffer offer) {
  for (final p in offer.prizes) {
    if (_prizeOrder(p.position) == 1) return p.value;
  }
  return 0;
}

/// Soma dos prêmios de 1º lugar de todas as categorias.
double tournamentCategoryFirstPlaceTotalAll(
  List<TournamentCategoryOffer> offers,
) {
  double total = 0;
  for (final o in offers) {
    total += tournamentCategoryFirstPlaceValue(o);
  }
  return total;
}

String _titleCaseWords(String raw) {
  final words = raw.trim().split(' ').where((w) => w.isNotEmpty);
  return words
      .map((w) {
        final lower = w.toLowerCase();
        if (lower.isEmpty) return lower;
        return lower[0].toUpperCase() + lower.substring(1);
      })
      .join(' ');
}

enum TournamentCategoryCtaKind {
  register,
  waitlist,
  disabled,
  viewRegistration,

  /// Abre a visão da categoria (partidas / grupos / chave) quando não há
  /// inscrição disponível — categoria lotada sem fila, chave publicada, etc.
  viewCategory,
}

/// Lista de espera só enquanto a categoria ainda não começou (chave não
/// publicada). Depois de `bracketStatus: published`, promover da fila não
/// entra no chaveamento — o CTA e os selos não devem mais oferecer a fila.
bool categoryAcceptsWaitlist(TournamentCategoryOffer offer) {
  return offer.waitlistEnabled && !offer.bracketPublished;
}

class TournamentCategoryVacancyUi {
  const TournamentCategoryVacancyUi({
    required this.enrolled,
    required this.total,
    required this.fill,
    required this.barColor,
    required this.caption,
    required this.captionColor,
  });

  final int enrolled;
  final int total;
  final double fill;
  final Color barColor;
  final String caption;
  final Color captionColor;
}

class CategoryPrizeRow {
  const CategoryPrizeRow({
    required this.positionLabel,
    required this.amountLabel,
    required this.highlight,
  });

  final String positionLabel;
  final String amountLabel;
  final bool highlight;
}

String? genderTagFromText(String raw) {
  final lower = raw.trim().toLowerCase();
  if (lower.isEmpty) return null;
  if (lower == 'm' ||
      lower == 'male' ||
      lower == 'masculino' ||
      lower.contains('masc')) {
    return 'MASCULINO';
  }
  if (lower == 'f' ||
      lower == 'female' ||
      lower == 'feminino' ||
      lower.contains('fem')) {
    return 'FEMININO';
  }
  if (lower == 'mixed' ||
      lower == 'misto' ||
      lower.contains('misto') ||
      lower.contains('mix')) {
    return 'MISTO';
  }
  return null;
}

/// Rótulo em português para exibição (`genderType`, nome legado, etc.).
String categoryGenderDisplayLabelFromRaw(String raw) {
  return switch (genderTagFromText(raw)) {
    'MASCULINO' => 'Masculino',
    'FEMININO' => 'Feminino',
    'MISTO' => 'Misto',
    _ => '',
  };
}

String categoryGenderDisplayLabelFromTag(String tag) {
  return switch (tag) {
    'MASCULINO' => 'Masculino',
    'FEMININO' => 'Feminino',
    'MISTO' => 'Misto',
    'LIVRE' => 'Livre',
    _ => '',
  };
}

String tournamentCategoryGenderTag(TournamentCategoryOffer offer) {
  // Equipe (trio+) sem restrição de gênero: o doc grava mixed por retrocompat,
  // mas a tag certa é LIVRE.
  if (offer.genderFree) return 'LIVRE';
  final fromField = genderTagFromText(offer.genderType);
  if (fromField != null) return fromField;
  final fromName = genderTagFromText(offer.name);
  if (fromName != null) return fromName;
  return 'ABERTO';
}

String tournamentCategoryFormatTag(TournamentCategoryOffer offer) {
  final label = tournamentCategoryFormatName(offer);
  return label.isEmpty ? 'FORMATO A CONFIRMAR' : label.toUpperCase();
}

/// Rótulo curto do formato — cabe na linha de meta do card, ao lado de vagas e
/// taxa, onde o nome inteiro ("Fase de Grupos + Mata-mata") não cabe.
///
/// Dupla eliminatória mantém o nome completo: "Eliminatórias" sozinho
/// confundiria com mata-mata simples.
String tournamentCategoryShortFormatTag(TournamentCategoryOffer offer) {
  if (isDoubleEliminationBracketFormat(offer.bracketFormat)) {
    return 'Dupla eliminatória';
  }
  if (categoryHasGroupsPhase(offer)) return 'Grupos';
  final label = tournamentCategoryFormatName(offer);
  if (label.isEmpty) return 'A confirmar';
  final lower = label.toLowerCase();
  if (lower.contains('eliminat')) return 'Eliminatórias';
  return label;
}

TournamentCategoryVacancyUi tournamentCategoryVacancyUi(
  TournamentCategoryOffer offer, {
  int? inscriptionCount,
}) {
  final total = categoryMaxTeams(offer);
  final enrolled = categoryEnrolledCount(
    offer,
    inscriptionCount: inscriptionCount,
  );
  final spotsLeft = categorySpotsLeft(
    offer,
    inscriptionCount: inscriptionCount,
  );
  final fill = total > 0 ? (enrolled / total).clamp(0.0, 1.0) : 0.0;
  final closed =
      offer.registrationClosed ||
      offer.isCompleted ||
      (total > 0 && spotsLeft <= 0);

  if (closed && total > 0 && enrolled >= total) {
    return TournamentCategoryVacancyUi(
      enrolled: enrolled,
      total: total,
      fill: 1,
      barColor: AppColors.live,
      caption: 'Categoria encerrada — todas as vagas preenchidas',
      captionColor: AppColors.live,
    );
  }

  if (spotsLeft <= 0 && total > 0) {
    if (categoryAcceptsWaitlist(offer)) {
      return TournamentCategoryVacancyUi(
        enrolled: enrolled,
        total: total,
        fill: 1,
        barColor: AppColors.pending,
        caption: 'Categoria lotada — lista de espera aberta',
        captionColor: AppColors.pending,
      );
    }
    return TournamentCategoryVacancyUi(
      enrolled: enrolled,
      total: total,
      fill: 1,
      barColor: AppColors.live,
      caption: 'Categoria lotada',
      captionColor: AppColors.live,
    );
  }

  final left = spotsLeft;
  return TournamentCategoryVacancyUi(
    enrolled: enrolled,
    total: total,
    fill: fill,
    barColor: fill >= 0.75 ? AppColors.pending : AppColors.win,
    caption: left == 1 ? '1 vaga disponível' : '$left vagas disponíveis',
    captionColor: fill >= 0.75 ? AppColors.pending : AppColors.win,
  );
}

TournamentCategoryCtaKind tournamentCategoryCtaKind(
  TournamentCategoryOffer offer,
  TournamentListingStatus tournamentStatus, {
  int? inscriptionCount,
  bool registrationNotYetOpen = false,
}) {
  if (offer.isCompleted) {
    return TournamentCategoryCtaKind.viewCategory;
  }
  // Espelha o guard do servidor: `registrationOpensAt` futuro recusa inscrição
  // mesmo com o torneio publicado como aberto — ainda dá pra ver a categoria.
  if (registrationNotYetOpen) {
    return TournamentCategoryCtaKind.viewCategory;
  }
  if (offer.registrationClosed || !canRegisterForTournament(tournamentStatus)) {
    return TournamentCategoryCtaKind.viewCategory;
  }
  if (categoryMaxTeams(offer) > 0 &&
      categorySpotsLeft(offer, inscriptionCount: inscriptionCount) <= 0) {
    return categoryAcceptsWaitlist(offer)
        ? TournamentCategoryCtaKind.waitlist
        : TournamentCategoryCtaKind.viewCategory;
  }
  return TournamentCategoryCtaKind.register;
}

/// CTA da categoria no detalhe do torneio, considerando inscrição paga do atleta.
TournamentCategoryCtaKind tournamentCategoryCtaKindForAthlete({
  required TournamentCategoryOffer offer,
  required TournamentListingStatus tournamentStatus,
  required bool isRegistrationPaid,
  int? inscriptionCount,
  bool registrationNotYetOpen = false,
}) {
  if (isRegistrationPaid && !offer.isCompleted) {
    return TournamentCategoryCtaKind.viewRegistration;
  }
  return tournamentCategoryCtaKind(
    offer,
    tournamentStatus,
    inscriptionCount: inscriptionCount,
    registrationNotYetOpen: registrationNotYetOpen,
  );
}

String tournamentCategoryCtaLabel(TournamentCategoryCtaKind kind) {
  return switch (kind) {
    TournamentCategoryCtaKind.register => 'Inscreva-se',
    TournamentCategoryCtaKind.waitlist => 'Entrar na lista de espera',
    TournamentCategoryCtaKind.disabled => 'Inscrições indisponíveis',
    TournamentCategoryCtaKind.viewRegistration => 'Ver inscrição',
    TournamentCategoryCtaKind.viewCategory => 'Ver categoria',
  };
}

/// Rótulo de status da inscrição do atleta (Meus Torneios / detalhe).
String athleteRegistrationStatusLabel({
  required bool isPaid,
  required bool isWaitlist,
  bool athleteHasReserved = false,
}) {
  if (isWaitlist) return 'Na fila';
  if (isPaid) return 'Confirmado';
  if (athleteHasReserved) return 'Aguardando organizador';
  return 'Pagamento pendente';
}

List<CategoryPrizeRow> categoryPrizeRows(TournamentCategoryOffer offer) {
  if (offer.prizes.isEmpty) return const [];

  final sorted = [
    ...offer.prizes,
  ]..sort((a, b) => _prizeOrder(a.position).compareTo(_prizeOrder(b.position)));

  return sorted
      .map(
        (p) => CategoryPrizeRow(
          positionLabel: _prizePositionLabel(p.position),
          amountLabel: formatBRL(p.value),
          highlight: _prizeOrder(p.position) == 1,
        ),
      )
      .toList();
}

int _prizeOrder(String position) {
  final digits = position.codeUnits.where((c) => c >= 48 && c <= 57).toList();
  if (digits.isEmpty) return 99;
  final n = int.tryParse(String.fromCharCodes(digits));
  return n ?? 99;
}

String _prizePositionLabel(String position) {
  final order = _prizeOrder(position);
  return switch (order) {
    1 => '1º lugar',
    2 => '2º lugar',
    3 => '3º lugar',
    _ => '$positionº lugar',
  };
}

String formatCategoryEntryFee(TournamentCategoryOffer offer) {
  final fee = offer.entryFee;
  if (fee <= 0) return r'R$ —';
  return formatBRL(fee);
}

int tournamentSpotsRemaining(TournamentDetailStats stats) {
  if (stats.spotsTotal <= 0) return 0;
  return (stats.spotsTotal - stats.spotsEnrolled).clamp(0, stats.spotsTotal);
}

String tournamentSpotsRemainingLabel(TournamentDetailStats stats) {
  final left = tournamentSpotsRemaining(stats);
  if (stats.spotsTotal <= 0) return 'Vagas a confirmar';
  if (left == 1) return '1 vaga restante';
  return '$left vagas restantes';
}

double tournamentSpotsProgress(TournamentDetailStats stats) {
  if (stats.spotsTotal <= 0) return 0;
  return (stats.spotsEnrolled / stats.spotsTotal).clamp(0.0, 1.0);
}

String tournamentSpotsCounterLabel(TournamentDetailStats stats) {
  if (stats.spotsTotal <= 0) return '—';
  return '${stats.spotsEnrolled}/${stats.spotsTotal} DUPLAS';
}

/// Banner do herói enquanto as inscrições não abrem: anuncia a data e a hora
/// configuradas em `registrationOpensAt`. `null` quando já abriu (ou sem
/// agenda) — aí vale o banner de urgência normal.
String? tournamentRegistrationOpensBanner(
  DateTime? registrationOpensAt, {
  DateTime? now,
}) {
  if (!tournamentRegistrationNotYetOpen(registrationOpensAt, now: now)) {
    return null;
  }
  return tournamentRegistrationOpensLabel(registrationOpensAt!);
}

String? tournamentRecentlyOpenedBanner(
  TournamentDetail tournament,
  TournamentDetailStats stats,
) {
  if (!canRegisterForTournament(tournament.status)) return null;
  final createdAt = tournament.createdAt;
  final recentlyCreated =
      createdAt != null && DateTime.now().difference(createdAt).inDays <= 14;
  if (recentlyCreated || stats.spotsEnrolled == 0) {
    return 'Inscrições recém-abertas — garanta a vaga da sua dupla antes de lotar.';
  }
  return null;
}

String tournamentExploreCategoriesSubtitle(TournamentDetailStats stats) {
  final count = stats.categoryCount;
  final catLabel = count == 1 ? '1 categoria' : '$count categorias';
  if (stats.spotsTotal <= 0) return catLabel;
  return '$catLabel';
}

String tournamentExploreBracketSubtitle(TournamentDetail tournament) {
  return tournamentDetailFormatSummary(tournament);
}

String tournamentExplorePrizesSubtitle(TournamentDetailStats stats) {
  if (stats.prizeTotalLabel == '—') return 'Premiação a confirmar';
  return '${stats.prizeTotalLabel} em disputa';
}

TournamentCategoryOffer? firstOpenCategoryOffer(TournamentDetail tournament) {
  for (final offer in tournament.categoryOffers) {
    if (!offer.registrationClosed && !offer.isCompleted) return offer;
  }
  return tournament.categoryOffers.firstOrNull;
}

String tournamentDetailCompactDate(TournamentDetail detail) {
  final fmt = DateFormat("EEE • d MMM", 'pt_BR');
  return fmt.format(detail.startDate);
}

String tournamentMapsQuery(TournamentDetail detail) {
  final address = detail.locationAddress?.trim();
  if (address != null && address.isNotEmpty) return address;
  final city = detail.city.trim();
  if (city.isNotEmpty) return '${detail.location}, $city';
  return detail.location;
}

/// "Sáb, 14/11 · 09:00" — início da categoria no card da página do torneio.
String formatCategoryStartsAt(DateTime startsAt) {
  final weekday =
      DateFormat('EEE', 'pt_BR').format(startsAt).replaceAll('.', '');
  final capitalized = weekday.isEmpty
      ? weekday
      : '${weekday[0].toUpperCase()}${weekday.substring(1)}';
  return '$capitalized, ${DateFormat('dd/MM').format(startsAt)} · '
      '${DateFormat('HH:mm').format(startsAt)}';
}
