import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/active_role_providers.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/auth/post_login_destination.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../domain/credential_identity.dart';
import '../domain/credential_pose.dart';
import '../domain/credential_progress.dart';
import '../domain/post_login_bootstrap.dart';
import 'widgets/auth_loading_credential/credential_arrival.dart';
import 'widgets/auth_loading_credential/credential_clock.dart';
import 'widgets/auth_loading_credential/credential_handoff.dart';
import 'widgets/auth_loading_credential/credential_screen.dart';

/// Loading de toda abertura do app e de todo login: a credencial da pessoa,
/// picotada a cada passo real do carregamento. Fica o piso de [kPostLoginBootstrapMinDuration] ou até o
/// bootstrap concluir.
class AuthLoadingPage extends ConsumerStatefulWidget {
  const AuthLoadingPage({super.key});

  /// Entra com um fade: a credencial vem do login por cima da troca, e o que
  /// muda por baixo é só o fundo.
  static Page<void> page(LocalKey key) => CustomTransitionPage<void>(
        key: key,
        child: const AuthLoadingPage(),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  @override
  ConsumerState<AuthLoadingPage> createState() => _AuthLoadingPageState();
}

class _AuthLoadingPageState extends ConsumerState<AuthLoadingPage>
    with SingleTickerProviderStateMixin {
  late final CredentialClock _clock = CredentialClock(this)
    ..addListener(_restAfterFailure);
  late CredentialIdentity _identity = CredentialIdentity(
    accountName: ref.read(authProvider).valueOrNull?.displayName,
  );

  /// A credencial do login ainda está vindo para cá: esta espera por ela
  /// escondida, já aberta e com o relógio parado.
  late bool _isArriving = CredentialArrival.inFlight.value;
  late CredentialProgress _progress = CredentialProgress(
    openedAt: _isArriving ? CredentialArrival.openedLongAgo : 0,
  );
  Timer? _slowTimer;
  bool _running = false;
  bool _still = false;

  /// Na abertura do app a sessão ainda está sendo lida: até lá a tela fica
  /// na marca, igual à tela do sistema, e só então a credencial abre.
  late bool _sessionSettled = !ref.read(authProvider).isLoading;

  /// A peça já está na camada da entrega: aqui sobra só o fundo.
  bool _handedOff = false;

  /// Conta os carregamentos: um anterior que estourou o tempo segue por baixo
  /// e não pode picotar a peça do atual.
  int _attempt = 0;

  // O destino também lê papéis e vínculos (Firestore): sem teto, rede caída
  // prendia a tela.
  static const _destinationTimeout = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    if (_isArriving) CredentialArrival.inFlight.addListener(_onArrived);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _awaitArrival();
      _open();
    });
  }

  /// A peça só pousa com esta tela inteira à vista.
  void _awaitArrival() {
    if (!_isArriving || !mounted) return;
    final entrance = ModalRoute.of(context)?.animation;
    if (entrance == null || entrance.isCompleted) {
      CredentialArrival.isAwaited = true;
      return;
    }
    entrance.addStatusListener((status) {
      if (mounted && status.isCompleted) CredentialArrival.isAwaited = true;
    });
  }

  void _onArrived() {
    if (!mounted || !_isArriving || CredentialArrival.inFlight.value) return;
    setState(() => _isArriving = false);
    if (!_still) _clock.run();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _clock.stop();
    } else if (_sessionSettled && !_isArriving && !_progress.hasFailed) {
      _clock.run();
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    CredentialArrival.inFlight.removeListener(_onArrived);
    CredentialArrival.isAwaited = false;
    _clock.dispose();
    super.dispose();
  }

  /// Na falha a tela para de vez, depois que a peça se acomoda.
  void _restAfterFailure() {
    final failedAt = _progress.failedAt;
    if (failedAt == null) return;
    if (_clock.now >= failedAt + CredentialPose.failureSettlesMs) {
      _clock.stop();
    }
  }

  Future<void> _retry() async {
    if (_running) return;
    setState(() => _progress = _progress.resume(_clock.now));
    if (!_still) _clock.run();
    await _startBootstrap();
  }

  Future<void> _signOut() async {
    await ref.read(authServiceProvider).signOut();
  }

  Future<void> _open() async {
    if (!_sessionSettled) {
      final user = await _settledUser();
      if (!mounted) return;
      // Sem sessão o router já leva ao login: a credencial nem abre.
      if (user == null) return;
      setState(() {
        _sessionSettled = true;
        _identity = CredentialIdentity(accountName: user.displayName);
      });
      if (!_still) _clock.run();
    }
    await _startBootstrap();
  }

  Future<User?> _settledUser() async {
    try {
      return await ref.read(authProvider.future);
    } catch (_) {
      return null;
    }
  }

  Future<void> _startBootstrap() async {
    if (_running || !mounted) return;
    _running = true;
    _attempt++;
    _slowTimer?.cancel();
    _slowTimer = Timer(CredentialProgress.slowAfter, _onSlow);
    try {
      await _bootstrapAndLeave(_attempt);
    } catch (_) {
      // Erro ou demora DEPOIS do bootstrap (ex.: escolher o destino) deixava
      // a tela parada para sempre, sem saída: agora cai na mesma recuperação
      // da falha de rede.
      _fail();
    }
  }

  void _onSlow() {
    if (!mounted) return;
    setState(() => _progress = _progress.slowDown(_clock.now));
  }

  void _fail() {
    _slowTimer?.cancel();
    if (!mounted) return;
    _running = false;
    setState(() => _progress = _progress.fail(_clock.now));
  }

  void _onStep(int attempt, PostLoginStep step, PostLoginStepPhase phase) {
    if (!mounted || attempt != _attempt) return;
    if (phase != PostLoginStepPhase.finished || _progress.hasFailed) return;
    setState(() {
      _identity = _identityAfter(step);
      _progress = _progress.finish(step, _clock.now);
    });
  }

  /// Só entra na credencial o que o passo acabou de conferir.
  CredentialIdentity _identityAfter(PostLoginStep step) => switch (step) {
        PostLoginStep.account => _identity,
        PostLoginStep.access => _identity.withRole(
            ref.read(activeMobileRoleProvider),
          ),
        PostLoginStep.profile => _identity.withProfile(
            // Quem não é atleta não carrega perfil: não é aqui que vai começar.
            ref.exists(athleteProfileProvider)
                ? ref.read(athleteProfileProvider).valueOrNull
                : null,
          ),
      };

  Future<void> _bootstrapAndLeave(int attempt) async {
    final result = await ref.read(runPostLoginBootstrapProvider)(
      onProgress: (step, phase) => _onStep(attempt, step, phase),
    );

    if (!mounted) return;

    if (!result.success) {
      // Falha bloqueante (ex.: rede caiu no meio): em vez de prender o usuário
      // na tela de loading, oferece recuperação explícita.
      _fail();
      return;
    }

    if (result.errorMessage != null) {
      showAppSnackBar(context, result.errorMessage!, isError: false);
    }

    ref.read(sessionBootstrapProvider.notifier).markComplete();
    final destination = await ref
        .read(resolvePostLoginDestinationProvider)()
        .timeout(_destinationTimeout);
    if (!mounted) return;

    _slowTimer?.cancel();
    unawaited(HapticFeedback.lightImpact());
    _handOff(toHome: destination == AppRoutes.discover);
    context.go(destination);
  }

  /// A peça segue na tela por cima da navegação e termina a saída sozinha.
  void _handOff({required bool toHome}) {
    final overlay = Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;
    _clock.stop();
    setState(() => _handedOff = true);
    startCredentialHandoff(
      overlay,
      progress: _progress,
      identity: _identity,
      now: _clock.now,
      still: _still,
      // Sem o perfil conferido não há o que pousar no avatar.
      toHome: toHome && _progress.isComplete,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: _handedOff
            ? null
            : Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: _statusLabel,
                    child: const SizedBox.expand(),
                  ),
                  if (!_isArriving)
                    CredentialScreen(
                      clock: _clock,
                      progress: _progress,
                      identity: _identity,
                      still: _still,
                      onRetry: _retry,
                      onSignOut: _signOut,
                    ),
                ],
              ),
      ),
    );
  }

  /// O desenho da peça não é lido: a frase do estado é.
  String get _statusLabel {
    if (_progress.hasFailed) return credentialLineOf(_progress, _identity).text;
    final step = _progress.current;
    return step == null ? 'Tudo pronto' : credentialStepText(step);
  }
}
