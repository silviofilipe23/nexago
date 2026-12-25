/// O que a visão Partidas da categoria (visual Placar) desenha, já resolvido:
/// nenhum widget faz conta, escolhe palavra ou decide o que aparece.
///
/// A tela tem um palco (o que está em quadra, com o placar que se lê de
/// longe) e uma folha que sobe por cima dele, com os jogos agrupados por
/// estado e o próximo jogo do atleta na cabeça.
library;

import 'package:flutter/foundation.dart';

/// Em que pé a partida está, do jeito que a tela separa.
enum ScoreboardMatchState {
  /// Em andamento.
  live,

  /// Os dois lados são conhecidos e o jogo ainda não começou.
  scheduled,

  /// Falta definir ao menos um lado ("Vencedor do jogo 3").
  pending,

  /// Encerrada.
  done,

  /// Cancelada.
  canceled,
}

/// "Seguir partida": o placar vai para a tela bloqueada.
@immutable
class ScoreboardFollow {
  const ScoreboardFollow({
    required this.isFollowing,
    required this.label,
    required this.semanticsLabel,
  });

  final bool isFollowing;

  /// "Placar na tela bloqueada" seguindo, "Seguir na tela bloqueada" senão.
  final String label;

  /// "Seguir o jogo 9, o placar vai para a tela bloqueada".
  final String semanticsLabel;
}

// ─────────────────────────────────────────────────────────────── Palco ──

/// O palco mostra placar (ao vivo, encerrada) ou relógio (a jogar).
enum ScoreboardStageKind { score, clock }

/// Tom da linha de estado da página do palco.
enum ScoreboardStatusTone {
  /// "Ao vivo desde 14:52", com o ponto que pulsa.
  live,

  /// "Seu próximo jogo", "Seu primeiro jogo": laranja.
  mine,

  /// "Agendado", "Encerrado", "A definir".
  quiet,
}

/// Um lado da partida no palco.
@immutable
class ScoreboardStageSide {
  const ScoreboardStageSide({
    required this.name,
    required this.score,
    this.isMine = false,
    this.isServing = false,
    this.isDimmed = false,
    this.setsLabel = '',
  });

  /// Nome inteiro da dupla; no slot ainda vago, a descrição da vaga.
  final String name;

  /// O número gigante: pontos do set em curso (ao vivo), parcial do set único
  /// ou sets vencidos (encerrada). Vazio na página de relógio.
  final String score;

  final bool isMine;
  final bool isServing;

  /// Encerrada e este lado perdeu: número e nome apagados.
  final bool isDimmed;

  /// "1 set", "0 sets": só ao vivo em melhor de 3. Vazio no resto.
  final String setsLabel;
}

/// Chance de vitória antes do jogo. Só existe quando o dado existe.
@immutable
class ScoreboardChance {
  const ScoreboardChance({required this.percentA, required this.percentB});

  /// 0 a 100, somam 100.
  final int percentA;
  final int percentB;
}

/// Uma página do palco: um jogo.
@immutable
class ScoreboardStagePage {
  const ScoreboardStagePage({
    required this.matchId,
    required this.state,
    required this.kind,
    required this.courtLabel,
    required this.gameLabel,
    required this.statusLabel,
    required this.statusTone,
    required this.phaseLabel,
    required this.sideA,
    required this.sideB,
    required this.shortLabel,
    required this.semanticsLabel,
    this.isGold = false,
    this.isPinned = false,
    this.infoLine = '',
    this.clockCaption = '',
    this.clockTime = '',
    this.chance,
    this.follow,
  });

  final String matchId;
  final ScoreboardMatchState state;
  final ScoreboardStageKind kind;

  /// "Quadra 1". Sem quadra, "Quadra a definir".
  final String courtLabel;

  /// "Jogo 9". Vazio em chave antiga, sem numeração.
  final String gameLabel;

  /// "Ao vivo desde 14:52", "Encerrado", "Seu próximo jogo", "Agendado"…
  final String statusLabel;
  final ScoreboardStatusTone statusTone;

  /// "Grupo A, set único", "Final, 2º set", "Semifinal, melhor de 3".
  final String phaseLabel;

  final ScoreboardStageSide sideA;
  final ScoreboardStageSide sideB;

  /// A final, ao vivo ou encerrada: a página inteira em ouro.
  final bool isGold;

  /// Veio da lista (não é o "agora"): o botão ao lado tira do palco.
  final bool isPinned;

  /// Linha sob o placar: "Sets 1 a 0, parcial 21 a 19" ou "Depois, nesta
  /// quadra: jogo 12". Vazio quando não há o que dizer.
  final String infoLine;

  /// Página de relógio: "Previsto para hoje", "Previsto para domingo, 14/03",
  /// "Horário a definir".
  final String clockCaption;

  /// Página de relógio: "15:40". Sem horário, "--:--". Nunca vazio no relógio.
  final String clockTime;

  /// Só em partida a jogar, com os dois lados e rating que valha.
  final ScoreboardChance? chance;

  /// Nulo quando não dá para seguir (encerrada, a definir, cancelada, Rei e
  /// Rainha da Praia): o palco mostra "Abrir a partida" no lugar.
  final ScoreboardFollow? follow;

  /// "jogo 10, Quadra 2": para o leitor de tela no botão que passa a página.
  final String shortLabel;

  /// A página lida inteira: "Jogo 9, Grupo A, Quadra 1, Nina e Carol contra
  /// Sol e Vivi, ao vivo, 14 a 11, saque de Nina e Carol".
  final String semanticsLabel;
}

/// Tom do cartão da faixa (palco recolhido).
enum ScoreboardStripTone { neutral, gold, mine }

/// Uma linha do cartão da faixa.
@immutable
class ScoreboardStripLine {
  const ScoreboardStripLine({
    required this.label,
    this.score = '',
    this.sets = '',
  });

  /// Nome do lado (curto, se houver mais de um cartão).
  final String label;

  /// Pontos do set em curso. Vazio quando o cartão não é de jogo ao vivo.
  final String score;

  /// Parciais já fechadas deste lado, separadas por espaço ("21 18").
  final String sets;
}

/// Com a folha no alto, o palco vira uma faixa de cartões: um por jogo ao
/// vivo, ou um só com o primeiro do palco quando nada está em quadra.
@immutable
class ScoreboardStripCard {
  const ScoreboardStripCard({
    required this.matchId,
    required this.caption,
    required this.lines,
    required this.semanticsLabel,
    this.isLive = false,
    this.tone = ScoreboardStripTone.neutral,
    this.isWide = false,
  });

  final String matchId;

  /// "Quadra 1, jogo 9" ou "Seu primeiro jogo, previsto 09:00".
  final String caption;

  /// Sempre duas linhas.
  final List<ScoreboardStripLine> lines;
  final bool isLive;
  final ScoreboardStripTone tone;

  /// Melhor de 3: precisa de mais largura para as parciais.
  final bool isWide;

  /// "Voltar ao palco no jogo 9. …".
  final String semanticsLabel;
}

// ─────────────────────────────────────────────────────────────── Folha ──

/// Um traço da régua da cabeça da folha: um por jogo, na ordem de jogo.
enum ScoreboardTick {
  /// Fora do filtro ativo.
  filteredOut,
  done,
  live,

  /// O próximo jogo do atleta.
  mineNext,
  upcoming,
}

/// Cabeça da folha: sempre visível, é por ela que a folha sobe e desce.
@immutable
class ScoreboardHead {
  const ScoreboardHead({
    required this.title,
    required this.subtitle,
    required this.ticks,
  });

  /// "8 de 16 jogos encerrados", "16 jogos, nenhum começou", "A final está
  /// em quadra" ou o nome do filtro.
  final String title;

  /// "2 ao vivo", "5 jogos", "2 vitórias, 1 derrota". Pode ser vazio.
  final String subtitle;
  final List<ScoreboardTick> ticks;
}

/// O bloco laranja: o próximo jogo do atleta, quando ele não está no palco.
@immutable
class ScoreboardMyNext {
  const ScoreboardMyNext({
    required this.matchId,
    required this.timeLabel,
    required this.timeCaption,
    required this.placeLabel,
    required this.rivalLabel,
    required this.footLeading,
    required this.semanticsLabel,
    this.footTrailing = '',
    this.follow,
  });

  final String matchId;

  /// "15:40"; sem horário, "--:--".
  final String timeLabel;

  /// "previsto" (hoje), "previsto, dom." (outro dia), "a definir".
  final String timeCaption;

  /// "Quadra 2, jogo 11".
  final String placeLabel;

  /// "contra Duda e Jô".
  final String rivalLabel;

  /// "Lá agora: jogo 10, 16 a 18" quando há jogo naquela quadra, senão a fase.
  final String footLeading;

  /// "Chance de vitória 58%". Vazio sem o dado.
  final String footTrailing;
  final ScoreboardFollow? follow;
  final String semanticsLabel;
}

/// Outro jogo do atleta no mesmo dia: aparece no lugar do bloco laranja
/// quando o próximo jogo dele já é o palco.
@immutable
class ScoreboardMyDayCard {
  const ScoreboardMyDayCard({
    required this.matchId,
    required this.timeLabel,
    required this.ordinalLabel,
    required this.placeLabel,
    required this.rivalLabel,
    required this.semanticsLabel,
  });

  final String matchId;
  final String timeLabel;

  /// "Seu 2º jogo".
  final String ordinalLabel;

  /// "Quadra 1, jogo 5".
  final String placeLabel;

  /// "contra Sol e Vivi".
  final String rivalLabel;
  final String semanticsLabel;
}

/// Tom da segunda linha da coluna do número e da legenda do horário.
enum ScoreboardRowTone { strong, muted, live, gold, bronze }

/// Peso do nome na linha: quem ganhou e a dupla do atleta pesam mais.
enum ScoreboardNameWeight { strong, regular, soft }

/// Tom de uma parcial: de quem levou o set, de quem perdeu, ou em curso.
enum ScoreboardCellTone { won, lost, live }

@immutable
class ScoreboardRowCell {
  const ScoreboardRowCell({required this.text, required this.tone});

  final String text;
  final ScoreboardCellTone tone;
}

@immutable
class ScoreboardRowSide {
  const ScoreboardRowSide({
    required this.name,
    this.isMine = false,
    this.weight = ScoreboardNameWeight.regular,
    this.isDimmed = false,
    this.cells = const [],
  });

  /// Já encurtado quando a linha é apertada ("Maria E. e Ana C.").
  final String name;
  final bool isMine;
  final ScoreboardNameWeight weight;

  /// Perdeu, ou o lado ainda não está definido.
  final bool isDimmed;

  /// Uma coluna por set fechado e, ao vivo, mais uma com o set em curso.
  final List<ScoreboardRowCell> cells;
}

/// Uma linha da lista: um jogo.
@immutable
class ScoreboardRow {
  const ScoreboardRow({
    required this.matchId,
    required this.state,
    required this.numberLabel,
    required this.placeLabel,
    required this.placeTone,
    required this.sideA,
    required this.sideB,
    required this.opensDetail,
    required this.semanticsLabel,
    this.timeLabel = '',
    this.timeCaption = '',
    this.timeCaptionTone = ScoreboardRowTone.muted,
    this.follow,
  });

  final String matchId;
  final ScoreboardMatchState state;

  /// "#12". Vazio em chave antiga.
  final String numberLabel;

  /// Sob o número: "Ao vivo", a fase (encerrada) ou a quadra (a jogar).
  final String placeLabel;
  final ScoreboardRowTone placeTone;

  final ScoreboardRowSide sideA;
  final ScoreboardRowSide sideB;

  /// "15:40" nas linhas a jogar. Vazio nas encerradas e ao vivo.
  final String timeLabel;

  /// A fase, sob o horário.
  final String timeCaption;
  final ScoreboardRowTone timeCaptionTone;

  /// Só nas agendadas.
  final ScoreboardFollow? follow;

  /// Encerrada, a definir e cancelada abrem o detalhe em um toque; ao vivo e
  /// agendada vão para o palco.
  final bool opensDetail;

  /// Começa por "Abrir a partida 8. " ou "Pôr no palco o jogo 12. ".
  final String semanticsLabel;
}

/// Um grupo da lista: "A seguir", "Encerrados hoje", "A definir"…
@immutable
class ScoreboardSection {
  const ScoreboardSection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.rows,
  });

  /// Estável entre reconstruções (estado + dia): serve de chave.
  final String id;
  final String title;

  /// "horário previsto", "mais recente primeiro", "14/03". Pode ser vazio.
  final String subtitle;

  /// O número à direita do título. Em "A seguir" conta também o próximo jogo
  /// do atleta, que está no bloco laranja e não na lista.
  final int count;
  final List<ScoreboardRow> rows;
}

// ──────────────────────────────────────────────────────────────── Doca ──

/// Filtros que a doca abre. O primeiro é sempre "Tudo".
abstract final class ScoreboardFilterIds {
  static const all = 'all';
  static const mine = 'mine';
  static const myGroup = 'my_group';

  /// Todas as partidas de grupo.
  static const groups = 'groups';

  /// Prefixo das fases do mata-mata: `phase:<rótulo>`.
  static const phasePrefix = 'phase:';
}

@immutable
class ScoreboardFilterChip {
  const ScoreboardFilterChip({
    required this.id,
    required this.label,
    this.isSelected = false,
  });

  final String id;
  final String label;
  final bool isSelected;
}

/// Quanto da folha fica à vista no encaixe de baixo: depende do que a cabeça
/// dela precisa mostrar.
enum ScoreboardPeek {
  /// O bloco laranja do próximo jogo.
  myNext,

  /// Os cartões dos outros jogos do dia.
  myDay,

  /// Só o começo da lista.
  results,
}

// ──────────────────────────────────────────────────────────────── Tela ──

/// A visão Partidas inteira.
@immutable
class CategoryScoreboardView {
  const CategoryScoreboardView({
    required this.stagePages,
    required this.stageSemanticsLabel,
    required this.strip,
    required this.head,
    required this.sections,
    required this.filters,
    required this.peek,
    this.myNext,
    this.myDay = const [],
  });

  /// O que está no palco, nunca vazio: os jogos ao vivo ou, sem nenhum, o
  /// próximo a entrar em quadra. A partida posta no palco pela lista vem por
  /// último, com [ScoreboardStagePage.isPinned].
  final List<ScoreboardStagePage> stagePages;

  /// "Em quadra agora" ou "Próximo a entrar em quadra".
  final String stageSemanticsLabel;

  final List<ScoreboardStripCard> strip;
  final ScoreboardHead head;

  /// Nulo quando o atleta não tem jogo a jogar, quando o próximo já é o palco
  /// ou quando o filtro o esconde.
  final ScoreboardMyNext? myNext;

  /// Vazio, a não ser que o próximo jogo do atleta seja o palco e ele tenha
  /// mais jogos hoje.
  final List<ScoreboardMyDayCard> myDay;

  final List<ScoreboardSection> sections;

  /// Nunca vazio; exatamente um selecionado.
  final List<ScoreboardFilterChip> filters;
  final ScoreboardPeek peek;

  ScoreboardFilterChip get selectedFilter => filters.firstWhere(
    (chip) => chip.isSelected,
    orElse: () => filters.first,
  );

  bool get isFiltered => selectedFilter.id != ScoreboardFilterIds.all;

  /// Rótulo do botão da doca: "Filtrar" ou o nome do filtro ativo.
  String get filterButtonLabel => isFiltered ? selectedFilter.label : 'Filtrar';

  /// A página do palco desta partida, se ela está lá.
  int stagePageIndexOf(String matchId) =>
      stagePages.indexWhere((page) => page.matchId == matchId);
}
