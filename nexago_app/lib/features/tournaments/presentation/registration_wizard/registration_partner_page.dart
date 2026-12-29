import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/app_status_views.dart';
import '../../../../core/ui/nexa_async_view.dart';
import '../../../../core/ui/nexa_share.dart';
import '../../../athlete/domain/athlete_display_name.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../../athlete/domain/profile_access.dart'
    show formatMissingProfileStepsForAccess;
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import '../../data/partner_search_service.dart';
import '../../data/recent_partners_quick_repository.dart';
import '../../data/tournament_partner_invite_service.dart';
import '../../data/tournament_registration_service.dart';
import '../../domain/partner_search_logic.dart';
import '../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../../domain/registration_partner_seat/recent_partners.dart';
import '../../domain/registration_shell_logic.dart';
import '../../domain/registration_spot/registration_spot_athlete.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_invite_announcer.dart';
import '../../domain/tournament_invite_links.dart';
import '../../domain/tournament_partner_invite.dart';
import '../../domain/tournament_partner_invite_providers.dart';
import '../../domain/tournament_registration_logic.dart';
import '../../domain/tournament_registration_providers.dart';
import '../../domain/tournament_team_roster_logic.dart';
import '../widgets/registration_partner_seat/partner_seat_look.dart';
import '../widgets/registration_partner_seat/partner_seat_roster_view.dart';
import '../widgets/registration_partner_seat/partner_seat_search.dart';
import '../widgets/registration_partner_seat/partner_seat_view.dart';
import '../widgets/registration_partner_seat/partner_team_name_view.dart';
import '../widgets/registration_spot/registration_spot_view.dart';
import '../widgets/registration_spot/spot_photo.dart';
import '../widgets/tournament_partner_invite_error_feedback.dart';

/// Passo 4 do wizard: parceiro (dupla) ou elenco (equipe trio+).
///
/// O desenho é o "Lugar" ([PartnerSeatView]): a vaga da tela de condições com
/// os lugares, e escolher é sentar alguém no lugar aberto. A busca segue com
/// mínimo de 3 letras, teto de 10 e zero leitura ao abrir; o que se lê ao abrir
/// são as parceiras anteriores ([recentPartnersQuickProvider]), com teto.
///
/// Três variantes:
/// - **Dupla**: a vaga de dois lugares. Convite via `sendInvite`, ou reserva
///   solo via `registerSolo` quando o torneio permite (`!requireFormedPair`).
///   `sendInvite` aqui quase sempre nasce "no vácuo": sem uma reserva prévia
///   (`widget.registrationId` vazio — o caminho normal ao chegar da tela de
///   condições), o backend só CRIA a inscrição quando o convidado aceita
///   (`sendPartnerInviteFor`, modo "create" — ver
///   `functions/src/tournament-partner-invite.ts`). Por isso o sucesso sem
///   `registrationId` conhecido volta para a tela guarda-chuva
///   ([AppRouteNames.tournamentRegistration]), que resolve sozinha o que
///   mostrar quando a inscrição nascer, em vez de inventar um id.
/// - **Equipe sem inscrição** (`registrationId` vazio): campo de nome +
///   CTA que chama `createTeamRegistration` — só ela cria a equipe NOMEADA
///   que os convites (`sendInvite`) exigem para existir. É o vão que o
///   protótipo (só desenhou dupla) e o plano não cobriam: `sendInvite`
///   convida para uma equipe que já existe, não cria uma.
/// - **Equipe com inscrição** (`registrationId` presente):
///   a vaga com o elenco atual e os lugares que faltam —
///   o convite anexa à inscrição do capitão (modo "attach" no backend), e o
///   `registrationId` já conhecido segue direto para o próximo passo.
///
/// Em QUALQUER variante, o aceite LGPD chegou pela URL (`?lgpd=1`, desde a
/// tela de condições) e é carimbado como `lgpdAccepted` na callable que a
/// tela dispara — não há checkbox aqui.
class RegistrationPartnerPage extends ConsumerStatefulWidget {
  const RegistrationPartnerPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
    this.registrationId,
    this.lgpdAccepted = false,
  });

  final String tournamentId;
  final String categoryId;
  final String? registrationId;
  final bool lgpdAccepted;

  @override
  ConsumerState<RegistrationPartnerPage> createState() =>
      _RegistrationPartnerPageState();
}

class _RegistrationPartnerPageState
    extends ConsumerState<RegistrationPartnerPage> {
  PartnerSeatPerson? _selected;
  PartnerSeatBusy? _busy;

  /// O último convite não chegou ao servidor.
  bool _inviteFailed = false;

  /// O convite saiu: a tela se despede antes de seguir.
  PartnerSeatSent? _sent;
  Timer? _farewell;

  /// Já seguiu: até a próxima tela cobrir esta, nada mais navega.
  bool _hasLeft = false;

  final _teamNameController = TextEditingController();
  late final PartnerSeatSearch _search = PartnerSeatSearch(_findPartners);

  /// O que a busca precisa saber da categoria; preenchido antes de a tela
  /// existir.
  String _genderFilter = '';

  bool get _submitting => _busy != null;

  @override
  void dispose() {
    _farewell?.cancel();
    _search.dispose();
    _teamNameController.dispose();
    super.dispose();
  }

  Future<List<AppUserProfile>> _findPartners(String query) {
    final uid = ref.read(authProvider).valueOrNull?.uid ?? '';
    if (uid.isEmpty) {
      return Future.error(StateError('Busca de atletas sem sessão.'));
    }
    return ref
        .read(partnerSearchServiceProvider)
        .searchPartners(
          currentUserId: uid,
          categoryGenderType: _genderFilter,
          query: query,
        );
  }

  void _choose(PartnerSeatPerson? person) => setState(() {
    _selected = person;
    _inviteFailed = false;
  });

  void _exit() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.goNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': widget.tournamentId},
    );
  }

  /// Sucesso de qualquer uma das três callables.
  ///
  /// Com `registrationId` conhecido, segue para uniforme/pagamento — a mesma
  /// regra em todas as variantes. Sem ele (convite de dupla "no vácuo", ver
  /// doc da classe), volta para a tela guarda-chuva: não há o que configurar
  /// enquanto a inscrição não existir de verdade.
  void _advanceAfterSuccess(
    TournamentCategoryOffer category,
    String? registrationId,
  ) {
    if (!mounted) return;
    final regId = registrationId?.trim() ?? '';
    if (regId.isEmpty) {
      context.pushNamed(
        AppRouteNames.tournamentRegistration,
        pathParameters: {'tournamentId': widget.tournamentId},
        queryParameters: {
          'categoryId': widget.categoryId,
          // O aceite tem de ATRAVESSAR: sem inscrição criada (convite de dupla
          // "no vácuo") ele só existe como parâmetro de rota. O porteiro manda
          // de volta para cá pelo ramo `hasSentInvitePending`, e sem `lgpd`
          // aqui a volta chegaria com `lgpdAccepted: false` — as callables
          // continuariam disponíveis e criariam a inscrição SEM o aceite, que
          // a CF simplesmente não grava (sem erro e sem log).
          if (widget.lgpdAccepted) 'lgpd': '1',
        },
      );
      return;
    }
    final next = categoryRequiresUniform(category)
        ? AppRouteNames.tournamentRegistrationUniform
        : AppRouteNames.tournamentRegistrationPayment;
    context.pushNamed(
      next,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': widget.categoryId,
        'registrationId': regId,
      },
    );
  }

  // ── ações ────────────────────────────────────────────────────────────────

  /// Cinto e suspensório do aceite LGPD.
  ///
  /// As três ações desta tela CRIAM inscrição (o convite de dupla cria no
  /// aceite do convidado). A callable só carimba `lgpdAcceptedUids` quando o
  /// flag chega `true` — em silêncio, sem erro, quando chega `false`. E não há
  /// segunda chance: daí em diante o porteiro trata inscrição existente como
  /// consentida. Então, sem aceite e sem inscrição, o caminho é o passo do
  /// consentimento, não a callable.
  ///
  /// Com inscrição já existente o aceite ou já foi carimbado ou é assunto de
  /// outra tela — aqui não se recolhe de novo.
  bool _consentMissing() {
    if (widget.lgpdAccepted) return false;
    if ((widget.registrationId?.trim() ?? '').isNotEmpty) return false;
    context.pushReplacementNamed(
      AppRouteNames.tournamentRegistrationConsent,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {'categoryId': widget.categoryId},
    );
    return true;
  }

  Future<void> _sendInvite(
    TournamentCategoryOffer category,
    PartnerSeatCopy copy,
  ) async {
    final candidate = _selected;
    if (candidate == null || _submitting || _sent != null) return;
    if (_consentMissing()) return;
    setState(() {
      _busy = PartnerSeatBusy.invite;
      _inviteFailed = false;
    });
    try {
      final profile = ref.read(athleteProfileProvider).valueOrNull;
      final inviterName = profile != null
          ? athleteDisplayName(profile, fallback: 'Atleta')
          : 'Atleta';
      final result = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .sendInvite(
            tournamentId: widget.tournamentId,
            categoryId: widget.categoryId,
            inviteeUid: candidate.userId,
            inviteeName: candidate.name,
            inviterName: inviterName,
            lgpdAccepted: widget.lgpdAccepted,
          );
      if (!mounted) return;
      // Quem está com o cadastro incompleto não consegue aceitar: sem este
      // aviso o convite ficava "aguardando" até expirar sem ninguém saber o
      // motivo (`inviteeProfileReady` / `inviteeMissingSteps`, devolvidos por
      // `sendInvite`).
      final sent = copy.sent(
        candidate.firstName,
        missingSteps: result.inviteeProfileReady
            ? null
            : formatMissingProfileStepsForAccess(result.inviteeMissingSteps),
      );
      setState(() => _sent = sent);
      // Com recado para ler, quem segue é a atleta.
      if (!sent.needsReading) {
        _farewell = Timer(
          PartnerSeatLook.farewell,
          () => _leaveAfterInvite(category),
        );
      }
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      await showTournamentPartnerInviteError(context, e);
    } catch (_) {
      if (!mounted) return;
      setState(() => _inviteFailed = true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _leaveAfterInvite(TournamentCategoryOffer category) {
    if (!mounted || _hasLeft) return;
    // Quem voltou durante a despedida ainda está aqui enquanto a tela sai:
    // abrir a próxima seria puxar a pessoa de volta.
    if (!(ModalRoute.of(context)?.isActive ?? true)) return;
    _hasLeft = true;
    _farewell?.cancel();
    _advanceAfterSuccess(category, widget.registrationId);
    // A tela continua embaixo da próxima: quem voltar encontra o lugar vazio,
    // e não a despedida. Espera a transição cobrir para ninguém ver a troca.
    _farewell = Timer(_underNextPage, () {
      if (!mounted) return;
      setState(() {
        _hasLeft = false;
        _sent = null;
        _selected = null;
      });
    });
  }

  static const Duration _underNextPage = Duration(milliseconds: 600);

  Future<void> _registerSolo(TournamentCategoryOffer category) async {
    if (_submitting) return;
    if (_consentMissing()) return;
    setState(() => _busy = PartnerSeatBusy.hold);
    try {
      final registrationId = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .registerSolo(
            tournamentId: widget.tournamentId,
            categoryId: widget.categoryId,
            lgpdAccepted: widget.lgpdAccepted,
          );
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Vaga reservada! Falta formar a dupla — convide seu parceiro.',
      );
      _advanceAfterSuccess(category, registrationId);
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      await showTournamentPartnerInviteError(context, e);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível reservar a vaga. Tente novamente.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _createTeam(TournamentCategoryOffer category) async {
    if (_submitting) return;
    if (_consentMissing()) return;
    final teamName = _teamNameController.text
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (teamName.length < 3 || teamName.length > 30) {
      showAppSnackBar(
        context,
        'Dê um nome de 3 a 30 caracteres para criar a equipe.',
        isError: true,
      );
      return;
    }
    setState(() => _busy = PartnerSeatBusy.hold);
    try {
      final result = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .createTeamRegistration(
            tournamentId: widget.tournamentId,
            categoryId: widget.categoryId,
            teamName: teamName,
            lgpdAccepted: widget.lgpdAccepted,
          );
      if (!mounted) return;
      showAppSnackBar(
        context,
        '$teamName está com a vaga reservada — convide os atletas para '
        'completar o elenco.',
      );
      _advanceAfterSuccess(category, result.registrationId);
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      await showTournamentPartnerInviteError(context, e);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível criar a equipe. Tente novamente.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Convite por link (parceiro sem conta ainda) — mesmo par de chamadas da
  /// tela única (`createExternalInvite` + `nexaShareText`).
  Future<void> _shareByLink(
    TournamentDetail tournament,
    TournamentCategoryOffer category, {
    String? teamName,
  }) async {
    if (_submitting) return;
    setState(() => _busy = PartnerSeatBusy.link);
    try {
      final profile = ref.read(athleteProfileProvider).valueOrNull;
      final inviterName = profile != null
          ? athleteDisplayName(profile, fallback: 'Atleta')
          : 'Atleta';
      final externalInviteId = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .createExternalInvite(
            tournamentId: widget.tournamentId,
            categoryId: widget.categoryId,
          );
      if (!mounted) return;
      final url = externalPartnerInviteUrl(
        externalInviteId: externalInviteId,
        referralCode: profile?.id,
        inviterName: inviterName,
      );
      if (url == null) {
        showAppSnackBar(
          context,
          'Não foi possível gerar o link do convite.',
          isError: true,
        );
        return;
      }
      await nexaShareText(
        context,
        externalPartnerInviteMessage(
          partnerName: null,
          tournamentName: tournament.name,
          categoryName: category.name,
          url: url,
          teamName: teamName,
        ),
      );
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      await showTournamentPartnerInviteError(context, e);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível gerar o link do convite.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  // ── build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tournamentAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );

    // Mesma guarda das telas irmãs: SÓ `hasError`, sem `&& !hasValue` — erro
    // numa assinatura já estabelecida preserva o valor anterior no mesmo
    // `AsyncValue` (`AsyncError.copyWithPrevious`), e o `.when()` do
    // `NexaAsyncView` cai no ramo de erro mesmo assim.
    if (tournamentAsync.hasError) {
      return _wizardChrome(
        context,
        AppErrorView(
          title: 'Não foi possível carregar',
          message: 'Não foi possível carregar o torneio.',
          onRetry: () =>
              ref.invalidate(tournamentDetailProvider(widget.tournamentId)),
        ),
      );
    }

    return NexaAsyncView<TournamentDetail?>(
      value: tournamentAsync,
      onRetry: () =>
          ref.invalidate(tournamentDetailProvider(widget.tournamentId)),
      errorTitle: 'Não foi possível carregar',
      errorMessage: 'Não foi possível carregar o torneio.',
      skeleton: _wizardChrome(context, const AppLoadingView()),
      emptyWhen: (value) =>
          value == null ||
          !value.categoryOffers.any((c) => c.id == widget.categoryId),
      empty: _wizardChrome(
        context,
        AppEmptyView(
          icon: Icons.category_outlined,
          title: 'Categoria não encontrada',
          subtitle: 'Ela pode ter sido removida ou o link está desatualizado.',
          actionLabel: 'Voltar',
          onAction: _exit,
        ),
      ),
      data: (value) {
        final tournament = value!;
        final category = tournament.categoryOffers.firstWhere(
          (c) => c.id == widget.categoryId,
        );
        // Explicitamente > 2: `TournamentCategoryOffer.isTeamCategory` conta
        // `teamSize != null`, mas uma dupla com `teamSize == 2` explícito
        // ainda é dupla na UI.
        final isTeam = category.teamSize != null && category.teamSize! > 2;
        final registrationId = widget.registrationId?.trim() ?? '';

        _genderFilter = categoryGenderForPartnerFilter(category);

        if (!isTeam) return _buildPair(tournament, category, registrationId);
        return registrationId.isEmpty
            ? _buildTeamName(tournament, category)
            : _buildTeam(tournament, category, registrationId);
      },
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

  RegistrationSpotAthlete _athlete(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
  ) => RegistrationSpotAthlete.of(
    ref.watch(athleteProfileProvider).valueOrNull,
    category: category,
    tournamentSport: tournament.sport,
  );

  List<TournamentPartnerInvite> _sentInvites() => sentPendingInvitesFor(
    invites:
        ref.watch(inviterTournamentPartnerInvitesProvider).valueOrNull ??
        const [],
    tournamentId: widget.tournamentId,
    categoryId: widget.categoryId,
  );

  /// A vaga com a busca, igual na dupla e na equipe.
  Widget _buildSeats({
    required TournamentDetail tournament,
    required TournamentCategoryOffer category,
    required PartnerSeatSpot spot,
    required PartnerSeatCopy copy,
    required List<PartnerSeatExit> exits,
    required List<String?> currentGenders,
    Set<String> excludeUserIds = const {},
    String? formedPairNote,
    String? teamName,
  }) {
    // Mantém a sessão viva para a busca, que só a lê.
    ref.watch(authProvider);
    final requiredGender = requiredPartnerGenderTag(
      offer: category,
      currentGenders: currentGenders,
    );
    List<PartnerSeatPerson> toPeople(List<AppUserProfile> profiles) => [
      for (final profile in filterPartnersByRequiredGender(
        profiles,
        requiredGender,
      ))
        if (!excludeUserIds.contains(profile.uid))
          PartnerSeatPerson.of(
            profile,
            tournamentSport: tournament.sport,
            requiredGender: requiredGender,
          ),
    ];
    final recents = ref.watch(recentPartnersQuickProvider);
    return PartnerSeatView(
      tournament: _spotTournament(tournament),
      spot: spot,
      copy: copy,
      search: _search,
      toPeople: toPeople,
      resultsLabel: (count) =>
          partnerResultsHeader(count: count, category: category),
      // Atalho que não chegou é atalho que não existe.
      recents: recents.isLoading
          ? null
          : toPeople(
              recents.valueOrNull ?? const [],
            ).take(kRecentPartnersShown).toList(),
      chosen: _selected,
      exits: exits,
      formedPairNote: formedPairNote,
      busy: _busy,
      hasFailed: _inviteFailed,
      sent: _sent,
      onChoose: _choose,
      onInvite: () => _sendInvite(category, copy),
      onExit: (kind) => switch (kind) {
        PartnerSeatExitKind.link => _shareByLink(
          tournament,
          category,
          teamName: teamName,
        ),
        PartnerSeatExitKind.hold => _registerSolo(category),
        PartnerSeatExitKind.payFull => _goToPayment(
          widget.registrationId?.trim() ?? '',
        ),
      },
      onContinue: () => _leaveAfterInvite(category),
      onBack: _exit,
    );
  }

  // ── variante dupla ──────────────────────────────────────────────────────

  Widget _buildPair(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    String registrationId,
  ) {
    final hasRegistration = registrationId.isNotEmpty;

    // Com inscrição já criada, o servidor recusa `registerSolo` por definição
    // ("Você já possui inscrição nesta categoria.",
    // `tournament-partner-invite.ts`). Oferecer "Guardar minha vaga" ali é
    // convidar o atleta a bater num erro — o lugar dela é justamente onde
    // entra "garantir a vaga pagando o integral" (abaixo).
    final allowsSolo = !tournament.requireFormedPair && !hasRegistration;

    // Reserva solo em aberto e ainda não paga: pagar o valor INTEGRAL garante
    // a vaga desde já, e quem aceitar depois entra sem taxa. A tela de
    // pagamento já trata este estado (`registrationAwaitingSoloPartner`
    // pré-seleciona 'full'), e o porteiro nunca leva até ela com o segundo
    // lugar vazio: pagamento (5) é posterior a parceiro (3).
    final snap = hasRegistration
        ? ref
              .watch(tournamentRegistrationSnapshotProvider(registrationId))
              .valueOrNull
        : null;
    final isHeld = registrationAwaitingSoloPartner(
      snap: snap,
      isFullyPaid: snap?.isPaid ?? false,
    );
    final isPaid = registrationPaidAwaitingPartner(snap: snap);
    final hasPendingInvite = _sentInvites().isNotEmpty;

    final spot = PartnerSeatSpot.pair(
      category: category,
      athlete: _athlete(tournament, category),
      isPaid: isPaid,
    );
    final total = spot.totalLabel;
    return _buildSeats(
      tournament: tournament,
      category: category,
      spot: spot,
      copy: PartnerSeatCopy(
        isTeam: false,
        reservation: isPaid
            ? PartnerSeatReservation.paid
            : isHeld
            ? PartnerSeatReservation.held
            : PartnerSeatReservation.none,
        hasFee: category.entryFee > 0,
        hasPendingInvite: hasPendingInvite,
      ),
      exits: [
        PartnerSeatExit.link,
        if (allowsSolo) PartnerSeatExit.hold,
        if (isHeld && total != null) PartnerSeatExit.payFull(total),
      ],
      currentGenders: [ref.watch(athleteProfileProvider).valueOrNull?.gender],
      formedPairNote: !tournament.requireFormedPair || hasRegistration
          ? null
          : registrationRosterNote(
              isTeamCategory: false,
              rosterCount: 1,
              teamSize: category.rosterSize,
              isCaptain: true,
              isPaid: false,
              hasPendingInvite: hasPendingInvite,
              requiresFormedPair: true,
            ),
    );
  }

  /// Abre o pagamento de uma inscrição que JÁ existe. Mesma rota e mesmos
  /// parâmetros que `_advanceAfterSuccess` usa — nenhum estado novo.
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

  // ── variante equipe ─────────────────────────────────────────────────────

  Widget _buildTeamName(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
  ) => PartnerTeamNameView(
    tournament: _spotTournament(tournament),
    formatLabel: category.formatLabel,
    controller: _teamNameController,
    isBusy: _submitting,
    onCreate: () => _createTeam(category),
    onBack: _exit,
  );

  Widget _buildTeam(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    String registrationId,
  ) {
    final snap = ref
        .watch(tournamentRegistrationSnapshotProvider(registrationId))
        .valueOrNull;
    // Assinatura ainda não resolveu (ou inscrição sumiu): espera em vez de
    // estourar; o snapshot chega no próximo frame.
    if (snap == null) return _wizardChrome(context, const AppLoadingView());

    final me = ref.watch(athleteProfileProvider).valueOrNull;
    // O convite que está saindo agora já ocupa o lugar na tela: quando o
    // servidor o publica, ele não pode contar duas vezes.
    final leaving = _busy == PartnerSeatBusy.invite || _sent != null
        ? _selected?.userId
        : null;
    final sentInvites = [
      for (final invite in _sentInvites())
        if (invite.inviteeUid != leaving) invite,
    ];
    final profiles =
        ref
            .watch(
              registrationRosterProfilesProvider(
                rosterProfilesKey(snap.participantUids),
              ),
            )
            .valueOrNull ??
        const <String, AppUserProfile>{};
    final remainingSlots = registrationRemainingInviteSlots(
      teamSize: category.rosterSize,
      rosterCount: snap.participantUids.length,
      pendingInviteCount: sentInvites.length,
    );
    // Meu gênero vem do meu perfil; o dos demais, dos perfis públicos.
    final genders = {
      for (final uid in snap.participantUids)
        uid: uid == me?.id ? me?.gender : profiles[uid]?.gender,
    };
    final spot = PartnerSeatSpot.team(
      category: category,
      teamName: snap.teamName,
      athlete: _athlete(tournament, category),
      members: buildTeamRoster(
        participantUids: snap.participantUids,
        captainUid: snap.captainUid ?? snap.player1Id,
        myUid: me?.id,
        nameByUid: {
          for (final e in profiles.entries) e.key: appUserDisplayName(e.value),
        },
        photoByUid: {
          for (final e in profiles.entries)
            e.key: ?appUserProfilePhotoUrl(e.value),
        },
      ),
      genderByUid: genders,
      pendingNames: [for (final invite in sentInvites) invite.inviteeName],
      openCount: remainingSlots,
    );
    final copy = PartnerSeatCopy(
      isTeam: true,
      reservation: PartnerSeatReservation.none,
      hasFee: category.entryFee > 0,
      size: category.rosterSize,
    );

    // Só o capitão convida: o servidor recusa qualquer outro integrante
    // ("Apenas o capitão convida atletas para a equipe.",
    // `tournament-partner-invite.ts`). O integrante comum vê o elenco, o recado
    // e o passo dele, que é seguir para uniforme/pagamento.
    if (!_isTeamCaptain(snap, me?.id)) {
      return PartnerSeatRosterView(
        tournament: _spotTournament(tournament),
        spot: spot,
        copy: copy,
        note: registrationRosterNote(
          isTeamCategory: true,
          rosterCount: snap.participantUids.length,
          teamSize: category.rosterSize,
          isCaptain: false,
          isPaid: snap.isPaid,
          hasPendingInvite: sentInvites.isNotEmpty,
        ),
        onBack: _exit,
        onContinue: () => _advanceAfterSuccess(category, registrationId),
      );
    }
    if (remainingSlots < 1) {
      return PartnerSeatRosterView(
        tournament: _spotTournament(tournament),
        spot: spot,
        copy: copy,
        note: 'Elenco completo — não há mais vagas para convidar.',
        onBack: _exit,
      );
    }
    return _buildSeats(
      tournament: tournament,
      category: category,
      spot: spot,
      copy: copy,
      exits: const [PartnerSeatExit.link],
      excludeUserIds: {
        ...snap.participantUids,
        ...sentInvites.map((i) => i.inviteeUid),
      },
      // Quem já ocupa vaga define o gênero que falta na composição da equipe.
      currentGenders: genders.values.toList(),
      teamName: snap.teamName,
    );
  }

  /// Sou o capitão desta equipe?
  ///
  /// Doc antigo pode não trazer `captainUid` — aí quem criou é o `player1Id`,
  /// mesma cadeia de `buildTeamRoster` e da tela única.
  bool _isTeamCaptain(TournamentRegistrationSnapshot snap, String? myUid) {
    final captain = snap.captainUid ?? snap.player1Id;
    // Sem capitão identificável não dá para acusar ninguém de não ser: manter
    // o convite disponível deixa o servidor decidir, que é o comportamento de
    // hoje. O contrário esconderia a ação do capitão de verdade.
    if (captain == null || captain.isEmpty) return true;
    return captain == myUid;
  }
}

/// Casca mínima para os estados de carregando/erro/vazio: `Scaffold` +
/// `SafeArea`, igual às telas irmãs. O ramo `data` já devolve telas que SÃO um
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
