import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/layout/nexa_app_bar.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/links/open_external_url.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../domain/athlete_notifications_logic.dart';
import '../domain/athlete_notifications_providers.dart';
import '../domain/notification_triage/notification_triage.dart';
import '../domain/notification_triage/notification_triage_providers.dart';
import 'widgets/notification_triage/triage_control.dart';
import 'widgets/notification_triage/triage_deck_section.dart';
import 'widgets/notification_triage/triage_inbox_view.dart';
import 'widgets/notification_triage/triage_news_sliver.dart';
import 'widgets/notification_triage/triage_skeleton.dart';
import 'widgets/notification_triage/triage_undo_bar.dart';

/// Notificações do atleta: em cima o que espera resposta, um cartão por vez;
/// embaixo as novidades. Aqui só se abre destino e se mostra erro; o resto é do
/// [NotificationTriageController].
class AthleteNotificationsPage extends ConsumerStatefulWidget {
  const AthleteNotificationsPage({super.key});

  @override
  ConsumerState<AthleteNotificationsPage> createState() =>
      _AthleteNotificationsPageState();
}

class _AthleteNotificationsPageState
    extends ConsumerState<AthleteNotificationsPage> {
  late final AppLifecycleListener _lifecycle;

  NotificationTriageController get _controller =>
      ref.read(notificationTriageControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Em segundo plano o sistema pode matar o app: a dispensa não espera.
    _lifecycle = AppLifecycleListener(
      onPause: () => _controller.commitDismissal(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Marca como lida e abre o destino. A gravação não segura a navegação: sem
  /// internet o Firestore só confirma quando a rede volta.
  void _open(TriageItem item) {
    if (!item.hasDestination) return;
    unawaited(_controller.markRead(item.id));
    unawaited(_openPresentation(item.presentation));
  }

  /// Link externo primeiro (fatura da mensalidade); se não abrir, a rota.
  Future<void> _openPresentation(
    AthleteNotificationPresentation presentation,
  ) async {
    final externalUrl = presentation.externalUrl;
    if (externalUrl != null && await openExternalUrl(externalUrl)) return;
    final path = presentation.routePath;
    if (!mounted || path == null || path.isEmpty) return;
    // Minhas reservas virou a aba Agenda: empilhar o redirect criaria um 2º
    // shell.
    if (path == AppRoutes.myBookings) {
      openDiscoverAgendaTab(context, ref: ref);
      return;
    }
    unawaited(context.push(path));
  }

  /// "Recusar": o convite de dupla se resolve no cartão; os outros, na tela
  /// deles.
  void _decline(TriageItem item) {
    if (item.declinesInPlace) {
      unawaited(_showFailure(_controller.declineInvite(item.id)));
      return;
    }
    showAppSnackBar(
      context,
      'Abra o convite para recusar na tela de detalhes.',
    );
    _open(item);
  }

  /// O controlador devolve a mensagem do que não deu certo, ou `null`.
  Future<void> _showFailure(Future<String?> attempt) async {
    final message = await attempt;
    if (!mounted || message == null) return;
    showAppSnackBar(context, message, isError: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.themeColors.canvas,
    appBar: _appBar(context),
    body: ref
        .watch(notificationTriageProvider)
        .when(
          loading: () => NexaReadableInset(
            builder: (_, inset) => TriageSkeleton(horizontalInset: inset),
          ),
          error: (error, _) => _LoadError(
            error: error,
            onRetry: () => ref.invalidate(athleteNotificationsProvider),
          ),
          data: _inbox,
        ),
  );

  PreferredSizeWidget _appBar(BuildContext context) {
    final colors = context.themeColors;
    return NexaAppBar(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        tooltip: 'Voltar',
        icon: const Icon(Icons.chevron_left_rounded, size: 28),
        onPressed: () => context.pop(),
      ),
      title: Text(
        'Notificações',
        style: AppTypography.soraRegular(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Preferências de notificação',
          icon: const Icon(Icons.tune_rounded),
          onPressed: () =>
              context.pushNamed(AppRouteNames.athleteNotificationSettings),
        ),
      ],
    );
  }

  Widget _inbox(NotificationTriage triage) => TriageInboxView(
    deck: TriageDeckSection(
      triage: triage,
      onPrimary: _open,
      onSecondary: _decline,
      onDefer: (id) => _controller.defer(id),
      onBringToFront: (id) => _controller.bringToFront(id),
      onOpen: _open,
      onMarkRead: (id) => unawaited(_controller.markRead(id)),
      onDismiss: (id) => _controller.dismiss(id),
    ),
    newsBuilder: (inset) => TriageNewsSliver(
      triage: triage,
      horizontalInset: inset,
      onOpen: _open,
      onAction: _open,
      onMarkRead: (id) => unawaited(_controller.markRead(id)),
      onDismiss: (id) => _controller.dismiss(id),
      onTogglePile: (id) => _controller.togglePile(id),
      onMarkPileRead: (id) =>
          unawaited(_showFailure(_controller.markPileRead(id))),
      onDismissPile: (id) => _controller.dismissPile(id),
    ),
    undoBar: TriageUndoBar(
      undo: triage.undo,
      onUndo: () => _controller.undoDismissal(),
    ),
    controlBuilder: ({required isDeckAway, required scrollToTop}) =>
        TriageFloatingControl(
          triage: triage,
          showBackToTop: isDeckAway,
          onToggleUnread: () {
            _controller.toggleUnreadOnly();
            // A lista muda de tamanho: mostra o começo dela.
            scrollToTop();
          },
          onReadAll: () => unawaited(_showFailure(_controller.readAll())),
          onClearNews: () => _controller.clearNews(),
          onBackToTop: scrollToTop,
        ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: AppErrorView(
        title: 'Não foi possível carregar as notificações',
        message: friendlyErrorReason(error) ?? 'Tente de novo em instantes.',
        onRetry: onRetry,
      ),
    ),
  );
}
