import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/settled_session.dart';
import '../deep_link/deep_link_providers.dart';
import '../links/open_external_url.dart';
import '../router/routes.dart';

import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';

/// Reserva dividida ("Dividir com os jogadores"): o convidado recebe o Pix
/// da fatia dele (`splitArenaBookingPaymentCore` em
/// `functions/src/arena-booking-split.ts`).
const arenaBookingSharePaymentPendingNotificationType =
    'arena_booking_share_payment_pending';

/// Mensalidade de aula com fatura online (`ensureClassAsaasPayment` em
/// `functions/src/asaas-class-billing.ts`): "Toque para pagar com PIX ou cartão".
const classChargeLinkNotificationType = 'arena_class_charge_link';

/// Mensalidade de Plano de horário com link online pronto
/// (`functions/src/arena-schedule-asaas.ts`). Diferente da aula, o toque abre
/// "Meu plano" (`url: /meus-planos-horario`), não a fatura: lá o "Pagar" busca
/// o link vivo (a fatura do push pode ter sido anulada por baixa manual).
const schedulePlanChargeLinkNotificationType = 'schedule_plan_charge_link';

/// Cobrança do professor independente (`createProfessorCharge` em
/// `functions/src/professor-wallet.ts`): mesma fatura online do Asaas.
const professorChargeLinkNotificationType = 'professor_charge_link';

/// Cobrança do professor paga (webhook do Asaas): abre "Pagamento confirmado".
const professorChargePaidNotificationType = 'professor_charge_paid';

/// Convite do professor para o atleta entrar na carteira dele.
const professorStudentInviteNotificationType = 'professor_student_invite';

/// Comunicado do professor para o aluno (aviso, enquete…).
const professorNoticeNotificationType = 'professor_notice';

/// O professor marcou o aluno no story do treino (`shareClassStory`).
const classStoryTagNotificationType = 'class_story_tag';

/// Avaliação do professor enviada ao aluno.
const professorEvaluationNotificationType = 'professor_evaluation';

/// Particular pedida/confirmada/recusada/cancelada (fase 10). O `url` já
/// vem do lado certo: `/professor/mais/disponibilidade` para o professor,
/// `/particulares` para o aluno.
const professorPrivateLessonNotificationType = 'professor_private_lesson';

/// Plano da aula publicado pelo professor (`saveLessonPlan`): o payload traz
/// `url: /aula/plano/{viewId}` e o `viewId`.
const lessonPlanPublishedNotificationType = 'lesson_plan_published';

/// Feedback da aula enviado pelo professor (`saveLessonReview`): mesmo
/// destino (`url: /aula/plano/{viewId}`).
const lessonFeedbackNotificationType = 'lesson_feedback';

/// Mensagem nova numa conversa professor ↔ aluno (ou no canal professor ↔
/// gestão da arena).
const conversationMessageNotificationType = 'conversation_message';

/// Comunicado da gestão da arena para o professor (F6). Começa com
/// `arena_professor_` mas NÃO é do vínculo: tem caso próprio antes.
const arenaProfessorNoticeNotificationType = 'arena_professor_notice';

/// Turma própria do professor encerrada pelo agendador (vínculo ou horário
/// fixo caíram) — `url: /professor/mais/turmas` — ou série mexida pela arena
/// (cancelou, pausou, retomou) — `url: /professor/mais/turmas/propria/{id}`.
const professorOwnClassEndedNotificationType = 'professor_own_class_ended';

/// Professor independente reservou horário fixo para turma própria — vai
/// para o gestor da arena, que vê a série nos horários fixos.
const professorOwnClassRecurringNotificationType =
    'professor_own_class_recurring';

/// Centro de treinamento → aluno (`functions/src/training-center-*.ts`).
/// Fatura (link e régua de cobrança) leva `invoiceUrl` do Asaas.
const centerInvoiceLinkNotificationType = 'training_center_invoice_link';
const centerBillingNoticeNotificationType = 'training_center_billing_notice';
const centerPaymentConfirmedNotificationType =
    'training_center_payment_confirmed';
const centerClassReminderNotificationType = 'training_center_class_reminder';
const centerSessionNoticeNotificationType = 'training_center_session_notice';
const centerEnrollmentNoticeNotificationType =
    'training_center_enrollment_notice';
const centerSeatOfferNotificationType = 'training_center_seat_offer';

/// Centro → ALUNO: contrato/termo para assinar (envio e lembrete,
/// `functions/src/training-center-contracts.ts`): abre a leitura (K7).
const centerContractNotificationType = 'training_center_contract';

/// Trancar, pausa por lesão e cancelar
/// (`functions/src/training-center-enrollment-requests.ts`): a resposta ao
/// ALUNO abre "Minha matrícula" (T5); o pedido novo para a GESTÃO abre o
/// detalhe do pedido (T11).
const centerEnrollmentRequestNotificationType =
    'training_center_enrollment_request';
const centerEnrollmentRequestStaffNotificationType =
    'training_center_enrollment_request_staff';

/// Centro → PROFESSOR: chamada não finalizada e aluno que avisou que não vai
/// abrem a chamada da aula no app do professor do centro.
const centerAttendancePendingNotificationType =
    'training_center_attendance_pending';
const centerStudentAbsenceNotificationType = 'training_center_student_absence';

/// A gestão da arena/CT respondeu o chamado de uma avaliação de aula
/// (`replyClassReviewTicket` em `functions/src/class-review-manager.ts`):
/// abre "Minhas avaliações" (A7), onde a resposta aparece.
const classReviewReplyNotificationType = 'class_review_reply';

/// Artes do Stories que o organizador mandou do painel web para o celular
/// (`sendStoriesToPhone` em `functions/src/organizer-stories-share.ts`).
const organizerStoriesReadyNotificationType = 'organizer_stories_ready';

/// Post novo no blog (`onBlogPostPublishedPush` em `functions/src/blog-push.ts`):
/// `url` é `/athlete/blog/<id>`, com `postId` e `category` junto.
const blogPostNotificationType = 'blog_post';

/// A equipe respondeu a dúvida do atleta num post (`moderateBlogComment` em
/// `functions/src/blog-comments.ts`): `url` é `/athlete/blog/<postId>`.
const blogCommentReplyNotificationType = 'blog_comment_reply';

/// Cancelamento por chuva (spec `2026-10-29-cancelamento-por-chuva-design.md`).
/// O `url` desses pushes é `/my-bookings` (existe nos apps da loja); este build
/// reconhece o tipo + `bookingId` e abre a escolha da reserva.
const arenaWeatherReleaseNotificationType = 'arena_weather_release';
const arenaWeatherCanceledNotificationType = 'arena_weather_canceled';
const arenaWeatherCreditNotificationType = 'arena_weather_credit';
const arenaWeatherRequestDecidedNotificationType =
    'arena_weather_request_decided';
const arenaWeatherCreditExpiringNotificationType =
    'arena_weather_credit_expiring';

/// Push "Como foi jogar na arena?" (`functions/src/arena-review-request.ts`).
const arenaReviewRequestNotificationType = 'arena_review_request';

/// Resultado da votação do destaque (`functions/src/tournament-voting-announce.ts`):
/// ao votante (`_result`) e a cada vencedor (`_winner`). `data` traz
/// `tournamentId`, `categoryId` e `url: /torneios/{tid}/destaque/{cat}`.
const tournamentVotingResultNotificationType = 'tournament_voting_result';
const tournamentVotingWinnerNotificationType = 'tournament_voting_winner';

/// Destino dos pushes de resultado da votação; `null` para outros tipos ou
/// sem torneio. O `url` vale quando já é a rota da votação; senão, monta
/// pelos ids (sem categoria, abre o torneio).
String? tournamentVotingNotificationRoute(
  String type,
  Map<String, dynamic> data,
) {
  if (type != tournamentVotingResultNotificationType &&
      type != tournamentVotingWinnerNotificationType) {
    return null;
  }
  final url = appRouteForNotificationUrl(data['url'] as String?);
  if (url != null &&
      url.startsWith('/torneios/') &&
      url.contains('/destaque/')) {
    return url;
  }
  final tournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
  if (tournamentId.isEmpty) return null;
  final categoryId = (data['categoryId'] as String?)?.trim() ?? '';
  if (categoryId.isEmpty) {
    return AppRoutes.tournamentDetail
        .replaceAll(':tournamentId', Uri.encodeComponent(tournamentId));
  }
  return AppRoutes.tournamentVoting
      .replaceAll(':tournamentId', Uri.encodeComponent(tournamentId))
      .replaceAll(':categoryId', Uri.encodeComponent(categoryId));
}

/// Destino do push de avaliar a arena; `null` para outros tipos.
String? arenaReviewRequestNotificationRoute(
  String type,
  Map<String, dynamic> data,
) {
  if (type != arenaReviewRequestNotificationType) return null;
  final bookingId = (data['bookingId'] as String?)?.trim() ?? '';
  if (bookingId.isEmpty) return AppRoutes.myBookings;
  return AppRoutes.bookingDetailsById
      .replaceAll(':bookingId', Uri.encodeComponent(bookingId));
}

/// Destino dos pushes de chuva; `null` para outros tipos.
String? arenaWeatherNotificationRoute(String type, Map<String, dynamic> data) {
  if (!type.startsWith('arena_weather_')) return null;
  if (type == arenaWeatherCreditExpiringNotificationType) {
    return AppRoutes.athleteWeatherCredits;
  }
  if (type == arenaWeatherCanceledNotificationType) return AppRoutes.myBookings;
  if (type == arenaWeatherReleaseNotificationType ||
      type == arenaWeatherCreditNotificationType ||
      type == arenaWeatherRequestDecidedNotificationType) {
    final bookingId = (data['bookingId'] as String?)?.trim() ?? '';
    if (bookingId.isNotEmpty) {
      return AppRoutes.bookingWeatherChoice
          .replaceAll(':bookingId', Uri.encodeComponent(bookingId));
    }
    return type == arenaWeatherCreditNotificationType
        ? AppRoutes.athleteWeatherCredits
        : AppRoutes.myBookings;
  }
  return appRouteForNotificationUrl(data['url'] as String?) ??
      AppRoutes.myBookings;
}

/// Lembretes automáticos do contrato de mensalista do CRM da arena
/// (`arena_crm_due_soon`, `_overdue_7`…; `functions/src/arena-crm-reminders.ts`).
/// O resumo do dia (`arena_crm_digest`) é do gestor e não entra.
bool isArenaContractNotificationType(String type) =>
    type.startsWith('arena_crm_') && type != 'arena_crm_digest';

/// Meu contrato no contrato do push. O `url` do payload é `/arena/{id}` para o
/// app antigo da loja (sem a tela); este build decide pelo tipo.
String arenaContractNotificationRoute(Map<String, dynamic> data) {
  final id = (data['contractId'] as String?)?.trim() ?? '';
  return id.isEmpty
      ? AppRoutes.myArenaContract
      : '${AppRoutes.myArenaContract}?id=${Uri.encodeQueryComponent(id)}';
}

/// Pushes dos Planos de horário (`arena_schedule_*` / `schedule_plan_*`).
bool isSchedulePlanNotificationType(String type) =>
    type.startsWith('arena_schedule_') || type.startsWith('schedule_plan_');

/// Agenda do atleta.
const athleteAgendaTabLocation = '${AppRoutes.discover}?tab=agenda';

/// Tela das artes do Stories pelo `tournamentId` + `shareId` do payload;
/// `null` sem os dois.
String? organizerStoriesNotificationRoute(Map<String, dynamic> data) {
  final tournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
  final shareId = (data['shareId'] as String?)?.trim() ?? '';
  if (tournamentId.isEmpty || shareId.isEmpty) return null;
  return AppRoutes.organizerTournamentStories
      .replaceAll(':tournamentId', Uri.encodeComponent(tournamentId))
      .replaceAll(':shareId', Uri.encodeComponent(shareId));
}

/// Planos e pagamentos (Meus treinos) — onde fica a mensalidade a pagar.
const athleteChargesLocation = AppRoutes.athleteTrainingPlans;

/// URL externa que o toque abre no navegador: a fatura da mensalidade de aula
/// ou da cobrança do professor (`invoiceUrl`, URL absoluta do Asaas; `webUrl` é a mesma). `null` =
/// o toque segue a rota interna de [resolveNotificationRoute].
String? externalNotificationUrl(Map<String, dynamic> data) {
  final type = (data['type'] as String?)?.toLowerCase().trim() ?? '';
  if (type != classChargeLinkNotificationType &&
      type != professorChargeLinkNotificationType) {
    return null;
  }
  for (final key in const ['invoiceUrl', 'webUrl']) {
    final raw = (data[key] as String?)?.trim() ?? '';
    final uri = Uri.tryParse(raw);
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty) {
      return raw;
    }
  }
  return null;
}

/// Destino do toque em uma notificação, já confrontado com o estado da sessão.
class NotificationTapDestination {
  const NotificationTapDestination({
    required this.path,
    required this.requiresLogin,
  });

  /// Rota interna do app (ex.: `/torneios-convite/inv-1`).
  final String path;

  /// Sem sessão o destino não pode abrir agora: vira deep link pendente e o
  /// router o consome ao sair do login.
  final bool requiresLogin;
}

/// Resolve o destino do toque considerando se já existe sessão.
NotificationTapDestination? resolveNotificationTapDestination({
  required Map<String, dynamic> data,
  required bool hasSession,
}) {
  final target = resolveNotificationRoute(data);
  if (target == null || target.isEmpty) return null;
  return NotificationTapDestination(
    path: target,
    requiresLogin: !hasSession,
  );
}

Future<void> navigateFromNotification(
  RemoteMessage message,
  GoRouter router, {
  required WidgetRef ref,
}) {
  return navigateFromNotificationData(message.data, router, ref: ref);
}

Future<void> navigateFromNotificationData(
  Map<String, dynamic> data,
  GoRouter router, {
  required WidgetRef ref,
  Future<bool> Function(String url) openExternal = openExternalUrl,
}) async {
  // Fatura da mensalidade: abre direto no navegador, sem esperar a sessão (a
  // página do Asaas não pede login). Se não abrir, segue para a rota interna.
  final externalUrl = externalNotificationUrl(data);
  if (externalUrl != null && await openExternal(externalUrl)) return;

  // Cold start (toque com o app fechado): o payload chega antes do Firebase
  // Auth restaurar a sessão. Navegar nesse instante mandava o atleta para o
  // login e o destino se perdia — o convite nunca abria.
  final hasSession = await awaitSettledSession(ref);
  final destination = resolveNotificationTapDestination(
    data: data,
    hasSession: hasSession,
  );
  if (destination == null) return;

  if (destination.requiresLogin) {
    // Mesmo mecanismo dos deep links: consumido em `leavingAuthRoute`.
    ref.read(pendingDeepLinkPathProvider.notifier).state = destination.path;
    router.go(AppRoutes.login);
    return;
  }

  // Login recém-feito, com a tela de carregamento à vista: o redirect desvia
  // qualquer rota para ela, e ela termina na home — o destino se perdia. Fica
  // pendente e o pós-login consome (mesmo caminho da Quick Action).
  if (ref.read(sessionBootstrapProvider) == SessionBootstrapState.pending) {
    ref.read(pendingDeepLinkPathProvider.notifier).state = destination.path;
    router.go(AppRoutes.authLoading);
    return;
  }

  // Garante navegação após estabilizar o frame atual.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    router.go(destination.path);
  });
}

/// Destino da notificação de VAGA LIBERADA, montado a partir dos ids.
///
/// Existe para o push e a lista de notificações não divergirem. O push resolvia o destino só
/// pelo `url` do payload; a lista já remontava o caminho pelos ids quando ele faltava. Resultado:
/// sem `url`, tocar no item da lista levava à inscrição e tocar no PUSH só abria o app. Duas
/// entradas para a mesma notificação têm de terminar no mesmo lugar — então as duas chamam isto.
///
/// `null` sem torneio: não há destino a inventar.
String? spotPassNotificationRoute({
  required String tournamentId,
  required String categoryId,
}) {
  final id = tournamentId.trim();
  if (id.isEmpty) return null;
  final category = categoryId.trim();
  final query =
      category.isEmpty ? '' : '?categoryId=${Uri.encodeComponent(category)}';
  return '/torneios/$id/inscricao$query';
}

/// Rota do app para o `url` do payload — `null` quando falta ou não tem equivalente no app.
///
/// `deliverNotificationToUser` manda o MESMO payload ao app e ao portal do organizador. As
/// notificações de quem opera o torneio levavam o `url` do PORTAL (`/painel/...`) e o app
/// navegava pra ele como estava: rota inexistente, tela de erro do GoRouter. O backend agora
/// manda a rota do app em `url` (e a do portal em `webUrl`); a tradução aqui cobre o que já
/// está gravado no inbox e functions ainda não redeployadas.
///
/// `/admin/...` é do admin web antigo e não tem equivalente: `null`, e quem decide é o tipo.
String? appRouteForNotificationUrl(String? raw) {
  final url = raw?.trim() ?? '';
  if (!url.startsWith('/')) return null;
  final path = url.split('?').first.split('#').first;
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  final root = segments.isEmpty ? '' : segments.first;

  if (root == 'painel') {
    // `/painel/eventos/{id}/...` — inscrições, pagamentos, cancelamentos do torneio.
    if (segments.length >= 3 && segments[1] == 'eventos') {
      return AppRoutes.organizerTournamentDetail
          .replaceAll(':tournamentId', segments[2]);
    }
    if (segments.length == 2 && segments[1] == 'financeiro') {
      return AppRoutes.organizerWallet;
    }
    return null;
  }
  if (root == 'admin') return null;
  return url;
}

String? resolveNotificationRoute(Map<String, dynamic> data) {
  final type = (data['type'] as String?)?.toLowerCase().trim() ?? '';

  // Avaliação do torneio: o payload leva `url: /torneios/{id}` para o app ANTIGO, que não tem o
  // formulário. Este build abre a avaliação direto — por isso o tipo vem antes da url.
  if (type == 'tournament_review_request' ||
      type == 'tournament_review_reminder') {
    final reviewTournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
    if (reviewTournamentId.isNotEmpty) {
      return AppRoutes.tournamentReview
          .replaceAll(':tournamentId', reviewTournamentId);
    }
  }

  // Fechamento das avaliações (organizador): o `url` leva ao torneio no app ANTIGO, que não tem
  // a tela. Este build abre as avaliações direto — por isso o tipo vem antes da url.
  if (type == 'tournament_review_closed') {
    final closedTournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
    if (closedTournamentId.isNotEmpty) {
      return AppRoutes.organizerTournamentReviews
          .replaceAll(':tournamentId', closedTournamentId);
    }
  }

  // Stories enviados do painel: o `url` leva ao torneio no app ANTIGO, que não tem a tela. Este
  // build abre as artes e já a folha de compartilhar — por isso o tipo vem antes da url.
  if (type == organizerStoriesReadyNotificationType) {
    final storiesRoute = organizerStoriesNotificationRoute(data);
    if (storiesRoute != null) return storiesRoute;
  }

  // Chuva: o `url` é `/my-bookings` (app antigo); este build abre a escolha
  // da reserva — por isso o tipo vem antes da url.
  final weatherRoute = arenaWeatherNotificationRoute(type, data);
  if (weatherRoute != null) return weatherRoute;

  // "Como foi jogar na arena?": o `url` é `/my-bookings` (app antigo); este build abre o
  // detalhe da reserva, com o "Avaliar experiência" — por isso o tipo vem antes da url.
  final reviewRoute = arenaReviewRequestNotificationRoute(type, data);
  if (reviewRoute != null) return reviewRoute;

  // Resposta ao chamado da avaliação de aula: sempre "Minhas avaliações".
  if (type == classReviewReplyNotificationType) {
    return AppRoutes.athleteTrainingReviews;
  }

  // Centro de treinamento: o payload não leva `url` — monta pela id.
  final centerRoute = _centerNotificationRoute(type, data);
  if (centerRoute != null) return centerRoute;

  // Pagamento ao professor confirmado: o `url` do payload é a Agenda (app
  // antigo, sem a tela); este build abre a confirmação pelo `chargeId`.
  if (type == professorChargePaidNotificationType) {
    final chargeId = (data['chargeId'] as String?)?.trim() ?? '';
    if (chargeId.isEmpty) return athleteAgendaTabLocation;
    return AppRoutes.lessonPaymentConfirmed
        .replaceAll(':chargeId', Uri.encodeComponent(chargeId));
  }

  // Mensalidade de aula: o toque abre a fatura ([externalNotificationUrl]); a
  // rota é o plano B (sem link ou sem navegador). Vem antes do `url` e longe do
  // ramo genérico de `arena` lá embaixo, que mandava o atleta pra agenda do GESTOR.
  if (type == classChargeLinkNotificationType ||
      type == professorChargeLinkNotificationType) {
    return athleteChargesLocation;
  }

  // Avaliação: `url` (`/avaliacao/{id}`); sem ele, monta pelo id.
  if (type == professorEvaluationNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final id = (data['evaluationId'] as String?)?.trim() ?? '';
    return id.isEmpty
        ? AppRoutes.athleteEvaluations
        : AppRoutes.athleteEvaluation
            .replaceAll(':evaluationId', Uri.encodeComponent(id));
  }

  // Particular: `url` decide o lado (professor ou aluno); sem ele, as
  // particulares do aluno. Caso próprio, antes de qualquer ramo genérico.
  if (type == professorPrivateLessonNotificationType) {
    return appRouteForNotificationUrl(data['url'] as String?) ??
        AppRoutes.athletePrivateLessons;
  }

  // Plano da aula e feedback da aula: `url` (`/aula/plano/{viewId}`); sem
  // ele, pelo `viewId`,
  // e sem nada a lista de planos do aluno. Caso próprio, antes dos ramos
  // genéricos (o tipo tem "lesson" e o payload nenhum `arenaId`).
  if (type == lessonPlanPublishedNotificationType ||
      type == lessonFeedbackNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final viewId = (data['viewId'] as String?)?.trim() ?? '';
    return viewId.isEmpty
        ? AppRoutes.athleteLessonPlans
        : AppRoutes.athleteLessonPlan
            .replaceAll(':viewId', Uri.encodeComponent(viewId));
  }

  // Mensagem: `url` já vem do lado certo (`/professor/mensagens/{id}`,
  // `/mensagens/{id}` ou, para a gestão no canal com a arena,
  // `/arena/professionals/{linkId}/conversa`); sem ele, a conversa no modo
  // Atleta.
  if (type == conversationMessageNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final id = (data['conversationId'] as String?)?.trim() ?? '';
    return id.isEmpty
        ? AppRoutes.athleteMessages
        : AppRoutes.athleteConversation
            .replaceAll(':conversationId', Uri.encodeComponent(id));
  }

  // Story do treino: `url` (`/story-do-treino/{id}`); sem ele, pelo `tagId`.
  if (type == classStoryTagNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final tagId = (data['tagId'] as String?)?.trim() ?? '';
    return tagId.isEmpty
        ? AppRoutes.home
        : AppRoutes.classStoryTag
            .replaceAll(':tagId', Uri.encodeComponent(tagId));
  }

  // Comunicado do professor: o payload traz `url` (`/aviso-professor/{id}`);
  // sem ele, monta pelo `noticeId`.
  if (type == professorNoticeNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final noticeId = (data['noticeId'] as String?)?.trim() ?? '';
    if (noticeId.isNotEmpty) {
      return AppRoutes.professorNoticeForStudent
          .replaceAll(':noticeId', Uri.encodeComponent(noticeId));
    }
    return AppRoutes.home;
  }

  // Comunicado da arena para o professor: `url`
  // (`/professor/mais/comunicados/arena/{id}`); sem ele, monta pelo
  // `noticeId`. Antes do ramo `arena_professor_` (vínculo) lá embaixo.
  if (type == arenaProfessorNoticeNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final noticeId = (data['noticeId'] as String?)?.trim() ?? '';
    if (noticeId.isEmpty) return AppRoutes.professorNotices;
    return AppRoutes.professorArenaNotice
        .replaceAll(':noticeId', Uri.encodeComponent(noticeId));
  }

  // Convite para a carteira do professor: o payload traz `url`
  // (`/convite-professor/{uid}`); sem ele, monta pelo `professorUid`.
  if (type == professorStudentInviteNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final professorUid = (data['professorUid'] as String?)?.trim() ?? '';
    if (professorUid.isNotEmpty) {
      return AppRoutes.professorStudentInvite
          .replaceAll(':professorUid', Uri.encodeComponent(professorUid));
    }
    return AppRoutes.home;
  }

  // Turma própria encerrada ou série mexida pela arena: `url` (Minhas turmas
  // ou o detalhe da turma); sem ele, o detalhe pelo `professorClassId` e, sem
  // nada, Minhas turmas.
  if (type == professorOwnClassEndedNotificationType) {
    final url = appRouteForNotificationUrl(data['url'] as String?);
    if (url != null) return url;
    final classId = (data['professorClassId'] as String?)?.trim() ?? '';
    if (classId.isEmpty) return AppRoutes.professorClasses;
    return AppRoutes.professorOwnClass
        .replaceAll(':classId', Uri.encodeComponent(classId));
  }

  // Horário fixo de turma própria (gestor): o payload traz `arenaId` e nenhum
  // `url` — sem este caso, o ramo genérico de arena abria a agenda do dia.
  if (type == professorOwnClassRecurringNotificationType) {
    return AppRoutes.arenaRecurring;
  }

  // Vínculo professor ↔ arena (`arenaProfessorNotices` em
  // arena-professor-links.ts): convite, aprovação, recusa, suspensão,
  // reativação, encerramento e permissões abrem o vínculo. O payload vem SEM
  // `url` e sem `arenaId` de propósito — o app antigo cairia na agenda do
  // GESTOR pelo ramo genérico de arena lá embaixo; este build resolve pelo tipo.
  // Contrato de professor enviado pela arena (`arena-agreements.ts`): abre o
  // contrato para ler e assinar. Sem `url`/`arenaId` no payload de propósito.
  if (type == 'professor_agreement_pending') {
    final agreementId = (data['agreementId'] as String?)?.trim() ?? '';
    if (agreementId.isEmpty) return AppRoutes.classAgreements;
    return AppRoutes.classAgreement
        .replaceAll(':agreementId', Uri.encodeComponent(agreementId));
  }

  // Lado da arena: professor assinou. O app não tem a lista da arena (é do
  // portal); abre os profissionais, não a agenda do ramo genérico de arena.
  if (type == 'arena_agreement_signed') {
    return AppRoutes.arenaProfessionals;
  }

  if (type.startsWith('professor_link_')) {
    final linkId = (data['linkId'] as String?)?.trim() ?? '';
    if (linkId.isEmpty) return AppRoutes.professorArenas;
    return AppRoutes.professorArenaLink
        .replaceAll(':linkId', Uri.encodeComponent(linkId));
  }

  // Lado da arena do mesmo vínculo (`arena_professor_request`,
  // `_invite_accepted`, `_invite_declined`, `_ended`), para dono e gestores: o
  // payload traz `arenaId` e nenhum `url`, então sem este caso o ramo genérico
  // de arena lá embaixo abria a agenda. Este build abre o vínculo.
  if (type.startsWith('arena_professor_')) {
    final linkId = (data['linkId'] as String?)?.trim() ?? '';
    if (linkId.isEmpty) return AppRoutes.arenaProfessionals;
    return AppRoutes.arenaProfessionalDetail
        .replaceAll(':linkId', Uri.encodeComponent(linkId));
  }

  // Lembrete do contrato de mensalista: abre Meu contrato, não a página da
  // arena do `url` (que fica para o app antigo) — por isso antes do `url`.
  if (isArenaContractNotificationType(type)) {
    return arenaContractNotificationRoute(data);
  }

  // Planos de horário da arena (assinatura, cobrança, atraso, pausa, oferta
  // da lista de espera): o `url` é `/meus-planos-horario`; sem ele, o tipo
  // ainda leva a Meu plano — e não ao ramo genérico de arena (agenda do gestor).
  if (isSchedulePlanNotificationType(type)) {
    return appRouteForNotificationUrl(data['url'] as String?) ??
        AppRoutes.mySchedulePlans;
  }

  // Votação do destaque (resultado ao votante e ao vencedor): abre a votação
  // da categoria, que mostra o resultado (R1). O `tournament_voting_closed`
  // (gestão) não entra: segue o `url` do painel como os demais.
  final votingRoute = tournamentVotingNotificationRoute(type, data);
  if (votingRoute != null) return votingRoute;

  final url = appRouteForNotificationUrl(data['url'] as String?);
  if (url != null) return url;

  // Clube de Vantagens (`benefit_partner_new`, `benefit_partner_ending`,
  // `benefit_expiry_reminder`): o `url` já é `/athlete/clube/<id>?origem=push`;
  // sem ele, monta pelo `partnerId` (ou abre o clube), sempre com a origem.
  if (type.startsWith('benefit_')) {
    final partnerId = (data['partnerId'] as String?)?.trim() ?? '';
    final path = partnerId.isEmpty
        ? AppRoutes.benefitsClub
        : AppRoutes.benefitsPartner
            .replaceFirst(':partnerId', Uri.encodeComponent(partnerId));
    return '$path?origem=push';
  }

  // Cashback liberado / vencendo: o backend manda `url: '/cashback'`; sem ele
  // (item antigo do inbox), o tipo ainda leva a Meu cashback.
  if (type.startsWith('cashback_')) return AppRoutes.athleteCashback;

  // Sorteio de brindes (`prize_draw_started`, `prize_draw_won`): o `url` já
  // é `/torneios/{id}/brindes`; sem ele, monta pelo `tournamentId`.
  if (type.startsWith('prize_draw_')) {
    final prizeTournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
    if (prizeTournamentId.isEmpty) return null;
    return AppRoutes.tournamentPrizeDraw
        .replaceAll(':tournamentId', prizeTournamentId);
  }

  // Sorteio nexaGO (`raffle_won`): o `url` já é `/sorteios/{id}`; sem ele,
  // monta pelo `raffleId` (sem os dois, a lista).
  if (type.startsWith('raffle_')) {
    final raffleId = (data['raffleId'] as String?)?.trim() ?? '';
    if (raffleId.isEmpty) return AppRoutes.raffles;
    return AppRoutes.raffleDetail
        .replaceAll(':raffleId', Uri.encodeComponent(raffleId));
  }

  // Ranking Escada (`ladder_*`): o push vem sem `url`. Com `groupId`, abre o
  // grupo da rodada; só com `ladderId`, o ranking; sem os dois, a lista.
  if (type.startsWith('ladder_')) {
    final ladderId = (data['ladderId'] as String?)?.trim() ?? '';
    final groupId = (data['groupId'] as String?)?.trim() ?? '';
    if (ladderId.isEmpty) return AppRoutes.ladders;
    final ladderPath = Uri.encodeComponent(ladderId);
    if (groupId.isEmpty) {
      return AppRoutes.ladderDetail.replaceAll(':ladderId', ladderPath);
    }
    return AppRoutes.ladderGroup
        .replaceAll(':ladderId', ladderPath)
        .replaceAll(':groupId', Uri.encodeComponent(groupId));
  }

  // Post do blog (e resposta à dúvida nele): sem `url`, monta pelo `postId`;
  // sem os dois, o feed.
  if (type == blogPostNotificationType ||
      type == blogCommentReplyNotificationType) {
    final postId = (data['postId'] as String?)?.trim() ?? '';
    if (postId.isEmpty) return AppRoutes.blog;
    return AppRoutes.blogPost
        .replaceAll(':postId', Uri.encodeComponent(postId));
  }

  // NexaSquad (`notifySquad` em squad-applications.ts): convite e os lembretes
  // dele abrem o convite; aditivo abre o Squad, onde o aceite está; repasse
  // abre os ganhos. Candidatura recusada não tem tela própria: só abre o app.
  if (type == 'squad_program') {
    final kind = (data['kind'] as String?)?.trim() ?? '';
    final inviteId = (data['inviteId'] as String?)?.trim() ?? '';
    if (kind == 'invite' && inviteId.isNotEmpty) {
      return AppRoutes.squadInvite.replaceAll(':inviteId', inviteId);
    }
    if (kind == 'amendment') return AppRoutes.squad;
    return null;
  }
  if (type == 'squad_payout') return AppRoutes.squadEarnings;

  // Pedido da Loja (`store_order_pickup_code`, `_payment`, `_shipped`,
  // `_canceled`): o push leva só o `orderId` — abre o pedido.
  if (type.startsWith('store_order_')) {
    final orderId = (data['orderId'] as String?)?.trim() ?? '';
    if (orderId.isEmpty) return AppRoutes.storeOrders;
    return AppRoutes.storeOrder
        .replaceAll(':orderId', Uri.encodeComponent(orderId));
  }

  // Lembrete de partida: mesmo destino do item no inbox. O `url` antigo apontava pro admin web.
  if (type == 'match_reminder') {
    final matchId = (data['matchId'] as String?)?.trim() ?? '';
    if (matchId.isEmpty) return AppRoutes.athleteMatchHistory;
    return AppRoutes.athleteMatchDetail.replaceAll(':matchId', matchId);
  }

  // Sem `url` no payload, este tipo não tinha caso próprio e o toque no push não resolvia nada
  // — só abria o app. Todos os outros tipos que importam já remontam o destino pelos ids.
  if (type == 'tournament_spot_pass_granted') {
    return spotPassNotificationRoute(
      tournamentId: (data['tournamentId'] as String?) ?? '',
      categoryId: (data['categoryId'] as String?) ?? '',
    );
  }

  if (type == 'slot_vacancy_available') {
    final arenaId = (data['arenaId'] as String?)?.trim() ?? '';
    if (arenaId.isEmpty) return null;
    final date = (data['date'] as String?)?.trim();
    final courtId = (data['courtId'] as String?)?.trim();
    final startTime = (data['startTime'] as String?)?.trim();
    final path = AppRoutes.arenaSlots.replaceAll(':arenaId', arenaId);
    final params = <String, String>{};
    if (date != null && date.isNotEmpty) params['date'] = date;
    if (courtId != null && courtId.isNotEmpty) params['courtId'] = courtId;
    if (startTime != null && startTime.isNotEmpty) {
      params['startTime'] = startTime;
    }
    if (params.isEmpty) return path;
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return '$path?$query';
  }

  if (type == 'tournament_partner_invite') {
    final inviteId = (data['inviteId'] as String?)?.trim() ?? '';
    if (inviteId.isEmpty) return null;
    return AppRoutes.tournamentPartnerInvite.replaceAll(':inviteId', inviteId);
  }

  // Convite de substituição (jornada v2) mora na MESMA coleção/tela de
  // convite de parceiro (`attachRegistrationId`, ver
  // `functions/src/tournament-substitution.ts`) — a tela de convite já
  // distingue pelo `isSubstitutionInvite`. Cobre tanto o push original
  // quanto o lembrete (`resendSubstitutionInvite`), que manda o mesmo tipo.
  if (type == 'tournament_substitution_invite') {
    final inviteId = (data['inviteId'] as String?)?.trim() ?? '';
    if (inviteId.isEmpty) return null;
    return AppRoutes.tournamentPartnerInvite.replaceAll(':inviteId', inviteId);
  }

  if (type == 'tournament_partner_invite_accepted') {
    final tournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
    final registrationId = (data['registrationId'] as String?)?.trim() ?? '';
    final categoryId = (data['categoryId'] as String?)?.trim() ?? '';
    final inviteId = (data['inviteId'] as String?)?.trim() ?? '';
    if (tournamentId.isEmpty || registrationId.isEmpty) return null;
    final path = AppRoutes.tournamentRegistration
        .replaceAll(':tournamentId', tournamentId);
    final params = <String, String>{
      'registrationId': registrationId,
      'step': 'payment',
    };
    if (categoryId.isNotEmpty) params['categoryId'] = categoryId;
    if (inviteId.isNotEmpty) params['inviteId'] = inviteId;
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    return '$path?$query';
  }

  // "Como foi o jogo?", placar sugerido pelo convidado
  // (`booking-result-nudge.ts`) e atleta liberado na tela de lançamento
  // (`booking-result-keepers.ts`): abrem o "Lançar placar" da reserva.
  if (type == 'pelada_score_prompt' ||
      type == 'pelada_score_suggested' ||
      type == 'pelada_score_keeper') {
    final bookingId = (data['bookingId'] as String?)?.trim() ?? '';
    if (bookingId.isEmpty) return AppRoutes.athleteMatchHistory;
    return AppRoutes.lancarPlacar
        .replaceAll(':bookingId', Uri.encodeComponent(bookingId));
  }

  // Pelada (`booking-result-write.ts`): placar para confirmar, lembrete das
  // 24h e contestação — todos abrem o detalhe da pelada. Sem `url` no
  // payload: o app de antes desta tela cai em Minhas reservas.
  if (type.startsWith('booking_result_')) {
    final bookingId = (data['bookingId'] as String?)?.trim() ?? '';
    if (bookingId.isEmpty) return AppRoutes.athleteMatchHistory;
    return AppRoutes.peladaDetail
        .replaceAll(':bookingId', Uri.encodeComponent(bookingId));
  }

  // Reserva dividida: o convidado abre a tela de pagar a fatia dele. Sem
  // este caso o tipo caía no ramo genérico de `booking` (Minhas reservas),
  // onde a fatia não aparece. Monta pelos ids; o `url` é o mesmo caminho.
  if (type == arenaBookingSharePaymentPendingNotificationType) {
    final bookingId = (data['bookingId'] as String?)?.trim() ?? '';
    final shareId = (data['shareId'] as String?)?.trim() ?? '';
    if (bookingId.isNotEmpty && shareId.isNotEmpty) {
      return AppRoutes.bookingSharePaymentLocation(bookingId, shareId);
    }
    return appRouteForNotificationUrl(data['url'] as String?) ??
        AppRoutes.myBookings;
  }

  if (type == 'booking_invite') {
    final inviteId = (data['inviteId'] as String?)?.trim() ?? '';
    if (inviteId.isEmpty) return null;
    return AppRoutes.bookingInvite.replaceAll(':inviteId', inviteId);
  }

  // Bora Jogar (match finder): todos os tipos caem no detalhe do jogo —
  // a tela se adapta ao status/papel.
  if (type.startsWith('friendly_match_')) {
    final matchId = (data['matchId'] as String?)?.trim() ?? '';
    if (matchId.isEmpty) return AppRoutes.friendlyMatchHub;
    return AppRoutes.friendlyMatchDetail.replaceAll(':matchId', matchId);
  }

  // `tournament_communication` é o aviso em broadcast do organizador: sem
  // destino próprio, abre o torneio de onde o aviso partiu.
  if (type == 'tournament_bracket_published' ||
      type == 'tournament_cancelled' ||
      type == 'tournament_communication' ||
      type == 'tournament_registration_cancelled') {
    final tournamentId = (data['tournamentId'] as String?)?.trim() ?? '';
    if (tournamentId.isNotEmpty) {
      return AppRoutes.tournamentDetail.replaceAll(
        ':tournamentId',
        tournamentId,
      );
    }
  }

  // Escada de níveis (engine de rating) -> Esportes e níveis. O backend já
  // envia `url`; isto é o fallback explícito por tipo.
  if (type == 'level_promotion' ||
      type == 'relegation_warning' ||
      type == 'relegation_applied' ||
      type == 'relegation_cleared') {
    return AppRoutes.athleteSportsLevels;
  }

  // Fluxo de reserva (atleta) -> tela de reservas.
  if (type.contains('booking') || data['bookingId'] != null) {
    return AppRoutes.myBookings;
  }

  // Fluxo de arena (gestor) -> agenda da arena.
  if (type.contains('arena') || data['arenaId'] != null) {
    return AppRoutes.arenaSchedule;
  }

  return null;
}

/// Destino dos pushes do centro para o ALUNO: aula → aula do centro (O7);
/// fatura → a fatura no app (F2, Pix e cartão); matrícula/vaga → tela do
/// centro (O6); contrato → a leitura do contrato (K7); pedido de
/// trancar/cancelar → "Minha matrícula" (aluno) ou o pedido (gestão). Sem
/// `centerId` cai no hub de Treinos. `null` = não é do centro.
String? _centerNotificationRoute(String type, Map<String, dynamic> data) {
  if (type == centerAttendancePendingNotificationType ||
      type == centerStudentAbsenceNotificationType) {
    final c = (data['centerId'] as String?)?.trim() ?? '';
    final s = (data['sessionId'] as String?)?.trim() ?? '';
    if (c.isEmpty || s.isEmpty) return AppRoutes.centerCoachAgenda;
    return AppRoutes.centerCoachSession
        .replaceFirst(':centerId', Uri.encodeComponent(c))
        .replaceFirst(':sessionId', Uri.encodeComponent(s));
  }
  if (type == centerEnrollmentRequestNotificationType) {
    final c = (data['centerId'] as String?)?.trim() ?? '';
    final e = (data['enrollmentId'] as String?)?.trim() ?? '';
    if (c.isEmpty) return AppRoutes.athleteTrainings;
    if (e.isEmpty) {
      return '${AppRoutes.athleteTrainingCenter.replaceFirst(':centerId', Uri.encodeComponent(c))}'
          '?aba=plano';
    }
    return AppRoutes.athleteTrainingCenterEnrollment
        .replaceFirst(':centerId', Uri.encodeComponent(c))
        .replaceFirst(':enrollmentId', Uri.encodeComponent(e));
  }
  if (type == centerEnrollmentRequestStaffNotificationType) {
    final c = (data['centerId'] as String?)?.trim() ?? '';
    final r = (data['requestId'] as String?)?.trim() ?? '';
    if (c.isEmpty) return AppRoutes.centerCoachAgenda;
    final list = AppRoutes.centerCoachExitRequests
        .replaceFirst(':centerId', Uri.encodeComponent(c));
    if (r.isEmpty) return list;
    return AppRoutes.centerCoachExitRequest
        .replaceFirst(':centerId', Uri.encodeComponent(c))
        .replaceFirst(':requestId', Uri.encodeComponent(r));
  }
  if (type == centerContractNotificationType) {
    final c = (data['centerId'] as String?)?.trim() ?? '';
    final k = (data['contractId'] as String?)?.trim() ?? '';
    if (c.isEmpty) return AppRoutes.athleteTrainings;
    if (k.isEmpty) {
      return AppRoutes.athleteTrainingCenterContracts
          .replaceFirst(':centerId', Uri.encodeComponent(c));
    }
    return AppRoutes.athleteTrainingCenterContract
        .replaceFirst(':centerId', Uri.encodeComponent(c))
        .replaceFirst(':contractId', Uri.encodeComponent(k));
  }
  final isSession = type == centerClassReminderNotificationType ||
      type == centerSessionNoticeNotificationType;
  final isBilling = type == centerInvoiceLinkNotificationType ||
      type == centerBillingNoticeNotificationType ||
      type == centerPaymentConfirmedNotificationType;
  final isEnrollment = type == centerEnrollmentNoticeNotificationType ||
      type == centerSeatOfferNotificationType;
  if (!isSession && !isBilling && !isEnrollment) return null;
  final centerId = (data['centerId'] as String?)?.trim() ?? '';
  if (centerId.isEmpty) return AppRoutes.athleteTrainings;
  final center = AppRoutes.athleteTrainingCenter
      .replaceFirst(':centerId', Uri.encodeComponent(centerId));
  final sessionId = (data['sessionId'] as String?)?.trim() ?? '';
  final invoiceId = (data['invoiceId'] as String?)?.trim() ?? '';
  if (isBilling && invoiceId.isNotEmpty) {
    return AppRoutes.athleteTrainingCenterInvoice
        .replaceFirst(':centerId', Uri.encodeComponent(centerId))
        .replaceFirst(':invoiceId', Uri.encodeComponent(invoiceId));
  }
  if (isSession && sessionId.isNotEmpty) {
    return AppRoutes.athleteTrainingCenterSession
        .replaceFirst(':centerId', Uri.encodeComponent(centerId))
        .replaceFirst(':sessionId', Uri.encodeComponent(sessionId));
  }
  return isBilling ? '$center?aba=plano' : center;
}
