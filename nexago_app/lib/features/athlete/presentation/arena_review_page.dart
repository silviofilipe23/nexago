import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/formatting/app_date_format.dart';
import '../../../core/observability/analytics_log.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaTextScale;
import '../domain/arena_review.dart';
import '../domain/arena_review_eligibility.dart';
import '../domain/arena_review_form_logic.dart';
import '../domain/arena_review_providers.dart';
import '../domain/athlete_display_name.dart';
import '../domain/athlete_profile_providers.dart';
import 'widgets/arena_review_pulso/pulso_view.dart';

/// "Avaliar a arena" (`/booking/:bookingId/review`) — canvas "Avaliar a arena",
/// proposta A · Pulso: um palco só, com a nota no gesto do polegar.
/// [initialRating] chega da estrela tocada na ilha da Agenda.
class ArenaReviewPage extends ConsumerStatefulWidget {
  const ArenaReviewPage({
    super.key,
    required this.bookingId,
    this.initialRating,
    this.preloaded,
  });

  final String bookingId;
  final int? initialRating;

  /// A reserva que a ilha da Agenda já leu: o palco abre pronto, sem o
  /// "Carregando a reserva…" no meio da passagem.
  final PendingArenaReview? preloaded;

  @override
  ConsumerState<ArenaReviewPage> createState() => _ArenaReviewPageState();
}

class _ArenaReviewPageState extends ConsumerState<ArenaReviewPage> {
  /// Depois de aberto, o formulário fica: ao enviar, a reserva vira "avaliada" e a
  /// tela trocaria o "Avaliação enviada" pelo "Você já avaliou".
  PendingArenaReview? _formTarget;

  @override
  Widget build(BuildContext context) {
    final preloaded = widget.preloaded;
    final target = preloaded != null
        ? AsyncData(preloaded)
        : ref.watch(arenaReviewTargetProvider(widget.bookingId));
    final status =
        ref.watch(arenaBookingReviewStatusProvider(widget.bookingId));
    final uid = ref.watch(authProvider).valueOrNull?.uid ?? '';

    final open = _formTarget;
    if (open != null) return _form(open);
    // A situação ainda vem do servidor: se a reserva já foi avaliada em outro
    // aparelho, o aviso entra no lugar do palco quando ela chegar. Enviada
    // daqui antes disso, quem fica é o "Avaliação enviada".
    if (preloaded != null &&
        (status.isLoading ||
            ref
                .read(locallyReviewedBookingsProvider)
                .contains(widget.bookingId))) {
      return _form(preloaded);
    }
    if (target.isLoading || status.isLoading) {
      // Já no escuro do palco: no tema claro a tela não pisca ao abrir.
      return _StageScaffold(
        theme: AppTheme.dark,
        appBar: const _ReviewAppBar(),
        child: const SafeArea(
          top: false,
          child: AppLoadingView(message: 'Carregando a reserva…'),
        ),
      );
    }
    if (target.hasError) {
      return _blocked(
        context,
        const AppInlineErrorView(
          message: 'Não foi possível carregar a reserva.',
        ),
      );
    }
    final reason =
        _blockReason(context, target.value, status.valueOrNull, uid);
    if (reason != null) return _blocked(context, reason);
    return _form(_formTarget = target.value!);
  }

  Widget _blocked(BuildContext context, Widget reason) => Scaffold(
        backgroundColor: context.themeColors.canvas,
        appBar: const _ReviewAppBar(),
        body: SafeArea(top: false, child: reason),
      );

  Widget _form(PendingArenaReview target) => ArenaReviewForm(
        key: ValueKey('arena-review-form-${target.bookingId}'),
        target: target,
        initialRating: widget.initialRating,
      );

  /// Por que a reserva não pode ser avaliada agora; null quando pode.
  Widget? _blockReason(
    BuildContext context,
    PendingArenaReview? target,
    ArenaBookingReviewStatus? status,
    String uid,
  ) {
    if (target == null) {
      return const AppEmptyView(
        icon: Icons.event_busy_outlined,
        title: 'Reserva não encontrada',
        subtitle: 'Ela pode ter sido removida pela arena.',
      );
    }
    if (status == ArenaBookingReviewStatus.reviewed) {
      return AppEmptyView(
        icon: Icons.star_rounded,
        title: 'Você já avaliou esta reserva',
        subtitle: 'Obrigado por contar como foi jogar na ${target.arenaName}.',
        actionLabel: 'Ver agenda',
        onAction: () => openDiscoverAgendaTab(context),
      );
    }
    if (target.ownerUid.isNotEmpty && target.ownerUid != uid) {
      return const AppEmptyView(
        icon: Icons.person_outline_rounded,
        title: 'Só quem reservou avalia',
        subtitle: 'A avaliação da arena fica com o dono da reserva.',
      );
    }
    final reviewable = isArenaBookingReviewable(
      rawStatus: target.rawStatus,
      dateRaw: target.dateRaw,
      startTime: target.startTime,
      endTime: target.endTime,
      now: DateTime.now(),
    );
    if (!reviewable) {
      return const AppEmptyView(
        icon: Icons.schedule_rounded,
        title: 'Ainda não dá para avaliar',
        subtitle: 'A avaliação abre alguns minutos depois que o horário acaba.',
      );
    }
    return null;
  }
}

class _ReviewAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ReviewAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return NexaAppBar(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      toolbarHeight: kToolbarHeight + 8,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: Material(
            color: colors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colors.outline.withValues(alpha: 0.35)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.canPop()
                  ? context.pop()
                  : openDiscoverAgendaTab(context),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.onSurface,
                  semanticLabel: 'Voltar',
                ),
              ),
            ),
          ),
        ),
      ),
      leadingWidth: 64,
      title: Text(
        'Avaliar a arena',
        style: AppTypography.soraRegular(fontSize: 16, color: colors.onSurface),
      ),
    );
  }
}

/// O palco "Pulso" de uma reserva: guarda as respostas, envia e, ao terminar, vira o
/// "Avaliação enviada". Público para os testes de widget.
class ArenaReviewForm extends ConsumerStatefulWidget {
  const ArenaReviewForm({super.key, required this.target, this.initialRating});

  final PendingArenaReview target;
  final int? initialRating;

  @override
  ConsumerState<ArenaReviewForm> createState() => _ArenaReviewFormState();
}

class _ArenaReviewFormState extends ConsumerState<ArenaReviewForm> {
  /// O palco é escuro nos dois temas do app: a foto com véu pede texto claro.
  static final ThemeData _stageTheme = AppTheme.dark;
  static const double _maxTextScale = 2;

  final _comment = TextEditingController();
  final _commentFocus = FocusNode();
  Set<String> _tags = const {};

  /// Nota sob o dedo e a última em que ele soltou (a que vale).
  late int? _rating = widget.initialRating;
  late int? _settled = widget.initialRating;
  bool? _onTime;
  bool _writing = false;
  bool _sending = false;
  bool _sent = false;

  /// Calculada uma vez, no envio: virar a meia-noite não troca a sugestão na tela.
  ArenaReviewRebookSuggestion? _rebook;

  @override
  void dispose() {
    _comment.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  void _cross(int value) {
    if (_sending || _sent) return;
    setState(() => _rating = value);
  }

  /// As opções só acompanham a nota quando o dedo solta: passar por cima de uma
  /// estrela não apaga nada.
  void _settle(int value) {
    if (_sending || _sent) return;
    setState(() {
      _tags = keepArenaReviewTags(_tags, from: _settled, to: value);
      _rating = value;
      _settled = value;
    });
  }

  void _toggleTag(String tag) => setState(() {
        _tags = _tags.contains(tag)
            ? _tags.where((t) => t != tag).toSet()
            : {..._tags, tag};
      });

  void _stopWriting() {
    _commentFocus.unfocus();
    setState(() => _writing = false);
  }

  Future<void> _submit() async {
    final rating = _settled;
    if (_sending || rating == null) return;
    final userId = ref.read(authProvider).valueOrNull?.uid ?? '';
    if (userId.isEmpty) {
      showAppSnackBar(
        context,
        'Sua sessão expirou. Entre de novo e tente outra vez.',
        isError: true,
      );
      return;
    }
    _commentFocus.unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _sending = true;
      _writing = false;
    });
    try {
      await _send(userId, rating);
      if (!mounted) return;
      setState(() {
        _rebook = arenaReviewRebookFor(
          widget.target,
          rating: rating,
          now: DateTime.now(),
        );
        _sent = true;
      });
    } catch (e) {
      if (mounted) _showSendError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send(String userId, int rating) async {
    final target = widget.target;
    final source = widget.initialRating == null ? 'screen' : 'agenda_card';
    final tags = _tags.toList(growable: false);
    final onTime = _onTime;
    final hasComment = _comment.text.trim().isNotEmpty;
    final comment = composeArenaReviewComment(
      tags,
      _comment.text,
      tone: arenaReviewToneFor(rating),
    );
    // O atleta pode sair durante o envio: o container sobrevive ao widget, o `ref` não.
    final container = ProviderScope.containerOf(context, listen: false);
    await container.read(arenaReviewServiceProvider).submitArenaReview(
          arenaId: target.arenaId,
          bookingId: target.bookingId,
          userId: userId,
          rating: rating,
          comment: comment,
          tags: tags,
          onTime: onTime,
        );
    // XP creditado pelo gatilho de `arena_reviews` nas functions.
    container.read(locallyReviewedBookingsProvider.notifier).update(
          (ids) => {...ids, target.bookingId},
        );
    container.invalidate(myBookingsStreamProvider);
    logAnalyticsIn(
      container,
      (a) => a.logArenaReviewSubmitted(
        rating: rating,
        tagCount: tags.length,
        hasComment: hasComment,
        onTime: onTime,
        source: source,
      ),
    );
  }

  void _showSendError(Object error) => showAppSnackBar(
        context,
        friendlyErrorMessage(
          error,
          action: 'Não foi possível enviar a avaliação',
          logReason: 'reserva:avaliar_arena',
        ),
        isError: true,
      );

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      openDiscoverAgendaTab(context);
    }
  }

  void _openRebook() {
    final target = widget.target;
    final rating = _settled;
    final suggestion = _rebook;
    if (rating == null || suggestion == null) return;
    logAnalytics(ref, (a) => a.logArenaReviewRebookTapped(rating: rating));
    context.pushNamed(
      AppRouteNames.arenaSlots,
      pathParameters: {'arenaId': target.arenaId},
      queryParameters: {
        'date': calendarDateKey(suggestion.date),
        'startTime': suggestion.startTime,
        if (target.courtId.trim().isNotEmpty) 'courtId': target.courtId.trim(),
        if (target.sport.trim().isNotEmpty) 'esporte': target.sport.trim(),
      },
    );
  }

  /// Com o comentário aberto, voltar só fecha o comentário.
  void _back() => _writing ? _stopWriting() : _leave();

  PulsoAnswers get _answers => PulsoAnswers(
        rating: _rating,
        settled: _settled,
        tags: _tags,
        onTime: _onTime,
        writing: _writing,
        sending: _sending,
        sent: _sent,
      );

  PulsoActions get _actions => PulsoActions(
        onCross: _cross,
        onSettle: _settle,
        onToggleTag: _toggleTag,
        onOnTime: (value) => setState(() => _onTime = value),
        onWrite: () => setState(() => _writing = true),
        onStopWriting: _stopWriting,
        onSubmit: _submit,
        onRebook: _openRebook,
        onBack: _back,
      );

  @override
  Widget build(BuildContext context) {
    // Mantém o login carregado: o envio lê o uid na hora do toque.
    ref.watch(authProvider);
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final photo = profile?.avatarUrl?.trim() ?? '';
    return PopScope(
      canPop: !_writing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _writing) _stopWriting();
      },
      child: _StageScaffold(
        theme: _stageTheme,
        // O palco posiciona a doca pelo teclado; a foto não pode encolher com ele.
        resizeForKeyboard: false,
        child: SumulaTextScale(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxTextScale,
            child: PulsoView(
              target: widget.target,
              answers: _answers,
              actions: _actions,
              author: (
                initials: profile == null ? '' : athleteInitials(profile),
                photoUrl: photo.isEmpty ? null : photo,
              ),
              comment: _comment,
              commentFocus: _commentFocus,
              rebook: _sent ? _rebook : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tela no tema escuro do palco, com a barra de status clara, em qualquer tema do app.
class _StageScaffold extends StatelessWidget {
  const _StageScaffold({
    required this.theme,
    required this.child,
    this.appBar,
    this.resizeForKeyboard = true,
  });

  final ThemeData theme;
  final PreferredSizeWidget? appBar;
  final bool resizeForKeyboard;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: theme,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemUiOverlayForBrightness(Brightness.dark),
          child: Scaffold(
            backgroundColor: AppColors.canvas,
            appBar: appBar,
            resizeToAvoidBottomInset: resizeForKeyboard,
            body: child,
          ),
        ),
      );
}
