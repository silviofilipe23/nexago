import 'package:nexago_app/features/tournaments/domain/focus/campaign_share_data.dart';
import 'package:nexago_app/features/tournaments/domain/focus/campaign_story.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';

import 'podium_panel_test_support.dart';

/// Apoio dos testes da tela montada: as categorias de exemplo do painel com o
/// story do atleta, que o painel sozinho não usa.

const viewerStory = CampaignStoryData(
  campaign: CampaignShareData(
    placement: CampaignPlacement.runnerUp,
    categoryLine: 'Feminino Iniciante',
    teamName: 'Bia Rocha e Lu Prado',
    players: [
      CampaignPlayer(initial: 'B'),
      CampaignPlayer(initial: 'L'),
    ],
    wins: 3,
    losses: 2,
    setsWon: 5,
    setsLost: 4,
    winRateLabel: null,
    rows: [],
    tournamentName: 'Open de Verão Areia Viva',
    locationName: null,
    dateRangeLabel: null,
  ),
  people: [],
);

PodiumCategoryView withStory(PodiumCategoryView c) => PodiumCategoryView(
  categoryId: c.categoryId,
  categoryName: c.categoryName,
  stage: c.stage,
  railStatus: c.railStatus,
  action: c.action,
  isViewerHighlighted: c.isViewerHighlighted,
  isIndividual: c.isIndividual,
  steps: c.steps,
  finalists: c.finalists,
  pendingTitle: c.pendingTitle,
  pendingMessage: c.pendingMessage,
  pendingPanelTitle: c.pendingPanelTitle,
  finalScore: c.finalScore,
  outsider: c.outsider,
  award: c.award,
  note: c.note,
  viewerStory: viewerStory,
  initialPlace: c.initialPlace,
);

final femWithStory = withStory(femCategory);
final quartetoWithStory = withStory(quartetoCategory);

PodiumScreenView screenView({
  List<PodiumCategoryView>? categories,
  String initial = 'fem',
}) => PodiumScreenView(
  tournamentName: 'Open de Verão Areia Viva',
  categories:
      categories ??
      [
        femWithStory,
        mascCategory,
        mistoCategory,
        quartetoWithStory,
        rainhaCategory,
      ],
  initialCategoryId: initial,
);
