/// Modelos da tela "Torneios e ligas" no desenho Palco: um pôster por vez,
/// com o painel de detalhe e a ação do polegar, e a mesma seleção em lista.
///
/// Aqui só há dados prontos para pintar. Quem monta é
/// `discovery_spotlight_logic.dart`; os widgets não fazem conta nem formatam.
library;

import 'tournament_discovery_models.dart';

/// Recorte da listagem: tudo, só torneios ou só ligas.
enum DiscoveryListSegment { all, tournaments, leagues }

/// Como a seleção aparece: pôsteres (palco) ou lista.
enum DiscoveryViewMode { posters, list }

/// Tom de um selo, barra ou texto de estado. A cor sai do tema na
/// apresentação (`spotlightToneColor`), nunca daqui.
enum SpotlightTone { brand, win, pending, live, invite, neutral, muted }

enum SpotlightItemKind { tournament, league }

/// Situação de uma etapa na régua da liga.
enum SpotlightStepState { done, current, upcoming }

/// Filtros da folha. Imutável: toda mudança sai por [copyWith].
class DiscoveryFilters {
  const DiscoveryFilters({
    this.category = TournamentDiscoveryCategoryFilter.all,
    this.format,
    this.sports = const {},
    this.dateFrom,
    this.priceMax,
    this.openOnly = false,
  });

  static const DiscoveryFilters empty = DiscoveryFilters();

  final TournamentDiscoveryCategoryFilter category;
  final TournamentFormat? format;

  /// Chaves de esporte já normalizadas (`SportCatalog.normalizeKey`).
  /// Vazio = todos.
  final Set<String> sports;

  /// Só eventos que começam neste dia ou depois.
  final DateTime? dateFrom;

  /// Teto de preço; gratuito passa sempre.
  final double? priceMax;
  final bool openOnly;

  int get activeCount {
    var count = 0;
    if (category != TournamentDiscoveryCategoryFilter.all) count++;
    if (format != null) count++;
    if (sports.isNotEmpty) count++;
    if (dateFrom != null) count++;
    if (priceMax != null) count++;
    if (openOnly) count++;
    return count;
  }

  bool get isActive => activeCount > 0;

  DiscoveryFilters copyWith({
    TournamentDiscoveryCategoryFilter? category,
    TournamentFormat? format,
    bool clearFormat = false,
    Set<String>? sports,
    DateTime? dateFrom,
    bool clearDateFrom = false,
    double? priceMax,
    bool clearPriceMax = false,
    bool? openOnly,
  }) {
    return DiscoveryFilters(
      category: category ?? this.category,
      format: clearFormat ? null : (format ?? this.format),
      sports: sports ?? this.sports,
      dateFrom: clearDateFrom ? null : (dateFrom ?? this.dateFrom),
      priceMax: clearPriceMax ? null : (priceMax ?? this.priceMax),
      openOnly: openOnly ?? this.openOnly,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DiscoveryFilters &&
        other.category == category &&
        other.format == format &&
        other.sports.length == sports.length &&
        other.sports.containsAll(sports) &&
        other.dateFrom == dateFrom &&
        other.priceMax == priceMax &&
        other.openOnly == openOnly;
  }

  @override
  int get hashCode => Object.hash(
        category,
        format,
        Object.hashAllUnordered(sports),
        dateFrom,
        priceMax,
        openOnly,
      );
}

/// Opção de um grupo de chips da folha (esporte, atalho de data).
class SpotlightOption<T> {
  const SpotlightOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Uma barra de ocupação do painel: o torneio inteiro ou uma categoria.
class SpotlightCapacityBar {
  const SpotlightCapacityBar({
    required this.fill,
    required this.tone,
    this.title,
    this.subtitle,
    this.valueLabel,
  });

  /// 0–1.
  final double fill;
  final SpotlightTone tone;

  /// "Masc". Nulo na barra única do torneio.
  final String? title;

  /// "Intermediário".
  final String? subtitle;

  /// "14/16".
  final String? valueLabel;
}

/// Bloco de vagas (torneio) ou de etapas (liga) do painel.
///
/// Torneio preenche [bars]; liga preenche [steps]. Os dois vazios = o bloco
/// mostra só o cabeçalho.
class SpotlightCapacity {
  const SpotlightCapacity({
    required this.label,
    required this.valueLabel,
    this.bars = const [],
    this.steps = const [],
    this.moreLabel,
  });

  /// "VAGAS", "VAGAS POR CATEGORIA", "ETAPAS CONCLUÍDAS".
  final String label;

  /// "38/48 duplas", "2/6 etapas". Vazio quando não há número a mostrar.
  final String valueLabel;
  final List<SpotlightCapacityBar> bars;
  final List<SpotlightStepState> steps;

  /// "+2 categorias", quando nem todas cabem.
  final String? moreLabel;
}

/// Um pôster do baralho e tudo que o painel e o botão mostram com ele.
class SpotlightItem {
  const SpotlightItem({
    required this.id,
    required this.kind,
    required this.sport,
    required this.badgeLabel,
    required this.badgeTone,
    required this.eyebrow,
    required this.title,
    required this.posterSubtitle,
    required this.statusLabel,
    required this.statusTone,
    required this.dateBig,
    required this.dateMonth,
    required this.placeTitle,
    required this.capacity,
    required this.ctaLabel,
    this.tournament,
    this.league,
    this.registration,
    this.coverUrl,
    this.countdownLabel,
    this.placeSubtitle,
    this.organizerId,
    this.note,
    this.ctaDetail,
  });

  /// Único no baralho: `t:<id>` ou `l:<id>`.
  final String id;
  final SpotlightItemKind kind;
  final DiscoveryTournament? tournament;
  final DiscoveryLeague? league;

  /// Inscrição do atleta neste torneio (ou numa etapa desta liga).
  final MyTournamentRegistration? registration;

  // ── Pôster ──────────────────────────────────────────────────────────────
  final String? coverUrl;
  final String sport;

  /// "Inscrito", "Destaque", "Ao vivo". Vazio = sem selo.
  final String badgeLabel;
  final SpotlightTone badgeTone;

  /// "VÔLEI DE PRAIA", "LIGA · 2026/27".
  final String eyebrow;
  final String title;

  /// "Dupla · Masc, Fem, Misto", "Goiânia · 6 etapas".
  final String posterSubtitle;

  // ── Painel ──────────────────────────────────────────────────────────────
  final String statusLabel;
  final SpotlightTone statusTone;

  /// "em 26 dias", "amanhã", "hoje", "3 jogos ao vivo".
  final String? countdownLabel;

  /// "17–18".
  final String dateBig;

  /// "JAN".
  final String dateMonth;

  /// "Arena Areia Viva", "Próxima: 3ª etapa".
  final String placeTitle;

  /// "Goiânia", "Arena Central · Goiânia".
  final String? placeSubtitle;

  /// `managerId` do torneio: a linha do organizador (com o selo de
  /// verificado) é resolvida pelo widget.
  final String? organizerId;
  final SpotlightCapacity capacity;

  /// "Você joga na Fem Intermediário.", "Abrem em 05/01 às 12:00".
  final String? note;

  // ── Ação do polegar ─────────────────────────────────────────────────────
  /// "Inscrever", "Ver inscrição", "Ver liga", "Ver detalhes".
  final String ctaLabel;

  /// "a partir de R$ 120".
  final String? ctaDetail;
}

/// Card de "Seus torneios" no modo lista.
class SpotlightMyCard {
  const SpotlightMyCard({
    required this.id,
    required this.kind,
    required this.sport,
    required this.statusLabel,
    required this.statusTone,
    required this.dateBig,
    required this.dateMonth,
    required this.title,
    required this.subtitle,
    this.tournament,
    this.league,
    this.registration,
    this.coverUrl,
  });

  final String id;
  final SpotlightItemKind kind;
  final DiscoveryTournament? tournament;
  final DiscoveryLeague? league;
  final MyTournamentRegistration? registration;
  final String? coverUrl;
  final String sport;
  final String statusLabel;
  final SpotlightTone statusTone;

  /// "10".
  final String dateBig;

  /// "JAN".
  final String dateMonth;
  final String title;

  /// "Fem Intermediário", "em 40 dias".
  final String subtitle;
}

/// Linha do modo lista: torneio ou liga.
class SpotlightRow {
  const SpotlightRow({
    required this.id,
    required this.kind,
    required this.sport,
    required this.dateBig,
    required this.dateMonth,
    required this.statusLabel,
    required this.statusTone,
    required this.title,
    required this.subtitle,
    this.tournament,
    this.league,
    this.registration,
    this.coverUrl,
    this.trailingLabel,
    this.trailingTone = SpotlightTone.muted,
    this.fill,
    this.fillTone = SpotlightTone.win,
    this.fillLabel,
    this.steps = const [],
    this.note,
    this.dimmed = false,
  });

  final String id;
  final SpotlightItemKind kind;
  final DiscoveryTournament? tournament;
  final DiscoveryLeague? league;
  final MyTournamentRegistration? registration;
  final String? coverUrl;
  final String sport;

  /// "17–18" sobre a miniatura.
  final String dateBig;

  /// "JAN".
  final String dateMonth;
  final String statusLabel;
  final SpotlightTone statusTone;

  /// À direita do selo: "desde R$ 120", "Goiânia", "3 jogos ao vivo".
  final String? trailingLabel;
  final SpotlightTone trailingTone;
  final String title;

  /// "Arena Areia Viva · Goiânia", "Próxima: 3ª etapa em 31 jan".
  final String subtitle;

  /// Barra de vagas, 0–1. Nulo = sem barra.
  final double? fill;
  final SpotlightTone fillTone;

  /// "38/48", "2/6".
  final String? fillLabel;

  /// Régua de etapas da liga; quando preenchida entra no lugar de [fill].
  final List<SpotlightStepState> steps;

  /// Linha no lugar da barra: "Abrem em 05/01 às 12:00",
  /// "64 duplas inscritas".
  final String? note;

  /// Evento concluído: miniatura sem cor e texto cinza.
  final bool dimmed;
}

/// Seções do modo lista, já na ordem de exibição.
class SpotlightListSections {
  const SpotlightListSections({
    this.mine = const [],
    this.live = const [],
    this.leagues = const [],
    this.upcoming = const [],
    this.completed = const [],
  });

  final List<SpotlightMyCard> mine;
  final List<SpotlightRow> live;
  final List<SpotlightRow> leagues;
  final List<SpotlightRow> upcoming;
  final List<SpotlightRow> completed;

  bool get isEmpty =>
      mine.isEmpty &&
      live.isEmpty &&
      leagues.isEmpty &&
      upcoming.isEmpty &&
      completed.isEmpty;
}

/// Tudo que a tela mostra para um recorte + filtros + busca.
class DiscoverySpotlight {
  const DiscoverySpotlight({
    required this.deck,
    required this.sections,
    required this.summaryLabel,
  });

  static const DiscoverySpotlight empty = DiscoverySpotlight(
    deck: [],
    sections: SpotlightListSections(),
    summaryLabel: '',
  );

  /// Pôsteres na ordem do baralho: o que é do atleta primeiro.
  final List<SpotlightItem> deck;
  final SpotlightListSections sections;

  /// "2 inscrições · 3 jogos ao vivo · 5 abertos". Vazio quando não há o
  /// que resumir.
  final String summaryLabel;

  /// Quantos resultados o recorte tem: o número do botão da folha.
  int get resultCount => deck.length;

  bool get isEmpty => deck.isEmpty;
}
