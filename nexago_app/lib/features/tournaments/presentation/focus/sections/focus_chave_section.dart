import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../data/tournament_inscriptions_repository.dart';
import '../../../domain/focus/focus_bracket_path.dart';
import '../../../domain/focus/focus_campaign_ended.dart';
import '../../../domain/focus/focus_court_label.dart';
import '../../../domain/focus/focus_double_elimination.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_detail_logic.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';
import '../../../domain/tournament_match_status.dart';
import '../../../domain/tournament_matches_logic.dart';
import '../../widgets/bracket/double_elimination_bracket_view.dart';
import '../focus_bottom_clearance.dart';
import '../focus_court_action.dart';
import '../focus_primary_action.dart';
import '../focus_rosters.dart';
import '../focus_section.dart';
import '../widgets/focus_bracket_hero.dart';
import '../widgets/focus_bracket_path.dart';
import '../widgets/focus_bracket_preview.dart';
import '../widgets/focus_duo.dart';
import '../widgets/focus_lives_card.dart';
import '../widgets/focus_pass.dart';
import '../widgets/focus_quiet_pass.dart';

/// Seção "Chave" do Focus: o caminho do atleta até o título e, a um toque, a
/// chave inteira.
///
/// A chave inteira continua sendo a [DoubleEliminationBracketView], a mesma da
/// rota `/chave-interativa`; aqui só entra o que é do atleta. Ela troca de
/// lugar com o caminho DENTRO da seção: empurrar a rota tiraria o atleta da
/// casca do Focus, e pôr o canvas no fim da lista faria o arrasto dele brigar
/// com a rolagem.
class FocusChaveSection extends ConsumerStatefulWidget {
  const FocusChaveSection({
    super.key,
    required this.tournament,
    required this.categoryId,
  });

  final TournamentDetail tournament;
  final String categoryId;

  @override
  ConsumerState<FocusChaveSection> createState() => _FocusChaveSectionState();
}

class _FocusChaveSectionState extends ConsumerState<FocusChaveSection> {
  bool _showsBracket = false;

  @override
  void didUpdateWidget(FocusChaveSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Outra categoria no seletor: volta ao caminho, que é a resposta dela.
    if (oldWidget.categoryId != widget.categoryId) _showsBracket = false;
  }

  void _setShowsBracket(bool value) => setState(() => _showsBracket = value);

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(
      tournamentMatchCardsProvider(widget.tournament.id),
    );
    // Falha com a chave já na tela não a derruba: o sinal da arena cai o tempo
    // todo, e o último dado bom vale mais que um aviso.
    return switch (cardsAsync.valueOrNull) {
      final List<TournamentMatchCardViewModel> cards => _body(cards),
      null when cardsAsync.hasError => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Text(
            'Não foi possível carregar a chave.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyM.copyWith(
              color: AppColors.onSurfaceMuted,
            ),
          ),
        ),
      ),
      null => const Center(
        child: CircularProgressIndicator(color: AppColors.brand),
      ),
    };
  }

  Widget _body(List<TournamentMatchCardViewModel> cards) {
    final categoryId = widget.categoryId;
    final teamIds = athleteTeamIdsForHighlight(
      ref
              .watch(
                tournamentUserTeamIdsByCategoryProvider(widget.tournament.id),
              )
              .valueOrNull ??
          const <String, String>{},
    );
    final offer = widget.tournament.categoryOffers
        .where((o) => o.id == categoryId)
        .firstOrNull;
    final matches = [
      for (final c in cards)
        if (c.match.categoryId == categoryId) c.match,
    ];
    final bracket = bracketMatchesForCategory(matches, categoryId);
    // O formato declarado manda; as partidas cobrem a categoria cuja oferta não
    // veio no detalhe.
    final isDouble = offer != null
        ? isDoubleEliminationBracketFormat(offer.bracketFormat)
        : matches.any((m) => focusBracketBadgeOf(m) == 'WB');
    final view = focusBracketViewOf(
      matches: matches,
      categoryId: categoryId,
      myTeamIds: teamIds,
      isDoubleElimination: isDouble,
      campaignEnded: athleteFocusCampaignEnded(
        matches: matches,
        categoryId: categoryId,
        myTeamIds: teamIds,
        isDoubleElimination: isDouble,
        qualifiersPerGroup: offer?.qualifiersPerGroup ?? 2,
        overallQualifiers: offer?.overallQualifiers ?? 0,
        extraQualifiers: offer?.extraQualifiers ?? 0,
      ),
      qualifiersPerGroup: offer?.qualifiersPerGroup ?? 2,
      overallQualifiers: offer?.overallQualifiers ?? 0,
      extraQualifiers: offer?.extraQualifiers ?? 0,
    );

    // A partida do passe; sem ela, o próximo jogo do atleta na categoria (ainda
    // nos grupos, a quadra que interessa é a de lá).
    final nextId = view.next?.id;
    final courtAction = focusCourtActionOf(
      tournament: widget.tournament,
      cards: [
        for (final c in cards)
          if (c.match.categoryId == categoryId &&
              (nextId == null || c.match.id == nextId))
            c,
      ],
      athleteTeamIds: teamIds,
    );
    final showsBracket = _showsBracket && bracket.isNotEmpty;

    return PopScope(
      // O voltar do sistema fecha a chave antes de sair do Focus. Só com a
      // seção na tela: o `IndexedStack` a mantém montada atrás das outras.
      canPop: !showsBracket || !Visibility.of(context),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setShowsBracket(false);
      },
      child: FocusPrimaryActionPublisher(
        section: FocusSection.chave,
        // Sobre a chave inteira a pílula cobriria os jogos.
        action: showsBracket ? null : courtAction,
        child: showsBracket
            ? _FullBracket(
                tournamentId: widget.tournament.id,
                categoryId: categoryId,
                onBack: () => _setShowsBracket(false),
              )
            : _path(
                view: view,
                cards: cards,
                matches: matches,
                bracket: bracket,
                teamIds: teamIds,
                isDouble: isDouble,
              ),
      ),
    );
  }

  Widget _path({
    required FocusBracketView view,
    required List<TournamentMatchCardViewModel> cards,
    required List<TournamentMatch> matches,
    required List<TournamentMatch> bracket,
    required Set<String> teamIds,
    required bool isDouble,
  }) {
    final rosters = FocusRosters.fromCards(cards);
    final now = DateTime.now();
    final next = view.next;
    final wins = view.winsToTitle;
    final seat = view.seat;
    // Na disputa de 3º lugar já não há "vidas": o lado da chave não decide nada.
    final standing =
        isDouble &&
            (view.stage == FocusBracketStage.awaitingAdvance ||
                next != null && !isThirdPlaceMatch(next))
        ? focusDoubleEliminationStandingOf(matches, widget.categoryId, teamIds)
        : null;
    // Encerrada a campanha, a prévia fica na rodada em que o atleta parou: a
    // próxima em aberto já é a história de outras duplas.
    final round = focusCurrentRoundOf(
      bracket,
      next ??
          view.outcome?.match ??
          // Quem só disputa o 3º lugar vê a disputa dele, não a final.
          (seat == FocusGroupSeat.thirdPlace ||
                  seat == FocusGroupSeat.openForThirdPlace
              ? view.steps.first.match
              : null),
    );
    // Rodada de um jogo só que já está no passe: a prévia o repetiria inteiro.
    final repeatsPass =
        round?.total == 1 && round?.matches.single.id == next?.id;

    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        // Voltar da chave inteira devolve a lista onde ela estava.
        key: PageStorageKey('focus-chave-${widget.categoryId}'),
        padding: EdgeInsets.fromLTRB(
          _gutterOf(constraints.maxWidth),
          0,
          _gutterOf(constraints.maxWidth),
          focusBottomClearance(context),
        ),
        children: [
          if (wins != null && wins > 0) ...[
            _inset(
              FocusBracketHero(
                wins: wins,
                done: view.winsDone,
                started: next != null,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (next != null)
            _inset(_nextPass(next, bracket, rosters, teamIds, now))
          else
            _inset(_quietPass(view, matches, bracket, rosters, teamIds)),
          for (final (i, step) in view.steps.indexed)
            _inset(
              _lockedStep(
                step,
                rosters,
                now,
                isFirst: i == 0,
                seated: next != null,
                seat: seat,
                isLast: i == view.steps.length - 1,
              ),
            ),
          if (standing != null) ...[
            const SizedBox(height: AppSpacing.xl),
            _LivesCard(standing: standing),
          ],
          // Sem respiro: a linha de 48 já traz o dela.
          if (round != null)
            _inset(
              FocusBracketPreview(
                caption: repeatsPass ? null : _captionOf(round, next),
                matches: repeatsPass
                    ? const []
                    : _previewOf(round, bracket, rosters, teamIds),
                onOpenBracket: () => _setShowsBracket(true),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
    child: child,
  );

  /// Em tablet o passe não estica, igual ao Agora.
  static double _gutterOf(double width) => NexaContentWidth.insetFor(width);

  Widget _nextPass(
    TournamentMatch next,
    List<TournamentMatch> bracket,
    FocusRosters rosters,
    Set<String> teamIds,
    DateTime now,
  ) {
    final clock = next.scheduleTime == null
        ? null
        : focusBracketClock(next.scheduleTime!, now);
    return FocusBracketPass(
      phase: focusBracketPhaseLabel(next, bracket),
      time: clock?.time,
      day: clock?.day,
      court: focusCourtShortLabelOf(next.courtName),
      live: TournamentMatchStatus.isInProgress(next.status),
      mine: _sideView(next, bracket, rosters, teamIds, mine: true),
      rival: _sideView(next, bracket, rosters, teamIds, mine: false),
      onOpenMatch: () => _openMatch(next.id),
    );
  }

  void _openMatch(String matchId) => context.pushNamed(
    AppRouteNames.athleteMatchDetail,
    pathParameters: {'matchId': matchId},
    queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
  );

  FocusBracketSideView _sideView(
    TournamentMatch m,
    List<TournamentMatch> bracket,
    FocusRosters rosters,
    Set<String> teamIds, {
    required bool mine,
  }) {
    final side = (matchSideOfAnyTeam(m, teamIds) == 'B') == mine ? 'B' : 'A';
    final id = side == 'A' ? m.teamAId : m.teamBId;
    return (
      players: rosters.playersOf(id),
      name: id.isEmpty
          // O número não se separa de "Jogo" na quebra de linha.
          ? (focusSlotSourceLabel(m, side, bracket) ?? 'A definir')
                .replaceFirst('Jogo ', 'Jogo\u00A0')
          : rosters.nameOf(id),
    );
  }

  Widget _lockedStep(
    FocusBracketStep step,
    FocusRosters rosters,
    DateTime now, {
    required bool isFirst,
    required bool seated,
    required FocusGroupSeat? seat,
    required bool isLast,
  }) {
    final clock = step.scheduleTime == null
        ? null
        : focusBracketClock(step.scheduleTime!, now);
    final court = _courtOf(step.match);
    final rival = step.opponentTeamId;
    final facts = [
      ?clock?.day,
      ?court,
      if (rival != null)
        'Contra ${focusDuoLabel(rosters.playersOf(rival), fallback: rosters.nameOf(rival)).replaceAll('\u00A0', ' ')}',
    ];
    final unlock = seated || !isFirst
        ? 'Vença para desbloquear'
        : switch (seat) {
            FocusGroupSeat.qualified ||
            FocusGroupSeat.thirdPlace => 'Confronto a definir',
            FocusGroupSeat.undecided => 'Depende dos outros grupos',
            FocusGroupSeat.openForThirdPlace =>
              'Sai da classificação final do grupo',
            _ => 'Classifique-se para desbloquear',
          };
    return FocusBracketLockedStep(
      title: step.label,
      // A primeira diz a regra; nas outras ela é a mesma, e o que se souber da
      // partida vale mais.
      subtitle: [
        if (isFirst || facts.isEmpty) unlock,
        if (step.hasBye && !seated) 'Quem folga entra na fase seguinte',
        if (facts.isNotEmpty) facts.join(' · '),
      ].join('\n'),
      time: clock?.time,
      solidLink: isFirst && seated,
      isLast: isLast,
    );
  }

  static String? _courtOf(TournamentMatch? m) {
    final label = m == null ? '' : matchCourtLabelForCard(m);
    return label.isEmpty ? null : label;
  }

  Widget _quietPass(
    FocusBracketView view,
    List<TournamentMatch> matches,
    List<TournamentMatch> bracket,
    FocusRosters rosters,
    Set<String> teamIds,
  ) {
    return switch (view.stage) {
      FocusBracketStage.ended => _endedPass(
        view.outcome ?? const FocusBracketOutcome(),
        matches,
        bracket,
        rosters,
        teamIds,
      ),
      FocusBracketStage.groupsOpen => const FocusBracketLockedPass(
        title: 'A chave abre quando os grupos fecharem',
        message:
            'Os confrontos do mata-mata saem da classificação final de cada '
            'grupo.',
      ),
      FocusBracketStage.awaitingDraw => const FocusPendingPass(),
      FocusBracketStage.awaitingSeat => _awaitingSeatPass(view),
      FocusBracketStage.awaitingAdvance => const FocusBracketLockedPass(
        title: 'Próximo confronto a definir',
        message:
            'O resultado do seu último jogo já entrou. A próxima partida '
            'aparece aqui assim que a chave avançar.',
      ),
      FocusBracketStage.noBracket || FocusBracketStage.playing =>
        matches.any((m) => m.isKingOfCourt)
            ? const FocusBracketLockedPass(
                title: 'Esta categoria não tem chave',
                message:
                    'No King of the Court a classificação sai das rodadas, sem '
                    'mata-mata.',
              )
            : const FocusBracketLockedPass(
                title: 'Chave ainda não publicada',
                message:
                    'Quando o organizador gerar os jogos eliminatórios desta '
                    'categoria, eles aparecem aqui.',
              ),
    };
  }

  /// Só quem ainda joga no grupo lê "classifique-se": a chave demora a ser
  /// preenchida porque espera o último grupo, não porque falte algo ao atleta.
  Widget _awaitingSeatPass(FocusBracketView view) {
    final confrontation = view.groupsPending
        ? 'O confronto sai quando os outros grupos fecharem.'
        : 'A fase de grupos terminou. O confronto aparece aqui assim que a chave for '
              'preenchida.';
    return switch (view.seat) {
      FocusGroupSeat.open => const FocusBracketLockedPass(
        title: 'Sua vaga sai do grupo',
        message:
            'A chave já está desenhada. Classifique-se e o seu primeiro '
            'confronto aparece aqui.',
      ),
      FocusGroupSeat.openForThirdPlace => const FocusBracketLockedPass(
        icon: FocusLockedPassIcon.none,
        title: 'O grupo ainda decide',
        message:
            'A final já não está ao alcance. Quem joga a disputa do 3º lugar '
            'sai da classificação final do grupo.',
      ),
      FocusGroupSeat.qualified => FocusBracketLockedPass(
        icon: FocusLockedPassIcon.check,
        title: 'Você está classificado',
        message: confrontation,
      ),
      FocusGroupSeat.undecided => FocusBracketLockedPass(
        icon: FocusLockedPassIcon.none,
        title: 'Sua vaga depende dos outros grupos',
        message: view.groupsPending
            ? 'O seu grupo fechou. A resposta sai quando os outros fecharem.'
            : 'A fase de grupos terminou. A resposta aparece aqui assim que a chave '
                  'for preenchida.',
      ),
      FocusGroupSeat.thirdPlace => FocusBracketLockedPass(
        icon: FocusLockedPassIcon.none,
        title: 'Você disputa o 3º lugar',
        message: confrontation,
      ),
      FocusGroupSeat.out || null => const FocusBracketLockedPass(
        title: 'Você ainda não está na chave',
        message:
            'Assim que a sua dupla entrar num confronto, ele aparece aqui.',
      ),
    };
  }

  Widget _endedPass(
    FocusBracketOutcome outcome,
    List<TournamentMatch> matches,
    List<TournamentMatch> bracket,
    FocusRosters rosters,
    Set<String> teamIds,
  ) {
    final match = outcome.match;
    final phase = outcome.phaseLabel;
    final sets = match == null
        ? const <String>[]
        : matchClosedSetTextsForSide(
            match,
            sideA: matchSideOfAnyTeam(match, teamIds) != 'B',
          );
    return FocusQuietPass(
      accent: outcome.place == 1,
      kicker: ['Fim de campanha', ?phase].join(' · ').toUpperCase(),
      title: switch (outcome.place) {
        1 => 'O título é seu',
        final int place => '$placeº lugar',
        null when match != null => 'O caminho parou aqui',
        null => 'A campanha parou nos grupos',
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (match != null) ...[
            FocusBracketFaceOff(
              mine: _sideView(match, bracket, rosters, teamIds, mine: true),
              rival: _sideView(match, bracket, rosters, teamIds, mine: false),
            ),
            const SizedBox(height: AppSpacing.md),
            FocusPassButton(
              label: sets.isEmpty ? 'Ver partida' : sets.join(' · '),
              semanticLabel: sets.isEmpty
                  ? 'Ver partida'
                  : 'Placar ${sets.join(', ')}. Ver partida',
              mono: sets.isNotEmpty,
              onTap: () => _openMatch(match.id),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          FocusCampaignStats(
            campaign: focusCampaignSummaryOf(
              matches: matches,
              categoryId: widget.categoryId,
              myTeamIds: teamIds,
            ),
          ),
        ],
      ),
    );
  }

  /// O passe laranja já diz a fase; repetir em cima da prévia só gasta linha.
  static String? _captionOf(FocusBracketRound round, TournamentMatch? next) {
    final cut = round.matches.length < round.total;
    final count = '${round.matches.length} de ${round.total} jogos';
    if (next == null) return cut ? '${round.label} · $count' : round.label;
    return cut ? count : null;
  }

  static List<FocusPreviewMatch> _previewOf(
    FocusBracketRound round,
    List<TournamentMatch> bracket,
    FocusRosters rosters,
    Set<String> teamIds,
  ) {
    final seeds = focusGroupSeedsByTeam(bracket);
    FocusPreviewSide side(TournamentMatch m, String side) {
      final id = side == 'A' ? m.teamAId : m.teamBId;
      if (id.isEmpty) {
        final slot = side == 'A' ? m.teamADescription : m.teamBDescription;
        final seed = focusGroupSeedOf(slot);
        return FocusPreviewSide(
          seed: seed,
          name: focusIsBye(m, bracket) && (slot?.trim() ?? '').isEmpty
              ? 'Folga'
              : seed == null
              // Meia largura não comporta "Vencedor do Jogo 28".
              ? (focusSlotSourceLabel(m, side, bracket) ?? 'A definir')
                    .replaceFirst('Vencedor do', 'Venc.')
                    .replaceFirst('Perdedor do', 'Perd.')
              : 'A definir',
          defined: false,
        );
      }
      final winner = m.winnerId?.trim() ?? '';
      return FocusPreviewSide(
        seed: seeds[id],
        name: focusDuoLabel(
          rosters.playersOf(id),
          fallback: rosters.nameOf(id),
        ),
        isMe: teamIds.contains(id),
        won: TournamentMatchStatus.isCompleted(m.status) && winner == id,
        lost:
            TournamentMatchStatus.isCompleted(m.status) &&
            winner.isNotEmpty &&
            winner != id,
        sets: [
          if (TournamentMatchStatus.isCompleted(m.status))
            for (final s in matchClosedDisplaySets(m)) side == 'A' ? s.a : s.b,
        ],
      );
    }

    return [for (final m in round.matches) (a: side(m, 'A'), b: side(m, 'B'))];
  }
}

/// O card de vidas do Agora, com o lado da chave em que o atleta está.
class _LivesCard extends StatelessWidget {
  const _LivesCard({required this.standing});

  final FocusDoubleEliminationStanding standing;

  @override
  Widget build(BuildContext context) => FocusBracketSideCards(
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
  );
}

/// A chave inteira, no espaço todo da seção.
class _FullBracket extends StatelessWidget {
  const _FullBracket({
    required this.tournamentId,
    required this.categoryId,
    required this.onBack,
  });

  final String tournamentId;
  final String categoryId;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: TextButton.icon(
            key: const Key('focus-chave-voltar'),
            onPressed: onBack,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurface,
              minimumSize: const Size(48, 48),
              textStyle: AppTypography.soraRegular(fontSize: 15),
            ),
            icon: const Icon(Icons.chevron_left_rounded, size: 24),
            label: const Text('Meu caminho'),
          ),
        ),
      ),
      Expanded(
        // A chave é pinça/arrasto: a viewport pode descer atrás do dock. Só
        // reserva o home indicator; a folga cheia encolhia a visualização.
        child: DoubleEliminationBracketView(
          tournamentId: tournamentId,
          categoryId: categoryId,
          bottomPadding: MediaQuery.viewPaddingOf(context).bottom + 8,
        ),
      ),
    ],
  );
}
