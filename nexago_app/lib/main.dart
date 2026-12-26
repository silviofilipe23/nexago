import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_update/app_update_gate.dart';
import 'core/layout/nexa_native_liquid_glass.dart';
import 'core/time/nexago_event_timezone.dart';
import 'core/auth/auth_providers.dart';
import 'core/live_activity/booking_live_activity_models.dart';
import 'core/live_activity/booking_live_activity_service.dart';
import 'core/biometric/biometric_app_gate.dart';
import 'core/deep_link/deep_link_navigation.dart';
import 'core/map/mapbox_config.dart';
import 'core/notifications/notification_navigation.dart';
import 'core/notifications/notification_providers.dart';
import 'core/notifications/notification_service.dart';
import 'core/home_widget/agenda_widget_channel.dart';
import 'core/quick_actions/athlete_quick_actions_logic.dart';
import 'core/quick_actions/athlete_quick_actions_providers.dart';
import 'core/quick_actions/quick_actions_navigation.dart';
import 'features/athlete/domain/agenda/agenda_widget_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/native_interface_style.dart';
import 'core/theme/system_ui_overlay_style.dart';
import 'core/theme/theme_mode_provider.dart';
import 'core/theme/theme_preferences_repository.dart';
import 'core/auth/role_preferences_repository.dart';
import 'core/auth/active_role_providers.dart';
import 'core/theme/app_text_scaler.dart';
import 'core/ui/toast/app_toast_host.dart';
import 'features/tournaments/data/tournament_registration_success_preferences_repository.dart';
import 'features/tournaments/domain/followed_matches_providers.dart';
import 'features/tournaments/domain/tournament_registration_success_preferences_providers.dart';
import 'firebase_options.dart';
import 'shared/constants/app_strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR', null);
  await initializeNexagoEventTimezone();

  // Entrega o token público ao SDK do mapa. Sem token vira no-op e a busca de
  // arenas cai no fallback em lista (ver `core/map/mapbox_config.dart`).
  initMapbox();

  // Evita registrar o app default duas vezes. Nota: em iOS/Android, **Hot restart (R)**
  // pode quebrar canais nativos (Firebase, shared_preferences → `channel-error`).
  // Pare o app (q) e rode `flutter run` de novo; prefira Hot reload (r).
  // Após adicionar shared_preferences, faça um cold start (não só hot restart).
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  }

  // Observabilidade: captura crashes/erros não tratados. Em debug a coleta fica
  // desligada para não poluir o painel com erros de desenvolvimento.
  final crashlytics = FirebaseCrashlytics.instance;
  await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
  FlutterError.onError = crashlytics.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    if (isBenignLiquidGlassPluginError(error)) {
      disableNativeLiquidGlassOnPluginError(error);
      return true;
    }
    if (error is MissingPluginException) {
      crashlytics.recordError(error, stack, fatal: false);
      return true;
    }
    crashlytics.recordError(error, stack, fatal: true);
    return true;
  };

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  final themePrefs = await ThemePreferencesRepository.create();
  final rolePrefs = await RolePreferencesRepository.create();
  final tournamentSuccessPrefs =
      await TournamentRegistrationSuccessPreferencesRepository.create();

  runApp(
    ProviderScope(
      overrides: [
        themePreferencesRepositoryProvider.overrideWithValue(themePrefs),
        rolePreferencesRepositoryProvider.overrideWithValue(rolePrefs),
        tournamentRegistrationSuccessPreferencesRepositoryProvider
            .overrideWithValue(tournamentSuccessPrefs),
      ],
      child: const NexagoApp(),
    ),
  );
}

class NexagoApp extends ConsumerStatefulWidget {
  const NexagoApp({super.key});

  @override
  ConsumerState<NexagoApp> createState() => _NexagoAppState();
}

class _NexagoAppState extends ConsumerState<NexagoApp> {
  ProviderSubscription<AsyncValue<User?>>? _authSub;
  ProviderSubscription<List<QuickActionItem>?>? _quickActionsSub;
  ProviderSubscription<String?>? _agendaWidgetSub;
  ProviderSubscription<BookingLiveActivityPlan?>? _bookingLiveActivitySub;
  StreamSubscription<Uri>? _deepLinkSub;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        unawaited(
          ref.read(notificationServiceProvider).clearDeliveredNotifications(),
        );
        // A janela de 2 horas anda com o relógio: voltar ao app pode ser o
        // momento de ligar o card da reserva (Live Activity).
        _syncBookingLiveActivity(ref.refresh(bookingLiveActivityPlanProvider));
      },
      // O menu do ícone fica gravado com o app fechado: recalcular ao sair
      // tira dele a reserva que já passou. Precisa ser aqui e síncrono — com
      // o app oculto não há frame para um `invalidate` rodar.
      onHide: () {
        _publishQuickActions(ref.refresh(athleteQuickActionsProvider));
        // Mesma razão para o widget "Próximo jogo" da tela inicial.
        _publishAgendaWidget(ref.refresh(agendaWidgetSnapshotProvider));
      },
    );
    _quickActionsSub = ref.listenManual<List<QuickActionItem>?>(
      athleteQuickActionsProvider,
      (_, items) => _publishQuickActions(items),
      fireImmediately: true,
    );
    _agendaWidgetSub = ref.listenManual<String?>(
      agendaWidgetSnapshotProvider,
      (_, json) => _publishAgendaWidget(json),
      fireImmediately: true,
    );
    _bookingLiveActivitySub = ref.listenManual<BookingLiveActivityPlan?>(
      bookingLiveActivityPlanProvider,
      (_, plan) => _syncBookingLiveActivity(plan),
      fireImmediately: true,
    );
    Future<void>(() async {
      final notifications = ref.read(notificationServiceProvider);
      final router = ref.read(goRouterProvider);

      // Quick Actions (toque longo no ícone) antes de tudo: o nativo guarda o
      // toque do cold start até o Dart buscar, e nada abaixo (push, token,
      // tópicos — rede sem timeout) pode atrasar o atleta até o destino.
      final quickActions = ref.read(quickActionsChannelProvider);
      Future<void> handleQuickAction() async {
        final tap = await quickActions.takePendingAction();
        if (tap == null || !mounted) return;
        await navigateFromQuickAction(tap, router, ref: ref);
      }

      quickActions.listen(() => unawaited(handleQuickAction()));
      unawaited(handleQuickAction());
      void handleNotificationTap(Map<String, dynamic> data) {
        debugPrint('Notification tap payload: $data');
        if (!mounted) return;
        unawaited(navigateFromNotificationData(data, router, ref: ref));
      }

      await notifications.initialize(
        onOpenMessage: (message) {
          debugPrint('FCM open payload: ${message.data}');
          if (!mounted) return;
          unawaited(navigateFromNotification(message, router, ref: ref));
        },
        onForegroundMessage: (message) {
          debugPrint('FCM foreground payload: ${message.data}');
        },
        onNotificationTap: handleNotificationTap,
      );
      // Partida a frio não passa pelo `onResume`.
      await notifications.clearDeliveredNotifications();

      await notifications
          .syncUserToken(ref.read(authProvider).valueOrNull?.uid);
      await _syncFollowedMatchTopics(
        previousUid: '',
        nextUid: ref.read(authProvider).valueOrNull?.uid.trim() ?? '',
      );

      // Deep links: link inicial (app aberto via link)
      final appLinks = AppLinks();
      final initialLink = await appLinks.getInitialLink();
      if (initialLink != null) _handleDeepLink(initialLink);

      // Deep links: app já em execução
      _deepLinkSub = appLinks.uriLinkStream.listen(_handleDeepLink);
    });

    _authSub = ref.listenManual<AsyncValue<User?>>(
      authProvider,
      (previous, next) async {
        final notifications = ref.read(notificationServiceProvider);
        final nextUid = next.valueOrNull?.uid.trim();
        await notifications.syncUserToken(nextUid);
        await _syncFollowedMatchTopics(
          previousUid: previous?.valueOrNull?.uid.trim() ?? '',
          nextUid: nextUid ?? '',
        );
      },
    );
  }

  /// Assinaturas de tópico do placar ao vivo acompanhando a sessão.
  ///
  /// A assinatura vive no token FCM do APARELHO, não na conta: sem desassinar
  /// na saída, quem logasse depois no mesmo celular veria na tela bloqueada o
  /// placar das partidas do dono anterior.
  ///
  /// Reassinar é idempotente e é o que cobre reinstalação, troca de aparelho e
  /// rotação de token — casos em que o doc em `followedMatches` sobrevive mas a
  /// assinatura não.
  Future<void> _syncFollowedMatchTopics({
    required String previousUid,
    required String nextUid,
  }) async {
    if (previousUid == nextUid) return;

    final repository = ref.read(followedMatchesRepositoryProvider);
    try {
      if (previousUid.isNotEmpty) await repository.unsubscribeAll();
      if (nextUid.isNotEmpty) await repository.resyncTopics(nextUid);
    } catch (e) {
      // Nunca derruba o boot das notificações: sem isto, uma falha de rede aqui
      // levaria junto o push do app inteiro.
      debugPrint('followedMatches: sync de tópicos falhou: $e');
    }
  }

  /// `null` = menu ainda não montável (dados carregando): mantém o gravado.
  void _publishQuickActions(List<QuickActionItem>? items) {
    if (items == null) return;
    unawaited(ref.read(quickActionsChannelProvider).setItems(items));
  }

  /// `null` = Agenda ainda carregando: o widget fica com o que já tinha.
  void _publishAgendaWidget(String? json) {
    if (json == null) return;
    unawaited(ref.read(agendaWidgetChannelProvider).saveSnapshot(json));
  }

  /// Live Activity da reserva (iOS): liga o card nas 2 horas antes do jogo e
  /// tira o de reserva cancelada.
  void _syncBookingLiveActivity(BookingLiveActivityPlan? plan) {
    unawaited(ref.read(bookingLiveActivityServiceProvider).sync(plan));
  }

  void _handleDeepLink(Uri uri) {
    navigateFromDeepLink(
      uri: uri,
      ref: ref,
      router: ref.read(goRouterProvider),
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _deepLinkSub?.cancel();
    _authSub?.close();
    _quickActionsSub?.close();
    _agendaWidgetSub?.close();
    _bookingLiveActivitySub?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(resolvedThemeModeProvider);
    syncNativeInterfaceStyle(themeMode);

    return AppUpdateGate(
      child: BiometricAppGate(
        child: MaterialApp.router(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: systemUiOverlayForBrightness(brightness),
              // Texto do app inteiro em 90%, sem descer de 11px.
              child: AppTextScale(
                // Avisos do app por cima de qualquer tela, modais inclusive.
                child: AppToastHost(child: child ?? const SizedBox.shrink()),
              ),
            );
          },
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('pt', 'BR'),
            Locale('en'),
          ],
          routerConfig: router,
        ),
      ),
    );
  }
}
