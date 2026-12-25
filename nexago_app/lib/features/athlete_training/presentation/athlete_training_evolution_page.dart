import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/application/professor_evaluations_providers.dart';
import '../../professor_mode/domain/professor_evaluations.dart';
import '../../professor_mode/presentation/widgets/professor_students_widgets.dart';
import '../domain/training_evolution.dart';
import 'training_shell_page.dart';
import 'widgets/evolution/evolution_frequency_strip.dart';
import 'widgets/evolution/evolution_fundamental_sheet.dart';
import 'widgets/evolution/evolution_hero.dart';
import 'widgets/evolution/evolution_notes.dart';
import 'widgets/evolution/evolution_selector.dart';

/// T8 · Minha evolução — o radar dos fundamentos da avaliação escolhida
/// (`professorEvaluations` enviadas), a frequência e o que o professor
/// escreveu.
class AthleteTrainingEvolutionPage extends ConsumerStatefulWidget {
  const AthleteTrainingEvolutionPage({super.key});

  @override
  ConsumerState<AthleteTrainingEvolutionPage> createState() =>
      _AthleteTrainingEvolutionPageState();
}

class _AthleteTrainingEvolutionPageState
    extends ConsumerState<AthleteTrainingEvolutionPage> {
  final _scroll = ScrollController();
  final _radarKey = GlobalKey();

  /// `null` até o atleta escolher: vale a mais recente.
  String? _selectedId;
  String? _openFundamental;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(ProfessorEvaluation e, String currentId) {
    if (e.id == (_selectedId ?? currentId)) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedId = e.id);
  }

  Future<void> _open(
    ProfessorEvaluation evaluation,
    EvolutionFundamental fundamental,
    List<ProfessorEvaluation> all,
  ) async {
    if (_openFundamental != null) return;
    setState(() => _openFundamental = fundamental.key);
    final offset = _scroll.offset;
    final radar = _radarKey.currentContext;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.slow;
    // Radar no topo: a folha sobe por baixo e o vértice continua à vista.
    if (radar != null) {
      Scrollable.ensureVisible(
        radar,
        duration: duration,
        curve: AppMotion.curve,
      );
    }
    await showEvolutionFundamentalSheet(
      context,
      evaluation: evaluation,
      fundamental: fundamental,
      all: all,
    );
    if (!mounted) return;
    setState(() => _openFundamental = null);
    if (!_scroll.hasClients) return;
    if (duration == Duration.zero) {
      _scroll.jumpTo(offset);
    } else {
      _scroll.animateTo(offset, duration: duration, curve: AppMotion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(receivedEvaluationsProvider);
    final list = async.valueOrNull;
    final selected = list == null || list.isEmpty
        ? null
        : list.firstWhere((e) => e.id == _selectedId, orElse: () => list.first);
    return ProfessorLinksScaffold(
      title: 'Minha evolução',
      subtitle: selected == null
          ? 'AVALIAÇÕES E FREQUÊNCIA'
          : '${evaluationSportLabel(selected.sport)} · '
                  '${selected.professorName}'
              .toUpperCase(),
      // Aba do shell: voltar leva à aba Treinos.
      onBack: () => context.go(AppRoutes.athleteTrainings),
      body: NexaReadableInset(
        builder: (_, inset) => SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            inset,
            0,
            inset,
            trainingShellBottomPadding(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (selected != null)
                Padding(
                  // Os chips do radar chegam mais perto da borda.
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                  child: EvolutionHero(
                    evaluation: selected,
                    openKey: _openFundamental,
                    radarKey: _radarKey,
                    onOpen: (f) => _open(selected, f, list!),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (selected != null)
                      EvolutionSelector(
                        key: const Key('evolution-selector'),
                        evaluations: list!.reversed.toList(),
                        selectedId: selected.id,
                        onSelected: (e) => _select(e, selected.id),
                      )
                    else
                      _placeholder(async),
                    const SizedBox(height: 12),
                    EvolutionFrequencyStrip(period: selected?.period),
                    if (selected != null) EvolutionNotes(evaluation: selected),
                    const SizedBox(height: 24),
                    const _FrequencyFootnote(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// No lugar do radar: carregando, erro ou nenhuma avaliação.
  Widget _placeholder(AsyncValue<List<ProfessorEvaluation>> async) {
    if (async.hasValue) {
      return const ProfessorLinksCard(
        key: Key('training-evolution-empty'),
        child: ProfessorMutedText(
          'Nenhuma avaliação ainda. Quando seu professor avaliar seus '
          'fundamentos no mês, a evolução aparece aqui.',
        ),
      );
    }
    if (async.hasError) {
      return ProfessorRetryCard(
        message: 'Não foi possível carregar suas avaliações.',
        onRetry: () => ref.invalidate(receivedEvaluationsProvider),
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Center(child: CircularProgressIndicator(color: AppColors.brand)),
    );
  }
}

class _FrequencyFootnote extends StatelessWidget {
  const _FrequencyFootnote();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Contam as aulas da arena e as particulares dos últimos 6 meses. '
      'Falta (avisada ou não) zera a sequência.',
      style: AppTypography.bodyS.copyWith(
        fontSize: 11.5,
        height: 1.45,
        color: context.themeColors.onSurfaceMuted,
      ),
    );
  }
}
