import 'package:flutter/foundation.dart';

/// Contrato da seção "Meus palpites" da tela de Palpites (visual "Duelo").
///
/// A tela é uma quadra e cada jogo é uma decisão: um jogo por vez, tocar num
/// lado palpita. Tudo aqui já vem em texto pronto: os widgets só desenham.
/// Quem monta é `buildPredictionDuelView` (`prediction_duel_view_logic.dart`).

/// Um lado da quadra. `a` fica no fundo (em cima), `b` na frente (embaixo).
enum PredictionDuelSide { a, b }

/// Quem está na frente no jogo ao vivo, do ponto de vista do meu palpite.
enum PredictionDuelLead { ahead, behind, level }

/// Um atleta em quadra.
@immutable
class PredictionDuelAthlete {
  const PredictionDuelAthlete({
    required this.label,
    required this.initials,
    this.photoUrl,
  });

  /// Primeiro nome, sob o disco. Vazio quando a partida só trouxe o rótulo da
  /// equipe: aí o lado tem um disco só e o nome que vale é o da equipe.
  final String label;
  final String initials;
  final String? photoUrl;
}

/// Um lado do jogo.
@immutable
class PredictionDuelTeam {
  const PredictionDuelTeam({
    required this.teamId,
    required this.name,
    required this.athletes,
    this.points = '',
    this.setsLabel = '',
    required this.semanticLabel,
  });

  final String teamId;

  /// "Lu e Pri".
  final String name;

  /// De 1 a 5 discos. Equipe maior mostra os 5 primeiros.
  final List<PredictionDuelAthlete> athletes;

  /// Pontos do set em curso ("14"). Vazio fora do ao vivo.
  final String points;

  /// "1 set", "0 sets". Vazio fora do ao vivo.
  final String setsLabel;

  /// "Palpitar em Lu e Pri", "Seu palpite, Lu e Pri", "Travado, Lu e Pri".
  final String semanticLabel;
}

/// Um jogo no palco: uma quadra.
@immutable
class PredictionDuelGame {
  const PredictionDuelGame({
    required this.matchId,
    required this.phaseLabel,
    required this.whereLabel,
    required this.sideA,
    required this.sideB,
    required this.pick,
    required this.isLive,
    required this.isFinal,
    required this.points,
    required this.semanticLabel,
  });

  final String matchId;

  /// "Semifinal, Feminino Iniciante".
  final String phaseLabel;

  /// "Quadra 2, previsto 15:40" ou, ao vivo, "Quadra 1, 2º set".
  final String whereLabel;
  final PredictionDuelTeam sideA;
  final PredictionDuelTeam sideB;

  /// O meu palpite neste jogo.
  final PredictionDuelSide? pick;

  /// Já começou: travado, mostra o placar.
  final bool isLive;

  /// Decide o campeão: quadra dourada e o rodapé com o que vale.
  final bool isFinal;

  /// O que o jogo rende a quem acerta: 1, ou 4 na final.
  final int points;

  /// "Semifinal, Feminino Iniciante, Lu e Pri contra Nina e Carol".
  final String semanticLabel;

  bool get isOpen => !isLive;

  PredictionDuelTeam team(PredictionDuelSide side) =>
      side == PredictionDuelSide.a ? sideA : sideB;
}

/// De que cor é um segmento da fila.
enum PredictionDuelSegmentTone { plain, finalGame, live }

/// Um segmento da barra do alto: um jogo, ou um horário quando a fila é longa.
@immutable
class PredictionDuelSegment {
  const PredictionDuelSegment({
    required this.matchId,
    required this.isCurrent,
    required this.fill,
    required this.tone,
    required this.semanticLabel,
  });

  /// Para onde o toque leva.
  final String matchId;

  /// O jogo (ou o horário) em cena: mais alto e com contorno.
  final bool isCurrent;

  /// Quanto está cheio, de 0 a 1. Num jogo só: 1 com palpite, 0 sem.
  final double fill;
  final PredictionDuelSegmentTone tone;

  /// "Lu e Pri contra Nina e Carol, falta palpite".
  final String semanticLabel;
}

/// Título e o botão que abre a lista de jogos abertos.
@immutable
class PredictionDuelHeader {
  const PredictionDuelHeader({
    required this.title,
    required this.scopeLabel,
    required this.scopeSemanticLabel,
  });

  /// "Faltam 2 palpites", "Tudo palpitado", "Agora é torcer".
  final String title;

  /// "Ver os 4", "Ver todos" ou o nome da categoria filtrada.
  final String scopeLabel;
  final String scopeSemanticLabel;
}

/// O pé do palco, entre a quadra e a folha de resultados.
@immutable
class PredictionDuelFooter {
  const PredictionDuelFooter({
    required this.title,
    required this.subtitle,
    this.lead,
    this.undoLabel,
    this.undoMatchId,
    this.undoSemanticLabel,
    required this.canGoBack,
    required this.nextLabel,
    required this.nextSemanticLabel,
    this.finishLabel,
  });

  /// "Toque em quem vence", "Palpite gravado", "Você está na frente".
  final String title;

  /// "Trava quando o jogo começar", "14 de 26 foram com você".
  final String subtitle;

  /// Só no jogo ao vivo: dá o tom do título.
  final PredictionDuelLead? lead;

  /// "Você foi de Lu e Pri": aparece no lugar do título logo depois de o palco
  /// avançar sozinho, e tocar volta ao jogo [undoMatchId] para trocar.
  final String? undoLabel;
  final String? undoMatchId;
  final String? undoSemanticLabel;
  final bool canGoBack;

  /// "Pular" enquanto falta palpite neste jogo; vazio (só a seta) depois.
  final String nextLabel;
  final String nextSemanticLabel;

  /// Quando há, o pé vira um botão só: "Torcer nos 2 ao vivo", "Rever meus 4
  /// palpites".
  final String? finishLabel;
}

/// Quantos foram em cada lado de um jogo travado.
@immutable
class PredictionDuelCrowd {
  const PredictionDuelCrowd({
    required this.sideA,
    required this.sideB,
    required this.label,
  });

  final int sideA;
  final int sideB;

  /// "14 de 26 foram com você".
  final String label;
}

/// Uma linha do placar de um jogo ao vivo, na folha.
@immutable
class PredictionDuelScoreLine {
  const PredictionDuelScoreLine({
    required this.name,
    required this.sets,
    required this.points,
    required this.isMine,
  });

  final String name;
  final String sets;
  final String points;
  final bool isMine;
}

/// Um jogo ao vivo em que palpitei.
@immutable
class PredictionDuelLiveResult {
  const PredictionDuelLiveResult({
    required this.matchId,
    required this.lead,
    required this.standingLabel,
    required this.shortStanding,
    required this.pickedName,
    required this.myScore,
    required this.courtLabel,
    required this.phaseLabel,
    required this.lines,
    this.crowd,
  });

  final String matchId;
  final PredictionDuelLead lead;

  /// "Você está na frente", "Você está atrás", "Tudo igual".
  final String standingLabel;

  /// "na frente", "atrás", "igual": a versão da folha fechada.
  final String shortStanding;

  /// A equipe em que fui: "Hugo e Alê".
  final String pickedName;

  /// O set em curso, com o meu lado primeiro: "14-11".
  final String myScore;

  /// "Quadra 1, 2º set".
  final String courtLabel;

  /// "Quartas, Masculino Intermediário".
  final String phaseLabel;

  /// Os dois lados, na ordem da partida.
  final List<PredictionDuelScoreLine> lines;

  /// Nulo quando o ranking não carregou.
  final PredictionDuelCrowd? crowd;
}

/// Um palpite dado em jogo que ainda não começou.
@immutable
class PredictionDuelWaiting {
  const PredictionDuelWaiting({
    required this.matchId,
    required this.pickedName,
    required this.subtitle,
    required this.semanticLabel,
  });

  final String matchId;

  /// "Tati e Mel".
  final String pickedName;

  /// "Contra Sol e Vivi, previsto 15:40".
  final String subtitle;

  /// "Trocar o palpite em Tati e Mel".
  final String semanticLabel;
}

/// Como terminou um jogo já conferido, para mim.
enum PredictionDuelVerdict { hit, miss, noPick }

/// Um jogo conferido.
@immutable
class PredictionDuelChecked {
  const PredictionDuelChecked({
    required this.matchId,
    required this.categoryId,
    required this.name,
    required this.resultLine,
    required this.detailLine,
    required this.verdict,
    required this.verdictLabel,
    required this.pointsLabel,
  });

  final String matchId;
  final String categoryId;

  /// A equipe em que fui; sem palpite, quem venceu.
  final String name;

  /// "Venceram Davi e Ravi, 2 a 0" ou "Perderam para Davi e Ravi, 2 a 1".
  final String resultLine;

  /// "Quartas, 14 de 26 foram com você" ou "Quartas, você não palpitou".
  final String detailLine;
  final PredictionDuelVerdict verdict;

  /// "Você acertou", "Você errou", "Sem palpite".
  final String verdictLabel;

  /// "+1", "+4", "0"; vazio sem palpite.
  final String pointsLabel;
}

/// Uma categoria, para os filtros.
@immutable
class PredictionDuelCategory {
  const PredictionDuelCategory({required this.id, required this.name});

  final String id;
  final String name;
}

/// A folha "Resultados": fechada mostra um resumo, aberta mostra tudo.
@immutable
class PredictionDuelResults {
  const PredictionDuelResults({
    required this.subtitle,
    required this.rankLabel,
    required this.rankSemanticLabel,
    required this.live,
    required this.waiting,
    required this.checked,
    required this.checkedSummary,
    required this.trail,
    required this.categories,
    this.noteTitle,
    this.noteBody,
  });

  /// "9 acertos em 13"; antes do primeiro resultado, "Primeiro jogo previsto
  /// 09:00".
  final String subtitle;

  /// "9 pontos, 7º de 38"; sem posição, "Ver ranking".
  final String rankLabel;
  final String rankSemanticLabel;
  final List<PredictionDuelLiveResult> live;

  /// "Vão começar", por horário.
  final List<PredictionDuelWaiting> waiting;

  /// "Conferidos", do mais recente para o mais antigo.
  final List<PredictionDuelChecked> checked;

  /// "9 acertos em 13".
  final String checkedSummary;

  /// Um traço por jogo conferido, em ordem de jogo.
  final List<PredictionDuelVerdict> trail;

  /// Categorias com jogo conferido, para filtrar a lista.
  final List<PredictionDuelCategory> categories;

  /// Com a folha fechada, o recado no lugar da linha do ao vivo: "Até 9
  /// pontos ainda em jogo para você" e "2 jogos ao vivo e 4 que vão começar".
  final String? noteTitle;
  final String? noteBody;

  bool get isEmpty => live.isEmpty && waiting.isEmpty && checked.isEmpty;
}

/// Em que pé está um jogo na lista de abertos.
enum PredictionDuelQueueStatus { picked, missing, missingFinal }

/// Um jogo aberto na lista.
@immutable
class PredictionDuelQueueGame {
  const PredictionDuelQueueGame({
    required this.matchId,
    required this.nameA,
    required this.nameB,
    required this.pick,
    required this.phaseLabel,
    required this.status,
    required this.statusLabel,
    required this.semanticLabel,
  });

  final String matchId;
  final String nameA;
  final String nameB;
  final PredictionDuelSide? pick;
  final String phaseLabel;
  final PredictionDuelQueueStatus status;

  /// "Palpitado", "Falta", "Falta, vale 4".
  final String statusLabel;
  final String semanticLabel;
}

/// Os jogos abertos de um horário.
@immutable
class PredictionDuelQueueGroup {
  const PredictionDuelQueueGroup({required this.label, required this.games});

  /// "Previsto 15:40"; sem horário, "Horário a definir".
  final String label;
  final List<PredictionDuelQueueGame> games;
}

/// Um filtro de categoria da lista de abertos.
@immutable
class PredictionDuelQueueFilter {
  const PredictionDuelQueueFilter({
    required this.categoryId,
    required this.label,
    required this.missing,
    required this.isSelected,
    required this.semanticLabel,
  });

  /// Vazio é "Todas".
  final String categoryId;
  final String label;

  /// Quantos palpites faltam ali. Zero não mostra número.
  final int missing;
  final bool isSelected;
  final String semanticLabel;
}

/// A folha "Ver os N": todos os jogos abertos, por horário.
@immutable
class PredictionDuelQueueList {
  const PredictionDuelQueueList({
    required this.title,
    required this.filters,
    required this.groups,
    required this.actionLabel,
    required this.actionIsPrimary,
    this.actionMatchId,
  });

  /// "Faltam 2 de 4", "4 jogos abertos".
  final String title;
  final List<PredictionDuelQueueFilter> filters;
  final List<PredictionDuelQueueGroup> groups;

  /// "Dar os 2 que faltam", "Dar o palpite que falta", "Voltar ao palco".
  final String actionLabel;

  /// Laranja enquanto falta palpite; depois, o botão claro.
  final bool actionIsPrimary;

  /// O jogo a que a ação leva; nulo só fecha a folha.
  final String? actionMatchId;
}

/// O palco sem jogo para mostrar.
@immutable
class PredictionDuelEmptyStage {
  const PredictionDuelEmptyStage({required this.title, required this.body});

  /// "Nenhum jogo aberto".
  final String title;
  final String body;
}

/// A seção inteira, pronta para desenhar.
@immutable
class PredictionDuelView {
  const PredictionDuelView({
    required this.header,
    required this.segments,
    required this.games,
    required this.currentIndex,
    required this.footer,
    required this.results,
    required this.queueList,
    required this.showHint,
    this.emptyStage,
  });

  final PredictionDuelHeader header;
  final List<PredictionDuelSegment> segments;

  /// A fila: os jogos abertos e, torcendo, os ao vivo em que palpitei.
  final List<PredictionDuelGame> games;

  /// O jogo em cena. Zero quando [games] está vazia.
  final int currentIndex;
  final PredictionDuelFooter footer;
  final PredictionDuelResults results;
  final PredictionDuelQueueList queueList;

  /// Nenhum palpite dado ainda: a bola chama o toque.
  final bool showHint;

  /// Não nulo quando [games] está vazia.
  final PredictionDuelEmptyStage? emptyStage;

  PredictionDuelGame? get current =>
      games.isEmpty ? null : games[currentIndex.clamp(0, games.length - 1)];
}
