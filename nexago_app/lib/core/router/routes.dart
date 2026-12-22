/// Caminhos e nomes de rotas (uso com [GoRouter]).
abstract final class AppRoutes {
  AppRoutes._();

  /// Raiz `/` redireciona para [discover] (ver [GoRouter]).
  static const String home = '/';

  /// Atleta: quadras disponíveis (lista / descoberta).
  static const String discover = '/discover';

  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  /// Seleção de papel após login (multi-role).
  static const String roleSelection = '/auth/role-selection';

  /// Loading pós-login / cold start autenticado.
  static const String authLoading = '/auth/loading';

  /// Home do organizador de torneio.
  static const String organizerHome = '/organizer';

  /// Home do modo Professor (papel `professor`): aulas de hoje, chamada,
  /// Minhas arenas e reserva como professor. As telas de vínculo e de chamada
  /// seguem em `/athlete/professor/...` (links de push já gravados).
  static const String professorHome = '/professor';

  /// Home do modo Centro de treinamento (papel `center`): a agenda do centro
  /// escolhido. As telas de aula, turma, hoje e check-in seguem em
  /// `/athlete/professor/centros/...` (abertas em qualquer papel e nos pushes).
  static const String centerHome = '/centro';

  /// Abas do modo Professor (shell com a barra inferior): Alunos e Mais.
  static const String professorStudents = '/professor/alunos';

  /// Fase 7 — Mensagens (aba). Conversa, modelos e horário sem a barra.
  static const String professorMessages = '/professor/mensagens';
  static const String professorMessageTemplates =
      '/professor/mensagens/respostas-rapidas';
  static const String professorServiceHours =
      '/professor/mensagens/atendimento';
  static const String professorConversation =
      '/professor/mensagens/:conversationId';

  /// Mensagens do ATLETA com os professores (modo Atleta).
  static const String athleteMessages = '/mensagens';
  static const String athleteConversation = '/mensagens/:conversationId';

  /// Fase 5 — Agenda (aba). Telas internas sem a barra.
  static const String professorAgenda = '/professor/agenda';
  static const String professorAgendaSession =
      '/professor/agenda/aula/:sessionId';
  static const String professorAgendaLesson =
      '/professor/agenda/particular/:bookingId';
  static const String professorBlockNew = '/professor/agenda/bloqueio';
  static const String professorBlockEdit =
      '/professor/agenda/bloqueio/:blockId';
  static const String professorCalendarSync = '/professor/agenda/sincronizar';
  static const String professorMore = '/professor/mais';

  /// Aluno do professor (sem a barra): `/professor/alunos/:arenaId/:studentId`.
  static const String professorStudent =
      '/professor/alunos/:arenaId/:studentId';

  /// Perfil público do aluno aberto pelo professor (I2–I6).
  static const String professorStudentProfile =
      '/professor/alunos/:arenaId/:studentId/perfil/:athleteId';

  /// Minhas turmas (sem a barra), aberta pelo Mais.
  static const String professorClasses = '/professor/mais/turmas';

  /// Turma própria do independente com horário fixo de quadra (B10).
  static const String professorOwnClassNew =
      '/professor/mais/turmas/nova-propria';
  static const String professorOwnClass =
      '/professor/mais/turmas/propria/:classId';

  /// Fase 2 — ações do professor da equipe nas Aulas da arena (sem a barra).
  static const String professorAddStudent = '/professor/acoes/adicionar';
  static const String professorEnroll = '/professor/acoes/:arenaId/matricular';
  static const String professorConvertTrial =
      '/professor/acoes/:arenaId/experimental';
  static const String professorNewLesson =
      '/professor/acoes/:arenaId/nova-aula';
  static const String professorMakeup =
      '/professor/acoes/:arenaId/reposicao/:studentId';
  static const String professorWaitlist =
      '/professor/acoes/:arenaId/espera/:classId';
  static const String professorNotice = '/professor/acoes/:arenaId/comunicado';

  /// Fase 3 — carteira do professor independente (Mais › Dinheiro, sem a barra).
  /// Comunicados do professor (Mais › Alunos e aulas), sem a barra.
  static const String professorNotices = '/professor/mais/comunicados';
  static const String professorNoticeNew = '/professor/mais/comunicados/novo';
  static const String professorNoticeReport =
      '/professor/mais/comunicados/:noticeId';
  static const String professorNoticeEdit =
      '/professor/mais/comunicados/:noticeId/editar';

  /// Comunicado da gestão da arena para o professor (F6, push
  /// `arena_professor_notice`).
  static const String professorArenaNotice =
      '/professor/mais/comunicados/arena/:noticeId';

  /// Comunicado do professor para o ATLETA (push `professor_notice`). Abre no
  /// modo Atleta.
  static const String professorNoticeForStudent = '/aviso-professor/:noticeId';

  /// Pagamento ao professor independente confirmado (B17) e o comprovante
  /// (B19), no modo Atleta. Abre pela Agenda (volta do Asaas) e pelo push
  /// `professor_charge_paid`.
  static const String lessonPaymentConfirmed = '/pagamento-aula/:chargeId';
  static const String lessonPaymentReceipt =
      '/pagamento-aula/:chargeId/comprovante';

  /// Avaliações dos alunos (fase 8), sem a barra.
  static const String professorEvaluations = '/professor/mais/avaliacoes';
  static const String professorEvaluate =
      '/professor/mais/avaliacoes/:athleteId';

  /// Avaliações recebidas pelo ATLETA (modo Atleta).
  static const String athleteEvaluations = '/avaliacoes';
  static const String athleteEvaluation = '/avaliacao/:evaluationId';

  /// Fase 10 — Disponibilidade para particulares (A10, Mais › Alunos e
  /// aulas) e, no modo Atleta, as particulares do aluno e o agendamento.
  static const String professorAvailability = '/professor/mais/disponibilidade';
  static const String athletePrivateLessons = '/particulares';
  static const String athletePrivateLessonBook =
      '/particulares/agendar/:professorUid';

  /// Planos de aula (H1) e o editor (H2, `?kind=&refId=`), sem a barra.
  /// `/professor/mais/planos` já é dos planos de cobrança da carteira.
  static const String professorLessonPlans = '/professor/mais/planos-de-aula';
  static const String professorLessonPlanEditor =
      '/professor/mais/planos-de-aula/editar';

  /// Modo aula (H6, `?planId=`) e o registro pós-aula (H7, `?planId=`).
  static const String professorLessonLive =
      '/professor/mais/planos-de-aula/aula';
  static const String professorLessonReview =
      '/professor/mais/planos-de-aula/registro';

  /// Treinos do ATLETA (canvas "Atleta — Treinos"): hub e as telas dele.
  static const String athleteTrainings = '/treinos';
  static const String athleteTrainingClasses = '/treinos/aulas';
  static const String athleteTrainingFeedbacks = '/treinos/feedbacks';

  /// Avaliar aulas: "Como foi?" (A1), o formulário de um treino (A2–A6, a
  /// chave é a de `classReviewKey`, `?n=` traz as estrelas do A1) e "Minhas
  /// avaliações" (A7).
  static const String athleteTrainingReviewStart = '/treinos/avaliar';
  static const String athleteTrainingReview = '/treinos/avaliar/:key';
  static const String athleteTrainingReviews = '/treinos/avaliacoes';
  static const String athleteTrainingEvolution = '/treinos/evolucao';
  static const String athleteTrainingProfessors = '/treinos/professores';
  static const String athleteTrainingFindProfessor = '/treinos/encontrar';
  static const String athleteTrainingProfessorProfile =
      '/treinos/professor/:professorUid';
  static const String athleteTrainingHomework = '/treinos/tarefa/:viewId';
  static const String athleteTrainingPlans = '/treinos/planos';

  /// Escolher reposição com o crédito (T7, `?credito=`) e check-in na arena
  /// (T5).
  static const String athleteTrainingMakeup = '/treinos/reposicao';
  static const String athleteTrainingCheckIn = '/treinos/checkin/:sessionId';

  /// Treinos por origem (Treinos v2): agenda unificada (O2) e o detalhe de
  /// cada vínculo — particular (O4), turma de arena (O5), centro de
  /// treinamento (O6) e a aula do centro (O7).
  static const String athleteTrainingAgenda = '/treinos/agenda';

  /// Aba "Mais" do shell de Meus treinos: os atalhos que não são aba.
  static const String athleteTrainingMore = '/treinos/mais';
  static const String athleteTrainingPrivateLink =
      '/treinos/particular/:professorUid';
  static const String athleteTrainingArenaClass =
      '/treinos/arena/:enrollmentId';
  static const String athleteTrainingCenter = '/treinos/centro/:centerId';
  static const String athleteTrainingCenterSession =
      '/treinos/centro/:centerId/aula/:sessionId';

  /// Fatura do centro no app (F2, destino do push da cobrança) e "Adicionar
  /// treino" com o convite do centro (O3).
  static const String athleteTrainingCenterInvoice =
      '/treinos/centro/:centerId/fatura/:invoiceId';

  /// Contratos do aluno no centro: lista (K6), leitura (K7, destino do push
  /// `training_center_contract`), assinatura (K8) e confirmação (K9).
  static const String athleteTrainingCenterContracts =
      '/treinos/centro/:centerId/contratos';
  static const String athleteTrainingCenterContract =
      '/treinos/centro/:centerId/contrato/:contractId';
  static const String athleteTrainingCenterContractSign =
      '/treinos/centro/:centerId/contrato/:contractId/assinar';
  static const String athleteTrainingCenterContractSigned =
      '/treinos/centro/:centerId/contrato/:contractId/assinado';

  /// Minha matrícula no centro (T5, destino do push
  /// `training_center_enrollment_request`): trancar, pausa por lesão (T6/T7)
  /// e cancelar (T8–T10).
  static const String athleteTrainingCenterEnrollment =
      '/treinos/centro/:centerId/matricula/:enrollmentId';
  static const String athleteTrainingCenterEnrollmentPause =
      '/treinos/centro/:centerId/matricula/:enrollmentId/trancar';
  static const String athleteTrainingCenterEnrollmentInjury =
      '/treinos/centro/:centerId/matricula/:enrollmentId/lesao';
  static const String athleteTrainingCenterEnrollmentCancel =
      '/treinos/centro/:centerId/matricula/:enrollmentId/cancelar';
  static const String athleteTrainingAdd = '/treinos/adicionar';

  /// Plano da aula publicado para o ATLETA (H8, push
  /// `lesson_plan_published`) e a lista deles. Abrem no modo Atleta.
  static const String athleteLessonPlans = '/aula/planos';
  static const String athleteLessonPlan = '/aula/plano/:viewId';

  /// Ganhos do repasse (equipe da arena): saldo e saque por PIX.
  static const String professorEarnings = '/professor/mais/ganhos';
  static const String professorWithdraw = '/professor/mais/ganhos/sacar';
  static const String professorPixKey = '/professor/mais/ganhos/chave-pix';
  static const String professorWithdrawals = '/professor/mais/ganhos/saques';
  static const String professorPayoutAccount = '/professor/mais/conta';
  static const String professorWalletPlans = '/professor/mais/planos';
  static const String professorWallet = '/professor/mais/carteira';
  static const String professorWalletAddStudent =
      '/professor/mais/carteira/adicionar';
  static const String professorWalletStudent =
      '/professor/mais/carteira/aluno/:athleteId';
  static const String professorWalletCharge =
      '/professor/mais/carteira/aluno/:athleteId/cobrar';

  /// Perfil público do aluno da carteira, aberto pelo professor (I2–I6).
  static const String professorWalletStudentProfile =
      '/professor/mais/carteira/aluno/:athleteId/perfil';

  /// Convite do professor para o ATLETA entrar na carteira dele (push
  /// `professor_student_invite`). Abre no modo Atleta.
  static const String professorStudentInvite =
      '/convite-professor/:professorUid';
  static const String organizerWallet = '/organizer/wallet';

  /// Editor do perfil público do organizador (logo, capa, bio, WhatsApp).
  static const String organizerPublicProfileEdit = '/organizer/perfil-publico';

  /// O próprio perfil público visto de dentro do modo organizador — `/competir/**`
  /// é rota de atleta e o guard de papel devolveria o organizador à home.
  static const String organizerPublicProfilePreview =
      '/organizer/perfil-publico/visualizar';
  static const String organizerCreate = '/organizer/create';
  static const String organizerTournamentCreateExpress =
      '/organizer/tournaments/new/express';
  static const String organizerTournamentCreateIdentity =
      '/organizer/tournaments/new/identity';
  static const String organizerTournamentCreateLocation =
      '/organizer/tournaments/new/location';
  static const String organizerTournamentCreateCategories =
      '/organizer/tournaments/new/categories';
  static const String organizerTournamentCreateFormat =
      '/organizer/tournaments/new/format';
  static const String organizerTournamentCreateRegistration =
      '/organizer/tournaments/new/registration';
  static const String organizerTournamentCreatePrizes =
      '/organizer/tournaments/new/prizes';
  static const String organizerTournamentCreateRules =
      '/organizer/tournaments/new/rules';
  static const String organizerTournamentCreateReview =
      '/organizer/tournaments/new/review';
  static const String organizerTournamentPublished =
      '/organizer/tournaments/published';
  static const String organizerLeagueCreateIdentity =
      '/organizer/leagues/new/identity';
  static const String organizerLeagueCreateSeason =
      '/organizer/leagues/new/season';
  static const String organizerLeagueCreateCategories =
      '/organizer/leagues/new/categories';
  static const String organizerLeagueCreateRanking =
      '/organizer/leagues/new/ranking';
  static const String organizerLeagueCreateStages =
      '/organizer/leagues/new/stages';
  static const String organizerLeagueCreateReview =
      '/organizer/leagues/new/review';
  static const String organizerLeaguePublished = '/organizer/leagues/published';
  static const String organizerLeagueStageCreateLocation =
      '/organizer/leagues/:leagueId/stages/new/location';
  static const String organizerLeagueStageCreateCategories =
      '/organizer/leagues/:leagueId/stages/new/categories';
  static const String organizerLeagueStageCreateReview =
      '/organizer/leagues/:leagueId/stages/new/review';
  static const String organizerLeagueStagePublished =
      '/organizer/leagues/:leagueId/stages/published';

  /// Detalhe operacional do torneio (A3).
  static const String organizerTournamentDetail =
      '/organizer/tournaments/:tournamentId';

  static const String organizerTournamentUniforms =
      '/organizer/tournaments/:tournamentId/uniforms';

  static const String organizerTournamentCategories =
      '/organizer/tournaments/:tournamentId/categories';

  static const String organizerTournamentOverview =
      '/organizer/tournaments/:tournamentId/overview';

  static const String organizerTournamentFinancial =
      '/organizer/tournaments/:tournamentId/financial';

  static const String organizerTournamentOperations =
      '/organizer/tournaments/:tournamentId/operations';

  static const String organizerTournamentStaff =
      '/organizer/tournaments/:tournamentId/staff';

  static const String organizerTournamentAnnounce =
      '/organizer/tournaments/:tournamentId/announce';

  /// Avaliações dos atletas sobre o torneio (anônimas).
  static const String organizerTournamentReviews =
      '/organizer/tournaments/:tournamentId/reviews';

  /// Artes do Stories enviadas do painel web para o celular (push
  /// `organizer_stories_ready`): baixa e abre a folha de compartilhar.
  static const String organizerTournamentStories =
      '/organizer/tournaments/:tournamentId/stories/:shareId';

  /// Shell da categoria (E1).
  static const String organizerCategoryShell =
      '/organizer/tournaments/:tournamentId/categories/:categoryId';

  static const String organizerCategorySeeding =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/seeding';

  static const String organizerCategoryGenerateBracket =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/generate-bracket';

  static const String organizerCategoryFormat =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/format';

  static const String organizerCategoryCommunicate =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/communicate';

  static const String organizerCategoryBracket =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/bracket';

  static const String organizerCategoryTeams =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/teams';

  static const String organizerCategoryPayments =
      '/organizer/tournaments/:tournamentId/categories/:categoryId/payments';

  /// Central de partidas (G1).
  static const String organizerMatchCenter =
      '/organizer/tournaments/:tournamentId/matches';

  static const String organizerMatchQueue =
      '/organizer/tournaments/:tournamentId/matches/queue';

  static const String organizerMatchCourts =
      '/organizer/tournaments/:tournamentId/matches/courts';

  static const String organizerMatchSchedule =
      '/organizer/tournaments/:tournamentId/matches/schedule';

  static const String organizerMatchSchedulePick =
      '/organizer/tournaments/:tournamentId/matches/schedule/pick';

  static const String organizerMatchScheduleTime =
      '/organizer/tournaments/:tournamentId/matches/schedule/pick/:matchId/time';

  static const String organizerMatchAutoSchedule =
      '/organizer/tournaments/:tournamentId/matches/auto-schedule';

  static const String organizerMatchInsights =
      '/organizer/tournaments/:tournamentId/matches/insights';

  static const String organizerMatchCheckIn =
      '/organizer/tournaments/:tournamentId/matches/:matchId/check-in';

  static const String organizerMatchLive =
      '/organizer/tournaments/:tournamentId/matches/:matchId/live';

  static const String organizerMatchQuickScore =
      '/organizer/tournaments/:tournamentId/matches/:matchId/quick-score';

  /// Telão da categoria King of the Court — segue a rodada que está valendo.
  static const String publicKocBoard =
      '/tournaments/:tournamentId/koc-board/:categoryId';

  /// Mesa da rodada King of the Court.
  static const String organizerKocTable =
      '/organizer/tournaments/:tournamentId/matches/:matchId/koc';

  static const String organizerMatchValidate =
      '/organizer/tournaments/:tournamentId/matches/:matchId/validate';

  static const String organizerMatchSummary =
      '/organizer/tournaments/:tournamentId/matches/:matchId/summary';

  /// Transmissão pública (J2).
  static const String publicMatchLive =
      '/torneios/:tournamentId/ao-vivo/:matchId';

  /// Reservas do atleta (`arenaBookings`).
  static const String myBookings = '/my-bookings';

  /// Arenas favoritas do atleta (fluxo Reservar).
  static const String favoriteArenas = '/reservar/favoritas';

  /// Perfil do atleta (Firestore `athletes/{uid}`).
  static const String athleteProfile = '/athlete/profile';

  /// Edição do perfil do atleta.
  static const String athleteProfileEdit = '/athlete/profile/edit';

  /// Completar perfil (passos + XP).
  static const String athleteCompleteProfile = '/athlete/profile/complete';

  /// Objetivos do perfil (passo de completar perfil).
  static const String athleteProfileGoals = '/athlete/profile/goals';

  /// Conquistas / badges do atleta.
  static const String athleteAchievements = '/athlete/achievements';

  static const String athleteSettings = '/athlete/settings';

  /// Convide um amigo (programa de indicação).
  static const String athleteReferral = '/athlete/referral';

  /// Novidades do app: lista, stories pós-atualização e detalhe.
  /// `appNewsStories` é literal e deve vir ANTES de [appNewsDetail] no
  /// router (senão "stories" casa como :featureId).
  static const String appNews = '/athlete/novidades';

  /// Retrospectiva anual do atleta ("Seu ano na areia"), em stories.
  static const String yearRecap = '/athlete/retrospectiva/:year';

  static String yearRecapFor(int year) => '/athlete/retrospectiva/$year';

  /// Presente de aniversário do ano ("Meu presente"). O push `birthday_gift`
  /// abre esta rota (`functions/src/birthday-gifts.ts`).
  static const String birthdayGift = '/athlete/aniversario/:year';

  static String birthdayGiftFor(int year) => '/athlete/aniversario/$year';
  static const String appNewsStories = '/athlete/novidades/stories';
  static const String appNewsDetail = '/athlete/novidades/:featureId';

  /// Central de ajuda: guias "como usar" de cada função (lista e guia).
  static const String appGuide = '/athlete/ajuda';
  static const String appGuideTopic = '/athlete/ajuda/:topicId';

  /// Blog do atleta: feed, Salvos e lendo, e leitura do post. `blogSaved` é
  /// literal e deve vir ANTES de [blogPost] no router (senão "salvos" casa
  /// como :postId).
  static const String blog = '/athlete/blog';
  static const String blogSaved = '/athlete/blog/salvos';
  static const String blogPost = '/athlete/blog/:postId';

  /// Clube de Vantagens Nexa: vitrine, parceiro e formulário "Quero
  /// contratar". A origem da visita vai em `?origem=` (ver `BenefitSource`).
  /// `benefitsMine` e `benefitsSearch` são literais e devem vir ANTES de
  /// [benefitsPartner] no router (senão "meus"/"busca" casam como :partnerId).
  static const String benefitsClub = '/athlete/clube';
  static const String benefitsMine = '/athlete/clube/meus';
  static const String benefitsSearch = '/athlete/clube/busca';
  static const String benefitsPartner = '/athlete/clube/:partnerId';
  static const String benefitsPartnerLead =
      '/athlete/clube/:partnerId/contratar';

  /// Sorteio nexaGO para atletas: lista e detalhe. Mesmo caminho do portal
  /// (link público `atleta.nexago.com.br/sorteios/:raffleId`, com `?ref=` no
  /// link de indicação) e do `url` do push `raffle_won`.
  static const String raffles = '/sorteios';
  static const String raffleDetail = '/sorteios/:raffleId';

  /// Ranking Escada (lista que sobe e desce, grupos de 4 por rodada): meus
  /// rankings, o ranking da divisão e o grupo da rodada. Destino dos pushes
  /// `ladder_*`, que vêm sem `url` (resolvidos pelo tipo).
  static const String ladders = '/ranking-escada';
  static const String ladderDetail = '/ranking-escada/:ladderId';
  static const String ladderGroup = '/ranking-escada/:ladderId/grupos/:groupId';

  /// Meu cashback (saldo, regras e extrato). Mesmo caminho do portal e do
  /// `url` dos pushes `cashback_released` / `cashback_expiring`.
  static const String athleteCashback = '/cashback';

  /// Cancelamento por chuva: escolha (remarcar ou guardar crédito) de uma
  /// reserva liberada pela arena. Os pushes `arena_weather_*` com `bookingId`
  /// abrem aqui (o `url` deles é `/my-bookings`, para os apps antigos).
  static const String bookingWeatherChoice = '/booking/:bookingId/rain';

  /// Avaliar a arena depois do horário. Abre pelo cartão de Minhas reservas e
  /// pelo botão "Avaliar experiência" do detalhe da reserva.
  static const String bookingArenaReview = '/booking/:bookingId/review';

  /// Detalhe da reserva só pelo id. Destino do push `arena_review_request`
  /// ("Como foi jogar na arena?"), cujo `url` é `/my-bookings` para os apps antigos.
  static const String bookingDetailsById = '/booking/:bookingId/details';

  /// Créditos de chuva do atleta (saldo por arena, validade, usados/vencidos).
  static const String athleteWeatherCredits = '/weather-credits';

  /// Listas de espera de quadra do atleta (aberta pela ampulheta da Agenda).
  static const String athleteWaitlist = '/athlete/lista-de-espera';

  /// Assinar a Agenda no calendário do celular (feed `.ics`).
  static const String athleteCalendarSync = '/athlete/agenda/calendario';

  /// Planos de horário da arena (atleta) — A1. Fora de `/arena/...` para não
  /// disputar com as rotas literais do gestor antes de [arenaDetail].
  static const String arenaSchedulePlans = '/planos-horario/:arenaId';

  /// A2 · escolher dias/horário/ciclo do plano. Query `oferta={entryId}`
  /// aceita a vaga da lista de espera; `trocar={subscriptionId}` troca o
  /// horário de uma assinatura.
  static const String arenaSchedulePlanSignup =
      '/planos-horario/:arenaId/:planId';

  /// A3 · Meu plano. Mesmo caminho do `url` dos pushes dos planos.
  static const String mySchedulePlans = '/meus-planos-horario';

  /// Pagamento de uma mensalidade do plano (Pix no app ou cartão).
  static const String schedulePlanPayment =
      '/meus-planos-horario/pagar/:chargeId';

  /// Meu contrato: contrato de mensalista do CRM da arena (`?id=` abre um
  /// contrato). Destino dos lembretes automáticos do contrato (`arena_crm_*`).
  static const String myArenaContract = '/meu-contrato';

  /// Contratos de aulas: o atleta contrata um plano de aulas da arena (plano →
  /// professor → dias → contrato) e assina pelo app. Fora de `/athlete/` de
  /// propósito: abre em qualquer papel.
  static const String classPlanSignup = '/aulas/contratar/:arenaId';

  /// Contratos de aulas do atleta (aluno) e do professor, os dois juntos.
  static const String classAgreements = '/contratos-aulas';

  /// Cancelar plano de aula (aviso prévio e multa). Fora de `/athlete/`.
  static const String classCancel = '/aulas/cancelar/:enrollmentId';

  /// Um contrato: leitura, comprovante e (professor) assinatura. Destino do
  /// push `professor_agreement_pending`.
  static const String classAgreement = '/contratos-aulas/:agreementId';

  /// Cobranças do atleta: tudo que ele paga num lugar (aulas, horário fixo,
  /// reservas e inscrições). `?aba=recorrentes|historico`, `?tipo=aulas|…`.
  static const String athleteBilling = '/cobrancas';

  /// Cartão salvo do atleta (débito automático dos planos) e o formulário
  /// de novo cartão (devolve `SavedPaymentCard` no pop).
  static const String savedPaymentCard = '/cartao';
  static const String paymentCardNew = '/cartao/novo';

  /// NexaSquad (embaixadores): telas internas, fora do shell (sem tab bar).
  /// Entrada pelo perfil e pela home; o push do convite abre [squadInvite].
  static const String squad = '/athlete/squad';
  static const String squadShare = '/athlete/squad/compartilhar';
  static const String squadEarnings = '/athlete/squad/ganhos';
  static const String squadRanking = '/athlete/squad/ranking';
  static const String squadBenefits = '/athlete/squad/beneficios';
  static const String squadInvite = '/athlete/squad/convite/:inviteId';

  /// Vínculos professor ↔ arena, lado do professor (Minhas arenas, detalhe e
  /// "Solicitação enviada"). Fora de `/arena/...` de propósito: lá
  /// `/arena/:arenaId` é a página pública da arena e engoliria estas rotas.
  /// Entrada pelos ajustes e pela página da arena; o push `professor_link_*`
  /// abre o detalhe.
  static const String professorArenas = '/athlete/professor/arenas';
  static const String professorArenaLink = '/athlete/professor/arenas/:linkId';

  /// Professor do CENTRO DE TREINAMENTO (P1–P9): agenda do dia, chamada e
  /// histórico da turma. Abrem em qualquer papel (`/athlete/professor/`).
  static const String centerCoachAgenda = '/athlete/professor/centros';
  static const String centerCoachSession =
      '/athlete/professor/centros/:centerId/aula/:sessionId';
  static const String centerCoachClass =
      '/athlete/professor/centros/:centerId/turma/:classId';

  /// Hoje no centro (gestão e recepção, G1).
  static const String centerCoachToday =
      '/athlete/professor/centros/:centerId/hoje';
  static const String centerCoachCheckin =
      '/athlete/professor/centros/:centerId/checkin';

  /// Alunos do centro (G9) e perfil do aluno (G10).
  static const String centerCoachStudents =
      '/athlete/professor/centros/:centerId/alunos';
  static const String centerCoachStudent =
      '/athlete/professor/centros/:centerId/alunos/:studentId';

  /// Novo aluno (conta NexaGO ou convite por e-mail); `?matricular=1` segue
  /// para a matrícula depois. Registrada antes de [centerCoachStudent].
  static const String centerCoachNewStudent =
      '/athlete/professor/centros/:centerId/alunos/novo';

  /// Alertas do centro (G3, owner/admin).
  static const String centerCoachAlerts =
      '/athlete/professor/centros/:centerId/alertas';

  /// Cobranças do centro (G15) e a cobrança com a baixa manual (G16).
  static const String centerCoachFinance =
      '/athlete/professor/centros/:centerId/financeiro';
  static const String centerCoachInvoice =
      '/athlete/professor/centros/:centerId/financeiro/:invoiceId';

  /// Lista de espera do centro (G14).
  static const String centerCoachWaitlist =
      '/athlete/professor/centros/:centerId/fila';

  /// Captação (C6): interessados e aulas experimentais; o cadastro no balcão
  /// (C7) fica em `captacao/novo` — registrada antes de qualquer
  /// `captacao/:x`.
  static const String centerCoachLeads =
      '/athlete/professor/centros/:centerId/captacao';
  static const String centerCoachNewLead =
      '/athlete/professor/centros/:centerId/captacao/novo';

  /// Avaliação da aula experimental pelo professor (C8); `trialKey` é a chave
  /// do espelho `sessions/{id}.trials` (athleteId ou `l_{leadId}`).
  static const String centerCoachTrialReview =
      '/athlete/professor/centros/:centerId/aula/:sessionId/experimental/:trialKey';

  /// Mensagens da equipe do centro com os alunos (chat no lugar do
  /// WhatsApp) e a conversa.
  static const String centerCoachMessages =
      '/athlete/professor/centros/:centerId/mensagens';
  static const String centerCoachConversation =
      '/athlete/professor/centros/:centerId/mensagens/:conversationId';

  /// Turmas do centro (aba Turmas do professor; todas para a gestão).
  static const String centerCoachClasses =
      '/athlete/professor/centros/:centerId/turmas';

  /// Equipe do centro + convidar (G17/G18, owner/admin).
  static const String centerCoachTeam =
      '/athlete/professor/centros/:centerId/equipe';

  /// Assinatura da mensalidade do aluno (R6).
  static const String centerCoachSubscription =
      '/athlete/professor/centros/:centerId/alunos/:studentId/assinatura/:subscriptionId';

  /// Contratos do aluno na gestão (K5).
  static const String centerCoachStudentContracts =
      '/athlete/professor/centros/:centerId/alunos/:studentId/contratos';

  /// Matricular aluno (G11–G13); `?aluno=` já escolhe o aluno.
  static const String centerCoachEnroll =
      '/athlete/professor/centros/:centerId/matricular';

  /// Trancar e cancelar (gestão): pedidos dos alunos e o detalhe com o
  /// atestado (T11, destino do push `training_center_enrollment_request_staff`).
  static const String centerCoachExitRequests =
      '/athlete/professor/centros/:centerId/pedidos';
  static const String centerCoachExitRequest =
      '/athlete/professor/centros/:centerId/pedidos/:requestId';
  static const String professorLinkRequestSent =
      '/athlete/professor/arenas/:linkId/enviada';

  /// Chamada de uma aula que o usuário dá (vínculo com "Gerenciar as próprias
  /// aulas"); entrada pelo "Fazer chamada" do modo Professor.
  static const String professorClassAttendance =
      '/athlete/professor/aulas/:sessionId';

  /// G1 · Treino encerrado (depois da chamada / aula que já terminou) →
  /// "Compartilhar no story".
  static const String professorClassClosed =
      '/athlete/professor/aulas/:sessionId/encerrado';

  /// G3 · Aluno marcado no story do treino (push `class_story_tag`).
  static const String classStoryTag = '/story-do-treino/:tagId';

  /// Comunidade como página própria: com a Loja na barra inferior (flag
  /// `appConfig/store.enabled`), é o destino do "Ver todos" da Home e de
  /// `/discover?tab=comunidade`.
  static const String community = '/comunidade';

  /// Loja · vitrine (tela 01). Mesmo caminho do portal; deep link
  /// `nexago://loja`. Aceita `?categoria=`, `?colecao=` e `?q=` como o web.
  static const String store = '/loja';

  /// Busca da Loja em tela cheia (devolve o termo para a vitrine).
  static const String storeSearch = '/loja/busca';

  /// Página do produto (tela 02). Deep link `nexago://loja/produto/:id` ou
  /// `nexago://loja/p/:id`; aceita `?origem=` (analytics).
  static const String storeProduct = '/loja/produto/:productId';

  /// Personalizar (app 02b nome / 02c imagem), aberta pelo bloco
  /// "Personalize" da página do produto com o SKU escolhido (`?sku=`).
  static const String storeCustomize = '/loja/produto/:productId/personalizar';

  /// Todas as avaliações do produto (resumo, caimento, filtros e a lista),
  /// aberta pelo "Ver todas" da página do produto; `?tamanho=` é o valor do
  /// eixo Tamanho escolhido lá (liga o filtro "Tamanho M").
  static const String storeProductReviews =
      '/loja/produto/:productId/avaliacoes';

  /// Carrinho e checkout (app 03/04). Deep link `nexago://loja/carrinho`.
  static const String storeCart = '/loja/carrinho';

  /// Favoritos da Loja (app 09), aberta pelo coração do header da vitrine.
  /// Mesmo caminho do portal; tela interna, sem a barra inferior.
  static const String storeFavorites = '/loja/favoritos';

  /// Novo endereço / editar (app 05); `?id=` edita. Devolve o id salvo.
  static const String storeAddress = '/loja/endereco';

  /// Meus pedidos (app 08). Deep link `nexago://loja/pedidos`.
  static const String storeOrders = '/loja/pedidos';

  /// Pedido (app 06 Pix · 07 retirada). O checkout manda o Pix recém-criado
  /// pelo `extra` (o espelho `storeOrderViews` nasce ~1 s depois).
  static const String storeOrder = '/loja/pedidos/:orderId';

  /// Avaliar compra (app 08b, um produto por vez) e o agradecimento (08c).
  /// Só pedido entregue/retirado; na edição (30 dias) vem preenchida.
  static const String storeOrderReview = '/loja/pedidos/:orderId/avaliar';

  /// Esportes e níveis do atleta.
  static const String athleteSportsLevels = '/athlete/profile/sports-levels';

  /// Preferências de notificação do atleta.
  static const String athleteNotificationSettings =
      '/athlete/settings/notifications';

  /// Caixa de entrada de notificações do atleta.
  static const String athleteNotifications = '/athlete/notifications';

  /// Privacidade e segurança do atleta.
  static const String athletePrivacySecurity = '/athlete/settings/privacy';

  static const String athleteChangePassword =
      '/athlete/settings/privacy/change-password';

  static const String athleteActiveSessions =
      '/athlete/settings/privacy/sessions';

  /// Gamificação amplificada (protótipo Quest).
  static const String athleteQuest = '/athlete/quest';

  /// Trilha de elos (sistema de elos da gamificação).
  static const String athleteRankTrack = '/athlete/rank';

  /// "Como funciona": nível, elo e XP, ranking. `?aba=nivel|elo|ranking` e
  /// `?de=<aba>` quando aberta da própria tela daquela aba.
  static const String athleteHowItWorks = '/athlete/como-funciona';

  /// Histórico de partidas e torneios do atleta.
  static const String athleteMatchHistory = '/athlete/history';

  /// Detalhe de partida: `/athlete/history/match/:matchId`
  static const String athleteMatchDetail = '/athlete/history/match/:matchId';

  /// Análise ponto a ponto: `/athlete/history/match/:matchId/play-by-play`
  static const String athleteMatchPlayByPlay =
      '/athlete/history/match/:matchId/play-by-play';

  /// Query em [athleteMatchDetail]: `1` oculta «Ir ao torneio» (já está no torneio).
  static const String matchDetailFromTournamentQuery = 'fromTournament';

  /// Detalhe do torneio (campanha): `/athlete/history/tournament/:tournamentId`
  static const String athleteTournamentDetail =
      '/athlete/history/tournament/:tournamentId';

  /// Sucesso após salvar perfil do atleta.
  static const String athleteProfileUpdateSuccess = '/athlete/profile/updated';

  /// Onboarding pós-cadastro do atleta.
  static const String athleteOnboarding = '/athlete/onboarding';
  static const String athleteOnboardingWelcome = '/athlete/onboarding/welcome';
  static const String athleteOnboardingPrimarySport =
      '/athlete/onboarding/primary-sport';
  static const String athleteOnboardingLevel = '/athlete/onboarding/level';
  static const String athleteOnboardingProfile = '/athlete/onboarding/profile';

  // --- Painel da arena (gestor) — literais antes de [arenaDetail] no router ---

  static const String arenaDashboard = '/arena/dashboard';
  static const String arenaSchedule = '/arena/schedule';
  static const String arenaComandas = '/arena/comandas';
  static const String arenaCourts = '/arena/courts';
  static const String arenaBookings = '/arena/bookings';

  /// Detalhe de reserva (gestor): `/arena/bookings/detail/:bookingId`
  static const String arenaBookingDetail = '/arena/bookings/detail/:bookingId';

  /// Horários fixos / mensalistas (gestor).
  static const String arenaRecurring = '/arena/bookings/recurring';
  static const String arenaRecurringNew = '/arena/bookings/recurring/new';
  static const String arenaRecurringCreated =
      '/arena/bookings/recurring/created';
  static const String arenaRecurringDetail =
      '/arena/bookings/recurring/series/:seriesId';

  /// Pós-cancelamento com undo: `/arena/bookings/canceled`
  static const String arenaBookingCanceled = '/arena/bookings/canceled';

  // --- Clubinho (gestor) — literais antes de [arenaDetail] no router ---
  static const String arenaClubs = '/arena/clubs';
  static const String arenaClubNew = '/arena/clubs/new';

  /// Sessão do clubinho (gestor): `/arena/clubs/session/:sessionId`
  static const String arenaClubSession = '/arena/clubs/session/:sessionId';
  static const String arenaClubDetail = '/arena/clubs/:clubId';
  static const String arenaClubEdit = '/arena/clubs/:clubId/edit';

  // --- Aulas (gestor) — literais antes de [arenaDetail] no router ---
  /// Aulas do dia + turmas: `/arena/classes`
  static const String arenaClasses = '/arena/classes';

  /// Chamada de uma aula: `/arena/classes/session/:sessionId`
  static const String arenaClassSession = '/arena/classes/session/:sessionId';

  /// Aluno das aulas (plano, frequência): `/arena/classes/student/:studentId`
  static const String arenaClassStudent = '/arena/classes/student/:studentId';

  /// Mensalidades das aulas: `/arena/classes/charges` (agenda ou financeiro)
  static const String arenaClassCharges = '/arena/classes/charges';

  /// Conversas da gestão com os alunos (chat no lugar do WhatsApp):
  /// `/arena/classes/messages`; o push `conversation_message` da resposta
  /// do aluno abre `/arena/classes/messages/:conversationId`.
  static const String arenaClassMessages = '/arena/classes/messages';
  static const String arenaClassConversation =
      '/arena/classes/messages/:conversationId';

  // --- Profissionais (vínculos com professores, gestor) — literais antes de
  // [arenaDetail] no router ---
  /// Lista de professores vinculados + solicitações: `/arena/professionals`
  static const String arenaProfessionals = '/arena/professionals';

  /// Detalhe do vínculo; o push `arena_professor_*` abre aqui:
  /// `/arena/professionals/:linkId`
  static const String arenaProfessionalDetail = '/arena/professionals/:linkId';

  /// Canal com o professor (D4, lado da gestão); push `conversation_message`
  /// do canal abre aqui: `/arena/professionals/:linkId/conversa`
  static const String arenaProfessionalConversation =
      '/arena/professionals/:linkId/conversa';

  /// Nova matrícula em 4 passos: `/arena/classes/enroll`
  static const String arenaClassEnroll = '/arena/classes/enroll';

  /// Repasse dos professores no mês: `/arena/classes/payouts[?month=AAAA-MM]`
  /// (financeiro)
  static const String arenaClassPayouts = '/arena/classes/payouts';

  /// Repasse de um professor no mês:
  /// `/arena/classes/payouts/:teacherId[?month=AAAA-MM]` (financeiro)
  static const String arenaClassTeacherPayout =
      '/arena/classes/payouts/:teacherId';

  static const String arenaSettings = '/arena/settings';

  /// Disponibilidade / horários na agenda (gestor). Antes de [arenaDetail].
  static const String arenaAvailabilitySettings =
      '/arena/settings/availability';

  /// Sucesso após gerar horários (gestor). Antes de [arenaDetail].
  static const String arenaAvailabilitySlotsSuccess =
      '/arena/settings/availability/done';

  /// Perfil da arena (gestor). Deve ficar **antes** de [arenaDetail] no router.
  static const String arenaProfile = '/arena/profile';
  static const String arenaFollowers = '/arena/profile/followers';
  static const String arenaManagerReviews = '/arena/reviews';

  /// Relatórios de ocupação de quadra (gestor). Literal antes de [arenaDetail].
  static const String arenaOccupancyReport = '/arena/relatorios';

  /// Edição de perfil (gestor). Literal antes de [arenaDetail].
  static const String arenaProfileEdit = '/arena/profile/edit';

  /// Sucesso após salvar perfil (gestor). Literal antes de [arenaDetail].
  static const String arenaProfileUpdateSuccess = '/arena/profile/updated';

  /// Detalhe de horário (gestor): `/arena/schedule/slot/:slotId`
  static const String arenaSlotDetail = '/arena/schedule/slot/:slotId';

  /// Detalhe (atleta): `/arena/:arenaId`
  static const String arenaDetail = '/arena/:arenaId';

  /// Horários: `/arena/:arenaId/slots`
  static const String arenaSlots = '/arena/:arenaId/slots';
  static const String arenaReviews = '/arena/:arenaId/reviews';

  /// Confirmação (paridade com web `/arenas/:id/book`).
  static const String arenaBookingConfirm = '/arena/:arenaId/book/confirm';

  /// Pagamento PIX in-app.
  static const String arenaBookingPix = '/arena/:arenaId/book/pix';

  /// Sucesso após confirmação.
  static const String arenaBookingSuccess = '/arena/:arenaId/book/success';

  /// Clubinho (atleta): sessão com lista pública e PIX por vaga.
  static const String clubSession = '/clubinho/:sessionId';
  static const String clubSessionPix = '/clubinho/:sessionId/pix';

  /// Clubinhos abertos de todas as arenas (porta da aba Jogar).
  static const String clubSessionsDiscovery = '/clubinhos';

  /// Pagamentos / saldo (gestor). Filha de [arenaSettings] — evita conflito com `/arena/:arenaId`.
  static const String arenaPayments = '/arena/settings/payments';

  /// Plano/assinatura da arena (gestor). Filha de [arenaSettings].
  static const String arenaPlan = '/arena/settings/plan';

  /// Meta de faturamento do mês (só o dono grava). Filha de [arenaSettings].
  static const String arenaMonthGoal = '/arena/settings/goal';

  /// Celebração pós-ativação do plano pago.
  static const String arenaPlanActivated = '/arena/settings/plan/activated';

  /// Aguardando confirmação PIX/cartão da assinatura.
  static const String arenaSubscriptionPending = '/arena/settings/plan/pending';

  /// Catálogo de produtos (gestor).
  static const String arenaProducts = '/arena/products';

  /// Novo produto (gestor).
  static const String arenaProductNew = '/arena/products/new';

  /// Editar produto: `/arena/products/:productId/edit`
  static const String arenaProductEdit = '/arena/products/:productId/edit';

  /// Alertas de estoque (gestor).
  static const String arenaProductStock = '/arena/products/stock';

  /// Repor estoque: `/arena/products/:productId/restock`
  static const String arenaProductRestock =
      '/arena/products/:productId/restock';

  /// Pós-exclusão de produto (desfazer).
  static const String arenaProductDeleted = '/arena/products/deleted';

  /// Pós-registro de movimentação de estoque.
  static const String arenaStockMovementRegistered =
      '/arena/products/movement-registered';

  /// Nova comanda — wizard (gestor).
  static const String arenaComandaNewType = '/arena/comandas/new/type';
  static const String arenaComandaNewLink = '/arena/comandas/new/link';
  static const String arenaComandaNewCustomer = '/arena/comandas/new/customer';
  static const String arenaComandaNewReview = '/arena/comandas/new/review';
  static const String arenaComandaOpened = '/arena/comandas/opened';
  static const String arenaComandaDetail = '/arena/comandas/:comandaId';
  static const String arenaComandaQuickAdd =
      '/arena/comandas/:comandaId/quick-add';
  static const String arenaComandaPayment =
      '/arena/comandas/:comandaId/payment';
  static const String arenaComandaClosed = '/arena/comandas/:comandaId/closed';

  /// Bloqueio do atleta ao tentar reservar.
  static const String arenaBookingBlocked = '/arena/:arenaId/book/blocked';

  /// Legado: manter rota simples se necessário.
  static const String bookingSuccess = '/booking/success';

  /// Convite para jogar: `/convite/:inviteId`
  static const String bookingInvite = '/convite/:inviteId';

  /// Convidado paga a sua fatia da reserva dividida ("Dividir com os
  /// jogadores"). É o `url` do push `arena_booking_share_payment_pending`.
  static const String bookingSharePayment =
      '/reservas/:bookingId/parcela/:shareId';

  static String bookingSharePaymentLocation(String bookingId, String shareId) =>
      bookingSharePayment
          .replaceFirst(':bookingId', Uri.encodeComponent(bookingId))
          .replaceFirst(':shareId', Uri.encodeComponent(shareId));

  /// Conferir o placar do pós-jogo do aluguel (confirmar / contestar).
  static const String bookingResultReview = '/reservar/resultado/:bookingId';

  /// "Lançar placar" da reserva (push "Como foi o jogo?" e placar sugerido).
  static const String lancarPlacar = '/reservar/placar/:bookingId';

  /// Detalhe da pelada (10c) — o placar do pós-jogo de uma reserva.
  static const String peladaDetail = '/peladas/:bookingId';

  /// Peladas confirmadas de outro atleta (`?userId=`), do perfil público.
  static const String athletePeladas = '/athlete/peladas';

  /// Bora Jogar (match finder): hub, builder e detalhe.
  /// `friendlyMatchNew` é literal e deve vir ANTES de [friendlyMatchDetail]
  /// no router (senão "novo" casa como :matchId).
  static const String friendlyMatchHub = '/bora-jogar';
  static const String friendlyMatchNew = '/bora-jogar/novo';
  static const String friendlyMatchDetail = '/bora-jogar/:matchId';

  /// Detalhe de torneio: `/torneios/:tournamentId`
  static const String tournamentDetail = '/torneios/:tournamentId';

  /// Categorias do torneio: `/torneios/:tournamentId/categorias`
  static const String tournamentCategories =
      '/torneios/:tournamentId/categorias';

  /// "Hoje" do torneio: `/torneios/:tournamentId/hoje`
  static const String tournamentToday = '/torneios/:tournamentId/hoje';

  /// Modo Focus:
  /// `/torneios/:tournamentId/focus?secao=agora|grupo|chave|arena|palpites`
  static const String tournamentFocus = '/torneios/:tournamentId/focus';

  /// Query que escolhe a seção de entrada do Modo Focus.
  static const String focusSectionQuery = 'secao';

  /// "Minha inscrição": `/torneios/:tournamentId/minha-inscricao`
  static const String tournamentMyRegistration =
      '/torneios/:tournamentId/minha-inscricao';

  /// Visão da categoria (Partidas/Grupos/Chave):
  /// `/torneios/:tournamentId/categorias/:categoryId`
  static const String tournamentCategoryView =
      '/torneios/:tournamentId/categorias/:categoryId';

  /// Visão do grupo (cascata Torneio → Categoria → Grupo):
  /// `/torneios/:tournamentId/categorias/:categoryId/grupos/:poolId`
  static const String tournamentGroupView =
      '/torneios/:tournamentId/categorias/:categoryId/grupos/:poolId';

  /// Chave do torneio: `/torneios/:tournamentId/chave`
  static const String tournamentBracket = '/torneios/:tournamentId/chave';

  /// Grupos do torneio: `/torneios/:tournamentId/grupos`
  static const String tournamentGroups = '/torneios/:tournamentId/grupos';

  /// Premiação do torneio: `/torneios/:tournamentId/premiacao`
  static const String tournamentPrizes = '/torneios/:tournamentId/premiacao';

  /// Pódio do torneio: `/torneios/:tournamentId/podio`
  static const String tournamentPodium = '/torneios/:tournamentId/podio';

  /// Avaliação do torneio pelo atleta: `/torneios/:tournamentId/avaliar`
  static const String tournamentReview = '/torneios/:tournamentId/avaliar';

  /// Atletas com inscrição confirmada:
  /// `/torneios/:tournamentId/atletas-inscritos`
  static const String tournamentEnrolledAthletes =
      '/torneios/:tournamentId/atletas-inscritos';

  /// Palpites da torcida no chaveamento: `/torneios/:tournamentId/palpites`
  static const String tournamentPredictions =
      '/torneios/:tournamentId/palpites';

  /// Sorteio de brindes do torneio: `/torneios/:tournamentId/brindes`
  /// (destino dos pushes `prize_draw_started` e `prize_draw_won`).
  static const String tournamentPrizeDraw = '/torneios/:tournamentId/brindes';

  /// Requisitos do apoiador de um brinde.
  static const String tournamentPrizeDrawRequirements =
      '/torneios/:tournamentId/brindes/requisitos/:prizeId';

  /// Montar o story do brinde ganho.
  static const String tournamentPrizeDrawStory =
      '/torneios/:tournamentId/brindes/story/:prizeId';

  /// Votação do destaque de uma categoria (A2–A5 e o resultado R1):
  /// `/torneios/:tournamentId/destaque/:categoryId` (destino dos pushes
  /// `tournament_voting_result` e `tournament_voting_winner`).
  static const String tournamentVoting =
      '/torneios/:tournamentId/destaque/:categoryId';

  /// Card do destaque para compartilhar (R3), só para o vencedor:
  /// `/torneios/:tournamentId/destaque/:categoryId/card`.
  static const String tournamentVotingCard =
      '/torneios/:tournamentId/destaque/:categoryId/card';

  /// Chave interativa (dupla eliminatória): `/torneios/:tournamentId/chave/:categoryId`
  static const String tournamentDoubleEliminationBracket =
      '/torneios/:tournamentId/chave/:categoryId';

  /// Inscrição: `/torneios/:tournamentId/inscricao`
  static const String tournamentRegistration =
      '/torneios/:tournamentId/inscricao';

  /// Pagamento da inscrição: `/torneios/:tournamentId/inscricao/pagamento`
  static const String tournamentRegistrationPayment =
      '/torneios/:tournamentId/inscricao/pagamento';

  /// PIX da inscrição: `/torneios/:tournamentId/inscricao/pix`
  static const String tournamentRegistrationPix =
      '/torneios/:tournamentId/inscricao/pix';

  /// Sucesso da inscrição: `/torneios/:tournamentId/inscricao/sucesso`
  static const String tournamentRegistrationSuccess =
      '/torneios/:tournamentId/inscricao/sucesso';

  /// Detalhe da inscrição confirmada (mockup 1 da jornada de substituição):
  /// `/torneios/:tournamentId/inscricao/:registrationId/detalhe`
  static const String tournamentRegistrationDetail =
      '/torneios/:tournamentId/inscricao/:registrationId/detalhe';

  /// Wizard de substituição (Task 5):
  /// `/torneios/:tournamentId/inscricao/:registrationId/substituir`
  static const String tournamentSubstitutionWizard =
      '/torneios/:tournamentId/inscricao/:registrationId/substituir';

  /// Passo 1 do wizard: `/torneios/:tournamentId/inscricao/categoria`
  static const String tournamentRegistrationCategory =
      '/torneios/:tournamentId/inscricao/categoria';

  /// Consentimento LGPD: `/torneios/:tournamentId/inscricao/consentimento`
  static const String tournamentRegistrationConsent =
      '/torneios/:tournamentId/inscricao/consentimento';

  /// Condições da inscrição: `/torneios/:tournamentId/inscricao/condicoes`
  static const String tournamentRegistrationTerms =
      '/torneios/:tournamentId/inscricao/condicoes';

  /// Parceiro/elenco: `/torneios/:tournamentId/inscricao/parceiro`
  static const String tournamentRegistrationPartner =
      '/torneios/:tournamentId/inscricao/parceiro';

  /// Aguardando a dupla: `/torneios/:tournamentId/inscricao/aguardando`
  static const String tournamentRegistrationWaiting =
      '/torneios/:tournamentId/inscricao/aguardando';

  /// Uniforme: `/torneios/:tournamentId/inscricao/uniforme`
  static const String tournamentRegistrationUniform =
      '/torneios/:tournamentId/inscricao/uniforme';

  /// Acompanhamento da substituição (Task 6):
  /// `/torneios/:tournamentId/substituicao/:inviteId`
  static const String tournamentSubstitutionStatus =
      '/torneios/:tournamentId/substituicao/:inviteId';

  /// Convite de dupla por LINK (parceiro sem conta): `/convite-dupla/:externalInviteId`
  static const String tournamentExternalInvite =
      '/convite-dupla/:externalInviteId';

  /// Convite de parceiro para torneio: `/torneios-convite/:inviteId`
  static const String tournamentPartnerInvite = '/torneios-convite/:inviteId';

  /// Detalhe de liga: `/ligas/:leagueId`
  static const String leagueDetail = '/ligas/:leagueId';

  /// Listagem completa de torneios/ligas no hub Competir.
  static const String tournamentDiscoveryList = '/competir/torneios';

  /// Ranking de atletas (temporada).
  static const String athleteRanking = '/competir/ranking';

  /// Descobrir atletas (catálogo público).
  static const String athleteDiscover = '/competir/descobrir';

  /// Listagem de duplas (catálogo público).
  static const String teamDiscover = '/competir/duplas';

  /// Perfil público da dupla: `/competir/duplas/:teamId`
  static const String teamProfile = '/competir/duplas/:teamId';

  /// Torneios inscritos do atleta (em andamento e concluídos).
  static const String myTournaments = '/competir/meus-torneios';

  /// Lista "Organizadores" do hub Competir.
  static const String organizersDirectory = '/competir/organizadores';

  /// Perfil público do organizador: `/competir/organizadores/:organizerId`
  static const String organizerPublicProfile =
      '/competir/organizadores/:organizerId';

  /// Hub › Aulas e treinos: arenas, CTs e professores independentes (H2).
  static const String classDirectory = '/competir/aulas';

  /// Arena no diretório de aulas (H4).
  static const String classDirectoryArena = '/competir/aulas/arena/:arenaId';

  /// Centro de treinamento no diretório de aulas (H5).
  static const String classDirectoryCenter = '/competir/aulas/ct/:centerId';
}

abstract final class AppRouteNames {
  AppRouteNames._();

  static const String home = 'home';
  static const String discover = 'discover';
  static const String login = 'login';
  static const String register = 'register';
  static const String forgotPassword = 'forgotPassword';
  static const String roleSelection = 'roleSelection';
  static const String authLoading = 'authLoading';
  static const String organizerHome = 'organizerHome';
  static const String professorHome = 'professorHome';
  static const String centerHome = 'centerHome';
  static const String professorStudents = 'professorStudents';
  static const String professorMessages = 'professorMessages';
  static const String professorMessageTemplates = 'professorMessageTemplates';
  static const String professorServiceHours = 'professorServiceHours';
  static const String professorConversation = 'professorConversation';
  static const String athleteMessages = 'athleteMessages';
  static const String athleteConversation = 'athleteConversation';
  static const String professorAgenda = 'professorAgenda';
  static const String professorAgendaSession = 'professorAgendaSession';
  static const String professorAgendaLesson = 'professorAgendaLesson';
  static const String professorBlockNew = 'professorBlockNew';
  static const String professorBlockEdit = 'professorBlockEdit';
  static const String professorCalendarSync = 'professorCalendarSync';
  static const String professorStudent = 'professorStudent';
  static const String professorStudentProfile = 'professorStudentProfile';
  static const String professorMore = 'professorMore';
  static const String professorClasses = 'professorClasses';
  static const String professorOwnClassNew = 'professorOwnClassNew';
  static const String professorOwnClass = 'professorOwnClass';
  static const String professorAddStudent = 'professorAddStudent';
  static const String professorEnroll = 'professorEnroll';
  static const String professorConvertTrial = 'professorConvertTrial';
  static const String professorNewLesson = 'professorNewLesson';
  static const String professorMakeup = 'professorMakeup';
  static const String professorWaitlist = 'professorWaitlist';
  static const String professorNotice = 'professorNotice';
  static const String professorNotices = 'professorNotices';
  static const String professorNoticeNew = 'professorNoticeNew';
  static const String professorNoticeReport = 'professorNoticeReport';
  static const String professorNoticeEdit = 'professorNoticeEdit';
  static const String professorArenaNotice = 'professorArenaNotice';
  static const String professorNoticeForStudent = 'professorNoticeForStudent';
  static const String lessonPaymentConfirmed = 'lessonPaymentConfirmed';
  static const String lessonPaymentReceipt = 'lessonPaymentReceipt';
  static const String professorEvaluations = 'professorEvaluations';
  static const String professorEvaluate = 'professorEvaluate';
  static const String athleteEvaluations = 'athleteEvaluations';
  static const String athleteEvaluation = 'athleteEvaluation';
  static const String professorAvailability = 'professorAvailability';
  static const String athletePrivateLessons = 'athletePrivateLessons';
  static const String athletePrivateLessonBook = 'athletePrivateLessonBook';
  static const String professorLessonPlans = 'professorLessonPlans';
  static const String professorLessonPlanEditor = 'professorLessonPlanEditor';
  static const String professorLessonLive = 'professorLessonLive';
  static const String professorLessonReview = 'professorLessonReview';
  static const String athleteTrainings = 'athleteTrainings';
  static const String athleteTrainingClasses = 'athleteTrainingClasses';
  static const String athleteTrainingFeedbacks = 'athleteTrainingFeedbacks';
  static const String athleteTrainingReviewStart = 'athleteTrainingReviewStart';
  static const String athleteTrainingReview = 'athleteTrainingReview';
  static const String athleteTrainingReviews = 'athleteTrainingReviews';
  static const String athleteTrainingEvolution = 'athleteTrainingEvolution';
  static const String athleteTrainingProfessors = 'athleteTrainingProfessors';
  static const String athleteTrainingFindProfessor =
      'athleteTrainingFindProfessor';
  static const String athleteTrainingProfessorProfile =
      'athleteTrainingProfessorProfile';
  static const String athleteTrainingHomework = 'athleteTrainingHomework';
  static const String athleteTrainingPlans = 'athleteTrainingPlans';
  static const String athleteTrainingMakeup = 'athleteTrainingMakeup';
  static const String athleteTrainingCheckIn = 'athleteTrainingCheckIn';
  static const String athleteTrainingAgenda = 'athleteTrainingAgenda';
  static const String athleteTrainingMore = 'athleteTrainingMore';
  static const String athleteTrainingPrivateLink = 'athleteTrainingPrivateLink';
  static const String athleteTrainingArenaClass = 'athleteTrainingArenaClass';
  static const String athleteTrainingCenter = 'athleteTrainingCenter';
  static const String athleteTrainingCenterSession =
      'athleteTrainingCenterSession';
  static const String athleteTrainingCenterInvoice =
      'athleteTrainingCenterInvoice';
  static const String athleteTrainingCenterContracts =
      'athleteTrainingCenterContracts';
  static const String athleteTrainingCenterContract =
      'athleteTrainingCenterContract';
  static const String athleteTrainingCenterContractSign =
      'athleteTrainingCenterContractSign';
  static const String athleteTrainingCenterContractSigned =
      'athleteTrainingCenterContractSigned';
  static const String athleteTrainingCenterEnrollment =
      'athleteTrainingCenterEnrollment';
  static const String athleteTrainingCenterEnrollmentPause =
      'athleteTrainingCenterEnrollmentPause';
  static const String athleteTrainingCenterEnrollmentInjury =
      'athleteTrainingCenterEnrollmentInjury';
  static const String athleteTrainingCenterEnrollmentCancel =
      'athleteTrainingCenterEnrollmentCancel';
  static const String athleteTrainingAdd = 'athleteTrainingAdd';
  static const String athleteLessonPlans = 'athleteLessonPlans';
  static const String athleteLessonPlan = 'athleteLessonPlan';
  static const String professorEarnings = 'professorEarnings';
  static const String professorWithdraw = 'professorWithdraw';
  static const String professorPixKey = 'professorPixKey';
  static const String professorWithdrawals = 'professorWithdrawals';
  static const String professorPayoutAccount = 'professorPayoutAccount';
  static const String professorWalletPlans = 'professorWalletPlans';
  static const String professorWallet = 'professorWallet';
  static const String professorWalletAddStudent = 'professorWalletAddStudent';
  static const String professorWalletStudent = 'professorWalletStudent';
  static const String professorWalletStudentProfile =
      'professorWalletStudentProfile';
  static const String professorWalletCharge = 'professorWalletCharge';
  static const String professorStudentInvite = 'professorStudentInvite';
  static const String organizerWallet = 'organizerWallet';
  static const String organizerCreate = 'organizerCreate';
  static const String organizerTournamentCreateExpress =
      'organizerTournamentCreateExpress';
  static const String organizerTournamentCreateIdentity =
      'organizerTournamentCreateIdentity';
  static const String organizerTournamentCreateLocation =
      'organizerTournamentCreateLocation';
  static const String organizerTournamentCreateCategories =
      'organizerTournamentCreateCategories';
  static const String organizerTournamentCreateFormat =
      'organizerTournamentCreateFormat';
  static const String organizerTournamentCreateRegistration =
      'organizerTournamentCreateRegistration';
  static const String organizerTournamentCreatePrizes =
      'organizerTournamentCreatePrizes';
  static const String organizerTournamentCreateRules =
      'organizerTournamentCreateRules';
  static const String organizerTournamentCreateReview =
      'organizerTournamentCreateReview';
  static const String organizerTournamentPublished =
      'organizerTournamentPublished';
  static const String organizerLeagueCreateIdentity =
      'organizerLeagueCreateIdentity';
  static const String organizerLeagueCreateSeason =
      'organizerLeagueCreateSeason';
  static const String organizerLeagueCreateCategories =
      'organizerLeagueCreateCategories';
  static const String organizerLeagueCreateRanking =
      'organizerLeagueCreateRanking';
  static const String organizerLeagueCreateStages =
      'organizerLeagueCreateStages';
  static const String organizerLeagueCreateReview =
      'organizerLeagueCreateReview';
  static const String organizerLeaguePublished = 'organizerLeaguePublished';
  static const String organizerLeagueStageCreateLocation =
      'organizerLeagueStageCreateLocation';
  static const String organizerLeagueStageCreateCategories =
      'organizerLeagueStageCreateCategories';
  static const String organizerLeagueStageCreateReview =
      'organizerLeagueStageCreateReview';
  static const String organizerLeagueStagePublished =
      'organizerLeagueStagePublished';
  static const String organizerTournamentDetail = 'organizerTournamentDetail';
  static const String organizerTournamentUniforms =
      'organizerTournamentUniforms';
  static const String organizerTournamentCategories =
      'organizerTournamentCategories';
  static const String organizerTournamentOverview =
      'organizerTournamentOverview';
  static const String organizerTournamentFinancial =
      'organizerTournamentFinancial';
  static const String organizerTournamentOperations =
      'organizerTournamentOperations';
  static const String organizerTournamentStaff = 'organizerTournamentStaff';
  static const String organizerTournamentAnnounce =
      'organizerTournamentAnnounce';
  static const String organizerTournamentReviews = 'organizerTournamentReviews';
  static const String organizerTournamentStories = 'organizerTournamentStories';
  static const String organizerCategoryShell = 'organizerCategoryShell';
  static const String organizerCategorySeeding = 'organizerCategorySeeding';
  static const String organizerCategoryGenerateBracket =
      'organizerCategoryGenerateBracket';
  static const String organizerCategoryFormat = 'organizerCategoryFormat';
  static const String organizerCategoryCommunicate =
      'organizerCategoryCommunicate';
  static const String organizerCategoryBracket = 'organizerCategoryBracket';
  static const String organizerCategoryTeams = 'organizerCategoryTeams';
  static const String organizerCategoryPayments = 'organizerCategoryPayments';
  static const String organizerMatchCenter = 'organizerMatchCenter';
  static const String organizerMatchQueue = 'organizerMatchQueue';
  static const String organizerMatchCourts = 'organizerMatchCourts';
  static const String organizerMatchSchedule = 'organizerMatchSchedule';
  static const String organizerMatchSchedulePick = 'organizerMatchSchedulePick';
  static const String organizerMatchScheduleTime = 'organizerMatchScheduleTime';
  static const String organizerMatchAutoSchedule = 'organizerMatchAutoSchedule';
  static const String organizerMatchInsights = 'organizerMatchInsights';
  static const String organizerMatchCheckIn = 'organizerMatchCheckIn';
  static const String organizerMatchLive = 'organizerMatchLive';
  static const String organizerMatchQuickScore = 'organizerMatchQuickScore';
  static const String organizerKocTable = 'organizerKocTable';
  static const String publicKocBoard = 'publicKocBoard';
  static const String organizerMatchValidate = 'organizerMatchValidate';
  static const String organizerMatchSummary = 'organizerMatchSummary';
  static const String publicMatchLive = 'publicMatchLive';
  static const String myBookings = 'myBookings';
  static const String favoriteArenas = 'favoriteArenas';
  static const String athleteProfile = 'athleteProfile';
  static const String athleteProfileEdit = 'athleteProfileEdit';
  static const String athleteCompleteProfile = 'athleteCompleteProfile';
  static const String athleteProfileGoals = 'athleteProfileGoals';
  static const String athleteAchievements = 'athleteAchievements';
  static const String athleteSettings = 'athleteSettings';
  static const String athleteReferral = 'athleteReferral';
  static const String appNews = 'appNews';
  static const String yearRecap = 'yearRecap';
  static const String birthdayGift = 'birthdayGift';
  static const String appNewsStories = 'appNewsStories';
  static const String appNewsDetail = 'appNewsDetail';
  static const String appGuide = 'appGuide';
  static const String appGuideTopic = 'appGuideTopic';
  static const String blog = 'blog';
  static const String blogSaved = 'blogSaved';
  static const String blogPost = 'blogPost';
  static const String benefitsClub = 'benefitsClub';
  static const String benefitsMine = 'benefitsMine';
  static const String benefitsSearch = 'benefitsSearch';
  static const String benefitsPartner = 'benefitsPartner';
  static const String benefitsPartnerLead = 'benefitsPartnerLead';
  static const String raffles = 'raffles';
  static const String raffleDetail = 'raffleDetail';
  static const String ladders = 'ladders';
  static const String ladderDetail = 'ladderDetail';
  static const String ladderGroup = 'ladderGroup';
  static const String athleteCashback = 'athleteCashback';
  static const String bookingWeatherChoice = 'bookingWeatherChoice';
  static const String bookingArenaReview = 'bookingArenaReview';
  static const String bookingDetailsById = 'bookingDetailsById';
  static const String athleteWeatherCredits = 'athleteWeatherCredits';
  static const String athleteWaitlist = 'athleteWaitlist';
  static const String athleteCalendarSync = 'athleteCalendarSync';
  static const String arenaSchedulePlans = 'arenaSchedulePlans';
  static const String arenaSchedulePlanSignup = 'arenaSchedulePlanSignup';
  static const String mySchedulePlans = 'mySchedulePlans';
  static const String schedulePlanPayment = 'schedulePlanPayment';
  static const String myArenaContract = 'myArenaContract';
  static const String classPlanSignup = 'classPlanSignup';
  static const String classAgreements = 'classAgreements';
  static const String classCancel = 'classCancel';
  static const String classAgreement = 'classAgreement';
  static const String athleteBilling = 'athleteBilling';
  static const String savedPaymentCard = 'savedPaymentCard';
  static const String paymentCardNew = 'paymentCardNew';
  static const String squad = 'squad';
  static const String squadShare = 'squadShare';
  static const String squadEarnings = 'squadEarnings';
  static const String squadRanking = 'squadRanking';
  static const String squadBenefits = 'squadBenefits';
  static const String squadInvite = 'squadInvite';
  static const String professorArenas = 'professorArenas';
  static const String professorArenaLink = 'professorArenaLink';
  static const String centerCoachAgenda = 'centerCoachAgenda';
  static const String centerCoachSession = 'centerCoachSession';
  static const String centerCoachClass = 'centerCoachClass';
  static const String centerCoachToday = 'centerCoachToday';
  static const String centerCoachCheckin = 'centerCoachCheckin';
  static const String centerCoachStudents = 'centerCoachStudents';
  static const String centerCoachStudent = 'centerCoachStudent';
  static const String centerCoachNewStudent = 'centerCoachNewStudent';
  static const String centerCoachAlerts = 'centerCoachAlerts';
  static const String centerCoachFinance = 'centerCoachFinance';
  static const String centerCoachInvoice = 'centerCoachInvoice';
  static const String centerCoachWaitlist = 'centerCoachWaitlist';
  static const String centerCoachLeads = 'centerCoachLeads';
  static const String centerCoachNewLead = 'centerCoachNewLead';
  static const String centerCoachTrialReview = 'centerCoachTrialReview';
  static const String centerCoachClasses = 'centerCoachClasses';
  static const String centerCoachMessages = 'centerCoachMessages';
  static const String centerCoachConversation = 'centerCoachConversation';
  static const String centerCoachTeam = 'centerCoachTeam';
  static const String centerCoachEnroll = 'centerCoachEnroll';
  static const String centerCoachExitRequests = 'centerCoachExitRequests';
  static const String centerCoachExitRequest = 'centerCoachExitRequest';
  static const String centerCoachSubscription = 'centerCoachSubscription';
  static const String centerCoachStudentContracts =
      'centerCoachStudentContracts';
  static const String professorLinkRequestSent = 'professorLinkRequestSent';
  static const String professorClassAttendance = 'professorClassAttendance';
  static const String professorClassClosed = 'professorClassClosed';
  static const String classStoryTag = 'classStoryTag';
  static const String community = 'community';
  static const String store = 'store';
  static const String storeSearch = 'storeSearch';
  static const String storeProduct = 'storeProduct';
  static const String storeCustomize = 'storeCustomize';
  static const String storeProductReviews = 'storeProductReviews';
  static const String storeCart = 'storeCart';
  static const String storeFavorites = 'storeFavorites';
  static const String storeAddress = 'storeAddress';
  static const String storeOrders = 'storeOrders';
  static const String storeOrder = 'storeOrder';
  static const String storeOrderReview = 'storeOrderReview';
  static const String athleteSportsLevels = 'athleteSportsLevels';
  static const String athleteNotificationSettings =
      'athleteNotificationSettings';
  static const String athleteNotifications = 'athleteNotifications';
  static const String athletePrivacySecurity = 'athletePrivacySecurity';
  static const String athleteChangePassword = 'athleteChangePassword';
  static const String athleteActiveSessions = 'athleteActiveSessions';
  static const String athleteQuest = 'athleteQuest';
  static const String athleteRankTrack = 'athleteRankTrack';
  static const String athleteHowItWorks = 'athleteHowItWorks';
  static const String athleteMatchHistory = 'athleteMatchHistory';
  static const String athleteMatchDetail = 'athleteMatchDetail';
  static const String athleteMatchPlayByPlay = 'athleteMatchPlayByPlay';
  static const String athleteTournamentDetail = 'athleteTournamentDetail';
  static const String athleteProfileUpdateSuccess =
      'athleteProfileUpdateSuccess';
  static const String athleteOnboardingWelcome = 'athleteOnboardingWelcome';
  static const String athleteOnboardingPrimarySport =
      'athleteOnboardingPrimarySport';
  static const String athleteOnboardingLevel = 'athleteOnboardingLevel';
  static const String athleteOnboardingProfile = 'athleteOnboardingProfile';

  static const String arenaDashboard = 'arenaDashboard';
  static const String arenaSchedule = 'arenaSchedule';
  static const String arenaComandas = 'arenaComandas';
  static const String arenaCourts = 'arenaCourts';
  static const String arenaBookings = 'arenaBookings';
  static const String arenaBookingDetail = 'arenaBookingDetail';
  static const String arenaBookingCanceled = 'arenaBookingCanceled';
  static const String arenaRecurring = 'arenaRecurring';
  static const String arenaRecurringNew = 'arenaRecurringNew';
  static const String arenaRecurringCreated = 'arenaRecurringCreated';
  static const String arenaRecurringDetail = 'arenaRecurringDetail';
  static const String arenaClubs = 'arenaClubs';
  static const String arenaClubNew = 'arenaClubNew';
  static const String arenaClubDetail = 'arenaClubDetail';
  static const String arenaClubEdit = 'arenaClubEdit';
  static const String arenaClubSession = 'arenaClubSession';
  static const String arenaClasses = 'arenaClasses';
  static const String arenaClassSession = 'arenaClassSession';
  static const String arenaClassStudent = 'arenaClassStudent';
  static const String arenaClassCharges = 'arenaClassCharges';
  static const String arenaClassMessages = 'arenaClassMessages';
  static const String arenaClassConversation = 'arenaClassConversation';
  static const String arenaClassEnroll = 'arenaClassEnroll';
  static const String arenaClassPayouts = 'arenaClassPayouts';
  static const String arenaClassTeacherPayout = 'arenaClassTeacherPayout';
  static const String arenaProfessionals = 'arenaProfessionals';
  static const String arenaProfessionalDetail = 'arenaProfessionalDetail';
  static const String arenaProfessionalConversation =
      'arenaProfessionalConversation';
  static const String clubSession = 'clubSession';
  static const String clubSessionPix = 'clubSessionPix';
  static const String clubSessionsDiscovery = 'clubSessionsDiscovery';
  static const String arenaSettings = 'arenaSettings';
  static const String arenaAvailabilitySettings = 'arenaAvailabilitySettings';
  static const String arenaAvailabilitySlotsSuccess =
      'arenaAvailabilitySlotsSuccess';
  static const String arenaProfile = 'arenaProfile';
  static const String arenaFollowers = 'arenaFollowers';
  static const String arenaManagerReviews = 'arenaManagerReviews';
  static const String arenaOccupancyReport = 'arenaOccupancyReport';
  static const String arenaProfileEdit = 'arenaProfileEdit';
  static const String arenaProfileUpdateSuccess = 'arenaProfileUpdateSuccess';

  static const String arenaSlotDetail = 'arenaSlotDetail';

  static const String arenaDetail = 'arenaDetail';
  static const String arenaSlots = 'arenaSlots';
  static const String arenaReviews = 'arenaReviews';
  static const String arenaBookingConfirm = 'arenaBookingConfirm';
  static const String arenaBookingPix = 'arenaBookingPix';
  static const String arenaBookingSuccess = 'arenaBookingSuccess';
  static const String arenaPayments = 'arenaPayments';
  static const String arenaPlan = 'arenaPlan';
  static const String arenaMonthGoal = 'arenaMonthGoal';
  static const String arenaPlanActivated = 'arenaPlanActivated';
  static const String arenaSubscriptionPending = 'arenaSubscriptionPending';
  static const String arenaProducts = 'arenaProducts';
  static const String arenaProductNew = 'arenaProductNew';
  static const String arenaProductEdit = 'arenaProductEdit';
  static const String arenaProductStock = 'arenaProductStock';
  static const String arenaProductRestock = 'arenaProductRestock';
  static const String arenaProductDeleted = 'arenaProductDeleted';
  static const String arenaStockMovementRegistered =
      'arenaStockMovementRegistered';
  static const String arenaComandaNewType = 'arenaComandaNewType';
  static const String arenaComandaNewLink = 'arenaComandaNewLink';
  static const String arenaComandaNewCustomer = 'arenaComandaNewCustomer';
  static const String arenaComandaNewReview = 'arenaComandaNewReview';
  static const String arenaComandaOpened = 'arenaComandaOpened';
  static const String arenaComandaDetail = 'arenaComandaDetail';
  static const String arenaComandaQuickAdd = 'arenaComandaQuickAdd';
  static const String arenaComandaPayment = 'arenaComandaPayment';
  static const String arenaComandaClosed = 'arenaComandaClosed';
  static const String arenaBookingBlocked = 'arenaBookingBlocked';
  static const String bookingSuccess = 'bookingSuccess';
  static const String bookingInvite = 'bookingInvite';
  static const String bookingSharePayment = 'bookingSharePayment';
  static const String bookingResultReview = 'bookingResultReview';
  static const String lancarPlacar = 'lancarPlacar';
  static const String peladaDetail = 'peladaDetail';
  static const String athletePeladas = 'athletePeladas';
  static const String friendlyMatchHub = 'friendlyMatchHub';
  static const String friendlyMatchNew = 'friendlyMatchNew';
  static const String friendlyMatchDetail = 'friendlyMatchDetail';
  static const String tournamentDetail = 'tournamentDetail';
  static const String tournamentCategories = 'tournamentCategories';
  static const String tournamentCategoryView = 'tournamentCategoryView';
  static const String tournamentGroupView = 'tournamentGroupView';
  static const String tournamentToday = 'tournamentToday';
  static const String tournamentFocus = 'tournamentFocus';
  static const String tournamentMyRegistration = 'tournamentMyRegistration';
  static const String tournamentBracket = 'tournamentBracket';
  static const String tournamentGroups = 'tournamentGroups';
  static const String tournamentPrizes = 'tournamentPrizes';
  static const String tournamentPodium = 'tournamentPodium';
  static const String tournamentReview = 'tournamentReview';
  static const String tournamentEnrolledAthletes = 'tournamentEnrolledAthletes';
  static const String tournamentPredictions = 'tournamentPredictions';
  static const String tournamentPrizeDraw = 'tournamentPrizeDraw';
  static const String tournamentPrizeDrawRequirements =
      'tournamentPrizeDrawRequirements';
  static const String tournamentPrizeDrawStory = 'tournamentPrizeDrawStory';
  static const String tournamentVoting = 'tournamentVoting';
  static const String tournamentVotingCard = 'tournamentVotingCard';
  static const String tournamentDoubleEliminationBracket =
      'tournamentDoubleEliminationBracket';
  static const String tournamentRegistration = 'tournamentRegistration';
  static const String tournamentRegistrationPayment =
      'tournamentRegistrationPayment';
  static const String tournamentRegistrationPix = 'tournamentRegistrationPix';
  static const String tournamentRegistrationSuccess =
      'tournamentRegistrationSuccess';
  static const String tournamentRegistrationDetail =
      'tournamentRegistrationDetail';
  static const String tournamentSubstitutionWizard =
      'tournamentSubstitutionWizard';
  static const String tournamentSubstitutionStatus =
      'tournamentSubstitutionStatus';
  static const String tournamentRegistrationCategory =
      'tournamentRegistrationCategory';
  static const String tournamentRegistrationConsent =
      'tournamentRegistrationConsent';
  static const String tournamentRegistrationTerms =
      'tournamentRegistrationTerms';
  static const String tournamentRegistrationPartner =
      'tournamentRegistrationPartner';
  static const String tournamentRegistrationWaiting =
      'tournamentRegistrationWaiting';
  static const String tournamentRegistrationUniform =
      'tournamentRegistrationUniform';
  static const String tournamentPartnerInvite = 'tournamentPartnerInvite';
  static const String tournamentExternalInvite = 'tournamentExternalInvite';
  static const String leagueDetail = 'leagueDetail';
  static const String tournamentDiscoveryList = 'tournamentDiscoveryList';
  static const String athleteRanking = 'athleteRanking';
  static const String athleteDiscover = 'athleteDiscover';
  static const String teamDiscover = 'teamDiscover';
  static const String teamProfile = 'teamProfile';
  static const String myTournaments = 'myTournaments';
  static const String organizersDirectory = 'organizersDirectory';
  static const String classDirectory = 'classDirectory';
  static const String classDirectoryArena = 'classDirectoryArena';
  static const String classDirectoryCenter = 'classDirectoryCenter';
  static const String organizerPublicProfile = 'organizerPublicProfile';
  static const String organizerPublicProfileEdit = 'organizerPublicProfileEdit';
  static const String organizerPublicProfilePreview =
      'organizerPublicProfilePreview';
}

/// Tela de acompanhamento da substituição (`AppRoutes.tournamentSubstitutionStatus`)
/// já está registrada no GoRouter (Task 6) — o passo 2 do wizard
/// (`tournament_substitution_pick_page.dart`) navega pra ela depois do envio.
const bool kSubstitutionStatusRouteReady = true;
