import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/deep_link/deep_link_providers.dart';
import '../../../core/profiles/app_user_profile.dart';
import '../../../core/router/routes.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../athlete/domain/athlete_display_name.dart';
import '../../athlete/domain/athlete_profile.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../data/tournament_partner_invite_service.dart';
import '../domain/category_level_eligibility.dart';
import '../domain/partner_invite_seat/partner_invite_copy.dart';
import '../domain/partner_invite_seat/partner_invite_ending.dart';
import '../domain/partner_invite_seat/partner_invite_scene.dart';
import '../domain/registration_spot/registration_spot.dart';
import '../domain/registration_spot/registration_spot_providers.dart';
import '../domain/registration_waiting_ring/waiting_ring_time.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_discovery_models.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_partner_invite.dart';
import '../domain/tournament_partner_invite_providers.dart';
import '../domain/tournament_registration_logic.dart';
import '../domain/tournament_registration_providers.dart';
import '../domain/tournament_uniform_selection.dart';
import 'widgets/partner_invite_seat/partner_invite_shell.dart';
import 'widgets/partner_invite_seat/partner_invite_uniform_step.dart';
import 'widgets/partner_invite_seat/partner_invite_view.dart';
import 'widgets/tournament_partner_invite_error_feedback.dart';
import 'widgets/tournament_registration/level_confirmation_sheet.dart';

/// Onde a resposta está, antes de ela sair do aparelho.
enum _Step { invite, uniform, term, refusing }

/// O convite e o que ele abre. Torneio e categoria podem faltar: a tela segue
/// sem inventar valor.
typedef _Subject = ({
  TournamentPartnerInvite invite,
  TournamentDetail? tournament,
  TournamentCategoryOffer? category,
});

class TournamentPartnerInvitePage extends ConsumerStatefulWidget {
  const TournamentPartnerInvitePage({super.key, required this.inviteId});

  final String inviteId;

  @override
  ConsumerState<TournamentPartnerInvitePage> createState() =>
      _TournamentPartnerInvitePageState();
}

class _TournamentPartnerInvitePageState
    extends ConsumerState<TournamentPartnerInvitePage> {
  _Step _step = _Step.invite;

  /// A confirmação do nível, entre o termo e o aceite.
  bool _confirming = false;
  bool _accepting = false;
  bool _declining = false;
  bool _declined = false;

  /// O aceite que voltou do servidor.
  TournamentPartnerInviteAcceptResult? _joined;

  /// O convite como estava quando a resposta saiu. Enquanto ela viaja, e
  /// depois do aceite ou da recusa, a tela desenha este e não o stream: ele
  /// vira `accepted` antes de a callable responder, e a dupla formada seria
  /// trocada por "Convite já aceito".
  _Subject? _answered;

  PartnerInviteError? _error;
  bool _termChecked = false;
  bool _termAsked = false;

  /// Aceite do termo de uso de imagem/LGPD já confirmado nesta tela.
  bool _lgpdAccepted = false;
  TournamentUniformSelection _inviteeUniform = const TournamentUniformSelection(
    sizeTop: 'M',
    jerseyNumber: 10,
    sizeShorts: 'M',
  );

  /// Voltar ao convite não pode apagar o uniforme já escolhido.
  bool _isUniformReady = false;
  bool _inviteRememberedForOnboarding = false;

  /// `markSubstitutionInviteViewed` só pode ser chamado UMA vez por sessão de
  /// tela — é o read-receipt do "Lembrar" na tela de acompanhamento
  /// (Task 6), não algo pra regravar a cada rebuild do `watchInvite`.
  bool _viewedMarked = false;

  /// O tempo que resta anda sozinho: a tela redesenha a cada [_tickEvery], na
  /// hora exata em que o convite vence e ao voltar do segundo plano.
  static const _tickEvery = Duration(minutes: 1);
  static const _tickToPay = Duration(seconds: 10);
  Timer? _tick;
  DateTime? _expiresAt;
  late final AppLifecycleListener _lifecycle;

  bool get _isBusy => _confirming || _accepting || _declining;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _redraw);
    _armTick();
    // Cadastro inicial incompleto: o banner manda pro onboarding, e o fim do
    // onboarding retoma o deep link pendente — sem isto o atleta concluía o
    // cadastro e caía na home, perdendo o convite de novo.
    ref.listenManual<TournamentAccessState>(
      tournamentAccessStateProvider,
      fireImmediately: true,
      (previous, access) {
        if (_inviteRememberedForOnboarding) return;
        if (access.isLoading ||
            access.canAccess ||
            access.onboardingCompleted) {
          return;
        }
        _inviteRememberedForOnboarding = true;
        // Microtask: fireImmediately dispara ainda no initState, e mutar
        // provider durante o build é proibido pelo Riverpod.
        Future.microtask(() {
          if (!mounted) return;
          ref.read(pendingDeepLinkPathProvider.notifier).state = AppRoutes
              .tournamentPartnerInvite
              .replaceAll(':inviteId', widget.inviteId);
        });
      },
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(registrationSpotClockProvider)();

  void _redraw() {
    if (!mounted) return;
    setState(() {});
    _armTick();
  }

  void _armTick() {
    _tick?.cancel();
    var next = _joined == null ? _tickEvery : _tickToPay;
    final left = _expiresAt?.difference(_now());
    if (left != null && left > Duration.zero && left < next) next = left;
    _tick = Timer(next, _redraw);
  }

  void _followDeadline(TournamentPartnerInvite? invite) {
    if (invite == null || invite.expiresAt == _expiresAt) return;
    _expiresAt = invite.expiresAt;
    _armTick();
  }

  TournamentCategoryOffer? _categoryForInvite(
    TournamentDetail? tournament,
    TournamentPartnerInvite invite,
  ) {
    if (tournament == null) return null;
    for (final c in tournament.categoryOffers) {
      if (c.id == invite.categoryId) return c;
    }
    return null;
  }

  void _initUniformForCategory(TournamentCategoryOffer category) {
    final tops = uniformSizeOptionsTopForCategory(category);
    final shorts = uniformSizeOptionsShortsForCategory(category);
    _inviteeUniform = TournamentUniformSelection(
      sizeTop: tops.contains('M') ? 'M' : tops.first,
      sizeShorts: categoryRequiresShorts(category)
          ? (shorts.contains('M') ? 'M' : shorts.first)
          : null,
      jerseyNumber: category.uniformNumberOnShirt ? 10 : null,
    );
  }

  void _showProfileAccessBlocked() {
    final access = ref.read(tournamentAccessStateProvider);
    final message = access.snackbarMessage;
    if (message != null && mounted) {
      showAppSnackBar(context, message, isError: true);
    }
  }

  /// Última chance de revisar o nível antes de travar o ratchet "nível só
  /// sobe" (plano de calibração de nível, Task 6) — mesma regra e mesma
  /// sheet do passo 1 do wizard (`registration_category_page.dart`, método
  /// `_advance`), aplicada aqui porque aceitar um convite TAMBÉM pode ser
  /// a 1ª inscrição ativa do atleta naquele esporte. Retorna false se não
  /// confirmou (fechou o sheet ou pediu para ajustar o nível — nesse caso já
  /// navega para "Esportes e níveis"); `_acceptInvite` NÃO deve chamar
  /// `acceptInvite` nesse caso.
  ///
  /// Usa `resolveLevelConfirmationPromptForTournament` com
  /// `athleteProfileProvider.future` (não `.valueOrNull`) E o torneio buscado
  /// FRESCO por `tournamentId` (não o `TournamentDetail?` já resolvido pela
  /// árvore de widgets) — fix pós-review (F2): no branch de ERRO de
  /// `tournamentAsync.when(...)` no `build()`, `_buildWizard` é chamado com
  /// `tournament: null`, e passar isso direto pra cá fazia
  /// `needsLevelConfirmation` tratar "não sei o esporte" como "esporte sem
  /// equivalente no perfil" — pulava a confirmação em SILÊNCIO exatamente no
  /// aceite que pode travar a janela. Perfil (ou torneio) ainda carregando
  /// também não pode virar "sem perfil"/"sem esporte" — isso faria o gate
  /// pular em silêncio. Erro em qualquer um dos dois bloqueia a aceitação
  /// com o aviso genérico já usado pelas outras ações desta tela.
  Future<bool> _ensureLevelConfirmed(String tournamentId) async {
    final LevelConfirmationPrompt? prompt;
    try {
      prompt = await CategoryLevelEligibility
          .resolveLevelConfirmationPromptForTournament(
            ref.read(athleteProfileProvider.future),
            ref
                .read(tournamentDetailProvider(tournamentId).future)
                .then((t) => t?.sport),
          );
    } catch (_) {
      if (!mounted) return false;
      showAppSnackBar(
        context,
        'Não foi possível confirmar seu nível. Tente novamente.',
        isError: true,
      );
      return false;
    }
    if (!mounted) return false;
    if (prompt == null) return true;
    final confirmed = await showLevelConfirmationSheet(
      context,
      levelLabel: prompt.levelLabel,
      sportLabel: prompt.sportLabel,
    );
    if (!mounted) return false;
    if (confirmed != true) {
      if (confirmed == false) {
        context.pushNamed(AppRouteNames.athleteSportsLevels);
      }
      return false;
    }
    return true;
  }

  void _accept(_Subject subject) {
    if (_isBusy) return;
    if (!ref.read(tournamentAccessStateProvider).canAccess) {
      _showProfileAccessBlocked();
      return;
    }
    // Já leu o termo e escolheu o uniforme: tentar de novo vai direto.
    if (_lgpdAccepted) {
      unawaited(_acceptInvite(subject));
      return;
    }
    final category = subject.category;
    final needsUniform = category != null && categoryRequiresUniform(category);
    if (needsUniform && !_isUniformReady) {
      _initUniformForCategory(category);
      _isUniformReady = true;
    }
    setState(() {
      _error = null;
      _step = needsUniform ? _Step.uniform : _Step.term;
    });
  }

  void _onContinueFromUniform(TournamentCategoryOffer category) {
    if (!ref.read(tournamentAccessStateProvider).canAccess) {
      _showProfileAccessBlocked();
      return;
    }
    final error = validateUniformSelection(
      category: category,
      selection: _inviteeUniform,
    );
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
      return;
    }
    setState(() => _step = _Step.term);
  }

  void _toggleTerm() => setState(() {
    _termChecked = !_termChecked;
    _termAsked = false;
  });

  void _confirmTerm(_Subject subject) {
    if (_isBusy) return;
    if (!_termChecked) {
      setState(() => _termAsked = true);
      return;
    }
    unawaited(_acceptInvite(subject));
  }

  Future<void> _acceptInvite(_Subject subject) async {
    if (_isBusy) return;

    if (!ref.read(tournamentAccessStateProvider).canAccess) {
      _showProfileAccessBlocked();
      return;
    }

    // Aceitar um convite é, para quem convidou, uma das duas formas de
    // ativar a inscrição (a outra é `_registerSolo` na tela de inscrição) —
    // `acceptTournamentPartnerInvite` é nomeada no trigger de backend
    // (`tournament-level-lock.ts`) como caminho que trava `levelLocked` na
    // 1ª inscrição ATIVA do esporte. Sem este gate aqui, quem entra numa
    // dupla via convite nunca via o último aviso (achado do review, C1).
    setState(() => _confirming = true);
    final isLevelConfirmed = await _ensureLevelConfirmed(
      subject.invite.tournamentId,
    );
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!isLevelConfirmed) return;
    // Venceu com a folha do nível aberta: a tela já diz isso.
    if (isPartnerInviteOver(subject.invite, _now())) return;

    final uid = ref.read(authProvider).valueOrNull?.uid;
    if (uid == null || uid.isEmpty) {
      _failAccept('Faça login para aceitar o convite.');
      return;
    }

    setState(() {
      _lgpdAccepted = true;
      _accepting = true;
      _answered = subject;
      _error = null;
    });
    try {
      final category = subject.category;
      final result = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .acceptInvite(
            widget.inviteId,
            inviteeUniform:
                category != null && categoryRequiresUniform(category)
                ? _inviteeUniform
                : null,
            lgpdAccepted: true,
          );
      if (!mounted) return;
      setState(() => _joined = result);
      _armTick();
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      if (e.isRegistrationConflict) {
        _failAccept(null);
        await showTournamentPartnerInviteError(context, e);
        return;
      }
      _failAccept(e.message);
    } catch (_) {
      if (!mounted) return;
      _failAccept(PartnerInviteCopy.acceptFailed);
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  /// De volta ao convite, com o erro na tela.
  void _failAccept(String? message) => setState(() {
    _answered = null;
    _step = _Step.invite;
    _error = message == null
        ? null
        : (
            message: message,
            // Um "não" do servidor pode ser sobre o próprio convite: só a
            // falha genérica deixa dizer que ele continua valendo.
            note: message == PartnerInviteCopy.acceptFailed
                ? PartnerInviteCopy.stillValid
                : PartnerInviteCopy.nothingCharged,
          );
  });

  Future<void> _decline(_Subject subject) async {
    if (_isBusy) return;
    setState(() {
      _declining = true;
      _answered = subject;
      _error = null;
    });

    try {
      await ref
          .read(tournamentPartnerInviteServiceProvider)
          .cancelInvite(widget.inviteId, asDecline: true);
      if (!mounted) return;
      setState(() => _declined = true);
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      _failDecline(e.message);
    } catch (_) {
      if (!mounted) return;
      _failDecline(PartnerInviteCopy.refuseFailed);
    } finally {
      if (mounted) setState(() => _declining = false);
    }
  }

  void _failDecline(String message) => setState(() {
    _answered = null;
    _error = (message: message, note: '');
  });

  /// Conclui a inscrição: o porteiro decide entre pagamento e acompanhamento.
  void _openRegistration({
    required String tournamentId,
    required String registrationId,
    required String categoryId,
  }) => context.goNamed(
    AppRouteNames.tournamentRegistration,
    pathParameters: {'tournamentId': tournamentId},
    queryParameters: {
      'registrationId': registrationId,
      'categoryId': categoryId,
      'inviteId': widget.inviteId,
      'step': 'waiting',
    },
  );

  void _openProfile() {
    if (!ref.read(tournamentAccessStateProvider).onboardingCompleted) {
      context.go(AppRoutes.athleteOnboardingWelcome);
      return;
    }
    context.pushNamed(AppRouteNames.athleteCompleteProfile);
  }

  void _openInviter(TournamentPartnerInvite invite) {
    if (invite.inviterUid.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteProfile,
      queryParameters: {'userId': invite.inviterUid},
    );
  }

  void _openTournament(TournamentPartnerInvite invite) => context.pushNamed(
    AppRouteNames.tournamentDetail,
    pathParameters: {'tournamentId': invite.tournamentId},
  );

  /// Sai da tela. Aberta por link ou push ela é a primeira da pilha: sem ter
  /// para onde voltar, vai para o início do Competir.
  void _leave() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AppRoutes.discover);
  }

  void _backToInvite() => setState(() {
    _step = _Step.invite;
    _termChecked = false;
    _termAsked = false;
    _error = null;
  });

  /// Read-receipt do convite de substituição: dispara `markSubstitutionInviteViewed`
  /// a 1ª vez que o CONVIDADO abre um convite pendente — a tela de
  /// acompanhamento (Task 6) usa isso pra mostrar "visualizado há X min" pro
  /// convidante. Fire-and-forget: nunca pode quebrar a tela do convite, então
  /// falha (rede, rate limit, o que for) é engolida em silêncio.
  void _maybeMarkViewed(TournamentPartnerInvite? invite) {
    if (_viewedMarked || invite == null) return;
    if (!invite.isSubstitutionInvite || !invite.isPending) return;
    final uid = ref.read(authProvider).valueOrNull?.uid;
    if (uid == null || uid != invite.inviteeUid) return;
    _viewedMarked = true;
    ref
        .read(tournamentPartnerInviteServiceProvider)
        .markSubstitutionInviteViewed(invite.id)
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final inviteAsync = ref.watch(
      tournamentPartnerInviteProvider(widget.inviteId),
    );
    // `ref.listen` cobre mudanças depois do 1º frame; a chamada direta
    // abaixo cobre o caso do 1º valor já chegar pronto (mesma dupla
    // checagem de `TournamentInviteAnnouncer._maybeAnnounce`).
    ref.listen<AsyncValue<TournamentPartnerInvite?>>(
      tournamentPartnerInviteProvider(widget.inviteId),
      (previous, next) => _maybeMarkViewed(next.valueOrNull),
    );
    _maybeMarkViewed(inviteAsync.valueOrNull);
    _followDeadline(inviteAsync.valueOrNull);

    // Mantida viva até o aceite, que lê a conta no toque.
    ref.watch(authProvider);

    if (_answered case final answered?) return _buildAnswered(answered);

    return inviteAsync.when(
      loading: () => PartnerInviteLoading(onBack: _leave),
      error: (_, _) => PartnerInviteMessage(
        message: 'Não foi possível carregar o convite.',
        onBack: _leave,
        actionLabel: 'Tentar de novo',
        onAction: () =>
            ref.invalidate(tournamentPartnerInviteProvider(widget.inviteId)),
      ),
      data: _buildInvite,
    );
  }

  Widget _buildInvite(TournamentPartnerInvite? invite) {
    if (invite == null) {
      return PartnerInviteMessage(
        message: 'Convite não encontrado.',
        onBack: _leave,
      );
    }
    // Antes do prazo: um convite aceito há mais de 48 h não "expirou".
    if (invite.isAccepted) return _buildAccepted(invite);

    final tournamentAsync = ref.watch(
      tournamentDetailProvider(invite.tournamentId),
    );
    final tournament = tournamentAsync.valueOrNull;
    final subject = (
      invite: invite,
      tournament: tournament,
      category: _categoryForInvite(tournament, invite),
    );
    if (isPartnerInviteOver(invite, _now())) {
      return _buildGone(subject, PartnerInviteGone.expired);
    }
    if (invite.isDeclined) return _buildGone(subject, PartnerInviteGone.refused);
    if (!invite.isPending) {
      return _buildGone(subject, PartnerInviteGone.unavailable);
    }
    if (tournamentAsync.isLoading && !tournamentAsync.hasValue) {
      return PartnerInviteLoading(onBack: _leave);
    }
    return _buildOpen(subject);
  }

  Widget _buildAccepted(TournamentPartnerInvite invite) {
    final registrationId = invite.registrationId ?? '';
    return PartnerInviteMessage(
      message: 'Convite já aceito.',
      onBack: _leave,
      actionLabel: registrationId.isEmpty ? null : 'Ir para inscrição',
      onAction: () => _openRegistration(
        tournamentId: invite.tournamentId,
        registrationId: registrationId,
        categoryId: invite.categoryId,
      ),
    );
  }

  Widget _buildGone(_Subject subject, PartnerInviteGone reason) => _seat(
    subject,
    PartnerInviteStage.gone,
    goneReason: reason,
    onBack: _leave,
  );

  Widget _buildOpen(_Subject subject) {
    final tournament = subject.tournament;
    final category = subject.category;
    if (_step == _Step.uniform && tournament != null && category != null) {
      return _guard(
        onBack: _backToInvite,
        child: PartnerInviteUniformStep(
          tournament: tournament,
          category: category,
          selection: _inviteeUniform,
          access: ref.watch(tournamentAccessStateProvider),
          onChanged: (v) => setState(() => _inviteeUniform = v),
          onBack: _backToInvite,
          onContinue: () => _onContinueFromUniform(category),
        ),
      );
    }
    final stage = switch (_step) {
      _Step.term => PartnerInviteStage.term,
      _Step.refusing => PartnerInviteStage.refusing,
      _ => PartnerInviteStage.invite,
    };
    return _seat(
      subject,
      stage,
      onBack: stage == PartnerInviteStage.invite ? _leave : _backToInvite,
    );
  }

  /// A resposta no ar, ou já dada.
  Widget _buildAnswered(_Subject subject) {
    if (_joined != null) {
      return _seat(subject, PartnerInviteStage.joined, onBack: _leave);
    }
    if (_declined) return _buildGone(subject, PartnerInviteGone.refused);
    return _seat(
      subject,
      _accepting ? PartnerInviteStage.joining : PartnerInviteStage.refusing,
      onBack: _backToInvite,
    );
  }

  Widget _seat(
    _Subject subject,
    PartnerInviteStage stage, {
    required VoidCallback onBack,
    PartnerInviteGone? goneReason,
  }) {
    final invite = subject.invite;
    final isLeaving = onBack == _leave;
    return _guard(
      onBack: isLeaving ? null : onBack,
      child: PartnerInviteView(
        scene: _scene(subject, stage, goneReason),
        actions: PartnerInviteActions(
          onBack: onBack,
          onInviter: () => _openInviter(invite),
          onTournament: () => _openTournament(invite),
          onAccept: () => _accept(subject),
          onProfile: _openProfile,
          onAskRefuse: () => setState(() {
            _error = null;
            _step = _Step.refusing;
          }),
          onRefuse: () => unawaited(_decline(subject)),
          onToggleTerm: _toggleTerm,
          onConfirmTerm: () => _confirmTerm(subject),
          onEnding: () {
            final joined = _joined;
            if (joined == null) return;
            _openRegistration(
              tournamentId: joined.tournamentId,
              registrationId: joined.registrationId,
              categoryId: joined.categoryId,
            );
          },
        ),
      ),
    );
  }

  /// O voltar do sistema faz o mesmo que a seta. Com [onBack] nulo, sai.
  Widget _guard({required VoidCallback? onBack, required Widget child}) =>
      PopScope(
        canPop: onBack == null && !_isBusy,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _isBusy) return;
          onBack?.call();
        },
        child: child,
      );

  PartnerInviteScene _scene(
    _Subject subject,
    PartnerInviteStage stage,
    PartnerInviteGone? goneReason,
  ) {
    final (:invite, :tournament, :category) = subject;
    final access = ref.watch(tournamentAccessStateProvider);
    final inviter = ref
        .watch(athleteProfileByIdProvider(invite.inviterUid))
        .valueOrNull;
    final invitee = ref.watch(athleteProfileProvider).valueOrNull;
    final copy = PartnerInviteCopy.of(
      invite,
      tournament: tournament,
      category: category,
    );
    final isBlocked =
        stage == PartnerInviteStage.invite && !access.canAccess;
    return PartnerInviteScene(
      stage: stage,
      copy: copy,
      time: WaitingRingTime.ofInvite(invite, _now()),
      inviter: _seatOf(inviter, invite.inviterName),
      invitee: _seatOf(invitee, invite.inviteeName),
      coverUrl: tournament?.imageUrl,
      sport: tournament?.sport ?? '',
      missing: !isBlocked
          ? const []
          : access.missingStepTitles.isEmpty
          ? const ['Cadastro inicial']
          : access.missingStepTitles,
      profileLabel: !isBlocked
          ? null
          : access.onboardingCompleted
          ? 'Completar perfil'
          : 'Continuar cadastro',
      error: _error,
      goneReason: goneReason,
      ending: stage == PartnerInviteStage.joined
          ? _ending(copy, invitee, invite)
          : null,
      isBusy: _isBusy,
      isTermChecked: _termChecked,
      isTermAsked: _termAsked,
    );
  }

  PartnerInviteEnding _ending(
    PartnerInviteCopy copy,
    AthleteProfile? invitee,
    TournamentPartnerInvite invite,
  ) => PartnerInviteEnding.of(
    copy,
    inviteeName: invitee == null
        ? invite.inviteeName
        : athleteDisplayName(invitee, fallback: invite.inviteeName),
    uid: invite.inviteeUid,
    registration: ref
        .watch(
          tournamentRegistrationSnapshotProvider(_joined?.registrationId ?? ''),
        )
        .valueOrNull,
    now: _now(),
  );

  static RegistrationSpotSeat _seatOf(AthleteProfile? profile, String name) {
    final photo = profile?.avatarUrl?.trim() ?? '';
    return RegistrationSpotSeat(
      name: profile == null
          ? name
          : athleteDisplayName(profile, fallback: name),
      initials: profile == null
          ? initialsFromDisplayName(name)
          : athleteInitials(profile),
      photoUrl: photo.isEmpty ? null : photo,
    );
  }
}
