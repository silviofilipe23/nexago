import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../benefits_club/domain/partner_extras.dart';
import '../../../../benefits_club/presentation/widgets/benefits_game_moment_card.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../data/tournament_announcements_repository.dart';
import '../../../domain/focus/campaign_story.dart';
import '../../../domain/focus/campaign_story_builder.dart';
import '../../../domain/focus/focus_campaign_ended.dart';
import '../../../domain/focus/focus_court_label.dart';
import '../../../domain/focus/focus_double_elimination.dart';
import '../../../domain/focus/focus_live_board.dart';
import '../../../domain/focus/focus_now_state.dart';
import '../../../domain/focus/focus_providers.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/koc/koc_round_providers.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_detail_tabs_logic.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_match_display.dart';
import '../../../domain/tournament_match_status.dart';
import '../../../../../core/time/nexago_event_timezone.dart';
import '../campaign_story_page.dart';
import '../focus_arena_directions.dart';
import '../focus_bottom_clearance.dart';
import '../focus_primary_action.dart';
import '../focus_rosters.dart';
import '../focus_section.dart';
import '../focus_section_header.dart';
import '../../../domain/tournament_detail_logic.dart';
import '../widgets/focus_glyph.dart';
import '../widgets/focus_kob_cards.dart';
import '../widgets/focus_koc_round_card.dart';
import '../widgets/focus_lives_card.dart';
import '../widgets/focus_match_deck.dart';
import '../widgets/focus_notice_banner.dart';
import '../widgets/focus_now_hero.dart';
import '../widgets/focus_pass.dart';
import '../widgets/focus_share_match_sheet.dart';
import '../../../domain/kob/kob_athlete_focus.dart';
import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_focus_texts.dart';
import '../../../domain/kob/kob_labels.dart';
import '../../../domain/kob/kob_words.dart';
import '../../../domain/tournament_matches_logic.dart';

/// Seção "Agora": o passe da próxima partida, com as outras partidas do atleta
/// como abas do mesmo baralho.
///
/// Na chamada e no ao vivo o passe enche a tela até a pílula e o resto desce:
/// quem está indo para a quadra, ou jogando, só tem uma coisa para ler.
class FocusAgoraSection extends ConsumerWidget {
  const FocusAgoraSection({
    super.key,
    required this.tournament,
    required this.categoryId,
    required this.athleteTeamIds,
  });

  final TournamentDetail tournament;
  final String? categoryId;
  final Set<String> athleteTeamIds;

  void _openMatch(BuildContext context, String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': id},
      queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardsAsync = ref.watch(tournamentMatchCardsProvider(tournament.id));

    return cardsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.only(top: 60),
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
      ),
      error: (error, stackTrace) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Center(
          child: Text(
            'Não foi possível carregar as partidas de hoje.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyM.copyWith(
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ),
      ),
      data: (cards) => _body(context, ref, cards),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    List<TournamentMatchCardViewModel> cards,
  ) {
    final byId = {for (final c in cards) c.match.id: c};
    final all = [for (final c in cards) c.match];
    final now = DateTime.now();

    final rosters = FocusRosters.fromCards(cards);

    final categoryMatches = categoryId == null
        ? all
        : all.where((m) => m.categoryId == categoryId).toList();

    final day = myTournamentDayTimeline(
      all,
      athleteTeamIds,
      now,
      tournamentRunningToday: tournamentIsEventToday(tournament, now),
    );

    // Baralho: TODAS as partidas do atleta na categoria (ou no torneio), não só
    // as de hoje — jogadas e a jogar. O filtro de dia escondia encerradas sem
    // horário e jogos de outros dias do evento.
    final deckMatches = myFocusMatchRailTimeline(
      categoryMatches,
      athleteTeamIds,
    );

    // Herói: próxima partida do atleta em QUALQUER dia.
    final next = pickAthleteFocusNextMatch(all, athleteTeamIds);
    final acknowledged = ref.watch(focusAcknowledgedCallProvider);
    final offer = _offerOf();
    final isDouble =
        offer != null && isDoubleEliminationBracketFormat(offer.bracketFormat);
    final qualifiers = offer?.qualifiersPerGroup ?? 2;
    final campaignEnded =
        categoryId != null &&
        athleteFocusCampaignEnded(
          matches: categoryMatches,
          categoryId: categoryId!,
          myTeamIds: athleteTeamIds,
          isDoubleElimination: isDouble,
          qualifiersPerGroup: qualifiers,
          overallQualifiers: offer?.overallQualifiers ?? 0,
          extraQualifiers: offer?.extraQualifiers ?? 0,
          kob: offer?.kob,
        );
    final state = focusNowStateWithCampaignOf(
      next,
      acknowledged,
      categoryHasPendingKnockout:
          categoryId != null &&
          hasPendingKnockoutInCategory(categoryMatches, categoryId!) &&
          !campaignEnded &&
          (isDouble ||
              !eliminatedFromKnockout(
                categoryMatches,
                categoryId!,
                athleteTeamIds,
              )),
      campaignEnded: campaignEnded,
    );

    final ctx = FocusViewContext(
      matches: categoryMatches,
      myTeamIds: athleteTeamIds,
      duoNameOf: rosters.nameOf,
      standingsOf: (_) => const [],
      nextMatch: next,
    );

    final standing = isDouble && categoryId != null
        ? focusDoubleEliminationStandingOf(
            categoryMatches,
            categoryId!,
            athleteTeamIds,
            phaseLabelOf: (m) =>
                matchPhaseDisplayLabel(m, categoryMatches: categoryMatches),
          )
        : null;
    final inRepescagem = standing?.side == FocusBracketSide.losers;

    final heroView = nextMatchViewOf(ctx, now);
    // Só confrontos definidos — sem fases futuras / slots sem adversário.
    final entries = timelineOf(ctx, deckMatches);
    final announcements =
        ref.watch(tournamentAnnouncementsProvider(tournament.id)).valueOrNull ??
        const [];

    // `FocusRosters` indexa nomes pelos DOIS LADOS das partidas, e a rodada
    // KOTC grava os dois vazios — sem isto o card sairia com "A definir" em
    // todas as linhas do elenco.
    final kocNames = next != null && next.isKingOfCourt
        ? ref.watch(kocRosterNamesProvider(next.id)).valueOrNull
        : null;

    // Rei/Rainha da Praia: a dupla muda a cada rodada, então o "Agora" fala do
    // atleta (com quem joga, em que lugar está, quando folga).
    final kobState = offer?.kob;
    final kobFocus = kobState == null
        ? null
        : kobAthleteFocusOf(
            state: kobState,
            categoryMatches: categoryMatches,
            myTeamIds: athleteTeamIds,
          );
    final kobAthletes = KobAthletes.fromCards(cards);
    final kobWords = _kobWordsOf(next?.categoryId ?? categoryId);
    final nextKob = next?.kob;
    final nextPartnerId = nextKob?.partnerOf(
      athleteTeamIdInMatch(next!, athleteTeamIds) ?? '',
    );
    final standingLines =
        kobFocus == null ||
            nextKob == null ||
            nextKob.isFinal ||
            next?.categoryId != categoryId
        ? const <String>[]
        : kobStandingLines(kobFocus, kobWords);

    final showsKobHero = next == null && kobFocus != null;
    final campaign =
        (state == FocusNowState.eliminated || showsKobHero) &&
            categoryId != null
        ? focusCampaignSummaryOf(
            matches: categoryMatches,
            categoryId: categoryId!,
            myTeamIds: athleteTeamIds,
          )
        : null;
    final campaignStory =
        state == FocusNowState.eliminated || state == FocusNowState.idle
        ? _campaignStoryOf(categoryMatches, rosters, offer)
        : null;

    final firstMatchStarted = athleteFirstMatchStarted(day);
    final mySide = next == null
        ? null
        : matchSideOfAnyTeam(next, athleteTeamIds);
    // O poster da partida só fecha com os dois lados definidos.
    final canShare =
        next != null &&
        next.teamAId.trim().isNotEmpty &&
        next.teamBId.trim().isNotEmpty;
    void share() => showFocusShareMatchSheet(context, next!.id);
    final action = _primaryActionOf(
      state: state,
      next: next,
      firstMatchStarted: firstMatchStarted,
      onAcknowledge: () => ref
          .read(focusAcknowledgedCallProvider.notifier)
          .acknowledge(next!.id),
      onShare: canShare ? share : null,
      onShareCampaign: campaignStory == null || showsKobHero
          ? null
          : () => openCampaignStory(context, campaignStory),
    );

    final isKocRound = next != null && next.isKingOfCourt;
    // Só estes dois enchem a tela: o baralho e o aviso descem para depois.
    final fillsScreen =
        !isKocRound &&
        !showsKobHero &&
        (state == FocusNowState.called || state == FocusNowState.live);
    final deck = focusDeckOf(
      entries,
      heroMatchId: next?.id,
      canceledIds: {
        for (final m in deckMatches)
          if (TournamentMatchStatus.isCanceled(m.status)) m.id,
      },
    );
    void openMatch(String id) => _openMatch(context, id);

    return FocusPrimaryActionPublisher(
      section: FocusSection.agora,
      action: action,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final clearance = focusBottomClearance(context);
          final Widget hero;
          if (isKocRound) {
            // Rodada KOTC tem passe próprio: o de duelo mostra "você ×
            // adversário", e a rodada não tem adversário — tem elenco.
            hero = FocusKocRoundCard(
              match: next,
              round: ref.watch(kocRoundProvider(next.id)).valueOrNull,
              myTeamIds: athleteTeamIds,
              nameOf: (teamId) => kocNames?[teamId] ?? rosters.nameOf(teamId),
              phaseLabel: kingOfCourtPhaseLabel(next).toUpperCase(),
            );
          } else if (showsKobHero) {
            hero = FocusKobHero(
              focus: kobFocus,
              athletes: kobAthletes,
              words: kobWords,
              campaign:
                  campaign ?? const FocusCampaignSummary(wins: 0, losses: 0),
            );
          } else {
            final (dayEyebrow, timeValue) = _scheduleOf(next, now);
            final (stakeEyebrow, stakeValue) = _stakeOf(
              next,
              categoryMatches,
              entries,
            );
            hero = FocusNowHero(
              state: state,
              view: heroView,
              card: next == null ? null : byId[next.id],
              kicker: _kickerOf(next, categoryMatches, standing, full: true),
              shortKicker: _kickerOf(
                next,
                categoryMatches,
                standing,
                full: false,
              ),
              fillHeight: math.max(
                0,
                constraints.maxHeight - _topPadding - clearance - _haloGap,
              ),
              liveBoard: next == null
                  ? null
                  : focusLiveBoardOf(next, iAmA: mySide != 'B'),
              calledAt: next?.matchStartedAt == null
                  ? null
                  : matchTimeLabelForCard(next!),
              leadIn: inRepescagem
                  ? 'Você perdeu ${standing!.lastLossPhase != null ? 'em ${standing.lastLossPhase!.toLowerCase()}' : 'na chave dos vencedores'}. '
                        'Ainda dá título — pela repescagem o caminho passa '
                        'pela final dos perdedores.'
                  : nextKob == null
                  ? null
                  : kobNextMatchSentence(
                      nextKob,
                      athleteTeamIds,
                      kobAthletes,
                      kobWords,
                    ),
              partnerName: nextPartnerId == null
                  ? null
                  : kobAthletes.nameOf(nextPartnerId),
              dayEyebrow: dayEyebrow,
              timeValue: timeValue,
              stakeEyebrow: stakeEyebrow,
              stakeValue: stakeValue,
              campaign: campaign,
              isDoubleElimination: isDouble,
              onOpenMatch: () => openMatch(next!.id),
              onShare: canShare && !firstMatchStarted ? share : null,
            );
          }

          final notice = announcements.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: FocusNoticeBanner(
                    announcements: announcements,
                    timeOf: _hhmm,
                  ),
                );

          return ListView(
            // O halo da chamada passa da borda da lista; o cabeçalho, pintado
            // por cima, é quem o apaga.
            clipBehavior: Clip.none,
            padding: EdgeInsets.fromLTRB(
              _gutterOf(constraints.maxWidth),
              // O aviso é uma notificação: fica colado no cabeçalho.
              notice != null && !fillsScreen ? AppSpacing.xs : _topPadding,
              _gutterOf(constraints.maxWidth),
              clearance,
            ),
            children: [
              if (!fillsScreen) ?notice,
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenH,
                ),
                child: fillsScreen
                    ? hero
                    : FocusMatchDeck(
                        past: deck.past,
                        ahead: deck.ahead,
                        onOpen: openMatch,
                        child: hero,
                      ),
              ),
              // Fora da primeira tela: na chamada só o passe e a pílula.
              if (fillsScreen) const SizedBox(height: _belowFold),
              if (fillsScreen && state == FocusNowState.called)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    0,
                    AppSpacing.screenH,
                    AppSpacing.lg,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: FocusPassButton(
                          label: 'Como chegar',
                          onTap: () => openFocusArenaDirections(tournament),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: FocusPassButton(
                          label: 'Ver partida',
                          onTap: () => openMatch(next!.id),
                        ),
                      ),
                    ],
                  ),
                ),
              if (fillsScreen) ?notice,
              if (entries.isEmpty && next == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.lg,
                    AppSpacing.screenH,
                    0,
                  ),
                  child: Text(
                    'Nenhuma partida sua ainda.',
                    style: AppTypography.bodyM.copyWith(
                      color: AppColors.onSurfaceMuted,
                    ),
                  ),
                ),
              if (standing != null && state != FocusNowState.eliminated) ...[
                const FocusSectionHeader(
                  label: 'ONDE VOCÊ ESTÁ · DUPLA ELIMINATÓRIA',
                ),
                FocusBracketSideCards(
                  standing: standing,
                  winnersLabel: switch (standing.side) {
                    FocusBracketSide.winners => 'Você está aqui',
                    _ => 'Eliminado desta chave',
                  },
                  losersLabel: switch (standing.side) {
                    FocusBracketSide.winners => 'Rede de segurança',
                    FocusBracketSide.losers => 'Você está aqui',
                    FocusBracketSide.eliminated => 'Eliminado desta chave',
                  },
                ),
              ],
              if (standingLines.isNotEmpty) ...[
                const FocusSectionHeader(label: 'ONDE VOCÊ ESTÁ'),
                FocusKobStandingCard(lines: standingLines),
              ],
              if (fillsScreen && deck.past.length + deck.ahead.length > 0) ...[
                const FocusSectionHeader(label: 'SEUS OUTROS JOGOS'),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: FocusMatchList(
                    items: [...deck.past, ...deck.ahead],
                    onOpen: openMatch,
                  ),
                ),
              ],
              // Clube de Vantagens no dia de torneio: sem parceiro elegível ou
              // com o clube invisível para a pessoa, não ocupa espaço.
              const BenefitsGameMomentCard(
                placement: PartnerPlacement.tournamentDay,
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.xxl,
                  AppSpacing.screenH,
                  0,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static const double _topPadding = AppSpacing.lg;
  static const double _belowFold = 72;

  /// Entre o passe cheio e a folga da pílula: o anel da chamada (12 px e o
  /// traço) não pode encostar nela.
  static const double _haloGap = 14;

  /// Em tablet o passe não estica: a margem o deixa na largura de um celular
  /// grande, no centro.
  static double _gutterOf(double width) => math.max(0, (width - 560) / 2);

  /// A pílula de cada estado. "Como chegar" só antes da primeira partida do
  /// dia: depois dela o atleta já está na arena.
  FocusPrimaryAction? _primaryActionOf({
    required FocusNowState state,
    required TournamentMatch? next,
    required bool firstMatchStarted,
    required VoidCallback onAcknowledge,
    required VoidCallback? onShare,
    required VoidCallback? onShareCampaign,
  }) {
    if (next == null) {
      return onShareCampaign == null
          ? null
          : FocusPrimaryAction(
              label: 'Postar campanha no story',
              icon: FocusGlyph.sparkle,
              buttonKey: const Key('focus-share-campaign-story'),
              onPressed: onShareCampaign,
            );
    }
    if (state == FocusNowState.called && !next.isKingOfCourt) {
      return FocusPrimaryAction(
        label: 'Estou indo pra quadra',
        icon: FocusGlyph.arrow,
        emphasized: true,
        onPressed: onAcknowledge,
      );
    }
    if (!firstMatchStarted) {
      final court = focusCourtShortLabelOf(matchCourtLabelForCard(next));
      final numbered = court != null && int.tryParse(court) != null;
      return FocusPrimaryAction(
        label: numbered ? 'Como chegar na quadra $court' : 'Como chegar',
        icon: FocusGlyph.route,
        onPressed: () => openFocusArenaDirections(tournament),
      );
    }
    return onShare == null
        ? null
        : FocusPrimaryAction(
            label: state == FocusNowState.live
                ? 'Compartilhar placar'
                : 'Compartilhar',
            icon: FocusGlyph.share,
            onPressed: onShare,
          );
  }

  static String _hhmm(DateTime at) {
    final local = at.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  /// O story da campanha na categoria — `null` sem categoria ou sem nenhuma
  /// partida encerrada do atleta: um story de campanha sem jogo não diz nada.
  CampaignStoryData? _campaignStoryOf(
    List<TournamentMatch> categoryMatches,
    FocusRosters rosters,
    TournamentCategoryOffer? offer,
  ) {
    final id = categoryId;
    if (id == null) return null;
    return buildCampaignStory(
      tournament: tournament,
      offer: offer,
      categoryId: id,
      categoryMatches: categoryMatches,
      myTeamIds: athleteTeamIds,
      nameOf: rosters.nameOf,
      playersOf: rosters.playersOf,
    );
  }

  /// As palavras no gênero da categoria do jogo, que pode não ser a que está em
  /// foco.
  KobWords _kobWordsOf(String? id) {
    final offer = tournament.categoryOffers
        .where((o) => o.id == id)
        .firstOrNull;
    return offer == null ? KobWords.male : kobWordsForCategory(offer);
  }

  TournamentCategoryOffer? _offerOf() {
    for (final offer in tournament.categoryOffers) {
      if (offer.id == categoryId) return offer;
    }
    return null;
  }

  /// "JOGO 14 · GRUPO B · RODADA 3"; na dupla eliminação o lado da chave entra
  /// antes da fase. Sem [full], para no segundo item.
  static String _kickerOf(
    TournamentMatch? m,
    List<TournamentMatch> categoryMatches,
    FocusDoubleEliminationStanding? standing, {
    required bool full,
  }) {
    if (m == null) return '';
    final kob = m.kob;
    final parts = <String>[
      if (m.matchNumber > 0) 'JOGO ${m.matchNumber}',
      if (standing != null)
        switch (standing.side) {
          FocusBracketSide.winners => 'VENCEDORES',
          FocusBracketSide.losers => 'REPESCAGEM',
          FocusBracketSide.eliminated => 'ELIMINADO',
        },
      if (kob != null && kob.isFinal)
        'FINAL'
      else if (kob != null) ...[
        kobGroupLabel(kob) ?? '${kob.stage ?? 1}ª fase',
        'RODADA ${m.round}',
      ] else if (m.poolId.trim().isNotEmpty) ...[
        poolLabelForId(m.poolId),
        'RODADA ${poolRoundDisplayNumberOf([for (final o in categoryMatches)
          if (o.poolId == m.poolId) o], m)}',
      ] else
        matchPhaseDisplayLabel(m, categoryMatches: categoryMatches),
    ];
    return (full ? parts : parts.take(2)).join(' · ').toUpperCase();
  }

  /// O que o jogo vale. A última rodada do grupo decide a vaga; nas outras, a
  /// fase.
  static (String, String) _stakeOf(
    TournamentMatch? m,
    List<TournamentMatch> categoryMatches,
    List<TimelineEntry> entries,
  ) {
    if (m == null) return ('Fase', '—');
    // Rei/Rainha da Praia: sem isto o rodízio sairia sob o rótulo "Chave".
    final kob = m.kob;
    if (kob != null) {
      if (kob.isFinal) return ('Fase', 'Final');
      return (
        kobGroupLabel(kob) ?? '${kob.stage ?? 1}ª fase',
        'Rodada ${m.round}',
      );
    }
    if (m.poolId.trim().isEmpty) {
      return (
        'Fase',
        matchPhaseDisplayLabel(m, categoryMatches: categoryMatches),
      );
    }
    final decides = entries.any((e) => e.matchId == m.id && e.note != null);
    return decides ? ('Vale', 'a vaga') : ('Fase', poolLabelForId(m.poolId));
  }

  /// "Hora / 12:10" hoje; noutro dia o rótulo vira a data ("Sáb 27/12"), porque
  /// a próxima pode não ser hoje.
  static (String, String) _scheduleOf(TournamentMatch? m, DateTime now) {
    final at = m?.scheduleTime;
    if (at == null) return ('Hora', 'A definir');
    final local = toNexagoEventLocal(at);
    final today = toNexagoEventLocal(now);
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(local.hour)}:${two(local.minute)}';
    if (local.year == today.year &&
        local.month == today.month &&
        local.day == today.day) {
      return ('Hora', time);
    }
    const weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
    return (
      '${weekdays[local.weekday - 1]} ${two(local.day)}/${two(local.month)}',
      time,
    );
  }
}
