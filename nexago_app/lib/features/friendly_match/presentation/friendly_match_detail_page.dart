import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/ui/app_snackbar.dart';
import 'package:nexago_app/core/ui/app_status_views.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/observability/analytics_service.dart';
import '../domain/friendly_match_logic.dart';
import '../domain/friendly_match_models.dart';
import '../domain/friendly_match_providers.dart';
import 'widgets/friendly_match_athlete_picker_sheet.dart';
import 'widgets/friendly_match_counter_sheet.dart';
import 'widgets/friendly_match_detail_sections.dart';
import 'widgets/friendly_match_people_sections.dart';
import 'widgets/friendly_match_review_sheet.dart';

/// Detalhe do jogo — uma tela única que se adapta por status e papel:
/// responder convite, aguardar, check-in, cancelar, avaliar, ver resultado.
class FriendlyMatchDetailPage extends ConsumerStatefulWidget {
  const FriendlyMatchDetailPage({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<FriendlyMatchDetailPage> createState() =>
      _FriendlyMatchDetailPageState();
}

class _FriendlyMatchDetailPageState
    extends ConsumerState<FriendlyMatchDetailPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && success != null) showAppSnackBar(context, success);
    } on FriendlyMatchActionException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Não foi possível concluir a ação.',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmCancel(FriendlyMatch match) async {
    final config = ref.read(friendlyMatchConfigProvider).value ??
        FriendlyMatchConfig.defaults;
    final penalized = match.status == FriendlyMatchStatus.confirmed &&
        cancellationIsPenalized(match, config, DateTime.now());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            match.status == FriendlyMatchStatus.confirmed || !match.isOneOnOne
                ? 'Cancelar jogo?'
                : 'Retirar convite?'),
        content: Text(penalized
            ? 'Faltam menos de ${config.cancellationPenaltyWindowHours}h para o '
                'jogo — cancelar agora afeta sua reputação.'
            : match.isOneOnOne
                ? 'O outro atleta será avisado.'
                : 'Todo mundo do jogo será avisado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(penalized ? 'Cancelar mesmo assim' : 'Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      () => ref.read(friendlyMatchServiceProvider).cancelMatch(match.id),
      success: 'Cancelado.',
    );
  }

  Future<void> _fillSlot(FriendlyMatch match, FriendlyMatchSlot slot) async {
    final pick = await showFriendlyMatchAthletePickerSheet(
      context,
      title: 'Convidar para a vaga',
      excludedUids: {
        match.organizerUid,
        for (final s in match.slots)
          if (s.index != slot.index) s.uid,
      },
    );
    if (pick == null || !mounted) return;
    await _run(
      () => ref.read(friendlyMatchServiceProvider).fillOpenSlot(
            matchId: match.id,
            slotIndex: slot.index,
            toUid: pick.uid,
          ),
      success: 'Convite enviado para ${pick.name}.',
    );
  }

  void _markReviewed(String matchId, String revieweeUid) {
    final notifier = ref.read(friendlyMatchSubmittedReviewsProvider.notifier);
    final current = notifier.state;
    notifier.state = {
      ...current,
      matchId: {...?current[matchId], revieweeUid},
    };
  }

  Future<void> _review(FriendlyMatch match, String revieweeUid) async {
    final result = await showFriendlyMatchReviewSheet(
      context,
      otherName: match.nameOf(revieweeUid),
    );
    if (result == null || !mounted) return;
    await _run(
      () async {
        try {
          await ref.read(friendlyMatchServiceProvider).submitReview(
                matchId: match.id,
                revieweeUid: revieweeUid,
                stars: result.stars,
                tags: result.tags,
                comment: result.comment,
              );
        } on FriendlyMatchActionException catch (e) {
          // Nota já enviada antes (o app não lê as privadas): só some o botão.
          if (e.message.contains('já avaliou')) {
            _markReviewed(match.id, revieweeUid);
          }
          rethrow;
        }
        _markReviewed(match.id, revieweeUid);
        await ref
            .read(analyticsServiceProvider)
            .logFriendlyMatchReviewSubmitted(stars: result.stars);
      },
      success: 'Avaliação enviada. Fica oculta até a outra pessoa avaliar.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final matchAsync = ref.watch(friendlyMatchProvider(widget.matchId));
    final uid = ref.watch(authProvider).value?.uid ?? '';
    final submittedReviews = ref.watch(friendlyMatchSubmittedReviewsProvider);

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: NexaAppBar(
        backgroundColor: context.themeColors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        leadingWidth: 52,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Material(
              color: context.themeColors.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => context.pop(),
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: context.themeColors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Convite',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.themeColors.onSurface,
                letterSpacing: -0.3,
              ),
        ),
      ),
      body: NexaReadableInset(
        builder: (_, inset) => Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: matchAsync.when(
            loading: () => const AppLoadingView(),
            error: (_, __) => const AppInlineErrorView(
                message: 'Não foi possível carregar o jogo.'),
            data: (match) {
              if (match == null || !match.involves(uid)) {
                return const AppInlineErrorView(
                    message: 'Jogo não encontrado ou você não participa dele.');
              }
              return _MatchBody(
                match: match,
                uid: uid,
                busy: _busy,
                submittedReviewees: submittedReviews[match.id] ?? const {},
                onAccept: (chosenTime) => _run(
                  () async {
                    await ref
                        .read(friendlyMatchServiceProvider)
                        .acceptInvite(match.id, chosenTime: chosenTime);
                    await ref
                        .read(analyticsServiceProvider)
                        .logFriendlyMatchInviteAccepted(
                          wasCounter: match.isCountered,
                        );
                  },
                  success: friendlyMatchAcceptSuccessMessage(match),
                ),
                onDecline: () => _run(
                  () => ref
                      .read(friendlyMatchServiceProvider)
                      .declineInvite(match.id),
                  success: 'Convite recusado.',
                ),
                onCounter: () async {
                  final result = await showFriendlyMatchCounterSheet(
                    context,
                    initialTime: match.scheduledAt.toLocal(),
                  );
                  if (result == null) return;
                  await _run(
                    () => ref.read(friendlyMatchServiceProvider).counterInvite(
                          matchId: match.id,
                          scheduledAt: result.scheduledAt,
                          message: result.message,
                        ),
                    success: 'Contraproposta enviada.',
                  );
                },
                onCancel: () => _confirmCancel(match),
                onCheckIn: () => _run(
                  () async {
                    final completed = await ref
                        .read(friendlyMatchServiceProvider)
                        .checkIn(match.id);
                    await ref
                        .read(analyticsServiceProvider)
                        .logFriendlyMatchCheckedIn();
                    if (mounted && completed) {
                      showAppSnackBar(context, 'Todo mundo fez check-in! 🙌');
                    }
                  },
                  success: null,
                ),
                onReview: (revieweeUid) => _review(match, revieweeUid),
                onFillSlot: (slot) => _fillSlot(match, slot),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MatchBody extends StatelessWidget {
  const _MatchBody({
    required this.match,
    required this.uid,
    required this.busy,
    required this.submittedReviewees,
    required this.onAccept,
    required this.onDecline,
    required this.onCounter,
    required this.onCancel,
    required this.onCheckIn,
    required this.onReview,
    required this.onFillSlot,
  });

  final FriendlyMatch match;
  final String uid;
  final bool busy;
  final Set<String> submittedReviewees;
  final void Function(DateTime? chosenTime) onAccept;
  final VoidCallback onDecline;
  final VoidCallback onCounter;
  final VoidCallback onCancel;
  final VoidCallback onCheckIn;
  final ValueChanged<String> onReview;
  final ValueChanged<FriendlyMatchSlot> onFillSlot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final now = DateTime.now();
    final action = nextActionFor(
      uid,
      match,
      now,
      submittedReviewees: submittedReviewees,
    );
    final dateFormat = DateFormat("EEEE, d 'de' MMMM · HH:mm", 'pt_BR');

    // Proposta vigente (contraproposta substitui a original na exibição).
    final counter = match.counterProposal;
    final effectiveTime = counter?.scheduledAt ?? match.scheduledAt;
    final effectiveLocation =
        (counter?.location ?? match.location).displayLabel;

    final whenLabel = friendlyMatchDetailWhenLabel(effectiveTime);
    final alternativeWhenLabels = match.status.isPendingResponse &&
            match.alternativeTimes.isNotEmpty &&
            counter == null
        ? match.alternativeTimes
            .map((alt) => dateFormat.format(alt.toLocal()).replaceAll('.', ''))
            .toList()
        : const <String>[];

    final timelineSteps = friendlyMatchTimelineSteps(
      match: match,
      uid: uid,
      action: action,
      now: now,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        FriendlyMatchDetailProfileCard(match: match, uid: uid),
        const SizedBox(height: 12),
        FriendlyMatchDetailInfoCard(
          whenLabel: whenLabel,
          locationLabel: effectiveLocation,
          alternativeWhenLabels: alternativeWhenLabels,
          counterMessage: counter?.message,
        ),
        if (match.message != null &&
            match.message!.isNotEmpty &&
            counter == null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.outline.withValues(alpha: 0.12),
              ),
            ),
            child: Text(
              '“${match.message}”',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceMuted,
                  ),
            ),
          ),
        ],
        if (!match.isOneOnOne ||
            action == FriendlyMatchNextAction.fillOpenSlot) ...[
          const SizedBox(height: 12),
          FriendlyMatchSlotsSection(
            match: match,
            uid: uid,
            now: now,
            busy: busy,
            onFillSlot: onFillSlot,
          ),
        ],
        if (timelineSteps.isNotEmpty) ...[
          const SizedBox(height: 12),
          FriendlyMatchDetailTimeline(steps: timelineSteps),
        ],
        const SizedBox(height: 16),
        ..._actionArea(context, action, counter, effectiveTime),

        // Avaliações reveladas.
        if ((match.status == FriendlyMatchStatus.completed ||
                match.status == FriendlyMatchStatus.reviewed) &&
            match.reviews.isNotEmpty) ...[
          const SizedBox(height: 16),
          FriendlyMatchRevealedReviews(match: match, uid: uid),
        ],
      ],
    );
  }

  List<Widget> _actionArea(
    BuildContext context,
    FriendlyMatchNextAction action,
    FriendlyMatchCounterProposal? counter,
    DateTime effectiveTime,
  ) {
    final colors = context.themeColors;
    final theme = Theme.of(context);

    switch (action) {
      case FriendlyMatchNextAction.respond:
        final choices = [
          effectiveTime,
          if (counter == null) ...match.alternativeTimes,
        ];
        return [
          if (choices.length > 1)
            _Hint(
              text:
                  'Há mais de um horário proposto — o principal será confirmado. '
                  'Para outro horário, use "Sugerir outro".',
            ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brand,
              foregroundColor: AppColors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy ? null : () => onAccept(null),
            child: const Text(
              'Aceitar e confirmar jogo',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          if (match.isOneOnOne && counter == null) ...[
            OutlinedButton(
              onPressed: busy ? null : onCounter,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Sugerir outro horário',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            onPressed: busy ? null : onDecline,
            child: Text(
              'Recusar',
              style: TextStyle(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ];

      case FriendlyMatchNextAction.waitingResponse:
      case FriendlyMatchNextAction.fillOpenSlot:
        // Enquanto o grupo monta, só o organizador cancela (regra do backend).
        if (!match.isOrganizer(uid)) return const [];
        return [
          FriendlyMatchDetailOutlineButton(
            label: match.isOneOnOne ? 'Retirar convite' : 'Cancelar jogo',
            onPressed: onCancel,
            busy: busy,
            destructive: true,
          ),
        ];

      case FriendlyMatchNextAction.expired:
        return [
          _Hint(
              text: 'Este convite expirou sem resposta. Bora tentar de novo?'),
        ];

      case FriendlyMatchNextAction.waitingCheckInWindow:
        return [
          if (match.location.hasArena)
            OutlinedButton.icon(
              onPressed: () =>
                  GoRouter.of(context).push('/arena/${match.location.arenaId}'),
              icon: const Icon(Icons.stadium_outlined, size: 18),
              label: const Text('Reservar quadra na arena'),
            ),
          if (match.location.hasArena) const SizedBox(height: 8),
          FriendlyMatchDetailOutlineButton(
            label: 'Cancelar jogo',
            onPressed: onCancel,
            busy: busy,
            destructive: true,
          ),
        ];

      case FriendlyMatchNextAction.checkInAvailable:
        return [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brand,
              foregroundColor: AppColors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy ? null : onCheckIn,
            icon: const Icon(Icons.where_to_vote_rounded),
            label: const Text(
              'Fazer check-in — cheguei!',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          FriendlyMatchDetailOutlineButton(
            label: 'Cancelar jogo',
            onPressed: onCancel,
            busy: busy,
            destructive: true,
          ),
        ];

      case FriendlyMatchNextAction.checkInWaitingOther:
        return const [];

      case FriendlyMatchNextAction.review:
        final targets = pendingReviewTargets(
          match,
          uid,
          submittedReviewees: submittedReviewees,
        );
        return [
          if (targets.length > 1)
            _Hint(
              text: 'Avalie cada pessoa do jogo. A nota de cada um só aparece '
                  'quando ele também avaliar você (ou o prazo acabar).',
            ),
          for (final target in targets) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: AppColors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: busy ? null : () => onReview(target),
              icon: const Icon(Icons.star_rounded),
              label: Text(
                'Avaliar ${match.nameOf(target)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ];

      case FriendlyMatchNextAction.reviewWaitingOther:
        return const [];

      case FriendlyMatchNextAction.finished:
        final text = _finishedText();
        return [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ];
    }
  }
}

extension on _MatchBody {
  String _finishedText() {
    final ownSlot = match.slotOf(uid);
    switch (match.status) {
      case FriendlyMatchStatus.filling:
        return ownSlot?.status == FriendlySlotStatus.declined
            ? 'Você recusou este convite.'
            : 'Este convite foi encerrado.';
      case FriendlyMatchStatus.cancelled:
        return match.cancelledByUid == uid
            ? 'Você cancelou este jogo.'
            : '${match.nameOf(match.cancelledByUid ?? '')} cancelou este jogo.';
      case FriendlyMatchStatus.noShow:
        if (match.noShowUids.contains(uid)) {
          return 'Jogo encerrado sem o seu check-in — isso afeta sua reputação.';
        }
        if (match.noShowUids.isEmpty) {
          return 'Jogo encerrado sem check-in de ninguém.';
        }
        if (match.noShowUids.length == 1) {
          return '${match.nameOf(match.noShowUids.first)} não fez check-in. '
              'Bora buscar outro jogo?';
        }
        return '${match.noShowUids.length} pessoas não fizeram check-in. '
            'Bora buscar outro jogo?';
      case FriendlyMatchStatus.unfilled:
        return 'As vagas não fecharam até o horário do jogo.';
      case FriendlyMatchStatus.reviewed:
        return 'Jogo concluído. Boa! 🙌';
      case FriendlyMatchStatus.confirmed:
      case FriendlyMatchStatus.completed:
        return 'Este jogo foi encerrado.';
    }
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: colors.onSurface),
      ),
    );
  }
}
