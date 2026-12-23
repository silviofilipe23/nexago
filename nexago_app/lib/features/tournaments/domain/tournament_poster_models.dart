/// O que a tela de detalhe do torneio (visual Pôster) mostra, já em texto.
///
/// Só dados: quem decide é `tournament_poster_logic.dart`, quem desenha são os
/// widgets em `presentation/widgets/tournament_poster/`. Nenhum widget lê
/// `TournamentDetail` direto para montar frase.
library;

import '../data/tournament_inscriptions_repository.dart';
import '../../athlete/domain/athlete_profile.dart';
import 'category_filter.dart';
import 'discovery_spotlight_models.dart';
import 'tournament_detail_model.dart';
import 'tournament_match_card_view_model.dart';
import 'tournament_poster_category_schedule.dart';
import 'tournament_review_logic.dart';

/// Em que momento do torneio o atleta abriu a tela.
enum TournamentPosterMoment {
  /// Antes do evento (inscrito ou não).
  upcoming,

  /// Dia de evento com partida do atleta ainda por jogar: a capa vira ingresso.
  gameDay,

  /// Evento rolando sem partida pendente do atleta hoje (visitante, eliminado
  /// ou dia encerrado para ele).
  running,

  /// Torneio concluído.
  finished,

  /// Torneio cancelado.
  cancelled,
}

/// Tudo o que entra na decisão. O relógio vem por parâmetro.
class TournamentPosterInput {
  const TournamentPosterInput({
    required this.tournament,
    required this.now,
    this.enrollmentByCategoryId = const {},
    this.enrollmentCountsResolved = false,
    this.registrationsByCategoryId = const {},
    this.waitlistByCategoryId = const {},
    this.registrationResolved = false,
    this.spotPassCategoryIds = const {},
    this.teamIdsByCategoryId = const {},
    this.cards = const [],
    this.profile,
    this.profileResolved = false,
    this.selectedCategoryId,
    this.reviewState = TournamentReviewCtaState.none,
    this.reviewClosesLabel,
    this.reviewBadge,
  });

  final TournamentDetail tournament;
  final DateTime now;

  /// `tournamentCategoryEnrollmentCountsProvider`; a chave pode ser o nome da
  /// categoria em torneio legado (resolver com
  /// `resolveInscriptionCountForOffer`).
  final Map<String, int> enrollmentByCategoryId;
  final bool enrollmentCountsResolved;

  /// `tournamentUserRegistrationsByCategoryProvider`. Inclui quem está na fila
  /// de espera: cruzar com [waitlistByCategoryId].
  final Map<String, UserCategoryRegistration> registrationsByCategoryId;
  final Map<String, bool> waitlistByCategoryId;

  /// Autenticação, inscrições **e fila de espera** já responderam. Antes disso
  /// não se oferece inscrição (evita piscar "Inscrever" para quem já está
  /// inscrito, ou "Continuar inscrição" para quem está na fila).
  final bool registrationResolved;

  /// `tournamentSpotPassCategoryIdsProvider`: categorias em que o organizador
  /// liberou uma vaga para o atleta. Nelas a lotação não bloqueia; prazo e
  /// categoria encerrada continuam valendo (o servidor recusa do mesmo jeito).
  final Set<String> spotPassCategoryIds;

  /// `tournamentUserTeamIdsByCategoryProvider`: categoria -> time do atleta.
  final Map<String, String> teamIdsByCategoryId;

  /// `tournamentMatchCardsProvider`: partidas com nomes e fotos dos lados.
  final List<TournamentMatchCardViewModel> cards;

  /// Perfil do atleta logado; nulo deslogado ou carregando.
  final AthleteProfile? profile;

  /// Com `false` nenhuma categoria é dada como bloqueada por perfil.
  final bool profileResolved;

  /// Categoria que o atleta marcou no carrossel.
  final String? selectedCategoryId;

  /// Convite de avaliação pós-evento (`tournamentReviewCtaState`).
  final TournamentReviewCtaState reviewState;

  /// "24/01", quando há convite.
  final String? reviewClosesLabel;

  /// "★ 4,6 · 23 avaliações" (`tournamentReviewBadgeLabel`); nulo sem números
  /// públicos.
  final String? reviewBadge;
}

/// A tela inteira.
class TournamentPosterView {
  const TournamentPosterView({
    required this.moment,
    required this.header,
    required this.facts,
    required this.venue,
    required this.action,
    this.capacity,
    this.myStatus,
    this.categories = const [],
    this.categoriesHint,
    this.categoryFilters = const [],
    this.schedule,
    this.athleteKnown = false,
    this.prizes,
    this.ticket,
    this.liveMatches = const [],
    this.podium = const [],
    this.predictionsOpen = false,
    this.showFocusEntry = false,
    this.regulation,
    this.footnote,
  });

  final TournamentPosterMoment moment;
  final PosterHeader header;
  final PosterFacts facts;
  final PosterVenue venue;

  /// Ação do polegar; `kind == none` esconde a barra.
  final PosterAction action;

  /// Vagas do torneio. Nulo quando não faz sentido mostrar (em andamento,
  /// concluído, cancelado) ou quando [myStatus] ocupa o lugar.
  final PosterCapacity? capacity;

  /// Situação da inscrição do atleta; nulo para quem não está inscrito.
  final PosterMyStatus? myStatus;

  /// Antes do evento, na ordem do atleta; durante e depois, na do organizador
  /// (ver [schedule]). Vazio = torneio sem categorias cadastradas.
  final List<PosterCategory> categories;

  /// "Você pode entrar em 4. A do seu nível vem primeiro."
  final String? categoriesHint;

  /// Pílulas de gênero da folha "Ver todas"; vazio com um gênero só.
  final List<CategoryFilterOption> categoryFilters;

  /// As categorias por horário; nulo antes do evento.
  final PosterCategorySchedule? schedule;

  /// O perfil do atleta já respondeu: dá para dizer o que ele pode jogar.
  final bool athleteKnown;

  /// Nulo sem prêmio em dinheiro.
  final PosterPrizes? prizes;

  /// Só em [TournamentPosterMoment.gameDay].
  final PosterTicket? ticket;

  /// Partidas em quadra agora, do torneio todo (no máximo 6).
  final List<PosterLiveMatch> liveMatches;

  /// Campeões por categoria; só categorias com a final decidida.
  final List<PosterPodiumEntry> podium;

  /// Há confronto definido: a linha de Palpites aparece.
  final bool predictionsOpen;

  /// O atleta tem partida no dia de hoje (mesmo já jogada): existe Modo Focus
  /// para abrir.
  final bool showFocusEntry;

  /// Texto do regulamento; nulo quando o organizador não escreveu.
  final String? regulation;

  /// Frase miúda no fim da tela ("Grupos, jogos e palpites aparecem aqui
  /// quando os confrontos forem definidos."); nulo quando não se aplica.
  final String? footnote;
}

/// Capa e barra fixa.
class PosterHeader {
  const PosterHeader({
    required this.title,
    required this.sport,
    required this.statusLabel,
    required this.statusTone,
    this.coverUrl,
    this.eyebrow = '',
    this.statusPulses = false,
    this.barSubtitle,
    this.dimmed = false,
    this.reviewBadge,
  });

  /// Nome do torneio.
  final String title;

  /// Código do esporte (`tournaments/{id}.sport`), para a arte de fallback.
  final String sport;
  final String? coverUrl;

  /// "VÔLEI DE PRAIA" ou "VÔLEI DE PRAIA · 2ª ETAPA"; vazio sem esporte.
  final String eyebrow;

  /// "Inscrições abertas", "Em andamento", "Cancelado"...
  final String statusLabel;
  final SpotlightTone statusTone;

  /// Ponto do selo pulsa (há jogo em quadra).
  final bool statusPulses;

  /// Segunda linha da barra fixa: "Em andamento · 2 jogos ao vivo". Nulo =
  /// barra só com o nome.
  final String? barSubtitle;

  /// Capa sem cor (cancelado).
  final bool dimmed;

  /// "★ 4,6 · 23 avaliações".
  final String? reviewBadge;
}

/// Quando e onde, uma vez só.
class PosterFacts {
  const PosterFacts({
    required this.dateTitle,
    required this.dateSubtitle,
    required this.placeTitle,
    this.placeSubtitle,
  });

  /// "16 e 17 jan", "16 jan", "30 jan a 2 fev".
  final String dateTitle;

  /// "sáb e dom, em 24 dias", "hoje, dia 1 de 2", "terminou há 3 dias".
  final String dateSubtitle;

  /// Nome do local ("Arena Areia Viva").
  final String placeTitle;

  /// Cidade; nulo quando é o placeholder "Cidade a confirmar".
  final String? placeSubtitle;
}

/// Vagas do torneio inteiro.
class PosterCapacity {
  const PosterCapacity({
    required this.label,
    this.counter,
    this.fill,
    this.tone = SpotlightTone.win,
    this.note,
  });

  /// "10 vagas restantes", "Última vaga", "Lotado", "Vagas a confirmar".
  final String label;

  /// "38/48 duplas" (unidade certa: duplas, equipes, atletas, inscrições).
  final String? counter;

  /// 0..1; nulo sem capacidade definida (sem barra).
  final double? fill;

  /// Verde; amarelo a partir de 90% de ocupação; cinza (`muted`) lotado.
  final SpotlightTone tone;

  /// "Inscrições até qui 14 jan, 23:59", "Inscrições abrem em 05/01 às
  /// 12:00", "Inscrições encerradas".
  final String? note;
}

/// Situação da inscrição do atleta, no lugar das vagas.
class PosterMyStatus {
  const PosterMyStatus({
    required this.title,
    required this.tone,
    this.detail,
    this.categoryId,
  });

  /// "Inscrição confirmada", "Falta pagar a inscrição", "Falta sua dupla
  /// aceitar o convite", "Você está na fila de espera".
  final String title;
  final SpotlightTone tone;

  /// Nome da categoria (ou "2 categorias").
  final String? detail;

  /// Categoria a que o status se refere, quando é uma só.
  final String? categoryId;
}

/// O que tocar no cartão da categoria prepara.
enum PosterCategoryAction { register, waitlist, viewRegistration, none }

/// O que a categoria é para este atleta, na ordem em que o trilho mostra.
enum PosterCategoryStanding {
  /// Inscrito ou na fila.
  mine,

  /// O organizador liberou uma vaga para ele.
  spotPass,

  /// A do nível dele.
  myLevel,
  open,

  /// Só aceita fila de espera.
  waitlist,

  /// Gênero, nível ou idade não deixam.
  blocked,

  /// Encerrada, lotada sem fila ou em breve.
  unavailable,
}

/// Um cartão do carrossel (antes) ou uma linha da lista (durante e depois).
class PosterCategory {
  const PosterCategory({
    required this.id,
    required this.name,
    required this.kindLine,
    required this.priceLabel,
    required this.priceCaption,
    required this.spotsLabel,
    required this.action,
    this.prizeLabel,
    this.enrolled = 0,
    this.total = 0,
    this.spotsCounter,
    this.spotsTone = SpotlightTone.win,
    this.chipLabel,
    this.chipTone = SpotlightTone.muted,
    this.selected = false,
    this.blockedMessage,
    this.prizes = const [],
    this.isMine = false,
    this.standing = PosterCategoryStanding.open,
    this.formatLabel = '',
    this.spotsShortLabel = '',
    this.genderTag = '',
    this.startsAt,
    this.liveCount = 0,
    this.isCompleted = false,
    this.playsHere = false,
  });

  final String id;
  final String name;

  /// "Dupla feminina · Grupos + mata-mata".
  final String kindLine;

  /// "R$ 120" (sem centavos quando redondo), "Gratuita", "A confirmar".
  final String priceLabel;

  /// "por dupla", "por equipe", "por atleta"; vazio quando o preço não é
  /// número.
  final String priceCaption;

  /// Soma dos prêmios da categoria ("R$ 1.500"); nulo sem prêmio.
  final String? prizeLabel;

  /// Inscritos e capacidade. `total == 0` = capacidade indefinida (sem
  /// pontos nem barra).
  final int enrolled;
  final int total;

  /// "4 vagas restantes", "Última vaga", "Lotada", "Vagas a confirmar".
  final String spotsLabel;

  /// "12/16".
  final String? spotsCounter;
  final SpotlightTone spotsTone;

  /// Selo do cartão: "Do seu nível", "Você pode jogar", "Sua categoria", "Na
  /// fila de espera", "Só masculino", "Abaixo do seu nível", "Lotada", "Encerrada",
  /// "Em breve". Nulo enquanto o perfil não resolve.
  final String? chipLabel;
  final SpotlightTone chipTone;

  /// O que a barra de ação faz com esta categoria marcada.
  final PosterCategoryAction action;

  /// Pode ser marcada no carrossel (`action` é register ou waitlist e nada
  /// bloqueia o atleta).
  bool get selectable =>
      blockedMessage == null &&
      (action == PosterCategoryAction.register ||
          action == PosterCategoryAction.waitlist);

  /// É a marcada agora.
  final bool selected;

  /// Por que o atleta não pode se inscrever aqui (frase inteira, para a
  /// folha). Nulo quando pode.
  final String? blockedMessage;

  /// 1º, 2º, 3º... na ordem.
  final List<PosterPrizeLine> prizes;

  /// O atleta está inscrito (ou na fila) nesta categoria.
  final bool isMine;
  final PosterCategoryStanding standing;

  /// O formato em uma palavra ("Grupos"); vazio sem formato declarado.
  final String formatLabel;

  /// [spotsLabel] que cabe na linha da folha: "4 vagas", "Lotada".
  final String spotsShortLabel;

  /// `tournamentCategoryGenderTag`, para o filtro da folha.
  final String genderTag;

  /// Quando a categoria começa; nulo sem horário próprio.
  final DateTime? startsAt;

  /// Partidas em quadra agora.
  final int liveCount;
  final bool isCompleted;

  /// Inscrito de verdade: na fila não joga.
  final bool playsHere;

  /// Não há o que o atleta faça aqui: aparece apagada.
  bool get isDimmed => !selectable && !isMine;
}

class PosterPrizeLine {
  const PosterPrizeLine({
    required this.positionLabel,
    required this.amountLabel,
    this.highlight = false,
  });

  /// "1º", "2º", "3º".
  final String positionLabel;

  /// "R$ 900".
  final String amountLabel;

  /// Primeiro lugar.
  final bool highlight;
}

/// Seção Premiação.
class PosterPrizes {
  const PosterPrizes({
    required this.totalLabel,
    required this.caption,
    this.rows = const [],
  });

  /// "R$ 6.000".
  final String totalLabel;

  /// "em prêmios, divididos por categoria" / "em prêmios".
  final String caption;

  /// Uma linha por categoria com prêmio; vazio quando o prêmio é só do
  /// torneio.
  final List<PosterPrizeRow> rows;
}

class PosterPrizeRow {
  const PosterPrizeRow({
    required this.categoryId,
    required this.title,
    this.subtitle,
    this.first,
    this.second,
    this.third,
  });

  final String categoryId;

  /// Nome da categoria.
  final String title;

  /// Linha de apoio (formato), opcional.
  final String? subtitle;

  /// "R$ 900"; nulo quando a posição não tem prêmio.
  final String? first;
  final String? second;
  final String? third;
}

/// Endereço e rota.
class PosterVenue {
  const PosterVenue({
    required this.title,
    required this.mapsQuery,
    this.subtitle,
  });

  /// Endereço; sem endereço, o nome do local.
  final String title;

  /// Bairro ou cidade.
  final String? subtitle;

  /// Texto para abrir no mapa (`tournamentMapsQuery`).
  final String mapsQuery;
}

/// Linha do organizador (montada pela página com os providers do perfil
/// público).
class PosterOrganizer {
  const PosterOrganizer({
    required this.name,
    this.logoUrl,
    this.reputation,
    this.organizerId,
  });

  final String name;
  final String? logoUrl;

  /// "★ 4,7 (86 avaliações em 5 torneios)" (`organizerReputationLabel`).
  final String? reputation;

  /// Não nulo = a linha abre o perfil público.
  final String? organizerId;
}

class PosterAvatar {
  const PosterAvatar({required this.initials, this.photoUrl});

  final String initials;
  final String? photoUrl;
}

/// Faixa "Quem já está dentro".
class PosterTeamsPreview {
  const PosterTeamsPreview({required this.teams, this.moreCount = 0});

  /// No máximo 6.
  final List<PosterTeam> teams;

  /// Quantas equipes ficaram de fora da faixa.
  final int moreCount;
}

class PosterTeam {
  const PosterTeam({
    required this.teamId,
    required this.label,
    required this.fullName,
    required this.members,
  });

  final String teamId;

  /// "Bia e Lu" (primeiros nomes); em equipe de 3 ou mais, o nome da equipe.
  final String label;

  /// Nome completo, para o leitor de tela.
  final String fullName;
  final List<PosterAvatar> members;
}

enum PosterActionKind {
  register,
  waitlist,
  continueRegistration,
  focus,
  review,
  none,
}

/// A ação do polegar.
class PosterAction {
  const PosterAction({
    required this.kind,
    this.label = '',
    this.caption,
    this.value,
    this.categoryId,
  });

  const PosterAction.none() : this(kind: PosterActionKind.none);

  final PosterActionKind kind;

  /// "Inscrever minha dupla", "Inscrever", "Entrar na fila", "Continuar
  /// inscrição", "Entrar no Modo Focus", "Avaliar torneio".
  final String label;

  /// Linha miúda à esquerda: "a partir de", nome da categoria marcada,
  /// "Leva 10 segundos". Nulo = botão ocupa a barra inteira.
  final String? caption;

  /// Valor em destaque à esquerda: "R$ 120", "fecha em 24/01".
  final String? value;

  /// Categoria que a inscrição deve abrir já escolhida.
  final String? categoryId;
}

/// O ingresso do dia do jogo.
class PosterTicket {
  const PosterTicket({
    required this.matchId,
    required this.categoryId,
    required this.eyebrow,
    required this.timeLabel,
    required this.opponentsLabel,
    this.countdown,
    this.courtLabel,
    this.versusLead = 'contra',
    this.opponents = const [],
    this.isLive = false,
    this.lastResult,
    this.group,
    this.next,
  });

  final String matchId;
  final String categoryId;

  /// "Você joga", "Você está em quadra", "Chamaram seu jogo".
  final String eyebrow;

  /// "em 30 min", "em 2 h"; nulo sem horário ou já em quadra.
  final String? countdown;

  /// "15:40"; sem horário, "Hoje"; em quadra, o placar do set ("14 × 12").
  final String timeLabel;

  /// "Quadra 3"; nulo sem quadra definida.
  final String? courtLabel;

  /// "você e Bia Rocha contra" quando se sabe quem joga junto; senão
  /// "contra".
  final String versusLead;

  /// "Carol Nunes e Dani Farias"; adversário ainda indefinido: "A definir".
  final String opponentsLabel;
  final List<PosterAvatar> opponents;

  /// A partida já começou.
  final bool isLive;

  /// Último jogo do atleta hoje, já encerrado.
  final PosterTicketResult? lastResult;

  /// Posição no grupo; nulo fora de fase de grupos ou sem jogo encerrado.
  final PosterTicketGroup? group;

  /// O jogo seguinte do atleta no dia, depois deste.
  final PosterTicketNext? next;
}

class PosterTicketResult {
  const PosterTicketResult({
    required this.matchId,
    required this.title,
    required this.tone,
    required this.score,
    required this.opponentsLabel,
  });

  final String matchId;

  /// "Vitória às 13:20", "Derrota às 13:20".
  final String title;
  final SpotlightTone tone;

  /// "21 × 17" (um set) ou "2 × 1" (sets).
  final String score;
  final String opponentsLabel;
}

class PosterTicketGroup {
  const PosterTicketGroup({
    required this.categoryId,
    required this.poolId,
    required this.title,
    required this.rankLabel,
    this.caption,
  });

  final String categoryId;
  final String poolId;

  /// "Grupo B".
  final String title;

  /// "1º lugar".
  final String rankLabel;

  /// "passam 2 por grupo"; nulo quando a regra de classificação não é só por
  /// grupo.
  final String? caption;
}

class PosterTicketNext {
  const PosterTicketNext({
    required this.matchId,
    required this.timeLabel,
    required this.detail,
  });

  final String matchId;

  /// "17:00"; sem horário, "Depois".
  final String timeLabel;

  /// "Quadra 2 · Tati Melo e Nina Costa".
  final String detail;
}

/// Um jogo em quadra agora.
class PosterLiveMatch {
  const PosterLiveMatch({
    required this.matchId,
    required this.categoryId,
    required this.courtLabel,
    required this.phaseLine,
    required this.teamA,
    required this.teamB,
    required this.scoreA,
    required this.scoreB,
    this.isMine = false,
  });

  final String matchId;
  final String categoryId;

  /// "Quadra 2"; vazio sem quadra.
  final String courtLabel;

  /// "Masculino Intermediário · Grupo A".
  final String phaseLine;
  final String teamA;
  final String teamB;

  /// Placar corrente de cada lado ("14", "12"); "–" sem placar.
  final String scoreA;
  final String scoreB;

  /// É uma partida do atleta.
  final bool isMine;
}

/// Campeão de uma categoria.
class PosterPodiumEntry {
  const PosterPodiumEntry({
    required this.categoryId,
    required this.categoryName,
    required this.championLabel,
    this.players = const [],
  });

  final String categoryId;
  final String categoryName;

  /// "Bia Rocha e Lu Prado".
  final String championLabel;
  final List<PosterAvatar> players;
}
