import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_groups_deck_logic.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_display.dart';
import 'groups_deck_atoms.dart';

/// Uma página do Deslize: a capa do grupo, a classificação na lente escolhida
/// e os jogos dele.
class GroupsDeckPageView extends StatefulWidget {
  const GroupsDeckPageView({
    super.key,
    required this.page,
    required this.shortNames,
    required this.athleteTeamIds,
    required this.lens,
    required this.onLens,
    required this.expandedTeamId,
    required this.onToggleTeam,
    required this.onOpenMatch,
    required this.pulse,
    required this.scrollController,
    required this.bottomInset,
    required this.unitSingular,
    required this.now,
  });

  final GroupsDeckPage page;
  final Map<String, String> shortNames;

  /// Duplas do atleta: o nome delas sai em laranja na lista de jogos.
  final Set<String> athleteTeamIds;
  final GroupsDeckLens lens;
  final ValueChanged<GroupsDeckLens> onLens;
  final String expandedTeamId;
  final ValueChanged<String> onToggleTeam;
  final ValueChanged<String> onOpenMatch;
  final Animation<double> pulse;
  final ScrollController scrollController;

  /// Espaço que o trilho ocupa no pé da página.
  final double bottomInset;

  /// "dupla", "equipe" ou "atleta", para o leitor de tela.
  final String unitSingular;
  final DateTime now;

  @override
  State<GroupsDeckPageView> createState() => _GroupsDeckPageViewState();
}

class _GroupsDeckPageViewState extends State<GroupsDeckPageView>
    with AutomaticKeepAliveClientMixin {
  // A rolagem de cada grupo se mantém enquanto o atleta desliza entre eles.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = GroupsDeckPalette.of(context);
    final page = widget.page;
    final rows = [for (final team in page.teams) team.row];

    return Semantics(
      container: true,
      label: page.label,
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: _Cover(
              page: page,
              shortNames: widget.shortNames,
              palette: palette,
              pulse: widget.pulse,
              onOpenMatch: widget.onOpenMatch,
            ),
          ),
          if (page.started)
            SliverPersistentHeader(
              pinned: true,
              delegate: _LensHeader(
                lens: widget.lens,
                isGames: page.isGames,
                onLens: widget.onLens,
                palette: palette,
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Text(
                page.started
                    ? groupsDeckLensLegend(widget.lens, isGames: page.isGames)
                    : page.waitingLegend,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  height: 18 / 13,
                  color: palette.muted,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, team) in page.teams.indexed) ...[
                  _TeamRow(
                    team: team,
                    rows: rows,
                    started: page.started,
                    lens: widget.lens,
                    isGames: page.isGames,
                    expanded: widget.expandedTeamId == team.row.teamId,
                    onToggle: () => widget.onToggleTeam(team.row.teamId),
                    myNext: team.row.isAthleteTeam ? page.myNext : null,
                    onOpenMatch: widget.onOpenMatch,
                    palette: palette,
                    pulse: widget.pulse,
                    unitSingular: widget.unitSingular,
                  ),
                  if (page.cutAfter == index)
                    _CutLine(label: page.cutLabel, palette: palette),
                ],
              ],
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
          for (final section in page.sections)
            SliverToBoxAdapter(
              child: _Section(
                section: section,
                shortNames: widget.shortNames,
                athleteTeamIds: widget.athleteTeamIds,
                palette: palette,
                onOpenMatch: widget.onOpenMatch,
                now: widget.now,
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset)),
        ],
      ),
    );
  }
}

Color _toneColor(GroupsDeckTone tone, GroupsDeckPalette palette) =>
    switch (tone) {
      GroupsDeckTone.neutral => palette.ink,
      GroupsDeckTone.brand => palette.brandText,
      GroupsDeckTone.win => palette.win,
    };

String _nameOf(
  String teamId,
  String? description,
  Map<String, String> shortNames,
) {
  final known = shortNames[teamId.trim()];
  if (known != null && known.isNotEmpty) return known;
  final text = description?.trim() ?? '';
  return text.isEmpty ? 'A definir' : groupsDeckShortTeamName(text);
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.page,
    required this.shortNames,
    required this.palette,
    required this.pulse,
    required this.onOpenMatch,
  });

  final GroupsDeckPage page;
  final Map<String, String> shortNames;
  final GroupsDeckPalette palette;
  final Animation<double> pulse;
  final ValueChanged<String> onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final cover = page.cover;
    final live = cover.live;
    TextStyle title(Color color) => AppTypography.soraRegular(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          height: 27 / 22,
          color: color,
        );
    Widget fitted(String text, TextStyle style) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, maxLines: 1, style: style),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: GroupsDeckHeroLetter.height,
        ),
        child: Row(
          children: [
            GroupsDeckHeroLetter(
              letter: page.letter,
              total: page.totalMatches,
              done: page.doneMatches,
              live: page.liveMatches,
              pulse: pulse,
              palette: palette,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      cover.eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        height: 18 / 13,
                        color: palette.soft,
                      ),
                    ),
                  ),
                  if (cover.title1.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    fitted(
                      cover.title1,
                      title(_toneColor(cover.title1Tone, palette)),
                    ),
                    if (cover.title2.isNotEmpty)
                      fitted(
                        cover.title2,
                        title(_toneColor(cover.title2Tone, palette)),
                      ),
                  ],
                  if (cover.clock.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    fitted(
                      cover.clock,
                      AppTypography.mono(
                        fontSize: 50,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -4,
                        height: 54 / 50,
                        color: palette.ink,
                      ),
                    ),
                  ],
                  if (live != null)
                    _LiveCover(
                      match: live,
                      where: cover.liveWhere,
                      shortNames: shortNames,
                      palette: palette,
                      pulse: pulse,
                      onTap: () => onOpenMatch(live.id),
                    ),
                  if (cover.sub.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      cover.sub,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.2,
                        height: 18 / 13,
                        color: palette.soft,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A partida em quadra no alto da página de um grupo que não é o do atleta.
class _LiveCover extends StatelessWidget {
  const _LiveCover({
    required this.match,
    required this.where,
    required this.shortNames,
    required this.palette,
    required this.pulse,
    required this.onTap,
  });

  final TournamentMatch match;
  final String where;
  final Map<String, String> shortNames;
  final GroupsDeckPalette palette;
  final Animation<double> pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final score = matchLiveSideScore(match, sideA: true);
    final nameA = _nameOf(match.teamAId, match.teamADescription, shortNames);
    final nameB = _nameOf(match.teamBId, match.teamBDescription, shortNames);
    Widget side(String name, int? value) => SizedBox(
          height: 34,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.ink,
                  ),
                ),
              ),
              Text(
                value?.toString() ?? '–',
                textScaler: TextScaler.noScaling,
                style: AppTypography.mono(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -2,
                  height: 1,
                  color: palette.ink,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        );

    return GroupsDeckPressable(
      onTap: onTap,
      semanticLabel: 'Ao vivo. $where. $nameA ${score?.mine ?? 0}, '
          '$nameB ${score?.theirs ?? 0}. Abrir a partida',
      child: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            side(nameA, score?.mine),
            side(nameB, score?.theirs),
            const SizedBox(height: 4),
            Row(
              children: [
                GroupsDeckLiveDot(pulse: pulse),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    where,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      height: 18 / 13,
                      color: palette.live,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LensHeader extends SliverPersistentHeaderDelegate {
  _LensHeader({
    required this.lens,
    required this.isGames,
    required this.onLens,
    required this.palette,
  });

  final GroupsDeckLens lens;
  final bool isGames;
  final ValueChanged<GroupsDeckLens> onLens;
  final GroupsDeckPalette palette;

  @override
  double get minExtent => 54;

  @override
  double get maxExtent => 54;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: palette.canvas,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
        child: GroupsDeckLensBar(
          lens: lens,
          isGames: isGames,
          onLens: onLens,
          palette: palette,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_LensHeader old) =>
      old.lens != lens || old.isGames != isGames || old.palette != palette;
}

/// O segmentado das lentes: escolhe qual número a classificação mostra.
class GroupsDeckLensBar extends StatelessWidget {
  const GroupsDeckLensBar({
    super.key,
    required this.lens,
    required this.isGames,
    required this.onLens,
    required this.palette,
  });

  final GroupsDeckLens lens;
  final bool isGames;
  final ValueChanged<GroupsDeckLens> onLens;
  final GroupsDeckPalette palette;

  @override
  Widget build(BuildContext context) {
    const lenses = GroupsDeckLens.values;
    final calm = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      label: 'Número mostrado na classificação',
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: Alignment(
                -1 + 2 * lenses.indexOf(lens) / (lenses.length - 1),
                0,
              ),
              duration:
                  calm ? Duration.zero : const Duration(milliseconds: 260),
              curve: const Cubic(0.2, 0.9, 0.25, 1.08),
              child: FractionallySizedBox(
                widthFactor: 1 / lenses.length,
                child: Container(
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: palette.thumb,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final option in lenses)
                  Expanded(
                    child: GroupsDeckPressable(
                      onTap: () => onLens(option),
                      selected: option == lens,
                      child: Center(
                        child: Text(
                          groupsDeckLensLabel(option, isGames: isGames),
                          maxLines: 1,
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: option == lens ? palette.ink : palette.soft,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.team,
    required this.rows,
    required this.started,
    required this.lens,
    required this.isGames,
    required this.expanded,
    required this.onToggle,
    required this.myNext,
    required this.onOpenMatch,
    required this.palette,
    required this.pulse,
    required this.unitSingular,
  });

  final GroupsDeckTeam team;
  final List<TournamentPoolStandingsRow> rows;
  final bool started;
  final GroupsDeckLens lens;
  final bool isGames;
  final bool expanded;
  final VoidCallback onToggle;
  final GroupsDeckMyNext? myNext;
  final ValueChanged<String> onOpenMatch;
  final GroupsDeckPalette palette;
  final Animation<double> pulse;
  final String unitSingular;

  String get _semantics {
    final row = team.row;
    final parts = <String>[
      if (started) '${row.rank}º',
      team.shortName,
      if (row.isAthleteTeam) 'sua $unitSingular',
    ];
    if (started) {
      parts
        ..add(groupsDeckPlural(row.wins, 'vitória', 'vitórias'))
        ..add(groupsDeckPlural(row.losses, 'derrota', 'derrotas'))
        ..add('saldo ${row.pointsDiff}');
      if (team.confirmed) {
        parts.add('classificada');
      } else if (row.qualifies) {
        parts.add('na zona de classificação');
      }
      if (team.onCourt) parts.add('em quadra agora');
      return '${parts.join(', ')}. '
          '${expanded ? 'Fechar' : 'Ver'} todos os números';
    }
    final debut = team.debut;
    final clock = groupsDeckClock(debut?.scheduleTime);
    if (clock.isNotEmpty) parts.add('estreia $clock');
    return parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final row = team.row;
    final mine = row.isAthleteTeam;
    final outside = started && !row.qualifies && !mine;
    final ink = mine ? palette.onBrand : palette.ink;
    final nameColor =
        mine ? palette.onBrand : (outside ? palette.soft : palette.ink);
    final noteColor = mine ? palette.onBrand : palette.muted;
    final pad = mine ? 12.0 : 20.0;
    final campaign = started && lens == GroupsDeckLens.campaign;
    final pointsLens = lens == GroupsDeckLens.points;

    final header = ConstrainedBox(
      constraints: BoxConstraints(minHeight: mine ? 66 : 60),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: pad),
        child: Row(
          children: [
            if (started)
              SizedBox(
                width: 24,
                child: Text(
                  '${row.rank}',
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.mono(
                    fontSize: mine ? 24 : 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    color: mine
                        ? palette.onBrand
                        : (row.qualifies ? palette.win : palette.muted),
                  ),
                ),
              ),
            GroupsDeckDuoDiscs(
              players: team.players,
              fallbackName: team.shortName,
              fill: mine ? palette.onBrand : palette.disc,
              ink:
                  mine ? palette.brand : (outside ? palette.soft : palette.ink),
              ring: mine ? palette.brand : palette.canvas,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          team.shortName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.soraRegular(
                            fontSize: mine ? 18 : 16,
                            fontWeight: mine
                                ? FontWeight.w800
                                : (outside ? FontWeight.w600 : FontWeight.w700),
                            letterSpacing: -0.5,
                            height: 22 / (mine ? 18 : 16),
                            color: nameColor,
                          ),
                        ),
                      ),
                      if (team.onCourt) ...[
                        const SizedBox(width: 6),
                        GroupsDeckLiveDot(pulse: pulse),
                      ],
                      if (team.confirmed) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: mine ? palette.onBrand : palette.win,
                        ),
                      ],
                    ],
                  ),
                  SizedBox(
                    height: 18,
                    child: started
                        ? LayoutBuilder(
                            builder: (context, box) {
                              final width = math.min(160.0, box.maxWidth);
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned.fill(
                                    child: GroupsDeckMarksView(
                                      marks: groupsDeckMarks(
                                        lens: lens,
                                        team: team,
                                        rows: rows,
                                        width: width,
                                        strong: ink,
                                        weak: mine
                                            ? palette.onBrand.withValues(
                                                alpha: 0.32,
                                              )
                                            : palette.dim,
                                        negative: mine
                                            ? palette.onBrand.withValues(
                                                alpha: 0.5,
                                              )
                                            : palette.ink.withValues(
                                                alpha: 0.45,
                                              ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: team.form.length * 14.0 + 6,
                                    top: 0,
                                    child: AnimatedOpacity(
                                      opacity: campaign ? 1 : 0,
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      child: Text(
                                        groupsDeckPlural(
                                          row.points,
                                          'ponto',
                                          'pontos',
                                        ),
                                        maxLines: 1,
                                        style: AppTypography.soraRegular(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: -0.2,
                                          height: 18 / 13,
                                          color: noteColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          )
                        : Text(
                            team.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.soraRegular(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.2,
                              height: 18 / 13,
                              color: noteColor,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            if (started) ...[
              const SizedBox(width: 8),
              Text(
                groupsDeckLensValue(lens, row),
                textScaler: TextScaler.noScaling,
                style: AppTypography.mono(
                  fontSize: pointsLens ? (mine ? 20 : 18) : (mine ? 32 : 24),
                  fontWeight: FontWeight.w700,
                  letterSpacing: pointsLens ? -1 : -1.6,
                  color: nameColor,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ],
        ),
      ),
    );

    final next = myNext;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GroupsDeckPressable(
          onTap: started ? onToggle : null,
          highlight: mine ? null : palette.pressed,
          semanticLabel: _semantics,
          expanded: started ? expanded : null,
          child: header,
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: const Cubic(0.2, 0.8, 0.2, 1),
          alignment: Alignment.topCenter,
          child: expanded
              ? _TeamNumbers(
                  team: team,
                  isGames: isGames,
                  pad: pad,
                  ink: ink,
                  nameColor: mine ? palette.onBrand : palette.soft,
                  labelColor: noteColor,
                )
              : const SizedBox(width: double.infinity),
        ),
        if (next != null)
          _MyNextStrip(
            next: next,
            palette: palette,
            pulse: pulse,
            onTap: () => onOpenMatch(next.match.id),
          ),
      ],
    );

    if (!mine) return body;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.brand,
          borderRadius: BorderRadius.circular(20),
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(20), child: body),
      ),
    );
  }
}

/// Os oito números da dupla, por extenso: é a tabela inteira dela, aberta no
/// lugar.
class _TeamNumbers extends StatelessWidget {
  const _TeamNumbers({
    required this.team,
    required this.isGames,
    required this.pad,
    required this.ink,
    required this.nameColor,
    required this.labelColor,
  });

  final GroupsDeckTeam team;
  final bool isGames;
  final double pad;
  final Color ink;
  final Color nameColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final row = team.row;
    final unit = isGames ? 'Games' : 'Pontos';
    final numbers = <(String, String)>[
      ('Vitórias', '${row.wins}'),
      ('Derrotas', '${row.losses}'),
      ('Sets ganhos', '${row.setsWon}'),
      ('Sets perdidos', '${row.setsLost}'),
      ('$unit feitos', '${row.gamesWon}'),
      ('$unit tomados', '${row.gamesLost}'),
      ('Saldo de ${unit.toLowerCase()}', groupsDeckSigned(row.pointsDiff)),
      ('Pontos na tabela', '${row.points}'),
    ];
    Widget cell((String, String) item) => Expanded(
          child: MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.$2,
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.mono(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                      height: 26 / 20,
                      color: ink,
                    ),
                  ),
                  Text(
                    item.$1,
                    maxLines: 2,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.3,
                      height: 16 / 13,
                      color: labelColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 2, pad, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            team.fullName,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              height: 20 / 14,
              color: nameColor,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final item in numbers.take(4)) cell(item)],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final item in numbers.skip(4)) cell(item)],
          ),
        ],
      ),
    );
  }
}

class _MyNextStrip extends StatelessWidget {
  const _MyNextStrip({
    required this.next,
    required this.palette,
    required this.pulse,
    required this.onTap,
  });

  final GroupsDeckMyNext next;
  final GroupsDeckPalette palette;
  final Animation<double> pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = palette.onBrand;
    TextStyle line(FontWeight weight) => AppTypography.soraRegular(
          fontSize: 13,
          fontWeight: weight,
          letterSpacing: -0.3,
          height: 18 / 13,
          color: ink,
        );
    return GroupsDeckPressable(
      onTap: onTap,
      semanticLabel: '${next.line1}. ${next.line2}. Abrir a partida',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: ink.withValues(alpha: 0.24))),
          ),
          child: Row(
            children: [
              Text(
                next.big,
                textScaler: TextScaler.noScaling,
                style: AppTypography.mono(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -2.5,
                  height: 36 / 32,
                  color: ink,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next.line1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: line(FontWeight.w600),
                    ),
                    Text(
                      next.line2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: line(FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 22, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// A linha de corte: acima dela, quem passa.
class _CutLine extends StatelessWidget {
  const _CutLine({required this.label, required this.palette});

  final String label;
  final GroupsDeckPalette palette;

  @override
  Widget build(BuildContext context) {
    final rule = Container(height: 2, color: palette.win);
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          SizedBox(width: 18, child: rule),
          const SizedBox(width: 8),
          Icon(Icons.arrow_upward_rounded, size: 15, color: palette.win),
          const SizedBox(width: 5),
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width - 76,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 18 / 13,
                    color: palette.win,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: rule),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.section,
    required this.shortNames,
    required this.athleteTeamIds,
    required this.palette,
    required this.onOpenMatch,
    required this.now,
  });

  final GroupsDeckSection section;
  final Map<String, String> shortNames;
  final Set<String> athleteTeamIds;
  final GroupsDeckPalette palette;
  final ValueChanged<String> onOpenMatch;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              height: 32,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        section.title,
                        style: AppTypography.soraRegular(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 24 / 17,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    section.trailing,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final (index, match) in section.matches.indexed)
            _MatchRow(
              match: match,
              first: index == 0,
              shortNames: shortNames,
              athleteTeamIds: athleteTeamIds,
              palette: palette,
              onTap: () => onOpenMatch(match.id),
              now: now,
            ),
        ],
      ),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({
    required this.match,
    required this.first,
    required this.shortNames,
    required this.athleteTeamIds,
    required this.palette,
    required this.onTap,
    required this.now,
  });

  final TournamentMatch match;
  final bool first;
  final Map<String, String> shortNames;
  final Set<String> athleteTeamIds;
  final GroupsDeckPalette palette;
  final VoidCallback onTap;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final live = match.isInProgress;
    final done = match.isCompleted;
    final nameA = _nameOf(match.teamAId, match.teamADescription, shortNames);
    final nameB = _nameOf(match.teamBId, match.teamBDescription, shortNames);
    final court = matchCourtLabelForCard(match);
    final sets = done ? matchClosedDisplaySets(match) : const [];
    final liveScore = live ? matchLiveSideScore(match, sideA: true) : null;
    final clock = groupsDeckClock(match.scheduleTime);
    final note = groupsDeckClockNote(match.scheduleTime, now: now);
    final winner = match.winnerSide;
    // Resultado lançado sem sets (desistência, por exemplo): a linha diz que
    // não há placar, em vez de ficar muda.
    final noScore = done && sets.isEmpty;

    TextStyle number(Color color) => AppTypography.mono(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 20 / 15,
          color: color,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    Widget side({required bool sideA}) {
      final won = winner == (sideA ? 'A' : 'B');
      final mine = _isMine(sideA ? match.teamAId : match.teamBId);
      return SizedBox(
        height: 22,
        child: Row(
          children: [
            Expanded(
              child: Text(
                sideA ? nameA : nameB,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: won || mine
                      ? FontWeight.w700
                      : (done ? FontWeight.w500 : FontWeight.w600),
                  letterSpacing: -0.4,
                  height: 20 / 15,
                  color: mine
                      ? palette.brandText
                      : (done && !won ? palette.muted : palette.ink),
                ),
              ),
            ),
            if (liveScore != null)
              SizedBox(
                width: 30,
                child: Text(
                  '${sideA ? liveScore.mine : liveScore.theirs}',
                  textAlign: TextAlign.right,
                  textScaler: TextScaler.noScaling,
                  style: number(palette.live),
                ),
              ),
            for (final set in sets)
              SizedBox(
                width: 26,
                child: Text(
                  '${sideA ? set.a : set.b}',
                  textAlign: TextAlign.right,
                  textScaler: TextScaler.noScaling,
                  style: number(
                    (sideA ? set.a > set.b : set.b > set.a)
                        ? palette.ink
                        : palette.muted,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final String spoken;
    if (live) {
      spoken = 'ao vivo, ${liveScore?.mine ?? 0} a ${liveScore?.theirs ?? 0}';
    } else if (done) {
      spoken = 'venceu ${winner == 'B' ? nameB : nameA}, '
          '${noScore ? 'sem placar' : [
              for (final s in sets) '${s.a} a ${s.b}'
            ].join(', ')}';
    } else {
      spoken = clock.isEmpty ? 'sem horário' : 'previsto $clock';
    }

    return GroupsDeckPressable(
      onTap: onTap,
      highlight: palette.pressed,
      semanticLabel: 'Jogo ${match.matchNumber}'
          '${court.isEmpty ? '' : ', $court'}, '
          '$nameA contra $nameB, $spoken',
      child: Container(
        color: live ? palette.raised : null,
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${match.matchNumber}',
                    textScaler: TextScaler.noScaling,
                    style: number(done ? palette.muted : palette.ink),
                  ),
                  Text(
                    live ? 'Ao vivo' : court,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      height: 18 / 13,
                      color: live
                          ? palette.live
                          : (done ? palette.muted : palette.soft),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 62),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: first || live
                          ? palette.hairline.withValues(alpha: 0)
                          : palette.hairline,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [side(sideA: true), side(sideA: false)],
                      ),
                    ),
                    if (noScore) ...[
                      const SizedBox(width: 8),
                      Text(
                        'sem placar',
                        style: AppTypography.soraRegular(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.3,
                          height: 18 / 13,
                          color: palette.muted,
                        ),
                      ),
                    ],
                    if (!live && !done) ...[
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (clock.isNotEmpty)
                            Text(
                              clock,
                              textScaler: TextScaler.noScaling,
                              style: AppTypography.mono(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                height: 22 / 18,
                                color: _isMine(match.teamAId) ||
                                        _isMine(match.teamBId)
                                    ? palette.brandText
                                    : palette.ink,
                              ),
                            ),
                          Text(
                            note,
                            style: AppTypography.soraRegular(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.3,
                              height: 18 / 13,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isMine(String teamId) => athleteTeamIds.contains(teamId.trim());
}
