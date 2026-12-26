import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_group_view.dart';
import '../../../domain/focus/focus_journey_view.dart';
import '../../../domain/focus/focus_scenarios.dart';
import '../../../domain/focus/focus_views_logic.dart';
import '../../../domain/tournament_match_card_view_model.dart';
import '../focus_palette.dart';
import 'focus_duo.dart';
import 'focus_pass.dart';

/// Um desfecho da rodada e para onde ele leva ("quartas às 14:30 contra…").
typedef FocusScenarioEntry = ({RoundScenario scenario, String? destination});

/// O que a rodada decide: VENCE e PERDE como as duas metades de um cartão.
class FocusScenarioCards extends StatelessWidget {
  const FocusScenarioCards({super.key, required this.entries, this.round});

  final List<FocusScenarioEntry> entries;
  final int? round;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: round == null
          ? 'Em jogo nesta rodada'
          : 'Em jogo na rodada $round',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, entry) in entries.indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: _ScenarioCard(entry: entry)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({required this.entry});

  final FocusScenarioEntry entry;

  @override
  Widget build(BuildContext context) {
    final scenario = entry.scenario;
    final face = focusScenarioFaceOf(scenario, destination: entry.destination);
    final tag = scenario.won ? 'VENCE' : 'PERDE';

    return Semantics(
      container: true,
      label:
          '${scenario.won ? 'Se vencer' : 'Se perder'}: '
          '${[face.title, if (face.detail.isNotEmpty) face.detail].join('. ')}',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 90),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          // A cor afirma a vaga, não o placar: perder e avançar é verde, e sem
          // veredito o cartão fica neutro.
          color: switch (scenario.qualifies) {
            true => FocusPalette.winSurface,
            // Fora das vagas, mas com jogo pela frente: não é o fim da linha.
            false when (entry.destination ?? '').trim().isEmpty =>
              FocusPalette.lossSurface,
            _ => AppColors.surfaceRaised,
          },
          borderRadius: AppRadii.lgAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FocusPassLabel(
              tag,
              color: scenario.won ? AppColors.win : FocusPalette.lossText,
            ),
            const SizedBox(height: 2),
            Text(
              face.title,
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 22 / 16,
                color: AppColors.onSurface,
              ),
            ),
            if (face.detail.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                face.detail,
                style: AppTypography.bodyS.copyWith(
                  height: 1.25,
                  color: FocusPalette.avatarMate,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// O cruzamento que a chave já declara: um confronto por linha, com a colocação
/// melhor à esquerda e as vagas do grupo do atleta em destaque.
class FocusCrossingCard extends StatelessWidget {
  const FocusCrossingCard({
    super.key,
    required this.rows,
    required this.athletePoolId,
  });

  final List<CrossingRow> rows;
  final String athletePoolId;

  /// "1º do Grupo A" → "1º Grupo A".
  static String _compact(String raw) =>
      raw.replaceAll(RegExp(' do ', caseSensitive: false), ' ').trim();

  bool _isMyGroup(String slot) => slot.toLowerCase().endsWith(
    'grupo ${athletePoolId.trim()}'.toLowerCase(),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: AppRadii.lgAll,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, row) in rows.indexed) ...[
                if (index > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: FocusPalette.divider,
                  ),
                // A fase uma vez só; a final e a disputa de 3º, que dividem a
                // rodada, cada uma com a sua.
                if (index == 0 || rows[index - 1].label != row.label) ...[
                  if (index > 0) const SizedBox(height: 14),
                  FocusPassLabel(row.label.toUpperCase()),
                  const SizedBox(height: AppSpacing.xs),
                ],
                _matchup(row),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _matchup(CrossingRow row) {
    final sides = crossingBracketSides(row);
    final left = _compact(sides.left);
    final right = _compact(sides.right);

    Widget slot(String text, TextAlign align) {
      final mine = _isMyGroup(text);
      return Expanded(
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: mine ? FontWeight.w700 : FontWeight.w400,
            height: 1.25,
            color: mine ? AppColors.onSurface : AppColors.onSurfaceMuted,
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: '$left contra $right',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            slot(left, TextAlign.start),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                '×',
                style: AppTypography.mono(
                  fontSize: 14,
                  color: AppColors.onSurfaceMuted,
                ),
              ),
            ),
            slot(right, TextAlign.end),
          ],
        ),
      ),
    );
  }
}

/// Uma partida em quadra agora na categoria.
class FocusLiveRibbon extends StatelessWidget {
  const FocusLiveRibbon({
    super.key,
    required this.nameA,
    required this.nameB,
    required this.playersA,
    required this.playersB,
    required this.place,
    required this.score,
  });

  final String nameA;
  final String nameB;
  final List<TournamentMatchCardPlayerViewModel> playersA;
  final List<TournamentMatchCardPlayerViewModel> playersB;

  /// "Grupo B · Quadra 1".
  final String place;
  final String score;

  @override
  Widget build(BuildContext context) {
    final a = _nameOf(playersA, nameA);
    final b = _nameOf(playersB, nameB);

    return Semantics(
      container: true,
      label: [
        '$a contra $b',
        if (score.trim().isNotEmpty) spokenScoreLine(score),
        if (place.trim().isNotEmpty) place,
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          0,
          AppSpacing.screenH,
          6,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: AppRadii.lgAll,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (place.trim().isNotEmpty) ...[
                        FocusPassLabel(place.toUpperCase()),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      _side(playersA, a),
                      const SizedBox(height: AppSpacing.sm),
                      _side(playersB, b),
                    ],
                  ),
                ),
                if (score.trim().isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.md),
                  // Em games o placar traz sets, games e pontos: quebra em vez
                  // de espremer os nomes.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: Text(
                      score,
                      textAlign: TextAlign.end,
                      style: AppTypography.mono(
                        fontSize: score.length > 7 ? 13 : 20,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _nameOf(
    List<TournamentMatchCardPlayerViewModel> players,
    String name,
  ) => players.length == 2
      ? focusDuoLabel(players, fallback: name).replaceAll('\u00A0', ' ')
      : name;

  Widget _side(List<TournamentMatchCardPlayerViewModel> players, String name) =>
      Row(
        children: [
          FocusDuoAvatars(players: players, size: 24),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                color: AppColors.onSurface,
              ),
            ),
          ),
        ],
      );
}
