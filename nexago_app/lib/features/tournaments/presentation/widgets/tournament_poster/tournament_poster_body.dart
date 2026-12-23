import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/trailing_gap_if_visible.dart';
import '../../../../tournament_voting/presentation/widgets/tournament_voting_card.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../../../domain/tournament_review_logic.dart';
import '../live_stream/tournament_live_stream_section.dart';
import '../tournament_review/tournament_public_reviews_section.dart';
import 'poster_action_bar.dart';
import 'poster_category_list.dart';
import 'poster_category_rail.dart';
import 'poster_category_sheet.dart';
import 'poster_cover.dart';
import 'poster_facts_block.dart';
import 'poster_info_group.dart';
import 'poster_link_row.dart';
import 'poster_live_rail.dart';
import 'poster_podium_section.dart';
import 'poster_prize_draw_row.dart';
import 'poster_prizes_section.dart';
import 'poster_regulation_sheet.dart';
import 'poster_review_row.dart';
import 'poster_teams_strip.dart';
import 'poster_ticket.dart';
import 'tournament_poster_navigation.dart';

const double _factsGap = 20;
const double _categoriesGap = 24;
const double _sectionGap = AppSpacing.sectionGap;
const double _endGap = AppSpacing.xxxl;

/// Uma seção e o respiro em cima dela. A chave mantém o estado (vídeo, posição
/// do carrossel) quando outra seção entra ou sai antes dela.
typedef _Section = ({String key, double gap, Widget child});

/// A rolagem do detalhe do torneio: quais seções entram, e em que ordem, em
/// cada momento.
class TournamentPosterBody extends StatelessWidget {
  const TournamentPosterBody({
    super.key,
    required this.view,
    required this.tournament,
    required this.organizer,
    required this.navigation,
    required this.onToggleCategory,
    required this.onRegister,
    this.teams,
    this.hasRegistration = false,
    this.reviewState = TournamentReviewCtaState.none,
    this.reviewClosesLabel,
  });

  final TournamentPosterView view;
  final TournamentDetail tournament;
  final PosterOrganizer organizer;
  final TournamentPosterNavigation navigation;

  /// Marca ou desmarca no carrossel.
  final ValueChanged<PosterCategory> onToggleCategory;

  /// Inscrição numa categoria, a partir da folha dela.
  final ValueChanged<PosterCategory> onRegister;

  /// Faixa "Quem já está dentro"; nula enquanto não há o que mostrar.
  final PosterTeamsPreview? teams;

  /// O atleta tem inscrição ou time aqui.
  final bool hasRegistration;
  final TournamentReviewCtaState reviewState;
  final String? reviewClosesLabel;

  /// Altura da parte com foto, para a barra do topo saber quando fechar.
  static double coverHeightFor(
    BuildContext context,
    TournamentPosterView view,
  ) => view.ticket == null
      ? PosterCover.heightFor(context)
      : PosterTicketHero.coverHeightFor(context);

  @override
  Widget build(BuildContext context) {
    final hasAction = view.action.kind != PosterActionKind.none;
    return CustomScrollView(
      slivers: [
        _cover(),
        for (final section in _sections(context))
          SliverNexaContentWidth(
            key: ValueKey(section.key),
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: section.gap),
                child: section.child,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: hasAction
                ? PosterActionBar.reservedHeight(context)
                : MediaQuery.viewPaddingOf(context).bottom + _endGap,
          ),
        ),
      ],
    );
  }

  /// A capa já se limita sozinha no tablet; o ingresso, não.
  Widget _cover() {
    final ticket = view.ticket;
    if (ticket == null) {
      return SliverToBoxAdapter(child: PosterCover(header: view.header));
    }
    return SliverNexaContentWidth(
      sliver: SliverToBoxAdapter(
        child: PosterTicketHero(
          header: view.header,
          ticket: ticket,
          onOpenMatch: navigation.openMatch,
          onOpenGroup: navigation.openGroup,
        ),
      ),
    );
  }

  // ── Ordem por momento ─────────────────────────────────────────────────────

  List<_Section> _sections(BuildContext context) => switch (view.moment) {
    TournamentPosterMoment.upcoming => [
      _facts(),
      ..._myStatus(),
      ..._capacity(),
      _liveStream(),
      ..._categoryRail(context),
      ..._teamsStrip(),
      ..._prizes(),
      _prizeDraw(),
      ..._predictions(),
      _info(context),
      ..._footnote(context),
    ],
    TournamentPosterMoment.gameDay => [
      ..._pendingStatus(),
      _liveStream(),
      ..._liveRail(),
      ..._podium(),
      ..._predictions(),
      _prizeDraw(),
      _voting(),
      ..._categoryList(),
      ..._prizes(),
      _info(context),
    ],
    TournamentPosterMoment.running => [
      _facts(),
      ..._myStatus(),
      _liveStream(),
      ..._liveRail(),
      ..._podium(),
      ..._predictions(),
      _prizeDraw(),
      _voting(),
      ..._categoryList(),
      ..._prizes(),
      _info(context),
    ],
    TournamentPosterMoment.finished => [
      _facts(),
      _liveStream(),
      ..._podium(),
      ..._review(),
      _prizeDraw(),
      ..._predictions(),
      _voting(),
      _publicReviews(),
      ..._categoryList(),
      ..._prizes(),
      _info(context),
    ],
    TournamentPosterMoment.cancelled => [
      _facts(),
      _cancelledNotice(context),
      ..._myStatus(),
      _info(context),
    ],
  };

  // ── Seções ────────────────────────────────────────────────────────────────

  _Section _facts() => (
    key: 'facts',
    gap: _factsGap,
    child: PosterFactsBlock(facts: view.facts),
  );

  List<_Section> _capacity() => [
    if (view.myStatus == null)
      if (view.capacity case final capacity?)
        (
          key: 'capacity',
          gap: _factsGap,
          child: PosterCapacityBlock(capacity: capacity),
        ),
  ];

  List<_Section> _myStatus() => [
    if (view.myStatus case final status?)
      (
        key: 'my-status',
        gap: _factsGap,
        child: PosterMyStatusBlock(
          status: status,
          onTap: navigation.openMyRegistration,
        ),
      ),
  ];

  /// No dia do jogo o ingresso já diz que está tudo certo; só a pendência
  /// (pagar, convite, fila) precisa de um caminho.
  List<_Section> _pendingStatus() =>
      view.myStatus?.tone == SpotlightTone.win ? const [] : _myStatus();

  /// Some sozinha sem transmissão, junto com o respiro.
  _Section _liveStream() => (
    key: 'live-stream',
    gap: 0,
    child: TournamentLiveStreamSection(
      tournament: tournament,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        _sectionGap,
        AppSpacing.screenH,
        0,
      ),
    ),
  );

  List<_Section> _categoryRail(BuildContext context) => [
    if (view.categories.isNotEmpty)
      (
        key: 'category-rail',
        gap: _categoriesGap,
        child: PosterCategoryRail(
          categories: view.categories,
          onToggle: onToggleCategory,
          onDetails: (category) => _openCategorySheet(context, category),
          onOpenAll: navigation.openCategories,
        ),
      ),
  ];

  void _openCategorySheet(BuildContext context, PosterCategory category) {
    unawaited(
      showPosterCategorySheet(
        context,
        category: category,
        onOpenCategory: () => navigation.openCategory(category.id),
        onRegister: category.selectable ? () => onRegister(category) : null,
      ),
    );
  }

  List<_Section> _categoryList() => [
    if (view.categories.isNotEmpty)
      (
        key: 'category-list',
        gap: _sectionGap,
        child: PosterCategoryList(
          categories: view.categories,
          onOpen: (category) => navigation.openCategory(category.id),
          onOpenAll: navigation.openCategories,
        ),
      ),
  ];

  List<_Section> _teamsStrip() => [
    if (teams case final preview?)
      (
        key: 'teams',
        gap: _sectionGap,
        child: PosterTeamsStrip(
          preview: preview,
          onOpenAll: navigation.openEnrolledTeams,
          onOpenTeam: navigation.openTeam,
        ),
      ),
  ];

  List<_Section> _prizes() => [
    if (view.prizes case final prizes?)
      (
        key: 'prizes',
        gap: _sectionGap,
        child: PosterPrizesSection(
          prizes: prizes,
          onOpenCategory: navigation.openCategory,
        ),
      ),
  ];

  /// Traz o próprio respiro: sem sorteio publicado, não sobra nada.
  _Section _prizeDraw() => (
    key: 'prize-draw',
    gap: 0,
    child: PosterPrizeDrawRow(tournamentId: tournament.id),
  );

  /// Encerrado o evento não há mais o que palpitar: sobra o ranking.
  List<_Section> _predictions() {
    final isFinished = view.moment == TournamentPosterMoment.finished;
    return [
      if (view.predictionsOpen)
        (
          key: 'predictions',
          gap: _sectionGap,
          child: PosterLinkRow(
            title: isFinished ? 'Palpites' : 'Palpites abertos',
            subtitle: isFinished
                ? 'Veja o ranking da torcida'
                : 'Dê seus palpites e dispute o ranking da torcida',
            onTap: navigation.openPredictions,
          ),
        ),
    ];
  }

  List<_Section> _liveRail() => [
    if (view.liveMatches.isNotEmpty)
      (
        key: 'live-rail',
        gap: _sectionGap,
        child: PosterLiveRail(
          matches: view.liveMatches,
          onOpen: (match) => navigation.openMatch(match.matchId),
        ),
      ),
  ];

  _Section _voting() => (
    key: 'voting',
    gap: 0,
    child: _LeadingGapIfVisible(
      // O cartão já traz 8 em cima.
      gap: _sectionGap - AppSpacing.sm,
      child: TournamentVotingCard(
        tournamentId: tournament.id,
        categoryNames: {
          for (final offer in tournament.categoryOffers) offer.id: offer.name,
        },
      ),
    ),
  );

  _Section _publicReviews() => (
    key: 'public-reviews',
    gap: 0,
    child: _LeadingGapIfVisible(
      // A seção já traz 16 em cima.
      gap: _sectionGap - AppSpacing.lg,
      child: TournamentPublicReviewsSection(tournamentId: tournament.id),
    ),
  );

  List<_Section> _podium() => [
    if (view.podium.isNotEmpty)
      (
        key: 'podium',
        gap: _sectionGap,
        child: PosterPodiumSection(
          entries: view.podium,
          onOpenPodium: navigation.openPodium,
        ),
      ),
  ];

  /// Convite pendente não entra aqui: ele já é a ação do polegar.
  List<_Section> _review() {
    final closes = reviewClosesLabel;
    if (closes == null) return const [];
    final row = switch (reviewState) {
      TournamentReviewCtaState.submitted => PosterSubmittedReviewRow(
        tournamentId: tournament.id,
        closesLabel: closes,
        onTap: navigation.openReview,
      ),
      TournamentReviewCtaState.closed => PosterClosedReviewRow(
        closesLabel: closes,
      ),
      TournamentReviewCtaState.pending || TournamentReviewCtaState.none => null,
    };
    return [if (row != null) (key: 'review', gap: _sectionGap, child: row)];
  }

  _Section _info(BuildContext context) {
    final organizerId = organizer.organizerId;
    final regulation = view.regulation;
    // Antes do evento a faixa de equipes já leva à lista.
    final hasTeamsStrip =
        view.moment == TournamentPosterMoment.upcoming && teams != null;
    return (
      key: 'info',
      gap: _sectionGap,
      child: PosterInfoGroup(
        venue: view.venue,
        onOpenRoute: () => unawaited(navigation.openRoute(view.venue)),
        registrationSubtitle: _registrationSubtitle,
        onOpenRegistration: _showsRegistrationRow
            ? navigation.openMyRegistration
            : null,
        teamsTitle: _teamsTitle(tournament),
        onOpenTeams: tournament.enrolledTeamsVisible && !hasTeamsStrip
            ? navigation.openEnrolledTeams
            : null,
        organizer: organizer,
        onOpenOrganizer: organizerId == null
            ? null
            : () => navigation.openOrganizer(organizerId),
        onOpenRegulation: regulation == null
            ? null
            : () => unawaited(
                showPosterRegulationSheet(context, text: regulation),
              ),
      ),
    );
  }

  /// Antes do evento, e no cancelado, o bloco da inscrição já está logo acima.
  bool get _showsRegistrationRow {
    if (!hasRegistration) return false;
    return view.myStatus == null ||
        (view.moment != TournamentPosterMoment.upcoming &&
            view.moment != TournamentPosterMoment.cancelled);
  }

  String? get _registrationSubtitle {
    final status = view.myStatus;
    if (status == null) return null;
    final detail = status.detail ?? '';
    // Encerrado, o título do status é o próprio nome da linha.
    final isFinished = view.moment == TournamentPosterMoment.finished;
    return [
      if (!isFinished) status.title,
      if (detail.isNotEmpty) detail,
    ].join(' · ');
  }

  _Section _cancelledNotice(BuildContext context) => (
    key: 'cancelled',
    gap: _factsGap,
    child: _Note(
      text: 'Este torneio foi cancelado.',
      fontSize: 16,
      color: context.themeColors.onSurface,
    ),
  );

  List<_Section> _footnote(BuildContext context) => [
    if (view.footnote case final footnote?)
      (
        key: 'footnote',
        gap: _factsGap,
        child: _Note(
          text: footnote,
          fontSize: 13,
          color: context.themeColors.onSurfaceMuted,
        ),
      ),
  ];
}

/// Quem está inscrito, na unidade das categorias do torneio.
String _teamsTitle(TournamentDetail tournament) {
  final offers = tournament.categoryOffers;
  if (offers.isEmpty) {
    return tournament.format == TournamentFormat.individual
        ? 'Atletas do torneio'
        : 'Duplas do torneio';
  }
  if (offers.every((o) => o.isIndividualCategory)) return 'Atletas do torneio';
  if (offers.every((o) => o.isTeamCategory)) return 'Equipes do torneio';
  final isAllPairs = offers.every(
    (o) => !o.isTeamCategory && !o.isIndividualCategory,
  );
  return isAllPairs ? 'Duplas do torneio' : 'Inscritos no torneio';
}

/// Respiro em cima só quando o [child] aparece: [TrailingGapIfVisible] abre o
/// espaço embaixo e o conteúdo desce para dentro dele.
class _LeadingGapIfVisible extends StatelessWidget {
  const _LeadingGapIfVisible({required this.gap, required this.child});

  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) => TrailingGapIfVisible(
    gap: gap,
    child: Transform.translate(offset: Offset(0, gap), child: child),
  );
}

class _Note extends StatelessWidget {
  const _Note({
    required this.text,
    required this.fontSize,
    required this.color,
  });

  static const double _leading = 1.5;

  final String text;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
    child: Text(
      text,
      style: AppTypography.soraRegular(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        color: color,
        height: _leading,
      ),
    ),
  );
}
