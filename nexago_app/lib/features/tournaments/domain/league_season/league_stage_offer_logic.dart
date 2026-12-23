/// O bloco de inscrição da etapa aberta, a partir do que o Pôster do torneio
/// já decidiu.
library;

import '../discovery_spotlight_format.dart' show blankToNull;
import '../discovery_spotlight_models.dart' show SpotlightTone;
import '../tournament_poster_models.dart';
import '../tournament_poster_registration.dart';
import 'league_season_view.dart';

const String _captionLead = 'por ';

/// Sem o que oferecer: o botão leva ao detalhe do torneio.
const LeagueStageAction openStageAction = LeagueStageAction(
  kind: LeagueStageActionKind.openTournament,
  label: 'Ver a etapa',
);

/// [poster] montado com a categoria de quem olha marcada
/// (`selectedCategoryId: categoryId`).
LeagueStageOfferView buildLeagueStageOffer({
  required TournamentPosterView poster,
  required String categoryId,
  required String stageLabel,
}) {
  final category = poster.categories
      .where((c) => c.id == categoryId)
      .firstOrNull;
  final status = poster.myStatus;
  return LeagueStageOfferView(
    category: category == null ? null : _categoryOf(category, poster),
    myStatus: status?.title,
    myStatusTone: status?.tone ?? SpotlightTone.win,
    action: _actionOf(poster, stageLabel),
  );
}

LeagueStageAction _actionOf(TournamentPosterView poster, String stageLabel) {
  final action = poster.action;
  final categoryId = action.categoryId;
  switch (action.kind) {
    case PosterActionKind.continueRegistration:
      return LeagueStageAction(
        kind: LeagueStageActionKind.continueRegistration,
        label: 'Continuar inscrição',
        categoryId: categoryId,
      );
    case PosterActionKind.register when categoryId != null:
      return LeagueStageAction(
        kind: LeagueStageActionKind.register,
        label: 'Inscrever-se na $stageLabel',
        categoryId: categoryId,
      );
    case PosterActionKind.waitlist:
      return LeagueStageAction(
        kind: LeagueStageActionKind.waitlist,
        label: 'Entrar na fila da $stageLabel',
        categoryId: categoryId,
      );
    case PosterActionKind.focus || PosterActionKind.review:
      return openStageAction;
    // `register` sem categoria é "escolha uma": não é inscrição na dele.
    case PosterActionKind.register || PosterActionKind.none:
      final status = poster.myStatus;
      if (status == null) return openStageAction;
      return LeagueStageAction(
        kind: LeagueStageActionKind.viewRegistration,
        label: 'Ver minha inscrição',
        categoryId: status.categoryId,
      );
  }
}

LeagueStageCategoryOffer _categoryOf(
  PosterCategory category,
  TournamentPosterView poster,
) {
  final counter = category.spotsCounter;
  final left = category.total - category.enrolled;
  return LeagueStageCategoryOffer(
    categoryName: category.name,
    priceLabel: category.priceLabel,
    priceCaption: category.priceCaption,
    deadlineLabel: posterRegistrationDeadline(poster.capacity),
    spotsLabel: left > 1 ? 'Sobram $left vagas' : category.spotsLabel,
    spotsCounter: counter == null ? null : '$counter ${_unitOf(category)}',
    enrolled: category.enrolled,
    total: category.total,
    tone: category.spotsTone,
    blockedMessage: category.blockedMessage,
  );
}

/// "duplas", do "por dupla" do preço; categoria gratuita não tem essa legenda,
/// e aí quem diz é a composição ("Quarteto feminino · Grupos").
String _unitOf(PosterCategory category) {
  final caption = blankToNull(category.priceCaption);
  if (caption != null) return '${caption.replaceFirst(_captionLead, '')}s';
  return switch (category.kindLine.split(' ').first) {
    'Individual' => 'atletas',
    'Trio' || 'Quarteto' || 'Quinteto' => 'equipes',
    _ => 'duplas',
  };
}
