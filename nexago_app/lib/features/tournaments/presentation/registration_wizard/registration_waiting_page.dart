import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/profiles/users_repository.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/app_status_views.dart';
import '../../../../core/ui/nexa_share.dart';
import '../../../athlete/domain/athlete_display_name.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../data/tournament_partner_invite_service.dart';
import '../../data/tournament_registration_service.dart';
import '../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../domain/registration_spot/registration_spot.dart';
import '../../domain/registration_spot/registration_spot_providers.dart';
import '../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../../domain/registration_waiting_ring/waiting_ring_time.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_invite_announcer.dart';
import '../../domain/tournament_partner_invite.dart';
import '../../domain/tournament_partner_invite_providers.dart';
import '../../domain/tournament_registration_logic.dart';
import '../../domain/tournament_registration_navigation.dart';
import '../../domain/tournament_registration_providers.dart';
import '../widgets/registration_spot/registration_spot_view.dart';
import '../widgets/registration_spot/spot_photo.dart';
import '../widgets/registration_waiting_ring/waiting_ring_scene.dart';
import '../widgets/registration_waiting_ring/waiting_ring_view.dart';

/// Passo 5 do wizard: **aguardando a dupla**.
///
/// Entre o parceiro (4) e o uniforme (6). Antes desta tela, quem enviava o
/// convite voltava ao porteiro e caía de novo na busca de parceiro — com o
/// campo de busca aberto, logo depois de ter escolhido alguém.
///
/// O desenho é a [WaitingRingView]: a vaga com quem foi convidado dentro do
/// anel do tempo. Esta página só lê os dados, decide o estado e navega.
///
/// Neste momento **não existe inscrição**: o backend só a cria quando o
/// convidado aceita (`tournament-partner-invite.ts`). Daí as duas
/// consequências que governam a tela:
///
/// - **"Cancelar" cancela o CONVITE**, não a inscrição — não há inscrição a
///   cancelar. Volta para o passo do parceiro, onde dá para convidar outra
///   pessoa.
/// - **O aceite chega pelo mesmo stream que já alimenta a tela.**
///   `inviterTournamentPartnerInvitesProvider` traz os convites `pending`
///   **e** `accepted` do convidante, e o aceite carimba `registrationId` no
///   próprio convite. Não é preciso um segundo listener para descobrir a
///   inscrição que acabou de nascer.
///
/// A tela é VIVA: quando o convite vira `accepted` ela mostra a virada (o anel
/// fecha em verde, "Mari aceitou") por [_acceptedRevealDelay] e só então segue
/// sozinha para o uniforme (se a categoria exigir) ou para o pagamento.
class RegistrationWaitingPage extends ConsumerStatefulWidget {
  const RegistrationWaitingPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
    this.registrationId,
    this.inviteId,
    this.lgpdAccepted = false,
    this.isFromHome = false,
  });

  final String tournamentId;
  final String categoryId;

  /// Só chega preenchido quando a inscrição já existe (reserva solo com
  /// convite em voo). No caminho normal — convite "no vácuo" — vem nulo, e o
  /// id aparece no próprio convite no instante do aceite.
  final String? registrationId;

  /// Convite a destacar, quando a rota souber qual. Sem ele a tela pega o
  /// convite pendente mais antigo da categoria.
  final String? inviteId;

  final bool lgpdAccepted;

  /// Aberta pela Início: fechar volta para lá.
  final bool isFromHome;

  @override
  ConsumerState<RegistrationWaitingPage> createState() =>
      _RegistrationWaitingPageState();
}

class _RegistrationWaitingPageState
    extends ConsumerState<RegistrationWaitingPage> {
  /// Quanto tempo a virada fica na tela antes de a navegação acontecer.
  ///
  /// Pular direto para o pagamento no instante do aceite esconde do atleta o
  /// único momento em que ele descobre que a dupla fechou.
  static const _acceptedRevealDelay = Duration(milliseconds: 1500);

  Timer? _advanceTimer;

  /// Uma passagem só. Sem esta guarda, cada snapshot novo do Firestore
  /// rearmaria o timer e a navegação nunca chegaria a acontecer.
  bool _advanceArmed = false;

  bool _cancelling = false;

  /// A confirmação de cancelar, ou o erro dela, aberta dentro da vaga.
  WaitingRingPanel _panel = WaitingRingPanel.none;
  String? _cancelError;

  /// O tempo que resta anda sozinho: a tela redesenha a cada minuto enquanto
  /// o convite está de pé, e ao voltar do segundo plano.
  static const _tickEvery = Duration(minutes: 1);
  Timer? _tick;
  late final AppLifecycleListener _lifecycle;

  /// Id do convite que esta tela chegou a mostrar. Quando ele some da
  /// coleção, é por ele que descobrimos O QUE aconteceu — o stream do
  /// convidante só carrega `pending`/`accepted`, então recusa, cancelamento e
  /// expiração chegam aqui todos como ausência.
  String? _shownInviteId;

  /// O mesmo convite, para dizer de quem era o lugar depois que ele some.
  TournamentPartnerInvite? _shownInvite;

  /// A tela já está de saída. Duas guardas em uma:
  ///
  /// - o convite que some da coleção só devolve ao porteiro UMA vez — sem
  ///   isso, cada build repetiria o `pushReplacement` por cima da rota aberta;
  /// - o cancelamento apaga o convite, e o snapshot seguinte chegaria aqui
  ///   como "convite sumiu": sem a guarda, a volta ao porteiro correria com a
  ///   volta ao passo do parceiro, que é o destino certo desse caso.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _redraw);
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// Idempotente como [_armAdvance]: roda dentro do `build`.
  void _keepTicking(bool isWaiting) {
    if (!isWaiting) {
      _tick?.cancel();
      _tick = null;
      return;
    }
    _tick ??= Timer.periodic(_tickEvery, (_) => _redraw());
  }

  // ── navegação ────────────────────────────────────────────────────────────

  /// Sair do fluxo. Aberta pela Início, o que há embaixo é a própria Início,
  /// e fechar volta para ela como estava.
  ///
  /// Vindo do wizard, **nunca** um `pop`: a pilha real ao chegar aqui é `[…, parceiro, aguardando]`: a etapa 4
  /// empurra o porteiro com `push` e o porteiro se substitui por esta tela.
  /// Um `pop` cairia exatamente na busca de parceiro, com o campo aberto —
  /// que é o que esta etapa existe para evitar. E não há passo a desfazer:
  /// o convite já está em voo.
  ///
  /// `go` também limpa a pilha do wizard, então o gesto de voltar do sistema
  /// não reabre a busca por baixo. Por isso o cabeçalho mostra um "X", não
  /// uma seta.
  void _exit() {
    if (widget.isFromHome) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed(AppRouteNames.discover);
      }
      return;
    }
    context.goNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': widget.tournamentId},
    );
  }

  /// Volta ao porteiro, que decide sozinho a etapa certa.
  ///
  /// É a saída de todo estado que esta tela não sabe representar: convite
  /// recusado, cancelado ou expirado, e aceite sem `registrationId` conhecido.
  /// O aceite LGPD tem de ATRAVESSAR — sem inscrição criada ele só existe como
  /// parâmetro de rota, e perdê-lo aqui faria a callable seguinte gravar a
  /// inscrição sem o consentimento (em silêncio, sem erro e sem log).
  void _backToGate() {
    context.pushReplacementNamed(
      AppRouteNames.tournamentRegistration,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': widget.categoryId,
        if (widget.lgpdAccepted) 'lgpd': '1',
        if (widget.isFromHome) ...registrationFromHomeParams,
      },
    );
  }

  /// Convite cancelado: o lugar do atleta é a busca de parceiro, para chamar
  /// outra pessoa. Mesmos parâmetros com que ele chegou lá da primeira vez.
  void _backToPartnerStep() {
    context.pushReplacementNamed(
      AppRouteNames.tournamentRegistrationPartner,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': widget.categoryId,
        if ((widget.registrationId?.trim() ?? '').isNotEmpty)
          'registrationId': widget.registrationId!.trim(),
        if (widget.lgpdAccepted) 'lgpd': '1',
      },
    );
  }

  /// Abre o pagamento de uma inscrição que JÁ existe — mesma rota e mesmos
  /// parâmetros que a tela do parceiro usa em "garantir a vaga".
  void _goToPayment(String registrationId) {
    context.pushNamed(
      AppRouteNames.tournamentRegistrationPayment,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': widget.categoryId,
        'registrationId': registrationId,
      },
    );
  }

  /// Agenda a saída da tela depois da virada. Idempotente de propósito: é
  /// chamada de dentro do `build`, que roda a cada snapshot.
  void _armAdvance({
    required TournamentCategoryOffer category,
    required String registrationId,
  }) {
    if (_advanceArmed) return;
    _advanceArmed = true;
    _advanceTimer = Timer(_acceptedRevealDelay, () {
      if (!mounted) return;
      if (registrationId.isEmpty) {
        // Aceite sem id conhecido: inventar um seria pior que perguntar ao
        // porteiro, que deriva o passo do Firestore.
        _backToGate();
        return;
      }
      context.pushReplacementNamed(
        categoryRequiresUniform(category)
            ? AppRouteNames.tournamentRegistrationUniform
            : AppRouteNames.tournamentRegistrationPayment,
        pathParameters: {'tournamentId': widget.tournamentId},
        queryParameters: {
          'categoryId': widget.categoryId,
          'registrationId': registrationId,
        },
      );
    });
  }

  // ── ações ────────────────────────────────────────────────────────────────

  void _askCancel() {
    if (_cancelling) return;
    setState(() => _panel = WaitingRingPanel.confirm);
  }

  void _keepInvite() {
    if (_cancelling) return;
    setState(() => _panel = WaitingRingPanel.none);
  }

  /// Já confirmado, dentro da vaga.
  Future<void> _cancelInvite(TournamentPartnerInvite invite) async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelInvite(invite.id);
      if (!mounted) return;
      // O convite acabou de sumir da coleção; quem manda no destino é esta
      // ação, não o ramo genérico de "convite sumiu".
      _leaving = true;
      showAppSnackBar(context, 'Convite cancelado.');
      _backToPartnerStep();
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      _showCancelError(e.message);
    } catch (_) {
      if (!mounted) return;
      _showCancelError(WaitingRingCopy.cancelFailed);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _showCancelError(String message) => setState(() {
    _panel = WaitingRingPanel.error;
    _cancelError = message;
  });

  /// Abre o compartilhar do aparelho com um texto pronto. Sem link: o convite
  /// já está no app de quem foi convidado.
  Future<void> _messageInvitee(TournamentDetail tournament) async {
    try {
      await nexaShareText(context, waitingRingShareMessage(tournament.name));
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível abrir o compartilhamento.',
        isError: true,
      );
    }
  }

  // ── build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tournamentAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );
    final invitesAsync = ref.watch(inviterTournamentPartnerInvitesProvider);

    // Mesma guarda das telas irmãs: SÓ `hasError`, sem `&& !hasValue` — erro
    // numa assinatura já estabelecida preserva o valor anterior no mesmo
    // `AsyncValue`, e mostrar dado velho como se fosse ao vivo é justamente o
    // que uma tela de espera não pode fazer.
    if (tournamentAsync.hasError || invitesAsync.hasError) {
      return _wizardChrome(
        context,
        AppErrorView(
          title: 'Não foi possível carregar',
          message: 'Não foi possível acompanhar o convite. Verifique sua '
              'conexão e tente de novo.',
          onRetry: () {
            ref.invalidate(tournamentDetailProvider(widget.tournamentId));
            ref.invalidate(inviterTournamentPartnerInvitesProvider);
          },
        ),
      );
    }

    final tournament = tournamentAsync.valueOrNull;
    if (tournament == null || !invitesAsync.hasValue) {
      return _wizardChrome(context, const AppLoadingView());
    }

    final category = tournament.categoryOffers
        .where((c) => c.id == widget.categoryId)
        .firstOrNull;
    if (category == null) {
      return _wizardChrome(
        context,
        AppEmptyView(
          icon: Icons.category_outlined,
          title: 'Categoria não encontrada',
          subtitle: 'Ela pode ter sido removida ou o link está desatualizado.',
          actionLabel: 'Voltar',
          onAction: _exit,
        ),
      );
    }

    final invite = _currentInvite(invitesAsync.value!);
    if (invite == null) {
      final shownId = _shownInviteId;

      // Nunca houve convite nesta tela (link direto, categoria errada, aceite
      // que já virou inscrição): não há notícia a dar, e o porteiro sabe para
      // onde ir. Uma saída só — cada build repetiria o `pushReplacement`.
      if (shownId == null || _leaving) {
        if (!_leaving) {
          _leaving = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _backToGate();
          });
        }
        return _wizardChrome(context, const AppLoadingView());
      }

      // O convite que o atleta estava vendo saiu do ar. Ler o DOC dá o
      // desfecho exato (recusado / cancelado / expirado); o stream da lista
      // não dá, porque filtra por status antes de emitir. Sem isto a tela
      // pulava para trás sem uma palavra — e a CF só notifica recusa de
      // SUBSTITUIÇÃO, então não vem push nenhum para avisar.
      _keepTicking(false);
      final goneAsync = ref.watch(tournamentPartnerInviteProvider(shownId));
      final shown = _shownInvite;
      if (!goneAsync.hasValue && !goneAsync.hasError) {
        // O doc costuma responder no mesmo instante: a vaga fica de pé,
        // travada, em vez de piscar um loader entre a espera e o desfecho.
        return shown == null
            ? _wizardChrome(context, const AppLoadingView())
            : _view(
                tournament,
                category,
                shown,
                stage: WaitingRingStage.waiting,
                isLocked: true,
              );
      }
      final gone = goneAsync.valueOrNull;
      // Quem está cancelando já sabe o desfecho: a volta ao passo do parceiro
      // vem logo atrás, e "Convite cancelado" piscaria no meio.
      final isCancelling = _cancelling && shown != null;
      return _view(
        tournament,
        category,
        isCancelling ? shown : gone ?? shown,
        stage: isCancelling ? WaitingRingStage.waiting : _goneStage(gone),
      );
    }
    _shownInviteId = invite.id;
    _shownInvite = invite;

    final accepted = invite.isAccepted;
    _keepTicking(!accepted);
    if (accepted) {
      _armAdvance(
        category: category,
        registrationId:
            invite.registrationId?.trim().isNotEmpty == true
            ? invite.registrationId!.trim()
            : (widget.registrationId?.trim() ?? ''),
      );
    }

    return _view(
      tournament,
      category,
      invite,
      stage: accepted ? WaitingRingStage.accepted : WaitingRingStage.waiting,
    );
  }

  /// O desfecho de um convite que saiu do ar.
  ///
  /// Recusa de convite comum **não gera notificação** (a CF só notifica recusa
  /// de substituição), então sem dizer O QUE aconteceu o atleta veria a espera
  /// pular para trás sem uma palavra.
  ///
  /// O desfecho vem do DOC do convite, não da lista: `watchInvitesAsInviter`
  /// filtra por `status in ['pending','accepted']` e por expiração antes de
  /// emitir, de modo que recusado, cancelado e expirado chegam à lista todos
  /// como ausência. [gone] nulo = o documento sumiu de vez, e aí não há o que
  /// distinguir.
  WaitingRingStage _goneStage(TournamentPartnerInvite? gone) => switch (gone) {
    null => WaitingRingStage.unavailable,
    final invite when invite.isDeclined => WaitingRingStage.declined,
    final invite when invite.isCancelled => WaitingRingStage.cancelled,
    final invite when invite.isExpired => WaitingRingStage.expired,
    _ => WaitingRingStage.unavailable,
  };

  Widget _view(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    TournamentPartnerInvite? invite, {
    required WaitingRingStage stage,
    bool isLocked = false,
  }) {
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    // O convite só guarda o nome; a foto vem do perfil público. Sem ela (ou
    // enquanto não chega) ficam as iniciais.
    final guest = ref
        .watch(appUserPublicProfileProvider(invite?.inviteeUid ?? ''))
        .valueOrNull;

    // Reserva solo em aberto e ainda não paga: pagar o INTEGRAL garante a
    // vaga desde já, e o parceiro que aceitar depois entra sem taxa. A ação
    // vem junto do atleta que veio da reserva solo — deixá-la para trás na
    // tela do parceiro a tornaria inalcançável de novo, que é a regressão que
    // esta branch já teve uma vez. O porteiro nunca honra `step=payment` com
    // parceiro pendente (pagamento é posterior), então este é o único caminho.
    final registrationId = widget.registrationId?.trim() ?? '';
    final snap = registrationId.isEmpty
        ? null
        : ref
              .watch(tournamentRegistrationSnapshotProvider(registrationId))
              .valueOrNull;
    final canGuaranteeSpot =
        category.entryFee > 0 &&
        registrationAwaitingSoloPartner(
          snap: snap,
          isFullyPaid: snap?.isPaid ?? false,
        );

    final panel = stage.isWaiting ? _panel : WaitingRingPanel.none;
    return PopScope(
      // Com a confirmação aberta, o voltar do sistema fecha ela, como fechava
      // o diálogo.
      canPop: panel == WaitingRingPanel.none,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _keepInvite();
      },
      child: WaitingRingView(
        scene: WaitingRingScene(
          tournament: _spotTournament(tournament),
          categoryName: category.name,
          athlete: RegistrationSpotSeat(
            name: profile != null ? athleteDisplayName(profile) : 'Você',
            initials: profile != null ? athleteInitials(profile) : '?',
            photoUrl: _photoOf(profile?.avatarUrl),
          ),
          copy: _copy(tournament, category, invite, snap, stage),
          guestPhotoUrl: appUserProfilePhotoUrl(guest),
          panel: panel,
          errorMessage: _cancelError,
          isBusy: _cancelling || isLocked,
          guaranteeTotal: canGuaranteeSpot && stage.isWaiting
              ? formatRegistrationMoney(category.entryFee)
              : null,
        ),
        actions: WaitingRingActions(
          onExit: _exit,
          onAskCancel: _askCancel,
          onKeep: _keepInvite,
          onCancel: () {
            if (invite != null) _cancelInvite(invite);
          },
          onChooseAnother: _backToPartnerStep,
          onGuarantee: () => _goToPayment(registrationId),
          onMessage: () => _messageInvitee(tournament),
        ),
      ),
    );
  }

  WaitingRingCopy _copy(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    TournamentPartnerInvite? invite,
    TournamentRegistrationSnapshot? snap,
    WaitingRingStage stage,
  ) {
    // O convite de quem já tem a inscrição a carrega consigo; a rota nem
    // sempre traz o id.
    final hasRegistration = [
      widget.registrationId,
      invite?.attachRegistrationId,
    ].any((id) => (id?.trim() ?? '').isNotEmpty);
    final isPaid = snap?.isPaid ?? false;
    final hasShare = category.entryFee > 0 && !isPaid;
    return WaitingRingCopy(
      stage: stage,
      guestName: invite?.inviteeName ?? '',
      reservation: isPaid
          ? PartnerSeatReservation.paid
          : hasRegistration
          ? PartnerSeatReservation.held
          : PartnerSeatReservation.none,
      requiresFormedPair: tournament.requireFormedPair,
      requiresUniform: categoryRequiresUniform(category),
      shareLabel: hasShare
          ? formatRegistrationMoney(
              buildRegistrationQuote(
                entryFee: category.entryFee,
                teamSize: category.rosterSize,
              ).shareAmount,
            )
          : null,
      isTeam: category.rosterSize > 2,
      time: invite == null
          ? null
          : WaitingRingTime.ofInvite(
              invite,
              ref.watch(registrationSpotClockProvider)(),
            ),
    );
  }

  SpotTournament _spotTournament(TournamentDetail tournament) => SpotTournament(
    name: tournament.name,
    details: [
      tournament.dateLabel.trim(),
      tournament.location.trim(),
    ].where((part) => part.isNotEmpty).join(' · '),
    cover: SpotCover(url: tournament.imageUrl, sport: tournament.sport),
  );

  /// O convite que esta tela acompanha.
  ///
  /// Preferência para o id que a rota afirma; depois o pendente mais RECENTE;
  /// e, por fim, um ACEITO da categoria — este último é o que sustenta a
  /// virada, já que `sentPendingInvitesFor` filtra justamente os pendentes e
  /// o aceite esvaziaria a tela no pior momento.
  ///
  /// O mais recente, e não o mais antigo, porque a tela abre logo depois da
  /// ação: com dois convites em voo, quem acabou de convidar o Carlos não
  /// pode ler "aguardando Bruno" nem cancelar o convite errado.
  TournamentPartnerInvite? _currentInvite(
    List<TournamentPartnerInvite> invites,
  ) {
    final wanted = widget.inviteId?.trim() ?? '';
    if (wanted.isNotEmpty) {
      final match = invites.where((i) => i.id == wanted).firstOrNull;
      if (match != null) return match;
    }

    final pending = sentPendingInvitesFor(
      invites: invites,
      tournamentId: widget.tournamentId,
      categoryId: widget.categoryId,
    );
    if (pending.isNotEmpty) return pending.last;

    return invites
        .where(
          (i) =>
              i.isAccepted &&
              i.tournamentId == widget.tournamentId &&
              i.categoryId == widget.categoryId,
        )
        .firstOrNull;
  }

}

/// Casca mínima para carregando/erro/vazio: `Scaffold` + `SafeArea`, igual às
/// telas irmãs. O ramo normal devolve a [WaitingRingView], que já é um
/// `Scaffold`.
Widget _wizardChrome(BuildContext context, Widget child) {
  return Scaffold(
    backgroundColor: context.themeColors.canvas,
    body: NexaReadableInset(
      builder: (_, inset) => Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: SafeArea(child: child),
      ),
    ),
  );
}

String? _photoOf(String? url) {
  final trimmed = url?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
