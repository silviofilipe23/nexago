import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_home_dashboard_logic.dart';
import 'athlete_home_surface.dart';

/// Altura das barras do gráfico de jogos.
const double _barsHeight = 80;

/// Barra de mês sem jogo: um risco, para o mês não sumir do eixo.
const double _emptyBarHeight = 4;

/// "Sua evolução" da Início: jogos e vitórias dos últimos 12 meses (números
/// grandes e uma barra por mês, a parte laranja são as vitórias) e, embaixo,
/// os Desafios e o cashback. Sem partidas no histórico, sobram os dois.
class AthleteHomeEvolutionChart extends StatelessWidget {
  const AthleteHomeEvolutionChart({
    super.key,
    required this.series,
    required this.xpCurrent,
    required this.xpGoal,
    required this.onChallengesTap,
    this.cashbackCents,
    this.onCashbackTap,
  });

  /// `null` quando o atleta ainda não tem partida: sem números nem barras.
  final AthleteEvolutionSeries? series;
  final int xpCurrent;
  final int xpGoal;
  final VoidCallback onChallengesTap;

  /// Saldo do cashback; `null` com o recurso desligado ou sem saldo.
  final int? cashbackCents;
  final VoidCallback? onCashbackTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final series = this.series;
    final cashback = cashbackCents;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AthleteHomeSectionTitle(
          title: 'Sua evolução',
          note: series == null ? null : 'últimos 12 meses',
        ),
        const SizedBox(height: 12),
        Container(
          key: const Key('athlete-home-evolution'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (series != null) ...[
                _Totals(series: series),
                const SizedBox(height: 16),
                _Bars(series: series),
                const SizedBox(height: 18),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ChallengesTile(
                      current: xpCurrent,
                      goal: xpGoal,
                      onTap: onChallengesTap,
                    ),
                  ),
                  if (cashback != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _CashbackTile(
                        cents: cashback,
                        onTap: onCashbackTap,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.series});

  final AthleteEvolutionSeries series;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget stat(String value, String label, Color color) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTypography.soraRegular(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
                height: 34 / 30,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTypography.ui(
                fontSize: 12,
                color: colors.onSurfaceMuted,
              ),
            ),
          ],
        );
    return Row(
      children: [
        stat('${evolutionTotalGames(series)}', 'jogos', colors.onSurface),
        const SizedBox(width: 24),
        stat('${evolutionTotalWins(series)}', 'vitórias', colors.brandText),
      ],
    );
  }
}

/// Uma barra por mês: a altura é o número de jogos, a parte laranja de baixo
/// são as vitórias.
class _Bars extends StatelessWidget {
  const _Bars({required this.series});

  final AthleteEvolutionSeries series;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final games = series.games;
    final maxGames = games.fold<int>(0, (m, g) => g > m ? g : m);
    final track = colors.onSurface.withValues(alpha: 0.12);

    Widget columnFor(int i, Widget child) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 3, right: 3),
            child: child,
          ),
        );

    return ExcludeSemantics(
      child: Column(
        children: [
          SizedBox(
            height: _barsHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < games.length; i++)
                  columnFor(
                    i,
                    _Bar(
                      height: maxGames == 0 || games[i] == 0
                          ? _emptyBarHeight
                          : _barsHeight * games[i] / maxGames,
                      winFraction: series.winRatePct[i] / 100,
                      track: track,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < series.monthLabels.length; i++)
                columnFor(
                  i,
                  Text(
                    series.monthLabels[i].characters.first.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: AppTypography.ui(
                      fontSize: 10,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.height,
    required this.winFraction,
    required this.track,
  });

  final double height;
  final double winFraction;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final wins = height * winFraction.clamp(0, 1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Expanded(child: ColoredBox(color: track)),
            SizedBox(
              height: wins,
              child: const ColoredBox(
                color: AppColors.brand,
                child: SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.onTap, required this.children, super.key});

  final VoidCallback? onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: Color.alphaBlend(
        colors.onSurface.withValues(alpha: 0.04),
        colors.surfaceRaised,
      ),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}

TextStyle _tileLabel(BuildContext context) => AppTypography.ui(
      fontSize: 12,
      color: context.themeColors.onSurfaceMuted,
    );

TextStyle _tileValue(Color color) => AppTypography.soraRegular(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      height: 24 / 18,
      color: color,
    );

class _ChallengesTile extends StatelessWidget {
  const _ChallengesTile({
    required this.current,
    required this.goal,
    required this.onTap,
  });

  final int current;
  final int goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final progress = goal <= 0 ? 0.0 : (current / goal).clamp(0.0, 1.0);
    return Semantics(
      button: true,
      label: 'Desafios: $current de $goal XP. Ver seus Desafios',
      excludeSemantics: true,
      child: _Tile(
        key: const Key('athlete-home-challenges'),
        onTap: onTap,
        children: [
          Text('Desafios', style: _tileLabel(context)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: '$current',
              children: [
                TextSpan(
                  text: '/$goal XP',
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
            style: _tileValue(colors.onSurface),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              color: AppColors.brand,
              backgroundColor: colors.onSurface.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _CashbackTile extends StatelessWidget {
  const _CashbackTile({required this.cents, required this.onTap});

  final int cents;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return _Tile(
      key: const Key('athlete-home-cashback'),
      onTap: onTap,
      children: [
        Text('Cashback', style: _tileLabel(context)),
        const SizedBox(height: 2),
        Text(
          formatBRLFromCents(cents),
          style: _tileValue(colors.readableTone(AppColors.win)),
        ),
        const SizedBox(height: 6),
        Text('usar na próxima', style: _tileLabel(context)),
      ],
    );
  }
}
