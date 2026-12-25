import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/extra_qualifiers_logic.dart';
import '../../../domain/focus/focus_group_view.dart';
import '../../../domain/focus/focus_journey_view.dart';
import '../../../domain/focus/focus_scenarios.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/overall_qualifiers_logic.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../../../domain/tournament_match_display.dart';
import '../../../domain/tournament_match_status.dart';
import '../focus_bottom_clearance.dart';
import '../focus_court_action.dart';
import '../focus_primary_action.dart';
import '../focus_rosters.dart';
import '../focus_section.dart';
import '../focus_section_header.dart';
import '../widgets/focus_group_cards.dart';
import '../widgets/focus_group_tabs.dart';
import '../widgets/focus_standings_ribbons.dart';

export '../widgets/focus_group_tabs.dart' show FocusStandingsGroupChips;

/// Seção "Grupo": o que o atleta precisa fazer para passar, a classificação em
/// fitas, o cruzamento no mata-mata e o que está em quadra na categoria.
///
/// A classificação sai do mesmo motor da tabela do detalhe do torneio
/// ([buildPoolStandingsGroups]), para o Focus não discordar do que o atleta vê
/// fora dele. Com vários grupos, a pílula (ou o arrasto na horizontal) troca de
/// grupo; o veredito e os cenários são do atleta e só aparecem no grupo dele.
///
/// A categoria vem travada de fora: `poolId` só é único DENTRO da categoria —
/// os grupos são 'A', 'B', 'C'… em todas elas.
class FocusGrupoSection extends ConsumerStatefulWidget {
  const FocusGrupoSection({
    super.key,
    required this.tournament,
    required this.categoryId,
    required this.athleteTeamIds,
  });

  final TournamentDetail tournament;
  final String categoryId;
  final Set<String> athleteTeamIds;

  @override
  ConsumerState<FocusGrupoSection> createState() => _FocusGrupoSectionState();
}

class _FocusGrupoSectionState extends ConsumerState<FocusGrupoSection> {
  /// `null` = o grupo do atleta.
  String? _pickedPoolId;

  /// A dupla com o detalhe aberto: uma por vez.
  String? _openTeamId;

  void _pick(String poolId) => setState(() {
    _pickedPoolId = poolId;
    _openTeamId = null;
  });

  TournamentCategoryOffer? get _offer {
    for (final offer in widget.tournament.categoryOffers) {
      if (offer.id == widget.categoryId) return offer;
    }
    return null;
  }

  @override
  void didUpdateWidget(FocusGrupoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _pickedPoolId = null;
      _openTeamId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(tournamentMatchCardsProvider(widget.tournament.id));
    final cards = async.valueOrNull;

    return FocusPrimaryActionPublisher(
      section: FocusSection.grupo,
      action: focusCourtActionOf(
        tournament: widget.tournament,
        cards: cards ?? const [],
        athleteTeamIds: widget.athleteTeamIds,
      ),
      child: switch (cards) {
        final List<TournamentMatchCardViewModel> loaded => _body(
          context,
          loaded,
        ),
        null when async.hasError => const _Message(
          'Não foi possível carregar o seu grupo.',
        ),
        null => const Center(
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
      },
    );
  }

  Widget _body(BuildContext context, List<TournamentMatchCardViewModel> cards) {
    final categoryMatches = [
      for (final c in cards)
        if (c.match.categoryId == widget.categoryId) c.match,
    ];

    final rosters = FocusRosters.fromCards(cards);

    final myTeamId = _myTeamId(categoryMatches);
    final poolId = _myPoolId(categoryMatches, myTeamId);
    if (poolId == null) {
      return const _Message(
        'Sua classificação aparece aqui quando o grupo for sorteado.',
      );
    }

    final myPoolMatches = categoryMatches
        .where((m) => m.poolId == poolId)
        .toList();
    // Todos os grupos da categoria — o carrossel deixa o atleta ver o resto.
    final allPoolMatches = categoryMatches
        .where((m) => m.poolId.trim().isNotEmpty)
        .toList();
    final byId = {for (final c in cards) c.match.id: c};
    final qualifiers = _offer?.qualifiersPerGroup ?? 2;
    // Modo "melhores campanhas": a vaga sai da classificação geral entre os
    // grupos, então nada aqui pode afirmar classificação pela posição.
    final overallQualifiers = _offer?.overallQualifiers ?? 0;
    final isOverall = overallQualifiers > 0;
    // "N por grupo + os X melhores Q-ésimos": a Q-ésima depende dos outros
    // grupos — só a comparação com todos encerrados (ou o mata-mata) decide.
    final extraQualifiers = _offer?.extraQualifiers ?? 0;
    final isExtra = isExtraQualifiersMode(
      qualifiersPerGroup: qualifiers,
      extraQualifiers: extraQualifiers,
      overallQualifiers: overallQualifiers,
    );
    final resolvedTeamNames =
        ref
            .watch(
              tournamentCategoryPoolTeamDisplayNamesProvider((
                tournamentId: widget.tournament.id,
                categoryId: widget.categoryId,
              )),
            )
            .valueOrNull ??
        const <String, String>{};
    final standingsGroups = buildPoolStandingsGroups(
      poolMatches: allPoolMatches.isEmpty ? myPoolMatches : allPoolMatches,
      cardsById: byId,
      qualifiersPerGroup: qualifiers,
      athleteTeamIds: widget.athleteTeamIds,
      resolvedTeamNamesById: mergeTeamDisplayNameMaps(
        resolvedTeamNames,
        rosters.duoNamesByTeamId,
      ),
      overallQualifiers: overallQualifiers,
      extraQualifiers: isExtra ? extraQualifiers : 0,
      knockoutTeamIds: isOverall || isExtra
          ? knockoutTeamIdsOf(categoryMatches)
          : const {},
    );
    final myGroup = standingsGroups
        .where((g) => g.poolId == poolId)
        .firstOrNull;
    // Rank do atleta no próprio grupo — a nota das vagas extras só aparece
    // para quem está exatamente na colocação disputada.
    final myRank = myGroup?.rows
        .where((r) => r.isAthleteTeam)
        .map((r) => r.rank)
        .firstOrNull;

    final myIndex = standingsGroups.indexWhere((g) => g.poolId == poolId);
    final pickedIndex = standingsGroups.indexWhere(
      (g) => g.poolId == _pickedPoolId,
    );
    final visibleIndex = pickedIndex >= 0 ? pickedIndex : math.max(0, myIndex);
    final visibleGroup = standingsGroups.elementAtOrNull(visibleIndex);
    final showsMine = visibleGroup == null || visibleGroup.poolId == poolId;
    final visiblePoolMatches = visibleGroup == null
        ? myPoolMatches
        : categoryMatches
              .where((m) => m.poolId.trim() == visibleGroup.poolId)
              .toList();

    final myPending = _myPendingMatch(myPoolMatches, myTeamId);
    final scenarios = myPending == null
        ? const <RoundScenario>[]
        : roundScenariosOf(
            matches: categoryMatches,
            poolId: poolId,
            myTeamId: myTeamId,
            myMatchId: myPending.id,
            qualifiersPerGroup: qualifiers,
            overallQualifiers: overallQualifiers,
            extraQualifiers: isExtra ? extraQualifiers : 0,
          );

    String? destinationOf(int place) => knockoutDestinationOf(
      matches: [
        for (final m in categoryMatches)
          if (!TournamentMatchStatus.isCompleted(m.status) &&
              !TournamentMatchStatus.isCanceled(m.status))
            m,
      ],
      categoryId: widget.categoryId,
      place: place,
      poolId: poolId,
      nameOf: rosters.nameOf,
      phaseLabelOf: (m) => m.matchType == 'Third Place'
          // "3º lugar contra…" soaria como resultado, e ainda é um jogo.
          ? 'Disputa de 3º lugar'
          : matchPhaseDisplayLabel(m, categoryMatches: categoryMatches),
      timeLabelOf: (m) =>
          m.scheduleTime == null ? null : matchTimeLabelForCard(m),
    );

    // "1º do grupo · quartas às 14:30 contra o 2º Grupo A": o destino sai da
    // fiação declarada da chave. Sem slot correspondente o texto encolhe para a
    // posição — nunca aponta um cruzamento inventado.
    final entries = <FocusScenarioEntry>[
      for (final s in scenarios)
        (
          scenario: s,
          // Melhores campanhas: a colocação no grupo não leva a slot nenhum da
          // chave ("3ª melhor campanha" só se resolve com todos os grupos).
          // Vagas extras: a Q-ésima entra pela vaga "3º · 2ª melhor
          // campanha", que só se resolve com todos os grupos.
          destination:
              s.rank == null ||
                  poolId.isEmpty ||
                  isOverall ||
                  (isExtra && s.rank == qualifiers)
              ? null
              : destinationOf(s.rank!),
        ),
    ];

    final live = categoryMatches
        .where((m) => TournamentMatchStatus.isInProgress(m.status))
        .toList();
    final crossing = crossingRowsOf(categoryMatches, widget.categoryId);

    // A situação do atleta. Nos modos em que a vaga depende dos outros grupos,
    // quem responde é a comparação entre eles.
    final status = isOverall
        ? overallQualificationOf(
            categoryMatches: categoryMatches,
            myTeamIds: widget.athleteTeamIds,
          )
        : isExtra && myRank == qualifiers
        ? extraQualificationOf(
            categoryMatches: categoryMatches,
            myTeamIds: widget.athleteTeamIds,
            qualifiersPerGroup: qualifiers,
            extraQualifiers: extraQualifiers,
          )
        : null;
    final groupNote = status != null
        ? null
        : qualificationNoteOf(
            FocusViewContext(
              matches: categoryMatches,
              myTeamIds: widget.athleteTeamIds,
              duoNameOf: rosters.nameOf,
              standingsOf: (_) => myGroup?.rows ?? const [],
              nextMatch: myPending,
            ),
            poolId,
            qualifiers,
            myTeamId,
            extraQualifiers: isExtra ? extraQualifiers : 0,
          );
    // A nota afirma o avanço quando nada está pendente, e jogo cancelado não
    // está. No título, só com o grupo completo como o servidor exige.
    final groupComplete = focusGroupIsComplete(myPoolMatches);
    final advanced =
        status == OverallQualification.qualified ||
        (groupComplete && groupNote?.tone == QualificationTone.win);
    // Fora das vagas, mas com a disputa de 3º pela frente.
    final placement =
        groupComplete &&
            myRank != null &&
            groupNote?.tone == QualificationTone.neutral
        ? destinationOf(myRank)
        : null;

    final rule = isOverall
        ? overallQualifiersRuleText(overallQualifiers)
        : isExtra
        ? extraQualifiersRuleText(
            qualifiersPerGroup: qualifiers,
            extraQualifiers: extraQualifiers,
          )
        : qualifiers == 1
        ? 'Um avança.'
        : '$_qualifiersWord avançam.';
    final headline = !showsMine
        ? rule
        : advanced
        ? 'Você avançou para o mata-mata.'
        : focusGroupVerdictOf(
                scenarios,
                holds: ({required won}) =>
                    myPending != null &&
                    myTeamId != null &&
                    focusAdvanceHoldsOnWalkover(
                      poolMatches: myPoolMatches,
                      mine: myPending,
                      myTeamId: myTeamId,
                      won: won,
                      directSlots: isExtra ? qualifiers - 1 : qualifiers,
                    ),
              ) ??
              rule;

    final cuts = focusGroupCutsOf(
      rowCount: visibleGroup?.rows.length ?? 0,
      qualifiersPerGroup: qualifiers,
      overallQualifiers: overallQualifiers,
      extraQualifiers: isExtra ? extraQualifiers : 0,
    );

    void step(int delta) {
      final target = standingsGroups.elementAtOrNull(
        math.max(0, visibleIndex + delta),
      );
      if (target == null || target.poolId == visibleGroup?.poolId) return;
      _pick(target.poolId);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Em tablet as fitas não esticam: a mesma coluna do Agora e do dock.
        final gutter = NexaContentWidth.insetFor(constraints.maxWidth);
        return ListView(
          // O que rola some no degradê do cabeçalho, sem corte reto.
          clipBehavior: Clip.none,
          padding: EdgeInsets.fromLTRB(
            gutter,
            0,
            gutter,
            focusBottomClearance(context),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: standingsGroups.length > 1
                              ? FocusStandingsGroupChips(
                                  groups: standingsGroups,
                                  selectedIndex: visibleIndex,
                                  athletePoolId: poolId,
                                  onSelected: (i) =>
                                      _pick(standingsGroups[i].poolId),
                                )
                              : ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: 1,
                                    heightFactor: 1,
                                    child: Text(
                                      poolLabelForId(poolId),
                                      style: AppTypography.titleM.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      _Rounds(matches: visiblePoolMatches),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _Headline(headline),
                  if (showsMine && !advanced) ...[
                    if (status != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: FocusOverallQualificationNote(
                          status: status,
                          overallQualifiers: overallQualifiers,
                          openText: isExtra
                              ? extraQualificationOpenText(
                                  qualifiersPerGroup: qualifiers,
                                  extraQualifiers: extraQualifiers,
                                )
                              : null,
                          closedText: isExtra
                              ? extraQualificationClosedText(
                                  qualifiersPerGroup: qualifiers,
                                  extraQualifiers: extraQualifiers,
                                )
                              : null,
                        ),
                      )
                    // Com partida pela frente quem explica são os cartões.
                    else if (entries.isEmpty && groupNote != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: _Note(
                          placement == null || myRank == null
                              ? groupNote.text
                              : focusGroupPlacementNoteOf(myRank, placement),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (visibleGroup != null)
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: standingsGroups.length < 2
                    ? null
                    : (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity.abs() < 200) return;
                        step(velocity < 0 ? 1 : -1);
                      },
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppMotion.base,
                  switchInCurve: AppMotion.curve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    children: [...previous, ?current],
                  ),
                  child: FocusStandingsRibbons(
                    key: ValueKey('focus-standings-${visibleGroup.poolId}'),
                    group: visibleGroup,
                    openTeamId: _openTeamId,
                    onToggle: (teamId) => setState(
                      () => _openTeamId = _openTeamId == teamId ? null : teamId,
                    ),
                    playersOf: rosters.playersOf,
                    nextRivalId: _rivalOf(myPending, myTeamId),
                    cuts: cuts,
                  ),
                ),
              ),
            if (showsMine && entries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: FocusScenarioCards(
                  entries: entries,
                  round: myPending == null
                      ? null
                      : poolRoundDisplayNumberOf(myPoolMatches, myPending),
                ),
              ),
            if (visibleGroup != null)
              _Legend(
                group: visibleGroup,
                hasConfirmed: visibleGroup.rows.any(
                  (r) => focusGroupSlotConfirmed(visibleGroup, r, cuts),
                ),
                detailOpen: visibleGroup.rows.any(
                  (r) => r.teamId == _openTeamId,
                ),
                rule: groupQualificationRuleText(
                  qualifiersPerGroup: qualifiers,
                  overallQualifiers: overallQualifiers,
                  extraQualifiers: extraQualifiers,
                ),
              ),
            if (crossing.isNotEmpty) ...[
              const FocusSectionHeader(label: 'CRUZAMENTO NO MATA-MATA'),
              FocusCrossingCard(rows: crossing, athletePoolId: poolId),
            ],
            if (live.isNotEmpty) ...[
              const FocusSectionHeader(
                label: 'AO VIVO NA CATEGORIA',
                live: true,
              ),
              for (final m in live)
                FocusLiveRibbon(
                  nameA: rosters.nameOf(m.teamAId),
                  nameB: rosters.nameOf(m.teamBId),
                  playersA: rosters.playersOf(m.teamAId),
                  playersB: rosters.playersOf(m.teamBId),
                  place: [
                    if (m.poolId.isNotEmpty) poolLabelForId(m.poolId),
                    if (matchCourtLabelForCard(m).trim().isNotEmpty)
                      matchCourtLabelForCard(m),
                  ].join(' · '),
                  score: matchGroupLiveScoreLabel(m),
                ),
            ],
          ],
        );
      },
    );
  }

  static String? _rivalOf(TournamentMatch? match, String? myTeamId) =>
      match == null
      ? null
      : match.teamAId == myTeamId
      ? match.teamBId
      : match.teamAId;

  String get _qualifiersWord {
    final n = _offer?.qualifiersPerGroup ?? 2;
    return switch (n) {
      2 => 'Dois',
      3 => 'Três',
      4 => 'Quatro',
      _ => '$n',
    };
  }

  String? _myTeamId(List<TournamentMatch> matches) {
    for (final m in matches) {
      if (widget.athleteTeamIds.contains(m.teamAId)) return m.teamAId;
      if (widget.athleteTeamIds.contains(m.teamBId)) return m.teamBId;
    }
    return null;
  }

  String? _myPoolId(List<TournamentMatch> matches, String? myTeamId) {
    if (myTeamId == null) return null;
    for (final m in matches) {
      if (m.poolId.trim().isEmpty) continue;
      if (m.teamAId == myTeamId || m.teamBId == myTeamId) return m.poolId;
    }
    return null;
  }

  TournamentMatch? _myPendingMatch(
    List<TournamentMatch> poolMatches,
    String? myTeamId,
  ) {
    if (myTeamId == null) return null;
    final mine =
        poolMatches
            .where(
              (m) =>
                  (m.teamAId == myTeamId || m.teamBId == myTeamId) &&
                  !TournamentMatchStatus.isCompleted(m.status) &&
                  !TournamentMatchStatus.isCanceled(m.status),
            )
            .toList()
          ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));
    return mine.isEmpty ? null : mine.first;
  }
}

/// Situação da dupla no modo "melhores campanhas", sob o título da seção.
///
/// Só afirma o que a chave já confirma: avançou quem está numa partida de
/// mata-mata; ficou fora quem terminou o grupo e viu a 1ª rodada fechar sem a
/// dupla. No resto, diz de onde a vaga sai — nunca "classificada" nem
/// "eliminada" pela colocação no grupo.
@visibleForTesting
class FocusOverallQualificationNote extends StatelessWidget {
  const FocusOverallQualificationNote({
    required this.status,
    required this.overallQualifiers,
    this.openText,
    this.closedText,
    super.key,
  });

  final OverallQualification status;
  final int overallQualifiers;

  /// Textos de "em aberto" / "ficou fora" no lugar dos do modo "melhores
  /// campanhas" — o modo de vagas extras reaproveita esta nota.
  final String? openText;
  final String? closedText;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (status) {
      OverallQualification.qualified => (
        'Você avançou para o mata-mata.',
        AppColors.win,
      ),
      OverallQualification.eliminated => (
        closedText ?? overallQualificationClosedText(overallQualifiers),
        AppColors.onSurfaceMuted,
      ),
      OverallQualification.open => (
        openText ?? kOverallQualificationOpenText,
        AppColors.onSurfaceMuted,
      ),
    };
    return Text(text, style: AppTypography.bodyS.copyWith(color: color));
  }
}

/// A frase grande do topo.
class _Headline extends StatelessWidget {
  const _Headline(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    // O veredito é curto e vai no tamanho do desenho; a regra das melhores
    // campanhas é uma frase inteira e tomaria a tela.
    final big = text.length <= 24;
    return Semantics(
      container: true,
      header: true,
      label: text.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: Text(
        text,
        style: AppTypography.displayL.copyWith(
          fontSize: big ? 38 : 30,
          letterSpacing: big ? -1.2 : -0.8,
          height: big ? 48 / 38 : 1.2,
          color: AppColors.onSurface,
        ),
      ),
    );
  }
}

/// "2 de 3 rodadas".
class _Rounds extends StatelessWidget {
  const _Rounds({required this.matches});

  final List<TournamentMatch> matches;

  @override
  Widget build(BuildContext context) {
    final (closed: played, :total) = focusGroupRoundsOf(matches);
    if (total == 0) return const SizedBox.shrink();
    final number = AppTypography.mono(fontSize: 13, color: AppColors.onSurface);

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$played', style: number),
          const TextSpan(text: ' de '),
          TextSpan(text: '$total', style: number),
          TextSpan(text: total == 1 ? ' rodada' : ' rodadas'),
        ],
      ),
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: AppColors.onSurfaceMuted,
      ),
    );
  }
}

/// O rodapé que decifra as fitas: tamanho do grupo, regra e siglas.
class _Legend extends StatelessWidget {
  const _Legend({
    required this.group,
    required this.rule,
    required this.detailOpen,
    required this.hasConfirmed,
  });

  final TournamentPoolStandingsGroup group;

  /// Com uma fita aberta, o rodapé explica também o que ela revelou.
  final bool detailOpen;

  /// Alguma fita com o check da vaga confirmada.
  final bool hasConfirmed;
  final String rule;

  @override
  Widget build(BuildContext context) {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final unit = group.isGames ? 'games' : 'pontos';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.lg,
        AppSpacing.screenH,
        0,
      ),
      child: _Note(
        '${group.poolLabel} ${group.isComplete ? 'finalizado' : 'em andamento'}'
        ' · ${count(group.teamCount, 'dupla', 'duplas')}'
        ' · ${count(group.matchCount, 'jogo', 'jogos')}.\n'
        '$rule V vitórias, D derrotas; o número maior é o saldo de '
        '$unit.'
        '${hasConfirmed ? ' O check na colocação é vaga confirmada.' : ''}'
        '${detailOpen ? ' ${unit.toUpperCase()} feitos e tomados; '
                  'PTS pontos na classificação.' : ''}',
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.bodyS.copyWith(color: AppColors.onSurfaceMuted),
  );
}

/// Uma frase no lugar da seção: grupo não sorteado, falha ao carregar.
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.xxl),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTypography.bodyM.copyWith(color: AppColors.onSurfaceMuted),
    ),
  );
}
