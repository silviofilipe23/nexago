import 'package:flutter/foundation.dart';

export 'prediction_person_sheet_view.dart';

/// Contrato da seção Ranking da tela de Palpites (visual "Pódio vivo").
///
/// Tudo aqui já vem em texto pronto: os widgets só desenham. Quem monta é
/// `buildPredictionRankingView` (`prediction_ranking_view_logic.dart`) e, para
/// a folha de uma pessoa, `buildPredictionPersonSheet`
/// (`prediction_ranking_person_logic.dart`).

/// Um rosto do ranking: o mínimo para desenhar o disco e abrir a pessoa.
@immutable
class PredictionRankingPerson {
  const PredictionRankingPerson({
    required this.userId,
    required this.name,
    required this.firstName,
    required this.initials,
    this.photoUrl,
  });

  final String userId;

  /// Nome de exibição, como no resto do ranking (apelido, senão o nome).
  final String name;

  /// Primeiro nome, para frases ("Ver perfil de Théo").
  final String firstName;
  final String initials;
  final String? photoUrl;
}

/// Em que momento a disputa está.
enum PredictionRankingPhase {
  /// Nenhuma partida palpitável terminou: não há lugares, só quem já entrou.
  lineup,

  /// Já saiu resultado: pódio e classificação.
  standings,
}

/// Um degrau do pódio.
@immutable
class PredictionPodiumStep {
  const PredictionPodiumStep({
    required this.person,
    required this.place,
    required this.tier,
    required this.points,
    required this.pointsUnit,
    required this.picksLabel,
    required this.isViewer,
    required this.semanticLabel,
  });

  final PredictionRankingPerson person;

  /// 1, 2 ou 3: a posição, que também decide a medalha.
  final int place;

  /// Altura do degrau: 0 é o mais alto. Só cresce quando os pontos caem em
  /// relação ao degrau anterior, então empate fica na mesma altura.
  final int tier;
  final int points;

  /// "ponto" ou "pontos".
  final String pointsUnit;

  /// "16 palpites".
  final String picksLabel;
  final bool isViewer;

  /// "1º lugar, Rafa Lima, 12 pontos".
  final String semanticLabel;
}

/// Uma linha da classificação, do 4º em diante.
@immutable
class PredictionRankingRow {
  const PredictionRankingRow({
    required this.person,
    required this.rank,
    required this.delta,
    required this.points,
    required this.pointsUnit,
    required this.supportLine,
    required this.isViewer,
    required this.semanticLabel,
    this.tieNote,
  });

  final PredictionRankingPerson person;
  final int rank;

  /// Posições ganhas (positivo) ou perdidas desde a última partida pontuada.
  /// Nulo quando não há posição anterior; zero quando não mudou.
  final int? delta;
  final int points;
  final String pointsUnit;

  /// "13 palpites, 2 em jogo".
  final String supportLine;

  /// "Empate com o 2º e o 3º": só na primeira linha fora do pódio, quando ela
  /// tem os mesmos pontos de alguém que subiu.
  final String? tieNote;
  final bool isViewer;
  final String semanticLabel;
}

/// A situação de quem olha, na cápsula presa acima da ação.
enum PredictionViewerStanding {
  /// Tem posição na classificação.
  ranked,

  /// Já palpitou, mas ainda não há lugares (fase [PredictionRankingPhase.lineup]).
  waiting,

  /// Ainda não palpitou neste torneio.
  outside,
}

@immutable
class PredictionViewerCapsule {
  const PredictionViewerCapsule({
    required this.standing,
    required this.title,
    required this.detail,
    required this.semanticLabel,
    this.person,
    this.delta,
    this.moveLabel,
    this.points,
    this.pointsUnit,
    this.rowIndex,
  });

  final PredictionViewerStanding standing;

  /// Nulo quando o perfil de quem olha não carregou.
  final PredictionRankingPerson? person;

  /// "Você, 7º de 38", "Você está dentro" ou "Você ainda não palpitou".
  final String title;

  /// "1 ponto atrás de Théo Barros" ou "12 partidas abertas esperando você".
  final String detail;

  /// Só com [PredictionViewerStanding.ranked] e posição anterior conhecida.
  final int? delta;

  /// "subiu 3" ou "caiu 2". Nulo sem movimento.
  final String? moveLabel;

  /// Só com [PredictionViewerStanding.ranked].
  final int? points;
  final String? pointsUnit;

  /// Índice da linha de quem olha em [PredictionRankingView.rows]. Nulo quando
  /// está no pódio ou fora da classificação: aí o toque na cápsula leva ao topo.
  final int? rowIndex;
  final String semanticLabel;
}

/// A ação do polegar muda com quem olha.
enum PredictionRankingActionKind {
  /// Há partida aberta sem palpite: leva a "Meus palpites".
  givePicks,

  /// Tem posição e nada a palpitar: compartilha a imagem do ranking.
  sharePosition,

  /// Sem posição para mostrar: compartilha a imagem do ranking mesmo assim.
  shareRanking,
}

@immutable
class PredictionRankingAction {
  const PredictionRankingAction({required this.kind, required this.label});

  final PredictionRankingActionKind kind;

  /// "Dar 2 palpites", "Dar meus palpites", "Compartilhar minha posição" ou
  /// "Compartilhar o ranking".
  final String label;
}

/// Quem já entrou, antes do primeiro resultado.
@immutable
class PredictionLineupRow {
  const PredictionLineupRow({
    required this.person,
    required this.supportLine,
    required this.semanticLabel,
  });

  final PredictionRankingPerson person;

  /// "12 palpites enviados".
  final String supportLine;
  final String semanticLabel;
}

@immutable
class PredictionLineup {
  const PredictionLineup({
    required this.headline,
    required this.body,
    required this.insideLabel,
    required this.insideSemanticLabel,
    required this.faces,
    required this.extraFaces,
    required this.listTitle,
    required this.listNote,
    required this.people,
  });

  /// "O pódio está vago".
  final String headline;

  /// Uma ou duas frases; a quebra de linha separa as duas.
  final String body;

  /// "12 atletas já estão dentro". Vazio quando ninguém palpitou.
  final String insideLabel;
  final String insideSemanticLabel;

  /// Os primeiros rostos da fileira (no máximo oito).
  final List<PredictionRankingPerson> faces;

  /// Quantos ficaram fora da fileira, para o disco "+4". Zero quando cabem.
  final int extraFaces;

  /// "Quem já está dentro".
  final String listTitle;

  /// "Todo mundo com 0 pontos. Os lugares saem no primeiro resultado."
  final String listNote;
  final List<PredictionLineupRow> people;
}

/// A seção Ranking inteira.
@immutable
class PredictionRankingView {
  const PredictionRankingView({
    required this.tournamentName,
    required this.progressLine,
    required this.phase,
    required this.podium,
    required this.rows,
    required this.viewer,
    required this.action,
    required this.totalPlayers,
    this.lineup,
  });

  /// Vazio enquanto o torneio não carrega.
  final String tournamentName;

  /// "14 jogos decididos, 2 ao vivo". Vazio quando não há o que dizer.
  final String progressLine;
  final PredictionRankingPhase phase;

  /// Até três degraus, em ordem de posição (1º, 2º, 3º). Vazio na fase
  /// [PredictionRankingPhase.lineup]; com menos de três participantes, o
  /// palco desenha o lugar que falta como vago.
  final List<PredictionPodiumStep> podium;

  /// Do 4º em diante. Vazio na fase [PredictionRankingPhase.lineup].
  final List<PredictionRankingRow> rows;

  /// Só na fase [PredictionRankingPhase.lineup].
  final PredictionLineup? lineup;
  final PredictionViewerCapsule viewer;
  final PredictionRankingAction action;
  final int totalPlayers;
}
