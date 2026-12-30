import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/layout/nexa_shell_scaffold.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../professor_mode/application/professor_evaluations_providers.dart';
import '../../professor_mode/domain/professor_evaluations.dart';
import 'training_shell_page.dart';
import 'widgets/evolution_pile/evolution_face_down.dart';
import 'widgets/evolution_pile/evolution_frequency.dart';
import 'widgets/evolution_pile/evolution_header.dart';
import 'widgets/evolution_pile/evolution_look.dart';
import 'widgets/evolution_pile/evolution_stage.dart';

/// T8 · Minha evolução, no desenho "Treino do mês": os fundamentos da
/// avaliação do mês (`professorEvaluations` enviadas) numa pilha de cartas, a
/// do foco do professor na frente, com a frequência no pé.
class AthleteTrainingEvolutionPage extends ConsumerWidget {
  const AthleteTrainingEvolutionPage({super.key});

  /// No tablet, a mesma pilha do celular, no meio da tela.
  static const double _maxWidth = 460;
  static const double _maxHeight = 860;
  static const double _headerGap = 12;
  static const double _foot = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final safe = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: NexaReadableInset(
          maxWidth: _maxWidth,
          builder: (context, inset) => LayoutBuilder(
            builder: (context, box) {
              final top = safe.top + _headerGap;
              final bottom = _barHeight(context) + _foot;
              final spare = box.maxHeight - top - bottom - _maxHeight;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  inset + EvolutionLook.margin,
                  top + math.max(0, spare / 2),
                  inset + EvolutionLook.margin,
                  bottom + math.max(0, spare / 2),
                ),
                child: _content(context, ref),
              );
            },
          ),
        ),
      ),
    );
  }

  /// O que a barra das abas cobre.
  static double _barHeight(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return NexaNavRailScope.hasRailOf(context)
        ? bottom
        : math.max(bottom, kTrainingTabBarHeight);
  }

  Widget _content(BuildContext context, WidgetRef ref) {
    // Aba do shell: voltar leva à aba Treinos.
    void back() => context.go(AppRoutes.athleteTrainings);
    final async = ref.watch(receivedEvaluationsProvider);
    final received = async.valueOrNull;
    if (received != null && received.isNotEmpty) {
      return EvolutionStage(received: received, onBack: back);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EvolutionHeader(subtitle: 'Avaliações e frequência', onBack: back),
        const SizedBox(height: 13),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _faceDown(ref, async),
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: EvolutionFrequencyPanel(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// No lugar da pilha: nenhuma avaliação, erro ou carregando.
  Widget _faceDown(WidgetRef ref, AsyncValue<List<ProfessorEvaluation>> async) {
    if (async.hasValue) {
      return const EvolutionFaceDown.empty(
        key: Key('training-evolution-empty'),
      );
    }
    if (async.hasError && !async.isLoading) {
      return EvolutionFaceDown.failed(
        key: const Key('training-evolution-failed'),
        onRetry: () => ref.invalidate(receivedEvaluationsProvider),
      );
    }
    return const EvolutionFaceDown.loading(
      key: Key('training-evolution-loading'),
    );
  }
}
