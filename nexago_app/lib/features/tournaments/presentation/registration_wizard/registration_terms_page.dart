import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/app_status_views.dart';
import '../../../../core/ui/nexa_async_view.dart';
import '../../../athlete/domain/athlete_profile_providers.dart';
import '../../data/tournament_inscriptions_repository.dart';
import '../../data/tournament_partner_invite_service.dart';
import '../../domain/registration_spot/registration_spot.dart';
import '../../domain/registration_spot/registration_spot_athlete.dart';
import '../../domain/registration_spot/registration_spot_deadline.dart';
import '../../domain/registration_spot/registration_spot_providers.dart';
import '../../domain/registration_terms_copy.dart';
import '../../domain/tournament_category_spots.dart';
import '../../domain/tournament_detail_model.dart';
import '../../domain/tournament_discovery_labels.dart';
import '../../domain/tournament_discovery_models.dart';
import '../../domain/tournament_discovery_providers.dart';
import '../../domain/tournament_invite_announcer.dart';
import '../../domain/tournament_partner_invite.dart';
import '../../domain/tournament_partner_invite_providers.dart';
import '../widgets/registration_spot/registration_spot_view.dart';
import '../widgets/registration_spot/spot_actions.dart';
import '../widgets/registration_spot/spot_photo.dart';
import '../widgets/tournament_partner_invite_error_feedback.dart';

/// Passo 3 do wizard: condições da inscrição.
///
/// A inscrição é uma vaga com lugares (desenho "Vaga",
/// `widgets/registration_spot/`). Cinco variantes, todas na MESMA tela — só
/// mudam a cópia ([registrationTermsCopy]), a lotação da vaga
/// ([buildRegistrationSpot]) e as saídas do pé: dupla obrigatória, dupla com
/// reserva solo permitida, equipe trio+, individual, e o caso de quem RECEBEU
/// um convite para esta categoria (resolvido por [receivedInviteForCategory] a
/// partir dos convites pendentes do atleta — não há corte de sessão aqui,
/// diferente do anúncio automático: o atleta já está olhando esta categoria).
///
/// Na variante de convite recebido o CTA NÃO avança o wizard: ele abre a rota
/// dedicada do convite ([AppRouteNames.tournamentPartnerInvite]), que é onde
/// `acceptInvite`/`declineInvite` moram. O wizard não duplica o aceite.
///
/// O aceite LGPD chegou pela URL (`?lgpd=1`) na tela anterior e SEGUE
/// adiante daqui: viaja de novo na URL do próximo passo (parceiro/elenco) e é
/// carimbado como `lgpdAccepted` quando a própria tela dispara a reserva
/// solo.
class RegistrationTermsPage extends ConsumerStatefulWidget {
  const RegistrationTermsPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
    required this.lgpdAccepted,
  });

  final String tournamentId;
  final String categoryId;
  final bool lgpdAccepted;

  @override
  ConsumerState<RegistrationTermsPage> createState() =>
      _RegistrationTermsPageState();
}

/// As saídas do pé da tela.
enum _Exit { main, hold }

class _RegistrationTermsPageState extends ConsumerState<RegistrationTermsPage> {
  static const _reserveError =
      'Não foi possível reservar a vaga. Tente novamente.';

  /// A saída tocada, enquanto a inscrição está a caminho: tudo trava.
  _Exit? _busy;

  /// A última saída que falhou; o erro mora nela até tentar de novo.
  _Exit? _failed;

  bool get _processing => _busy != null;

  void _exit() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    _goToTournamentDetail();
  }

  void _goToTournamentDetail() {
    context.goNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': widget.tournamentId},
    );
  }

  void _advance() {
    if (_processing) return;
    context.pushNamed(
      AppRouteNames.tournamentRegistrationPartner,
      pathParameters: {'tournamentId': widget.tournamentId},
      queryParameters: {
        'categoryId': widget.categoryId,
        if (widget.lgpdAccepted) 'lgpd': '1',
      },
    );
  }

  /// Variante "convite recebido": o CTA diz "Aceitar convite" e precisa mesmo
  /// ACEITAR.
  ///
  /// O wizard não tem tela de aceite — a ação (`acceptInvite`/`declineInvite`)
  /// mora na rota dedicada do convite, que é a mesma que o push e o link
  /// abrem. Mandar para a busca de parceiro era a regressão: prometia aceitar
  /// e levava a "convide alguém", sem caminho para recusar.
  void _openReceivedInvite(TournamentPartnerInvite invite) {
    if (_processing) return;
    context.pushNamed(
      AppRouteNames.tournamentPartnerInvite,
      pathParameters: {'inviteId': invite.id},
    );
  }

  /// Guarda a vaga sem parceiro definido — mesma callable que a tela única
  /// usa hoje (`registerSolo`, via `TournamentPartnerInviteService`). A
  /// individual também passa por aqui, pelo botão principal ([from]).
  Future<void> _reserveSolo(_Exit from) async {
    if (_processing) return;
    setState(() {
      _busy = from;
      _failed = null;
    });
    try {
      final registrationId = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .registerSolo(
            tournamentId: widget.tournamentId,
            categoryId: widget.categoryId,
            lgpdAccepted: widget.lgpdAccepted,
          );
      if (!mounted) return;
      final individual =
          ref
              .read(tournamentDetailProvider(widget.tournamentId))
              .valueOrNull
              ?.categoryOffers
              .where((c) => c.id == widget.categoryId)
              .firstOrNull
              ?.isIndividualCategory ??
          false;
      showAppSnackBar(
        context,
        individual
            ? 'Inscrição feita! Sua vaga está reservada — falta só o pagamento.'
            : 'Vaga reservada! Falta formar a dupla — convide seu parceiro.',
      );
      context.pushNamed(
        AppRouteNames.tournamentRegistration,
        pathParameters: {'tournamentId': widget.tournamentId},
        queryParameters: {
          'categoryId': widget.categoryId,
          'registrationId': registrationId,
        },
      );
    } on TournamentPartnerInviteException catch (e) {
      if (!mounted) return;
      await showTournamentPartnerInviteError(context, e);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = from);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// A regra do nível por extenso, ao tocar no próprio disco.
  void _explainLevel(RegistrationSpot spot) => showAppSnackBar(
    context,
    registrationTermsLevelRule(
      spot.categoryName,
      fitsCategory: spot.seated.isMatch,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tournamentAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );

    // Mesma guarda das telas 1 e 2: SÓ `hasError`, sem `&& !hasValue` — erro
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

        final receivedInvite = receivedInviteForCategory(
          pending:
              ref.watch(pendingTournamentPartnerInvitesProvider).valueOrNull ??
              const [],
          tournamentId: widget.tournamentId,
          categoryId: widget.categoryId,
        );
        return _spotView(tournament, category, receivedInvite);
      },
    );
  }

  Widget _spotView(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    TournamentPartnerInvite? invite,
  ) {
    final now = ref.watch(registrationSpotClockProvider)();
    final closesAt = tournament.registrationClosesAt;
    final copy = registrationTermsCopy(
      category: category,
      requireFormedPair: tournament.requireFormedPair,
      hasReceivedInvite: invite != null,
      inviterName: invite?.inviterName,
      isTeamInvite: invite?.isTeamInvite ?? false,
    );
    final spot = _spot(tournament, category, invite, now);
    return RegistrationSpotView(
      tournament: SpotTournament(
        name: tournament.name,
        details: [
          tournament.dateLabel.trim(),
          tournament.location.trim(),
        ].where((part) => part.isNotEmpty).join(' · '),
        cover: SpotCover(url: tournament.imageUrl, sport: tournament.sport),
      ),
      copy: copy,
      spot: spot,
      deadline: registrationSpotDeadline(
        closesAt: closesAt,
        now: now,
        inviteExpiresAt: invite?.expiresAt,
      ),
      main: _mainAction(copy, invite),
      hold: _holdAction(
        copy,
        closesAt == null || now.isAfter(closesAt)
            ? null
            : tournamentRegistrationClosesLabel(closesAt),
      ),
      onBack: _exit,
      onSeat: invite == null
          ? () => _explainLevel(spot)
          : () => _openReceivedInvite(invite),
      // "Ver outras categorias" é uma saída de troca de categoria — faz
      // sentido em toda variante em que o atleta ainda não se comprometeu com
      // uma ação específica. NÃO depende de `copy.secondaryLabel`: prender os
      // dois deixava quem está em "dupla obrigatória" sem saída de um toque,
      // justamente quem mais precisa dela. Só fica de fora em "convite
      // recebido": ali a decisão é aceitar ou recusar o convite.
      onOtherCategories: invite == null ? _goToTournamentDetail : null,
    );
  }

  /// Perfil e contagem de vagas entram quando chegam; falhar não derruba a
  /// tela.
  RegistrationSpot _spot(
    TournamentDetail tournament,
    TournamentCategoryOffer category,
    TournamentPartnerInvite? invite,
    DateTime now,
  ) {
    final counts = ref.watch(
      tournamentCategoryEnrollmentCountsProvider(widget.tournamentId),
    );
    return buildRegistrationSpot(
      category: category,
      athlete: RegistrationSpotAthlete.of(
        ref.watch(athleteProfileProvider).valueOrNull,
        category: category,
        tournamentSport: tournament.sport,
      ),
      now: now,
      invite: invite,
      inscriptionCount: resolveInscriptionCountForOffer(
        counts.valueOrNull ?? const {},
        category,
        countsResolved: counts.hasValue,
      ),
    );
  }

  SpotAction _mainAction(
    RegistrationTermsCopy copy,
    TournamentPartnerInvite? invite,
  ) => SpotAction(
    label: copy.ctaLabel,
    hint: copy.ctaHint,
    busyHint: 'Reservando sua vaga',
    phase: _phaseOf(_Exit.main),
    error: _reserveError,
    onTap: invite != null
        ? () => _openReceivedInvite(invite)
        // Individual: o botão principal já inscreve (sem parceiro).
        : copy.registersDirectly
        ? () => _reserveSolo(_Exit.main)
        : _advance,
  );

  SpotAction? _holdAction(RegistrationTermsCopy copy, String? closesLabel) {
    final label = copy.secondaryLabel;
    if (label == null) return null;
    return SpotAction(
      label: label,
      hint: registrationTermsSoloHint(closesLabel),
      busyHint: 'Guardando seu lugar',
      phase: _phaseOf(_Exit.hold),
      error: _reserveError,
      onTap: () => _reserveSolo(_Exit.hold),
    );
  }

  SpotActionPhase _phaseOf(_Exit exit) {
    if (_busy == exit) return SpotActionPhase.busy;
    if (_processing) return SpotActionPhase.locked;
    return _failed == exit ? SpotActionPhase.failed : SpotActionPhase.ready;
  }
}

/// Casca mínima para os estados de carregando/erro/vazio: `Scaffold` +
/// `SafeArea`, igual às telas 1 e 2. Só usada em `skeleton`/`empty`/erro — o
/// ramo `data` já devolve `RegistrationSpotView` (que É um `Scaffold`).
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
