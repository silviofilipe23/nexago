/// O que o detalhe da liga (visual Temporada) desenha, já resolvido: nenhum
/// widget faz conta, escolhe palavra ou decide o que aparece.
///
/// Quem decide é `league_season_view_logic.dart` (a tela) e
/// `league_stage_offer_logic.dart` (a inscrição da etapa aberta); quem desenha
/// são os widgets em `presentation/widgets/league_season/`.
library;

import 'package:flutter/foundation.dart';

import '../discovery_spotlight_models.dart';

// ── A tela ──────────────────────────────────────────────────────────────────

/// A liga inteira: uma página por etapa, a Grande Final no fim, e o ranking
/// de cada categoria na folha presa embaixo.
@immutable
class LeagueSeasonView {
  const LeagueSeasonView({
    required this.leagueId,
    required this.title,
    required this.subtitle,
    required this.sport,
    required this.pages,
    required this.marks,
    required this.initialPageIndex,
    required this.categories,
    required this.viewerCategoryId,
    required this.strip,
    required this.rules,
    required this.shareText,
    this.coverUrl,
    this.notice,
  });

  final String leagueId;

  /// Nome da liga.
  final String title;

  /// "Temporada 2026/27 · Goiânia, GO". Vazio sem temporada nem cidade.
  final String subtitle;

  /// Código do esporte, para a arte de fallback das capas.
  final String sport;
  final String? coverUrl;

  /// Etapas na ordem da temporada; a Grande Final, quando existe, é a última.
  /// Nunca vazio: liga sem etapa publicada tem uma [LeagueStagePlannedPage].
  final List<LeagueSeasonPage> pages;

  /// Um ponto do trilho por página, na mesma ordem e com o mesmo tamanho.
  final List<LeagueSeasonMark> marks;

  /// Onde a tela abre: a primeira etapa que ainda não acabou; com todas
  /// encerradas, a Grande Final; sem Grande Final, a última etapa.
  final int initialPageIndex;

  /// O ranking de cada categoria, a de quem olha primeiro. Vazio em liga sem
  /// categoria cadastrada.
  final List<LeagueSeasonCategory> categories;

  /// Categoria em que a tela abre: a de quem disputa a liga; para quem nunca
  /// jogou, a primeira do gênero do perfil; senão a primeira. Vazio sem
  /// categorias.
  final String viewerCategoryId;

  /// A faixa do ranking recolhido, sempre sobre [viewerCategoryId].
  final LeagueSeasonStrip strip;

  /// A folha "Como pontua".
  final LeagueSeasonRules rules;

  /// Texto do compartilhar do telefone.
  final String shareText;

  /// Aviso de liga fora do ar ("Esta liga foi encerrada pelo organizador.");
  /// nulo no caso comum.
  final String? notice;

  LeagueSeasonCategory? categoryById(String id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }
}

// ── O trilho do alto ────────────────────────────────────────────────────────

/// Como uma etapa aparece no trilho.
enum LeagueSeasonMarkKind {
  /// Encerrada e quem olha jogou: o rótulo é a colocação ("9º").
  doneWithResult,

  /// Encerrada e quem olha disputa a liga mas não pontuou nesta: um traço.
  doneMissed,

  /// Encerrada, vista por quem não disputa a liga: um visto.
  done,

  /// Em quadra agora.
  live,

  /// Torneio publicado e ainda por jogar, com inscrição possível: anel verde.
  open,

  /// Ainda por jogar, sem inscrição aberta ou sem torneio publicado.
  upcoming,

  /// A Grande Final: uma taça.
  grandFinal,
}

@immutable
class LeagueSeasonMark {
  const LeagueSeasonMark({
    required this.kind,
    required this.caption,
    required this.semanticLabel,
    this.label = '',
  });

  final LeagueSeasonMarkKind kind;

  /// Texto dentro do disco: "9º", "Gr", "E6". Vazio nos pontos que levam
  /// ícone ([LeagueSeasonMarkKind.doneMissed], `done`, `grandFinal`).
  final String label;

  /// Embaixo do disco: o mês em três letras ("ago"); "E6" quando a etapa não
  /// tem data.
  final String caption;

  /// "Etapa 3, encerrada. Sua dupla: 5º lugar".
  final String semanticLabel;
}

// ── As páginas ──────────────────────────────────────────────────────────────

/// Uma página do carrossel.
@immutable
sealed class LeagueSeasonPage {
  const LeagueSeasonPage();
}

/// Outro torneio da mesma etapa (etapa com mais de um torneio publicado).
@immutable
class LeagueStageTournamentLink {
  const LeagueStageTournamentLink({
    required this.tournamentId,
    required this.name,
    this.detail,
  });

  final String tournamentId;
  final String name;

  /// "16 e 17 jan · Arena Areia Viva"; nulo sem data nem local.
  final String? detail;
}

/// O número grande da etapa por jogar.
@immutable
class LeagueStageHeadline {
  const LeagueStageHeadline({
    required this.value,
    this.lead = '',
    this.unit = '',
  });

  /// "Faltam", "Falta"; vazio quando [value] já diz tudo.
  final String lead;

  /// "24", "Hoje", "Amanhã", "Ao vivo".
  final String value;

  /// "dias", "dia", "3 jogos agora"; vazio em "Hoje" e "Amanhã".
  final String unit;
}

/// A frase que liga a etapa ao ranking de quem olha.
@immutable
class LeagueStageStandingNote {
  const LeagueStageStandingNote({required this.strong, required this.text});

  /// "Você está 80 pts atrás da zona da Grande Final."; para quem nunca jogou,
  /// "Circuito de 6 etapas."
  final String strong;

  /// "Seu pior resultado que conta é 120 pts. Um melhor aqui entra no lugar
  /// dele."
  final String text;
}

/// Etapa com torneio publicado e ainda não encerrada (por jogar ou em quadra).
///
/// O bloco de inscrição (categoria, preço, vagas e a ação) não está aqui: é um
/// [LeagueStageOfferView], que depende das inscrições do atleta no torneio.
@immutable
class LeagueStageOpenPage extends LeagueSeasonPage {
  const LeagueStageOpenPage({
    required this.stageId,
    required this.stageLabel,
    required this.tournamentId,
    required this.tournamentName,
    required this.statusLabel,
    required this.statusTone,
    required this.headline,
    required this.dateLine,
    required this.placeLine,
    required this.sport,
    this.statusPulses = false,
    this.coverUrl,
    this.standing,
    this.otherTournaments = const [],
  });

  final String stageId;

  /// "Etapa 6".
  final String stageLabel;

  /// Torneio da etapa que tem a categoria de quem olha; senão o primeiro.
  final String tournamentId;
  final String tournamentName;

  /// "Inscrições abertas", "Quase lotado", "Chaves prontas", "Em breve",
  /// "Ao vivo".
  final String statusLabel;
  final SpotlightTone statusTone;

  /// O ponto do selo pulsa (há jogo em quadra).
  final bool statusPulses;
  final LeagueStageHeadline headline;

  /// "16 e 17 jan 2027, sáb e dom".
  final String dateLine;

  /// "Arena Areia Viva, Goiânia".
  final String placeLine;
  final String sport;
  final String? coverUrl;

  /// Nulo quando não há o que dizer (liga sem ranking e sem regra para citar).
  final LeagueStageStandingNote? standing;
  final List<LeagueStageTournamentLink> otherTournaments;
}

/// A colocação de quem olha numa etapa encerrada.
@immutable
class LeagueStageViewerResult {
  const LeagueStageViewerResult({
    required this.placeLabel,
    required this.pointsLabel,
    required this.counts,
    required this.note,
  });

  /// O mesmo número do trilho: "3º", "5º" (quartas), "9º" (oitavas); só a
  /// fase de grupos vai por extenso: "Grupos".
  final String placeLabel;

  /// "120 pts".
  final String pointsLabel;

  /// O resultado entra na soma do ranking.
  final bool counts;

  /// "Conta para o ranking" ou "Descartado: os 4 melhores valem mais". Vazio
  /// quando a soma dos resultados não fecha com o total do servidor.
  final String note;
}

/// Um degrau do pódio da etapa, na categoria de quem olha.
@immutable
class LeagueStagePodiumStep {
  const LeagueStagePodiumStep({
    required this.place,
    required this.placeLabel,
    required this.teamId,
    required this.nameLines,
    required this.initials,
    required this.semanticLabel,
  });

  /// 1, 2 ou 3.
  final int place;

  /// "1º".
  final String placeLabel;
  final String teamId;

  /// Um nome por linha: ["Marina Prado", "Jú Sampaio"]. Equipe com nome
  /// próprio vem numa linha só.
  final List<String> nameLines;

  /// Iniciais de cada atleta, na ordem de [nameLines]: ["MP", "JS"].
  final List<String> initials;

  /// "1º lugar: Marina Prado e Jú Sampaio. Perfil da dupla".
  final String semanticLabel;
}

/// Etapa encerrada.
@immutable
class LeagueStageFinishedPage extends LeagueSeasonPage {
  const LeagueStageFinishedPage({
    required this.stageId,
    required this.stageLabel,
    required this.tournamentId,
    required this.tournamentName,
    required this.dateLine,
    required this.placeLine,
    required this.sport,
    this.statusLabel = 'Encerrada',
    this.dateTitle = '',
    this.coverUrl,
    this.viewerResult,
    this.missedNote,
    this.enrolledLabel,
    this.podiumCategoryName = '',
    this.podium = const [],
    this.scoredLabel,
    this.otherTournaments = const [],
  });

  final String stageId;
  final String stageLabel;

  /// Vazio quando o torneio não está no catálogo (cancelado, só por link).
  final String tournamentId;
  final String tournamentName;

  /// "Encerrada"; "Sem resultados" na etapa que passou sem torneio no catálogo
  /// e sem ninguém pontuando.
  final String statusLabel;

  /// "10 e 11 out 2026, sáb e dom".
  final String dateLine;

  /// A data em corpo grande, para quem não disputa a liga: "10 e 11 out".
  /// Vazio sem data.
  final String dateTitle;
  final String placeLine;
  final String sport;
  final String? coverUrl;

  /// Nulo para quem não pontuou na etapa.
  final LeagueStageViewerResult? viewerResult;

  /// Só para quem disputa a liga e não tem resultado nesta etapa (faltou, ou
  /// jogou e não pontuou): "Sem pontos nesta etapa. Seus outros 4 resultados
  /// contam." A primeira frase vai em corpo grande, o resto embaixo.
  final String? missedNote;

  /// Só para quem não disputa a liga: "38 duplas inscritas na etapa"; nulo sem
  /// o número.
  final String? enrolledLabel;

  /// Categoria do pódio (a de quem olha): "Feminino Intermediário".
  final String podiumCategoryName;

  /// Na ordem do desenho: 2º, 1º, 3º (sem os que faltarem). Vazio enquanto o
  /// ranking da etapa não tem campeão nesta categoria.
  final List<LeagueStagePodiumStep> podium;

  /// "14 duplas pontuaram"; nulo sem ninguém.
  final String? scoredLabel;
  final List<LeagueStageTournamentLink> otherTournaments;
}

/// Etapa prevista, ainda sem torneio publicado.
@immutable
class LeagueStagePlannedPage extends LeagueSeasonPage {
  const LeagueStagePlannedPage({
    required this.stageLabel,
    required this.title,
    required this.message,
    this.statusLabel = 'Em breve',
    this.dateLine,
    this.standing,
  });

  /// "Etapa 6".
  final String stageLabel;
  final String statusLabel;

  /// Nome que o organizador deu à etapa; sem nome próprio, repete
  /// [stageLabel].
  final String title;

  /// "Janeiro de 2027", ou o texto de data que o organizador escreveu.
  final String? dateLine;

  /// "O torneio desta etapa ainda não foi publicado. Ele aparece aqui quando
  /// as inscrições abrirem."
  final String message;
  final LeagueStageStandingNote? standing;
}

/// Uma vaga ocupada da Grande Final.
@immutable
class LeagueFinalSeat {
  const LeagueFinalSeat({
    required this.rankLabel,
    required this.name,
    required this.semanticLabel,
    this.isViewer = false,
  });

  /// "1º".
  final String rankLabel;

  /// Nome curto: "Marina e Jú"; equipe com nome próprio, o nome.
  final String name;
  final bool isViewer;
  final String semanticLabel;
}

/// O cartão do pé da Grande Final: quem olha, ou a última vaga.
@immutable
class LeagueFinalStanding {
  const LeagueFinalStanding({
    required this.rankLabel,
    required this.title,
    required this.note,
    required this.tone,
    required this.semanticLabel,
  });

  /// "9º".
  final String rankLabel;

  /// "Sua dupla, 560 pts"; para quem não disputa, "Aline e Teca, 640 pts".
  final String title;

  /// "Fora por 80 pts. Falta a Etapa 6.", "Dentro, com 120 pts de folga",
  /// "Última vaga hoje. Falta a Etapa 6."
  final String note;

  /// Verde dentro, amarelo fora, neutro para quem não disputa.
  final SpotlightTone tone;
  final String semanticLabel;
}

/// A Grande Final.
@immutable
class LeagueFinalPage extends LeagueSeasonPage {
  const LeagueFinalPage({
    required this.title,
    required this.subtitle,
    required this.insideTitle,
    required this.cutLabel,
    this.tournamentId = '',
    this.seats = const [],
    this.standing,
    this.emptyMessage,
  });

  /// "Grande Final".
  final String title;

  /// "Em março · 8 duplas por categoria"; com o torneio publicado, "20 e 21
  /// mar · 8 duplas por categoria".
  final String subtitle;

  /// O torneio da Grande Final; vazio enquanto não está no catálogo.
  final String tournamentId;

  /// "Dentro hoje no Feminino Intermediário"; com a temporada encerrada,
  /// "Classificadas no Feminino Intermediário".
  final String insideTitle;

  /// Quem ocupa as vagas hoje, na ordem do ranking (no máximo as vagas).
  final List<LeagueFinalSeat> seats;

  /// "Corte hoje: 640 pts"; com menos duplas que vagas, "Vagas abertas".
  final String cutLabel;

  /// Nulo sem ninguém no ranking da categoria.
  final LeagueFinalStanding? standing;

  /// "Ninguém pontuou nesta categoria ainda." quando [seats] está vazio.
  final String? emptyMessage;
}

// ── A inscrição da etapa aberta ─────────────────────────────────────────────

/// O que a ação da etapa faz.
enum LeagueStageActionKind {
  /// Abre a inscrição na categoria.
  register,

  /// Entra na fila de espera da categoria.
  waitlist,

  /// Volta ao convite ou ao pagamento que ficou pela metade.
  continueRegistration,

  /// Abre a inscrição já feita.
  viewRegistration,

  /// Abre o detalhe do torneio da etapa (sem inscrição a oferecer).
  openTournament,
}

/// A ação da etapa. Só `register`, `waitlist` e `continueRegistration` são
/// laranja; as outras duas vão no botão neutro.
@immutable
class LeagueStageAction {
  const LeagueStageAction({
    required this.kind,
    required this.label,
    this.categoryId,
  });

  final LeagueStageActionKind kind;

  /// "Inscrever-se na Etapa 6", "Entrar na fila da Etapa 6", "Continuar
  /// inscrição", "Ver minha inscrição", "Ver a etapa".
  final String label;
  final String? categoryId;

  bool get isPrimary =>
      kind == LeagueStageActionKind.register ||
      kind == LeagueStageActionKind.waitlist ||
      kind == LeagueStageActionKind.continueRegistration;
}

/// Categoria, preço e vagas da etapa aberta para quem olha.
@immutable
class LeagueStageCategoryOffer {
  const LeagueStageCategoryOffer({
    required this.categoryName,
    required this.priceLabel,
    required this.spotsLabel,
    required this.tone,
    this.priceCaption = '',
    this.deadlineLabel,
    this.spotsCounter,
    this.enrolled = 0,
    this.total = 0,
    this.blockedMessage,
  });

  /// "Feminino Intermediário".
  final String categoryName;

  /// "R$ 180" ou "Gratuita".
  final String priceLabel;

  /// "por dupla"; vazio em inscrição gratuita.
  final String priceCaption;

  /// "até qui 14 jan, 23:59"; nulo sem prazo.
  final String? deadlineLabel;

  /// "Sobram 3 vagas", "Última vaga", "Lotada", "Vagas a confirmar".
  final String spotsLabel;

  /// "9/12 duplas"; nulo sem capacidade definida.
  final String? spotsCounter;

  /// Para as marcas de vaga: [enrolled] de [total]. `total == 0` = sem
  /// capacidade definida (não desenha marcas).
  final int enrolled;
  final int total;

  /// Verde; amarelo perto de lotar; cinza lotada.
  final SpotlightTone tone;

  /// Por que quem olha não pode entrar nesta categoria ("Categoria feminina.");
  /// nulo quando pode.
  final String? blockedMessage;
}

/// O bloco de inscrição de uma [LeagueStageOpenPage].
@immutable
class LeagueStageOfferView {
  const LeagueStageOfferView({
    required this.action,
    this.category,
    this.myStatus,
    this.myStatusTone = SpotlightTone.win,
  });

  /// Nulo quando o torneio não tem a categoria de quem olha.
  final LeagueStageCategoryOffer? category;

  /// "Inscrição confirmada", "Falta pagar a inscrição", "Você está na fila de
  /// espera"; nulo para quem não está inscrito.
  final String? myStatus;
  final SpotlightTone myStatusTone;
  final LeagueStageAction action;
}

// ── O ranking ───────────────────────────────────────────────────────────────

/// A faixa presa embaixo, com o ranking recolhido.
@immutable
class LeagueSeasonStrip {
  const LeagueSeasonStrip({
    required this.eyebrow,
    required this.title,
    required this.semanticLabel,
    this.rankLabel = '',
    this.status,
    this.statusTone = SpotlightTone.neutral,
  });

  /// "9º"; vazio sem ninguém no ranking.
  final String rankLabel;

  /// "Ranking · Feminino Intermediário"; sem categorias, "Ranking".
  final String eyebrow;

  /// "Você, 560 pts"; para quem não disputa, "Marina e Jú, 1.900 pts"; vazio,
  /// "Ninguém pontuou ainda".
  final String title;

  /// "fora da final", "na zona da final"; nulo sem Grande Final ou para quem
  /// não disputa.
  final String? status;
  final SpotlightTone statusTone;
  final String semanticLabel;
}

/// O ranking de uma categoria, por dupla e por atleta.
@immutable
class LeagueSeasonCategory {
  const LeagueSeasonCategory({
    required this.id,
    required this.name,
    required this.progressNote,
    required this.teams,
    required this.athletes,
    this.isViewerCategory = false,
    this.teamsLabel = 'Duplas',
    this.barsNote,
  });

  final String id;
  final String name;

  /// A categoria de quem olha: leva o ícone de pessoa no trilho.
  final bool isViewerCategory;

  /// "Após 5 de 6 etapas."
  final String progressNote;

  /// Legenda das barrinhas: "Barra vazada: descartada." Nulo quando a liga
  /// não descarta resultado.
  final String? barsNote;

  /// Rótulo do lado das equipes no seletor: "Duplas", "Equipes".
  final String teamsLabel;
  final LeagueSeasonBoard teams;
  final LeagueSeasonBoard athletes;
}

/// Uma lista do ranking.
@immutable
class LeagueSeasonBoard {
  const LeagueSeasonBoard({
    this.rows = const [],
    this.cutAfterIndex,
    this.cutLabel = '',
    this.emptyMessage = '',
  });

  final List<LeagueSeasonRow> rows;

  /// Índice da última linha dentro da Grande Final: a marca de corte vem logo
  /// depois dela. Nulo sem Grande Final, com menos linhas que vagas, e sempre
  /// no ranking por atleta (as vagas são por dupla).
  final int? cutAfterIndex;

  /// "Até aqui, Grande Final".
  final String cutLabel;

  /// "Ninguém pontuou nesta categoria ainda. O ranking aparece depois da
  /// primeira etapa jogada."
  final String emptyMessage;
}

/// Como uma etapa pesa no total de uma linha.
enum LeagueSeasonResultKind {
  /// Jogou e o resultado entra na soma.
  counted,

  /// Jogou e o resultado foi descartado (ficou fora dos N melhores).
  discarded,

  /// A etapa foi jogada e esta dupla não pontuou nela.
  missed,

  /// A etapa ainda não foi jogada.
  pending,
}

/// A barrinha de uma etapa na linha fechada.
@immutable
class LeagueSeasonBar {
  const LeagueSeasonBar({required this.kind, this.fraction = 0});

  final LeagueSeasonResultKind kind;

  /// 0..1, os pontos da etapa sobre o maior resultado de etapa da categoria.
  /// Zero em `missed` e `pending`.
  final double fraction;
}

/// Uma etapa na campanha da linha aberta.
@immutable
class LeagueSeasonCampaignCell {
  const LeagueSeasonCampaignCell({
    required this.kind,
    required this.caption,
    required this.placeLabel,
    required this.pointsLabel,
    required this.pageIndex,
    required this.semanticLabel,
  });

  final LeagueSeasonResultKind kind;

  /// O mesmo de [LeagueSeasonMark.caption]: "ago".
  final String caption;

  /// "9º"; "–" em `missed` e `pending`.
  final String placeLabel;

  /// "120"; "sem pts" em `missed`; "aberta" ou "em breve" em `pending`.
  final String pointsLabel;

  /// Página da etapa em [LeagueSeasonView.pages], para o toque.
  final int pageIndex;

  /// "Etapa 4: 3º, 320 pts, descartado. Ir para a etapa".
  final String semanticLabel;
}

/// De quem é a linha, para o toque em "Perfil".
enum LeagueSeasonProfileKind { team, athlete }

/// Uma linha do ranking.
@immutable
class LeagueSeasonRow {
  const LeagueSeasonRow({
    required this.id,
    required this.rankLabel,
    required this.nameLines,
    required this.pointsLabel,
    required this.bars,
    required this.campaign,
    required this.summary,
    required this.profileKind,
    required this.profileLabel,
    required this.semanticLabel,
    this.isViewer = false,
    this.isOutsideCut = false,
  });

  /// Id da equipe ou do atleta (conforme [profileKind]).
  final String id;

  /// "9º".
  final String rankLabel;

  /// Dupla: um nome por linha, ["Bia Rezende (você)", "Lara Couto"]. Atleta ou
  /// equipe com nome próprio: uma linha.
  final List<String> nameLines;

  /// "560" (sem "pts": a unidade é desenhada ao lado).
  final String pointsLabel;

  /// A linha de quem olha: fundo próprio e presa ao pé da lista.
  final bool isViewer;

  /// Abaixo do corte da Grande Final: a colocação fica apagada.
  final bool isOutsideCut;

  /// Uma por etapa da temporada, na ordem.
  final List<LeagueSeasonBar> bars;

  /// Uma por etapa da temporada, na ordem.
  final List<LeagueSeasonCampaignCell> campaign;

  /// "Fez 2.220 pts. Descartou 320 da Etapa 4. 100 pts atrás do 1º."; só o
  /// total quando a soma não fecha com o servidor.
  final String summary;
  final LeagueSeasonProfileKind profileKind;

  /// "Perfil da dupla", "Perfil de Marina".
  final String profileLabel;

  /// "9º, Bia Rezende e Lara Couto, 560 pts".
  final String semanticLabel;
}

// ── A folha "Como pontua" ───────────────────────────────────────────────────

/// Uma etapa no exemplo de soma.
@immutable
class LeagueSeasonRuleBar {
  const LeagueSeasonRuleBar({
    required this.kind,
    required this.caption,
    required this.pointsLabel,
    this.fraction = 0,
  });

  final LeagueSeasonResultKind kind;

  /// "ago".
  final String caption;

  /// "120"; "sem pts"; "?" na etapa por jogar.
  final String pointsLabel;

  /// 0..1 sobre o maior resultado do exemplo.
  final double fraction;
}

@immutable
class LeagueSeasonRules {
  const LeagueSeasonRules({
    required this.title,
    required this.body,
    this.exampleBars = const [],
    this.exampleSum,
    this.finalTitle,
    this.finalBody,
    this.finalSpots = 0,
    this.regulation,
    this.organizerName,
    this.organizerId,
    this.organizerCaption,
  });

  /// "Valem os 4 melhores de 6"; quando tudo conta, "Todas as etapas contam".
  final String title;

  /// "Cada etapa dá pontos pela colocação da dupla. A partir do 5º resultado,
  /// o pior sai da conta."
  final String body;

  /// A campanha de quem olha (ou de quem lidera a categoria dele); vazio sem
  /// ninguém no ranking.
  final List<LeagueSeasonRuleBar> exampleBars;

  /// "Você: 120 + 200 + 120 + 120 = 560 pts"; nulo sem exemplo.
  final String? exampleSum;

  /// "As 8 primeiras vão à Grande Final"; nulo em liga sem Grande Final.
  final String? finalTitle;

  /// "Em março, 8 duplas de cada categoria."
  final String? finalBody;

  /// Vagas da Grande Final, para o desenho das caixas; 0 sem Grande Final.
  final int finalSpots;

  /// Texto que o organizador escreveu; nulo quando não escreveu.
  final String? regulation;
  final String? organizerName;

  /// Dono da liga, para abrir o perfil público; nulo quando a liga não traz.
  final String? organizerId;

  /// "Organiza a liga · Goiânia, GO".
  final String? organizerCaption;
}
