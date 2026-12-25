import 'package:flutter/foundation.dart';

import 'prediction_ranking_view.dart';

/// Tom da segunda linha de um número da folha.
enum PredictionStatTone { neutral, up, down }

/// Um dos três números do alto da folha.
@immutable
class PredictionPersonStat {
  const PredictionPersonStat({
    required this.value,
    required this.label,
    required this.note,
    this.suffix = '',
    this.tone = PredictionStatTone.neutral,
  });

  /// "6", "10".
  final String value;

  /// "º" ou "de 12", colado ao número em corpo menor. Vazio quando não há.
  final String suffix;

  /// "lugar", "pontos", "acertos".
  final String label;

  /// "subiu 1", "1 a mais que você", "2 em jogo". Vazia quando não há o que
  /// afirmar (lugar sem posição anterior).
  final String note;
  final PredictionStatTone tone;
}

/// Um lado de uma partida na comparação.
@immutable
class PredictionCompareSide {
  const PredictionCompareSide({
    required this.name,
    required this.won,
    required this.lost,
    required this.pickedByViewer,
    required this.pickedByOther,
  });

  /// "Davi e Ravi".
  final String name;
  final bool won;
  final bool lost;

  /// Quem olha palpitou neste lado: desenha a etiqueta "Você".
  final bool pickedByViewer;

  /// A outra pessoa palpitou neste lado: desenha a etiqueta com o primeiro nome.
  final bool pickedByOther;
}

/// Uma partida já travada, com o palpite de cada um.
@immutable
class PredictionCompareGame {
  const PredictionCompareGame({
    required this.matchId,
    required this.whereLabel,
    required this.outcomeLabel,
    required this.isLive,
    required this.sides,
  });

  final String matchId;

  /// "Masculino Intermediário, Grupo B".
  final String whereLabel;

  /// "Théo acertou", "Os dois acertaram", "Ao vivo". Vazio quando não há o
  /// que dizer.
  final String outcomeLabel;
  final bool isLive;

  /// Sempre dois, na ordem da partida.
  final List<PredictionCompareSide> sides;
}

enum PredictionCompareTabKind { differ, same, onlyOne }

/// Um recorte da comparação ("3 diferentes", "9 iguais", "4 só um deu").
@immutable
class PredictionCompareTab {
  const PredictionCompareTab({
    required this.kind,
    required this.count,
    required this.label,
    required this.summary,
    required this.games,
  });

  final PredictionCompareTabKind kind;
  final int count;

  /// "diferentes", "iguais", "só um deu" (singular quando [count] é 1).
  final String label;

  /// "Você acertou 1, Théo acertou 2."
  final String summary;
  final List<PredictionCompareGame> games;
}

/// Quem está logo acima ou logo abaixo de quem olha.
@immutable
class PredictionNeighbor {
  const PredictionNeighbor({
    required this.person,
    required this.title,
    required this.detail,
  });

  final PredictionRankingPerson person;

  /// "Théo Barros, 6º".
  final String title;

  /// "1 ponto na sua frente" ou "Mesmos pontos, 1 palpite a menos".
  final String detail;
}

/// O que o botão do pé da folha faz.
enum PredictionPersonActionKind { openProfile, sharePosition }

/// A folha que sobe ao tocar numa pessoa.
///
/// Para outra pessoa: os números dela e a comparação com os palpites de quem
/// olha, só nas partidas que já começaram. Para quem olha: os vizinhos de
/// classificação e os próprios palpites ainda em jogo.
@immutable
class PredictionPersonSheet {
  const PredictionPersonSheet({
    required this.person,
    required this.isViewer,
    required this.subtitle,
    required this.stats,
    required this.sectionTitle,
    required this.sectionLine,
    required this.tabs,
    required this.initialTab,
    required this.neighbors,
    required this.pendingGames,
    required this.note,
    required this.actionKind,
    required this.actionLabel,
  });

  final PredictionRankingPerson person;
  final bool isViewer;

  /// "Intermediário, Goiânia" ou "Você, Iniciante, Goiânia". Vazio quando o
  /// perfil é privado ou não traz nível nem cidade.
  final String subtitle;

  /// Lugar, pontos e acertos, nesta ordem. Vazio na fase
  /// [PredictionRankingPhase.lineup].
  final List<PredictionPersonStat> stats;

  /// "Seus palpites e os de Théo", "Os palpites de Théo" ou "Ainda em jogo
  /// para você".
  final String sectionTitle;

  /// "12 jogos em comum, dos 16 que já começaram". Vazio quando não se aplica.
  final String sectionLine;

  /// Recortes da comparação, só para outra pessoa. Vazio quando ainda não há
  /// partida travada para comparar; com um só, a folha não desenha o seletor.
  final List<PredictionCompareTab> tabs;

  /// Índice em [tabs] do recorte que abre selecionado.
  final int initialTab;

  /// Só para quem olha.
  final List<PredictionNeighbor> neighbors;

  /// Só para quem olha: os próprios palpites ainda sem resultado, ao vivo
  /// primeiro e depois os de partida que não começou.
  final List<PredictionCompareGame> pendingGames;

  /// Rodapé do conteúdo: "Jogo aberto só entra aqui quando começar." ou, sem
  /// nada a comparar, "Ainda não há jogos para comparar com Théo."
  final String note;
  final PredictionPersonActionKind actionKind;

  /// "Ver perfil de Théo", "Compartilhar minha posição" ou, antes de haver
  /// posição, "Compartilhar o ranking".
  final String actionLabel;
}
