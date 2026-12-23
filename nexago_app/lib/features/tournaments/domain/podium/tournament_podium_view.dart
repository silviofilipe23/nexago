/// O que a tela de pódio (visual Degraus) desenha, já resolvido: nenhum widget
/// faz conta, escolhe palavra ou decide o que aparece.
library;

import 'package:flutter/foundation.dart';

import '../focus/campaign_story.dart';

/// Como a categoria está.
enum PodiumCategoryStage {
  /// Final decidida: há degraus.
  decided,

  /// As duas finalistas são conhecidas e a final não foi jogada.
  awaitingFinal,

  /// Ainda não dá para dizer quem está na final.
  open,
}

/// A única ação laranja da tela.
enum PodiumActionKind {
  /// O atleta subiu ao pódio: abre o story da campanha.
  sharePodium,

  /// O atleta jogou e não subiu: abre o story da campanha.
  shareCampaign,

  /// Quem só assiste (ou não tem story): abre a chave da categoria.
  openBracket,
}

/// A tela inteira.
@immutable
class PodiumScreenView {
  const PodiumScreenView({
    required this.tournamentName,
    required this.categories,
    required this.initialCategoryId,
  });

  final String tournamentName;

  /// Na ordem em que o torneio oferece as categorias.
  final List<PodiumCategoryView> categories;

  /// Onde a tela abre: a categoria do atleta com melhor colocação, senão a
  /// primeira decidida, senão a primeira. Vazio sem categorias.
  final String initialCategoryId;

  PodiumCategoryView? categoryById(String id) {
    for (final category in categories) {
      if (category.categoryId == id) return category;
    }
    return null;
  }
}

/// Uma categoria: o palco, o painel de cada degrau e a ação do polegar.
@immutable
class PodiumCategoryView {
  const PodiumCategoryView({
    required this.categoryId,
    required this.categoryName,
    required this.stage,
    required this.railStatus,
    required this.action,
    this.isViewerHighlighted = false,
    this.isIndividual = false,
    this.steps = const [],
    this.finalists = const [],
    this.pendingTitle = '',
    this.pendingMessage = '',
    this.pendingPanelTitle = '',
    this.finalScore,
    this.outsider,
    this.award,
    this.note,
    this.viewerStory,
    this.initialPlace = 1,
  });

  final String categoryId;
  final String categoryName;
  final PodiumCategoryStage stage;

  /// Segunda linha do trilho de categorias: "Você, 2º lugar", "Você está na
  /// final", "14 duplas", "Falta a final".
  final String railStatus;

  /// O atleta jogou esta categoria: o trilho dá peso à linha dele.
  final bool isViewerHighlighted;

  /// Rei/Rainha da Praia: cada degrau é UM atleta.
  final bool isIndividual;

  /// Degraus em ordem de colocação (1º, 2º, 3º). Dois quando não houve
  /// disputa de 3º lugar. Vazio fora de [PodiumCategoryStage.decided].
  final List<PodiumStepView> steps;

  /// As duas finalistas em [PodiumCategoryStage.awaitingFinal]; vazio nos
  /// outros casos.
  final List<PodiumFinalistView> finalists;

  /// Frase do palco sem pódio: "Falta jogar a final".
  final String pendingTitle;

  /// "O pódio sobe aqui quando o resultado sair."
  final String pendingMessage;

  /// Título do painel sob o palco sem pódio: "Duas duplas na final", "Duas
  /// equipes na final". Vazio quando não há finalistas para listar.
  final String pendingPanelTitle;

  /// Placar da final. Nulo sem jogo de final (individual, King of the Court)
  /// ou com a final por jogar.
  final PodiumFinalScoreView? finalScore;

  /// A faixa do atleta que jogou e ficou fora do pódio ("4º · Você, com a
  /// Rede Furada"). Nulo quando ele subiu ou não jogou.
  final PodiumOutsiderView? outsider;

  /// Melhor jogador(a) eleito por votação. Nulo sem resultado.
  final PodiumAwardView? award;

  /// Recado do formato sob o painel: "Formato individual: na final, cada finalista joga com um parceiro."
  final String? note;

  /// Story da campanha do atleta nesta categoria. Nulo quando não há o que
  /// compartilhar (não jogou, individual, nenhuma partida encerrada).
  final CampaignStoryData? viewerStory;

  final PodiumActionView action;

  /// Degrau aceso ao abrir: o do atleta quando ele subiu, 4 quando parou na
  /// disputa de 3º ([outsider] selecionável), senão 1.
  final int initialPlace;

  PodiumStepView? stepAt(int place) {
    for (final step in steps) {
      if (step.place == place) return step;
    }
    return null;
  }
}

/// Um degrau e o painel que ele abre.
@immutable
class PodiumStepView {
  const PodiumStepView({
    required this.place,
    required this.teamId,
    required this.nameLines,
    required this.athletes,
    required this.panelTitle,
    required this.panelSubtitle,
    required this.semanticLabel,
    this.isViewer = false,
    this.prizeLabel,
    this.showsFinalScore = false,
    this.campaign,
    this.profileTeamId,
    this.profileLabel,
  });

  /// 1, 2 ou 3.
  final int place;
  final String teamId;

  /// O que vai escrito acima dos avatares: os nomes da dupla, um por linha,
  /// ou o nome da equipe em uma linha só.
  final List<String> nameLines;

  /// Até 4 no palco; o painel lista todos.
  final List<PodiumAthleteView> athletes;

  /// O atleta logado está neste degrau: ganha o selo "Você".
  final bool isViewer;

  /// "Campeãs", "Você foi vice-campeã", "3º lugar".
  final String panelTitle;

  /// "1º entre 12 duplas" ou o nome da equipe.
  final String panelSubtitle;

  /// "R$ 900". Nulo sem prêmio declarado: o painel não escreve "R$ 0".
  final String? prizeLabel;

  /// O placar da final entra no painel do 1º e do 2º.
  final bool showsFinalScore;

  /// Nulo quando não há partida encerrada da equipe para contar.
  final PodiumCampaignView? campaign;

  /// Equipe com perfil no app. Nulo esconde o atalho.
  final String? profileTeamId;

  /// "Perfil da dupla", "Perfil da equipe".
  final String? profileLabel;

  /// "1º lugar, Carol Nunes e Dani Farias".
  final String semanticLabel;
}

/// Um rosto: disco com foto ou iniciais.
@immutable
class PodiumAthleteView {
  const PodiumAthleteView({
    required this.name,
    required this.initials,
    this.photoUrl,
    this.isViewer = false,
  });

  final String name;
  final String initials;
  final String? photoUrl;
  final bool isViewer;
}

/// Uma finalista da categoria com a final por jogar.
@immutable
class PodiumFinalistView {
  const PodiumFinalistView({
    required this.teamId,
    required this.nameLines,
    required this.athletes,
    required this.semanticLabel,
    this.isViewer = false,
    this.profileTeamId,
  });

  final String teamId;
  final List<String> nameLines;
  final List<PodiumAthleteView> athletes;
  final bool isViewer;
  final String? profileTeamId;
  final String semanticLabel;
}

/// O placar da final: duas linhas, parciais e sets.
@immutable
class PodiumFinalScoreView {
  const PodiumFinalScoreView({
    required this.matchId,
    required this.winner,
    required this.loser,
    required this.semanticLabel,
  });

  /// Para abrir a partida.
  final String matchId;
  final PodiumFinalSideView winner;
  final PodiumFinalSideView loser;

  /// "Placar da final: Carol Nunes e Dani Farias 2, Bia Rocha e Lu Prado 1."
  final String semanticLabel;
}

@immutable
class PodiumFinalSideView {
  const PodiumFinalSideView({
    required this.name,
    required this.total,
    required this.partials,
  });

  /// "Carol Nunes e Dani Farias".
  final String name;

  /// Sets vencidos ("2"); em jogo de set único, os pontos.
  final String total;

  /// Parciais deste lado, set a set; [won] marca o set que ele venceu.
  final List<PodiumPartialView> partials;
}

@immutable
class PodiumPartialView {
  const PodiumPartialView({required this.text, required this.won});

  final String text;
  final bool won;
}

/// A campanha de uma equipe em degraus: grupo, mata-mata, final.
@immutable
class PodiumCampaignView {
  const PodiumCampaignView({required this.summary, required this.stages});

  /// "5 jogos, 3 vitórias".
  final String summary;

  /// Na ordem em que foram jogadas; a última é a mais alta. No máximo 4: o
  /// grupo vira um resumo e ficam as últimas fases do mata-mata.
  final List<PodiumCampaignStageView> stages;
}

@immutable
class PodiumCampaignStageView {
  const PodiumCampaignStageView({
    required this.score,
    required this.label,
    required this.outcome,
    this.isDecisive = false,
    this.matchId,
  });

  /// "2V 0D", "21-14", "2 × 1": sempre na ótica da equipe.
  final String score;

  /// "Grupo B", "Quartas", "Final".
  final String label;

  /// "1º do grupo", "venceu", "perdeu".
  final String outcome;

  /// A fase que definiu a colocação: ganha a cor da medalha.
  final bool isDecisive;

  /// Partida para abrir no toque. Nulo no resumo do grupo.
  final String? matchId;
}

/// Quem jogou e ficou fora do pódio.
@immutable
class PodiumOutsiderView {
  const PodiumOutsiderView({
    required this.title,
    required this.subtitle,
    required this.athlete,
    required this.semanticLabel,
    this.placeLabel,
    this.panelTitle = '',
    this.panelSubtitle = '',
    this.campaign,
  });

  /// "4º" quando a colocação é certa (perdeu a disputa de 3º). Nulo quando só
  /// se sabe onde parou.
  final String? placeLabel;

  /// "Você, com a Rede Furada".
  final String title;

  /// "Parou na disputa de 3º lugar", "Parou nas quartas".
  final String subtitle;
  final PodiumAthleteView athlete;

  /// Painel aberto ao tocar na faixa: "Você ficou em 4º" + nome da equipe.
  final String panelTitle;
  final String panelSubtitle;

  /// Nulo deixa a faixa sem painel (e sem seta).
  final PodiumCampaignView? campaign;
  final String semanticLabel;
}

/// "Dani Farias · Melhor jogadora, eleita por votação".
@immutable
class PodiumAwardView {
  const PodiumAwardView({required this.athleteName, required this.caption});

  final String athleteName;
  final String caption;
}

@immutable
class PodiumActionView {
  const PodiumActionView({required this.kind, required this.label});

  final PodiumActionKind kind;

  /// "Compartilhar meu pódio", "Compartilhar minha campanha", "Ver a chave da
  /// categoria".
  final String label;
}
