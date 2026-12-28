import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../tournaments/domain/tournament_match_card_row.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../../../../tournaments/presentation/widgets/follow_match_button.dart';
import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_parts.dart';

/// Partida seguida: o placar do set grande ou, agendada, a hora.
class HomePileShelfMatchTile extends StatelessWidget {
  const HomePileShelfMatchTile({super.key, required this.match});

  final HomePileShelfMatch match;

  void _open(BuildContext context) => context.pushNamed(
    AppRouteNames.athleteMatchDetail,
    pathParameters: {'matchId': match.followed.matchId},
    queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
  );

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    final row = buildTournamentMatchRow(viewModel: match.viewModel);
    final a = homePileShelfSideName(row.sideA);
    final b = homePileShelfSideName(row.sideB);
    final live = match.isLive;
    final when = homePileShelfMatchWhen(match.viewModel.match);
    final set = homePileShelfSetLabel(match.viewModel.match);
    return HomePileShelfCard(
      tapKey: Key('athlete-home-followed-${match.followed.matchId}'),
      semanticsLabel: live
          ? 'Ao vivo${set.isEmpty ? '' : ', $set'}. $a ${row.sideA.score}, '
                '$b ${row.sideB.score}. ${match.tournamentName}'
          : '${when.day} ${when.time}. $a contra $b. ${match.tournamentName}',
      onTap: () => _open(context),
      corner: UnfollowMatchButton(
        followed: match.followed,
        color: live ? HomePileShelfPhotoInk.soft : tones.muted,
      ),
      background: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: live ? _liveColors : tones.plainCard,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => live
            ? _LiveBody(
                height: box.maxHeight,
                match: match,
                row: row,
                setLabel: set,
              )
            : _ScheduledBody(
                height: box.maxHeight,
                match: match,
                a: a,
                b: b,
                when: when,
              ),
      ),
    );
  }

  static final List<Color> _liveColors = [
    Color.alphaBlend(
      AppColors.live.withValues(alpha: 0.2),
      AppColors.surfaceCard,
    ),
    Color.alphaBlend(
      AppColors.live.withValues(alpha: 0.05),
      AppColors.surfaceCard,
    ),
  ];
}

/// Espaço que o botão do canto cobre na linha de cima.
const double _cornerWidth = 34;

class _LiveBody extends StatelessWidget {
  const _LiveBody({
    required this.match,
    required this.height,
    required this.row,
    required this.setLabel,
  });

  final HomePileShelfMatch match;
  final double height;
  final TournamentMatchRow row;
  final String setLabel;

  static final Color _soft = Color.lerp(AppColors.live, AppColors.white, 0.78)!;

  @override
  Widget build(BuildContext context) {
    final behind = !row.sideA.leading && row.sideB.leading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: _cornerWidth),
          child: Row(
            children: [
              const HomePileShelfLiveDot(size: 8),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  setLabel.isEmpty ? 'Ao vivo' : 'Ao vivo, $setLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: homePileShelfText(
                    13,
                    weight: FontWeight.w700,
                    line: 18,
                    color: HomePileShelfPhotoInk.strong,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _ScoreLine(
            side: row.sideA,
            color: behind ? _soft : HomePileShelfPhotoInk.strong,
          ),
        ),
        Container(
          height: 1.5,
          margin: const EdgeInsets.symmetric(vertical: 4),
          color: AppColors.white.withValues(alpha: 0.2),
        ),
        Expanded(
          child: _ScoreLine(
            side: row.sideB,
            color: behind ? HomePileShelfPhotoInk.strong : _soft,
          ),
        ),
        const SizedBox(height: 10),
        _MatchFooter(
          match: match,
          height: height,
          title: HomePileShelfPhotoInk.strong,
          support: _soft,
        ),
      ],
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({required this.side, required this.color});

  final TournamentMatchRowSide side;
  final Color color;

  static const double _maxDigits = 74;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final digits = (box.maxHeight * 0.96).clamp(24.0, _maxDigits);
      return Row(
        children: [
          Expanded(
            child: Text(
              homePileShelfSideName(side),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: homePileShelfText(
                17,
                weight: FontWeight.w700,
                line: 21,
                tracking: -0.03,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Do tamanho da linha, e não da fonte do sistema: já é o maior que
          // cabe.
          Text(
            side.score,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: homePileShelfText(
              digits,
              weight: FontWeight.w800,
              line: digits,
              tracking: -0.06,
              color: color,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      );
    },
  );
}

class _ScheduledBody extends StatelessWidget {
  const _ScheduledBody({
    required this.match,
    required this.height,
    required this.a,
    required this.b,
    required this.when,
  });

  final HomePileShelfMatch match;
  final double height;
  final String a;
  final String b;
  final ({String day, String time}) when;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    final court = matchCourtLabelForCard(match.viewModel.match);
    Widget team(String name) => Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: homePileShelfText(
        17,
        weight: FontWeight.w700,
        line: 23,
        tracking: -0.03,
        color: tones.ink,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: _cornerWidth),
          child: Text(
            [when.day, court].where((p) => p.isNotEmpty).join(', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homePileShelfText(
              13,
              weight: FontWeight.w700,
              line: 18,
              color: tones.muted,
            ),
          ),
        ),
        Expanded(
          child: when.time.isEmpty
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    when.time,
                    textScaler: TextScaler.noScaling,
                    style: homePileShelfText(
                      66,
                      weight: FontWeight.w800,
                      line: 66,
                      tracking: -0.06,
                      color: tones.ink,
                    ),
                  ),
                ),
        ),
        team(a),
        team(b),
        const SizedBox(height: 10),
        _MatchFooter(
          match: match,
          height: height,
          title: tones.ink,
          support: tones.muted,
        ),
      ],
    );
  }
}

class _MatchFooter extends StatelessWidget {
  const _MatchFooter({
    required this.match,
    required this.height,
    required this.title,
    required this.support,
  });

  final HomePileShelfMatch match;

  /// Altura do miolo do cartão inteiro.
  final double height;
  final Color title;
  final Color support;

  /// Altura do miolo (na letra normal) em que o esporte já não cabe.
  static const double _tightHeight = 130;

  @override
  Widget build(BuildContext context) {
    final isTight =
        height < MediaQuery.textScalerOf(context).scale(_tightHeight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (match.tournamentName.isNotEmpty)
          Text(
            match.tournamentName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homePileShelfText(
              16,
              weight: FontWeight.w700,
              line: 22,
              color: title,
            ),
          ),
        if (match.sportLabel.isNotEmpty && !isTight)
          Text(
            match.sportLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homePileShelfText(
              13,
              weight: FontWeight.w500,
              line: 18,
              color: support,
            ),
          ),
      ],
    );
  }
}
