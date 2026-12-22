import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../application/ladder_providers.dart';
import '../../domain/ladder.dart';
import '../../domain/ladder_labels.dart';
import '../../domain/ladder_stages.dart';
import 'ladder_ranking_section.dart';
import 'ladder_ui.dart';

/// "Quero jogar": entra na liga em escada que aceita novos atletas.
class LadderJoinCard extends ConsumerStatefulWidget {
  const LadderJoinCard({super.key, required this.ladder});

  final Ladder ladder;

  @override
  ConsumerState<LadderJoinCard> createState() => _LadderJoinCardState();
}

class _LadderJoinCardState extends ConsumerState<LadderJoinCard> {
  String? _divisionId;
  bool _joining = false;

  Future<void> _join(String divisionId) async {
    setState(() => _joining = true);
    final feedback = await ref
        .read(ladderActionsProvider)
        .join(ladderId: widget.ladder.id, divisionId: divisionId);
    if (!mounted) return;
    setState(() => _joining = false);
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
  }

  @override
  Widget build(BuildContext context) {
    final divisions = widget.ladder.divisions;
    final divisionId = _divisionId ??
        (divisions.length == 1 ? divisions.single.id : null);
    return LadderSectionCard(
      title: 'Quer jogar?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LadderNote(
            'Esta liga aceita novos atletas. Quem entra começa no fim da '
            'lista e ganha um grupo quando a próxima rodada começar.',
          ),
          if (divisions.length > 1) ...[
            const SizedBox(height: AppSpacing.md),
            LadderChoiceChips<String?>(
              options: [for (final d in divisions) d.id],
              selected: divisionId,
              labelOf: (id) => widget.ladder.divisionById(id ?? '')?.label ?? '',
              onSelected: (id) => setState(() => _divisionId = id),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            key: const Key('ladder-join'),
            onPressed: divisionId == null || _joining
                ? null
                : () => _join(divisionId),
            child: Text(_joining ? 'Entrando…' : 'Entrar na liga'),
          ),
        ],
      ),
    );
  }
}

/// As etapas da liga: uma por rodada, em rolagem lateral que já abre na
/// rodada em andamento.
class LadderStagesCard extends StatefulWidget {
  const LadderStagesCard({super.key, required this.ladder});

  final Ladder ladder;

  @override
  State<LadderStagesCard> createState() => _LadderStagesCardState();
}

class _LadderStagesCardState extends State<LadderStagesCard> {
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    final current = ladderStages(widget.ladder)
        .indexWhere((s) => s.state == LadderStageState.current);
    _scroll = ScrollController(
      initialScrollOffset:
          current <= 0 ? 0 : current * (_StageTile.width + AppSpacing.sm),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stages = ladderStages(widget.ladder);
    if (stages.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: LadderSectionCard(
        eyebrow: 'Liga em escada',
        title: 'Etapas',
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final stage in stages) ...[
                _StageTile(stage: stage),
                const SizedBox(width: AppSpacing.sm),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({required this.stage});

  static const double width = 144;

  final LadderStage stage;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final current = stage.state == LadderStageState.current;
    final muted = AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted);
    return Container(
      width: width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: AppRadii.mdAll,
        border: Border.all(
          color: current
              ? colors.brand
              : colors.onSurfaceMuted.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rodada ${stage.round}',
              style: AppTypography.labelL.copyWith(color: colors.onSurface)),
          const SizedBox(height: 2),
          Text(ladderWindowLabel(stage.window), style: muted),
          Text(ladderStageStateLabel(stage.state),
              style: current ? muted.copyWith(color: colors.brandText) : muted),
        ],
      ),
    );
  }
}

/// Descrição e organização da liga; some quando não há nada a dizer.
class LadderAboutCard extends StatelessWidget {
  const LadderAboutCard({super.key, required this.ladder});

  final Ladder ladder;

  @override
  Widget build(BuildContext context) {
    final description = ladder.description;
    final organization = ladder.organizationName;
    if (description == null && organization == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: LadderSectionCard(
        title: 'Sobre a liga',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (description != null)
              Text(
                description,
                style: AppTypography.bodyM
                    .copyWith(color: context.themeColors.onSurface),
              ),
            if (description != null && organization != null)
              const SizedBox(height: AppSpacing.sm),
            if (organization != null) LadderNote('Organização: $organization'),
          ],
        ),
      ),
    );
  }
}
