import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/deep_link/app_domains.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/nexa_share.dart';
import '../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../prize_draw/presentation/widgets/prize_draw_buttons.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/raffle_providers.dart';
import '../domain/raffle.dart';
import '../domain/raffle_entry.dart';
import '../domain/raffle_labels.dart';
import '../domain/raffle_logic.dart';
import 'widgets/raffle_everyone_view.dart';
import 'widgets/raffle_participating_view.dart';
import 'widgets/raffle_prize_gallery.dart';
import 'widgets/raffle_requirements_section.dart';
import 'widgets/raffle_result_view.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

/// `/sorteios/:raffleId`: requisitos e "Participar" (A1), participando (A2),
/// resultado (A3), encerrado e cancelado — tudo derivado do doc público, da
/// entrada do atleta e da checagem do servidor. No modo "todo mundo" não há
/// inscrição: a tela diz se o atleta está concorrendo. No modo "atletas
/// escolhidos" também não: o escolhido vê o número da sorte (com o aviso de
/// que a equipe o incluiu) e quem não foi escolhido, que é só para convidados.
class RaffleDetailPage extends ConsumerStatefulWidget {
  const RaffleDetailPage({super.key, required this.raffleId, this.refCode});

  final String raffleId;

  /// `?ref=` do link de indicação de um amigo.
  final String? refCode;

  @override
  ConsumerState<RaffleDetailPage> createState() => _RaffleDetailPageState();
}

class _RaffleDetailPageState extends ConsumerState<RaffleDetailPage> {
  final _instagram = TextEditingController();
  Set<String> _declared = const {};
  bool _instagramTouched = false;
  bool _busy = false;

  String get _id => widget.raffleId;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      raffleSavedInstagramHandleProvider,
      (_, next) => _prefillInstagram(next.valueOrNull),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _instagram.dispose();
    super.dispose();
  }

  /// Prefill do @ salvo no perfil, só enquanto o atleta não digitou nada.
  void _prefillInstagram(String? saved) {
    if (_instagramTouched || _instagram.text.isNotEmpty) return;
    if (saved == null || saved.isEmpty) return;
    _instagram.text = normalizeInstagramHandle(saved) ?? saved;
  }

  void _toggleDeclared(String requirementId) {
    setState(() {
      _declared = _declared.contains(requirementId)
          ? _declared.difference({requirementId})
          : {..._declared, requirementId};
    });
  }

  Future<void> _openLink(RaffleRequirement requirement) async {
    final link = raffleInstagramLink(requirement);
    if (link == null) return;
    final opened = await ref.read(raffleLinkOpenerProvider)(link);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Não foi possível abrir o Instagram. Procure o perfil pelo app.',
        isError: true,
      );
    }
  }

  Future<void> _runAction(RaffleRequirementAction action) async {
    switch (action) {
      case RaffleRequirementAction.completeProfile:
      case RaffleRequirementAction.editProfile:
        await context.pushNamed(AppRouteNames.athleteProfileEdit);
        if (mounted) ref.invalidate(raffleEligibilityProvider(_id));
      case RaffleRequirementAction.findTournaments:
        context.go('${AppRoutes.discover}?tab=torneios');
      case RaffleRequirementAction.bookCourt:
        context.go('${AppRoutes.discover}?tab=reservar');
      case RaffleRequirementAction.enableNotifications:
        await context.pushNamed(AppRouteNames.athleteNotificationSettings);
        if (mounted) ref.invalidate(raffleEligibilityProvider(_id));
      case RaffleRequirementAction.none:
        return;
    }
  }

  Future<void> _join(Raffle raffle) async {
    if (_busy) return;
    final uid = ref.read(raffleUidProvider);
    setState(() => _busy = true);
    final feedback = await ref
        .read(raffleActionsProvider)
        .join(
          raffleId: _id,
          uid: uid,
          declaredRequirementIds: [
            for (final r in raffle.declaredRequirements)
              if (_declared.contains(r.id)) r.id,
          ],
          instagramHandle: raffle.needsInstagram
              ? normalizeInstagramHandle(_instagram.text)
              : null,
          ref: widget.refCode,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (feedback.rejection == RaffleJoinRejection.requirementsUnmet) {
      ref.invalidate(raffleEligibilityProvider(_id));
    }
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
  }

  Future<void> _shareReferral(Raffle raffle, RaffleEntry entry) =>
      nexaShareText(
        context,
        'Estou participando do sorteio "${raffle.title}" no nexaGO. Entre '
        'pelo meu link: ${raffleReferralLink(raffle, entry)}',
        subject: raffle.title,
      );

  Future<void> _copyReferral(Raffle raffle, RaffleEntry entry) async {
    await Clipboard.setData(
      ClipboardData(text: raffleReferralLink(raffle, entry)),
    );
    if (mounted) showAppSnackBar(context, 'Link copiado.');
  }

  Future<void> _shareWin(Raffle raffle, RaffleWinner win) {
    final prize = raffle.prizeById(win.prizeId)?.name ?? 'um prêmio';
    return nexaShareText(
      context,
      'Ganhei $prize no sorteio "${raffle.title}" do nexaGO! '
      '${AppShareLinks.raffle(raffle.id)}',
      subject: raffle.title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final raffleAsync = ref.watch(raffleProvider(_id));
    final raffle = raffleAsync.valueOrNull;
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PrizeDrawHeader(
              title: 'Sorteio nexaGO',
              subtitle: raffle == null ? '' : raffleSummaryLabel(raffle),
              fallbackLocation: AppRoutes.raffles,
              trailing: raffle == null
                  ? null
                  : PrizeTag(
                      label: raffleStatusLabel(raffle.status),
                      tone: raffle.status == RaffleStatus.open
                          ? PrizeTagTone.open
                          : PrizeTagTone.neutral,
                    ),
            ),
            Expanded(
              child: NexaAsyncView<Raffle?>(
                value: raffleAsync,
                onRetry: () => ref.invalidate(raffleProvider(_id)),
                errorTitle: 'Não foi possível carregar',
                errorMessage: 'Não foi possível carregar o sorteio.',
                emptyWhen: (r) => r == null || r.status == RaffleStatus.draft,
                empty: const AppEmptyView(
                  icon: Icons.card_giftcard_rounded,
                  title: 'Sorteio não encontrado',
                  subtitle:
                      'O link pode estar errado ou o sorteio ainda não '
                      'foi publicado.',
                ),
                data: (r) => r == null ? const SizedBox.shrink() : _content(r),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Raffle raffle) {
    final uid = ref.watch(raffleUidProvider);
    final entry = ref.watch(raffleEntryProvider(_id)).valueOrNull;
    final now = ref.watch(raffleClockProvider)();
    final state = raffleViewState(
      raffle: raffle,
      entry: entry,
      uid: uid,
      now: now,
    );
    final body = NexaReadableInset(
      builder: (context, inset) => ListView(
        padding: EdgeInsets.fromLTRB(20 + inset, 0, 20 + inset, 32),
        children: [
          _Intro(raffle: raffle, state: state, now: now),
          const SizedBox(height: 18),
          _stateBody(raffle, state, entry, uid),
        ],
      ),
    );
    if (state != RaffleViewState.open) return body;
    return Column(
      children: [
        Expanded(child: body),
        _joinBar(raffle, now),
      ],
    );
  }

  Widget _stateBody(
    Raffle raffle,
    RaffleViewState state,
    RaffleEntry? entry,
    String uid,
  ) {
    switch (state) {
      case RaffleViewState.cancelled:
        return PrizeNotice(
          key: const Key('raffle-cancelled'),
          icon: Icons.block_rounded,
          text: raffle.cancelReason == null
              ? 'Este sorteio foi cancelado pela equipe nexaGO.'
              : 'Este sorteio foi cancelado pela equipe nexaGO. Motivo: '
                    '${raffle.cancelReason}',
        );
      case RaffleViewState.won:
      case RaffleViewState.drawn:
        final wins = myStandingWins(raffle, uid);
        return RaffleResultView(
          raffle: raffle,
          myWins: wins,
          entry: entry,
          onShareWin: wins.isEmpty ? null : () => _shareWin(raffle, wins.first),
        );
      case RaffleViewState.participating:
        final myEntry = entry;
        if (myEntry == null) return const SizedBox.shrink();
        return RaffleParticipatingView(
          raffle: raffle,
          entry: myEntry,
          referralLink: raffleReferralLink(raffle, myEntry),
          onShare: () => _shareReferral(raffle, myEntry),
          onCopy: () => _copyReferral(raffle, myEntry),
        );
      case RaffleViewState.closed:
        final drawAt = raffle.drawAt;
        return PrizeNotice(
          key: const Key('raffle-closed'),
          icon: Icons.lock_clock_outlined,
          text: drawAt == null
              ? 'As inscrições deste sorteio encerraram.'
              : 'As inscrições deste sorteio encerraram. O resultado sai '
                    '${raffleDateTimeLabel(drawAt)}.',
        );
      case RaffleViewState.open:
        return _requirements(raffle);
      case RaffleViewState.everyone:
        return _everyone(raffle);
      case RaffleViewState.notSelected:
        return const PrizeNotice(
          key: Key('raffle-not-selected'),
          icon: Icons.lock_outline_rounded,
          text: raffleSelectedOnlyInvitedMessage,
        );
    }
  }

  /// Falha da checagem com o "Tentar de novo" (vazio sem erro).
  List<Widget> _eligibilityError(AsyncValue<RaffleEligibility?> value) {
    final error = value.error;
    if (error == null || value.isLoading) return const [];
    return [
      PrizeNotice(
        icon: Icons.error_outline_rounded,
        text: friendlyErrorMessage(
          error,
          action: 'Não foi possível conferir seus requisitos',
        ),
      ),
      TextButton(
        onPressed: () => ref.invalidate(raffleEligibilityProvider(_id)),
        child: const Text('Tentar de novo'),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _everyone(Raffle raffle) {
    final eligibilityAsync = ref.watch(raffleEligibilityProvider(_id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._eligibilityError(eligibilityAsync),
        RaffleEveryoneView(
          raffle: raffle,
          eligibility: eligibilityAsync.valueOrNull,
          onAction: _runAction,
        ),
      ],
    );
  }

  Widget _requirements(Raffle raffle) {
    final eligibilityAsync = ref.watch(raffleEligibilityProvider(_id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._eligibilityError(eligibilityAsync),
        RaffleRequirementsSection(
          raffle: raffle,
          eligibility: eligibilityAsync.valueOrNull,
          declared: _declared,
          instagramController: _instagram,
          callbacks: RaffleRequirementCallbacks(
            onToggleDeclared: _toggleDeclared,
            onOpenLink: _openLink,
            onAction: _runAction,
            onInstagramEdited: () => setState(() => _instagramTouched = true),
          ),
        ),
      ],
    );
  }

  Widget _joinBar(Raffle raffle, DateTime now) {
    final colors = context.themeColors;
    final eligibility = ref.watch(raffleEligibilityProvider(_id)).valueOrNull;
    final ready = canJoinRaffle(
      raffle: raffle,
      eligibility: eligibility,
      declared: _declared,
      instagramInput: _instagram.text,
      now: now,
    );
    final missing = raffleMissingCount(
      raffle: raffle,
      eligibility: eligibility,
      declared: _declared,
      instagramInput: _instagram.text,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          top: BorderSide(color: colors.onSurface.withValues(alpha: 0.08)),
        ),
      ),
      child: ready
          ? PrizePrimaryButton(
              key: const Key('raffle-join'),
              label: 'Participar do sorteio',
              busy: _busy,
              onPressed: () => _join(raffle),
            )
          : PrizeGhostButton(
              key: const Key('raffle-join-pending'),
              label: eligibility == null
                  ? 'Conferindo requisitos…'
                  : raffleMissingLabel(missing),
              onPressed: null,
            ),
    );
  }
}

/// Foto (capa ou prêmio), título, descrição, prêmios e o prazo.
class _Intro extends StatelessWidget {
  const _Intro({required this.raffle, required this.state, required this.now});

  final Raffle raffle;
  final RaffleViewState state;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final cover = raffleCoverImage(raffle);
    final closesAt = raffle.closesAt;
    final countdown = closesAt == null
        ? null
        : switch (state) {
            RaffleViewState.open => _signupCountdown(closesAt),
            RaffleViewState.everyone ||
            RaffleViewState.notSelected => _everyoneCountdown(closesAt),
            _ => null,
          };
    final participation = raffleParticipationLabel(raffle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cover != null) ...[
          RaffleHeroImage(imageUrl: cover),
          const SizedBox(height: 14),
        ],
        Text(
          raffle.title,
          style: AppTypography.soraRegular(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        if (countdown != null) ...[
          const SizedBox(height: 4),
          Text(
            countdown,
            key: const Key('raffle-countdown'),
            style: AppTypography.bodyS.copyWith(color: colors.brandText),
          ),
        ],
        if (participation != null) ...[
          const SizedBox(height: 4),
          Text(
            participation,
            key: const Key('raffle-participation'),
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
        ],
        if (raffle.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            raffle.description,
            style: AppTypography.bodyM.copyWith(
              color: colors.onSurface.withValues(alpha: 0.82),
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 14),
        RafflePrizeGallery(prizes: raffle.prizes),
      ],
    );
  }

  String? _signupCountdown(DateTime closesAt) {
    final countdown = raffleCountdownLabel(closesAt, now);
    if (countdown == null) return null;
    return '$countdown · inscrições até ${raffleDateTimeLabel(closesAt)}';
  }

  /// Sem inscrição: o prazo é só quando o sorteio fecha; vale o resultado.
  String? _everyoneCountdown(DateTime closesAt) {
    final countdown = raffleCountdownLabel(closesAt, now);
    if (countdown == null) return null;
    final drawAt = raffle.drawAt;
    if (drawAt == null) return countdown;
    return '$countdown · resultado ${raffleDateTimeLabel(drawAt)}';
  }
}
