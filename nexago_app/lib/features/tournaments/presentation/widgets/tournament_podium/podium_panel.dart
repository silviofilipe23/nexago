import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_panel_campaign.dart';
import 'podium_panel_header.dart';
import 'podium_panel_links.dart';
import 'podium_panel_people.dart';
import 'podium_panel_score.dart';

/// O painel sob o palco: conta a história do degrau aceso.
///
/// Não rola sozinho: a página o põe dentro da rolagem dela. Cada bloco só
/// aparece quando há dado, e cada atalho só quando há para onde ir.
class PodiumPanel extends StatelessWidget {
  const PodiumPanel({
    super.key,
    required this.category,
    required this.selectedPlace,
    required this.accent,
    required this.onAccent,
    this.onOpenFinal,
    this.onOpenStage,
    this.onOpenAward,
    this.onOpenTeamProfile,
    this.onOpenBracket,
  });

  /// [selectedPlace] do painel de quem jogou e ficou fora do pódio.
  static const int outsiderPlace = 4;

  /// Tamanho de equipe a partir do qual as finalistas ficam separadas.
  static const int _separateTeamsFrom = 3;

  final PodiumCategoryView category;

  /// 1 a 3, ou [outsiderPlace].
  final int selectedPlace;

  /// Cor da medalha do degrau: pinta a fase decisiva da campanha.
  final Color accent;

  /// Tinta legível sobre [accent].
  final Color onAccent;

  final VoidCallback? onOpenFinal;
  final ValueChanged<PodiumCampaignStageView>? onOpenStage;
  final VoidCallback? onOpenAward;
  final ValueChanged<String>? onOpenTeamProfile;
  final VoidCallback? onOpenBracket;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.xl,
        AppSpacing.screenH,
        AppSpacing.xl,
      ),
      child: _PanelEntrance(
        contentKey: ValueKey((category.categoryId, selectedPlace)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: _blocks(),
        ),
      ),
    );
  }

  List<Widget> _blocks() {
    if (category.stage != PodiumCategoryStage.decided) return _pendingBlocks();
    final outsider = category.outsider;
    if (selectedPlace == outsiderPlace && outsider != null) {
      return _outsiderBlocks(outsider);
    }
    final step = category.stepAt(selectedPlace);
    return step == null ? _footer() : _stepBlocks(step);
  }

  List<Widget> _stepBlocks(PodiumStepView step) {
    final score = step.showsFinalScore ? category.finalScore : null;
    final campaign = step.campaign;
    final award = category.award;
    return [
      PodiumPanelHeader(
        title: step.panelTitle,
        subtitle: step.panelSubtitle,
        prizeLabel: step.prizeLabel,
      ),
      if (score != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: PodiumFinalScore(score: score, onTap: onOpenFinal),
        ),
      if (campaign != null) _campaign(campaign),
      if (step.athletes.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: PodiumAthleteGrid(athletes: step.athletes),
        ),
      if (award != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: PodiumAwardRow(award: award, onTap: onOpenAward),
        ),
      ..._footer(step: step),
    ];
  }

  List<Widget> _outsiderBlocks(PodiumOutsiderView outsider) {
    final campaign = outsider.campaign;
    return [
      PodiumPanelHeader(
        title: outsider.panelTitle,
        subtitle: outsider.panelSubtitle,
      ),
      if (campaign != null) _campaign(campaign),
      ..._footer(),
    ];
  }

  List<Widget> _pendingBlocks() {
    final title = category.pendingPanelTitle.trim();
    final groups = _finalistGroups();
    return [
      if (title.isNotEmpty) PodiumPanelHeader(title: title),
      for (final (index, athletes) in groups.indexed)
        Padding(
          padding: EdgeInsets.only(top: _finalistGap(index, title)),
          child: PodiumAthleteGrid(athletes: athletes),
        ),
      ..._footer(),
    ];
  }

  /// Duplas e individual cabem numa grade só (uma linha por dupla). De três em
  /// diante cada finalista tem a sua, para não misturar as equipes.
  List<List<PodiumAthleteView>> _finalistGroups() {
    final teams = [
      for (final finalist in category.finalists)
        if (finalist.athletes.isNotEmpty) finalist.athletes,
    ];
    if (teams.any((team) => team.length >= _separateTeamsFrom)) return teams;
    final everyone = teams.expand((team) => team).toList(growable: false);
    return everyone.isEmpty ? const [] : [everyone];
  }

  static double _finalistGap(int index, String title) {
    if (index > 0) return AppSpacing.xxl;
    return title.isEmpty ? 0 : AppSpacing.lg;
  }

  Widget _campaign(PodiumCampaignView campaign) {
    if (campaign.stages.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: PodiumCampaignSteps(
        campaign: campaign,
        accent: accent,
        onAccent: onAccent,
        onOpenStage: onOpenStage,
      ),
    );
  }

  /// Atalhos e recado do formato: o fim de todo painel.
  List<Widget> _footer({PodiumStepView? step}) {
    final openProfile = onOpenTeamProfile;
    final teamId = step?.profileTeamId;
    final profileLabel = step?.profileLabel;
    final note = category.note?.trim() ?? '';
    final links = [
      if (openProfile != null && teamId != null && profileLabel != null)
        PodiumLink(label: profileLabel, onTap: () => openProfile(teamId)),
      if (onOpenBracket case final openBracket?)
        PodiumLink(label: 'Chave da categoria', onTap: openBracket),
    ];
    return [
      if (links.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: PodiumLinks(links: links),
        ),
      if (note.isNotEmpty) PodiumPanelNote(text: note),
    ];
  }
}

/// Troca de degrau ou de categoria: o conteúdo novo sobe um pouco e aparece.
/// O antigo sai na hora, para dois painéis de alturas diferentes nunca se
/// misturarem na tela.
class _PanelEntrance extends StatelessWidget {
  const _PanelEntrance({required this.contentKey, required this.child});

  static const double _rise = 10;

  final Key contentKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: contentKey, child: child);
    if (MediaQuery.disableAnimationsOf(context)) return content;
    return AnimatedSwitcher(
      duration: AppMotion.base,
      switchInCurve: AppMotion.curve,
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      transitionBuilder: (child, animation) => AnimatedBuilder(
        animation: animation,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, (1 - animation.value) * _rise),
          child: child,
        ),
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: content,
    );
  }
}
