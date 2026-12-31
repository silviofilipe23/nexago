import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/system_ui_overlay_style.dart';
import '../../../auth/domain/credential_identity.dart';
import '../../../auth/presentation/widgets/auth_loading_credential/credential_handoff.dart';
import '../domain/athlete_onboarding_draft.dart';
import '../domain/athlete_onboarding_options.dart';
import '../domain/athlete_onboarding_providers.dart';
import '../domain/onboarding_credential_layout.dart';
import '../domain/onboarding_credential_motion.dart';
import 'widgets/onboarding_credential/onboarding_credential_controller.dart';
import 'widgets/onboarding_credential/onboarding_credential_face.dart';
import 'widgets/onboarding_credential/onboarding_credential_spot.dart';
import 'widgets/onboarding_credential/onboarding_credential_text.dart';
import 'widgets/onboarding_credential/onboarding_credential_tones.dart';
import 'widgets/onboarding_credential/onboarding_opening_scene.dart';
import 'widgets/onboarding_credential/onboarding_sport_card.dart';
import 'widgets/onboarding_credential/onboarding_sport_panel.dart';
import 'widgets/onboarding_credential/onboarding_welcome_panel.dart';

/// Boas-vindas e passo 1 do cadastro, com a mesma credencial nas duas.
///
/// São duas rotas e uma página só: o router as entrega com a mesma [pageKey],
/// então trocar de uma para a outra só muda [stage] e a peça anda de um lugar
/// ao outro sem ser remontada.
class AthleteOnboardingOpeningPage extends ConsumerStatefulWidget {
  const AthleteOnboardingOpeningPage({super.key, required this.stage});

  static const ValueKey<String> pageKey =
      ValueKey<String>('athlete-onboarding-opening');

  final OnboardingOpeningStage stage;

  /// A página das duas rotas. Entra com um fade: a queda da peça já é a
  /// entrada.
  static Page<void> page(OnboardingOpeningStage stage) =>
      CustomTransitionPage<void>(
        key: pageKey,
        child: AthleteOnboardingOpeningPage(stage: stage),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  @override
  ConsumerState<AthleteOnboardingOpeningPage> createState() =>
      _AthleteOnboardingOpeningPageState();
}

class _AthleteOnboardingOpeningPageState
    extends ConsumerState<AthleteOnboardingOpeningPage>
    with SingleTickerProviderStateMixin {
  OnboardingCredentialController? _controllerOrNull;
  OnboardingCredentialFace? _faceOrNull;
  bool _isArmed = false;

  OnboardingCredentialController get _controller =>
      _controllerOrNull ??= _createController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.motion.still = MediaQuery.disableAnimationsOf(context);
    _controller.run();
    _precachePhotos();
  }

  OnboardingCredentialController _createController() {
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = OnboardingCredentialMotion(
      stage: widget.stage,
      still: still,
      held: credentialHandoffInFlight.value && !still,
    );
    final draft = ref.read(athleteOnboardingDraftProvider);
    if (draft.primarySportLabel != null) {
      motion.prefill(OnboardingCredentialField.sport);
    }
    if (_levelOf(draft) != null) {
      motion.prefill(OnboardingCredentialField.level);
    }
    credentialHandoffInFlight.addListener(_onHandoff);
    return OnboardingCredentialController(this, motion);
  }

  /// A credencial da abertura saiu da frente: agora esta cai.
  void _onHandoff() {
    if (!credentialHandoffInFlight.value) {
      _controller.apply((motion) => motion.drop());
    }
  }

  void _precachePhotos() {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    for (final option in AthleteOnboardingOptions.sports) {
      final photo = onboardingSportPhoto(option.id, pixelRatio);
      if (photo != null) unawaited(precacheImage(photo, context));
    }
  }

  @override
  void didUpdateWidget(AthleteOnboardingOpeningPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stage != widget.stage) _moveTo(widget.stage);
  }

  @override
  void dispose() {
    OnboardingCredentialSpot.clear(this);
    credentialHandoffInFlight.removeListener(_onHandoff);
    _controllerOrNull?.dispose();
    _faceOrNull?.dispose();
    super.dispose();
  }

  static String? _levelOf(AthleteOnboardingDraft draft) {
    final level = draft.level?.trim() ?? '';
    return level.isEmpty ? null : level;
  }

  void _moveTo(OnboardingOpeningStage stage) {
    _isArmed = false;
    _controller.apply((motion) => motion.goTo(stage));
  }

  /// A peça já sai andando; a rota chega logo depois e a encontra no caminho.
  void _start() {
    _moveTo(OnboardingOpeningStage.primarySport);
    context.go(AppRoutes.athleteOnboardingPrimarySport);
  }

  void _goBack() {
    _moveTo(OnboardingOpeningStage.welcome);
    context.go(AppRoutes.athleteOnboardingWelcome);
  }

  /// Saída de emergência: sem ela, quem trava no cadastro fica preso, porque o
  /// router devolve para cá enquanto o perfil não estiver completo.
  Future<void> _signOut() async {
    await ref.read(appSignOutProvider)();
    if (!mounted) return;
    context.go(AppRoutes.login);
  }

  void _select(String sportId) {
    if (ref.read(athleteOnboardingDraftProvider).primarySportId == sportId) {
      return;
    }
    unawaited(HapticFeedback.lightImpact());
    ref.read(athleteOnboardingDraftProvider.notifier).setPrimarySport(sportId);
    _controller.apply((motion) => motion.writeSport());
  }

  void _onDragged() {
    final isArmed = _controller.motion.isArmed;
    if (isArmed == _isArmed) return;
    _isArmed = isArmed;
    if (isArmed) unawaited(HapticFeedback.mediumImpact());
  }

  void _onRelease({required bool cancelled}) {
    var release = OnboardingCredentialRelease.none;
    _controller.apply(
      (motion) => release = motion.release(cancelled: cancelled),
    );
    _isArmed = false;
    switch (release) {
      case OnboardingCredentialRelease.start:
        _start();
      case OnboardingCredentialRelease.goBack:
        _goBack();
      case OnboardingCredentialRelease.none:
        break;
    }
  }

  OnboardingCredentialFace _faceFor(
    OnboardingCredentialContent content,
    OnboardingCredentialTones tones,
  ) {
    final current = _faceOrNull;
    if (current != null &&
        current.content == content &&
        identical(current.tones, tones)) {
      return current;
    }
    current?.dispose();
    return _faceOrNull =
        OnboardingCredentialFace(content: content, tones: tones);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tones = OnboardingCredentialTones.of(brightness);
    final draft = ref.watch(athleteOnboardingDraftProvider);
    final face = _faceFor(
      OnboardingCredentialContent(
        identity: CredentialIdentity(
          accountName: ref.watch(authProvider).valueOrNull?.displayName,
          profileName: draft.name,
        ),
        sport: draft.primarySportLabel,
        level: _levelOf(draft),
      ),
      tones,
    );

    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final metrics = OnboardingWelcomeMetrics.of(
      context,
      width: OnboardingCredentialLayout.footerWidthOf(size, padding),
      isShort: size.height < 700,
    );
    final layout = OnboardingCredentialLayout.of(
      size: size,
      padding: padding,
      footerHeight: metrics.height,
      hintHeight: OnboardingPullMessage.heightOf(context),
    );
    OnboardingCredentialSpot.place(this, layout.waitingRect);

    return PopScope(
      canPop: widget.stage == OnboardingOpeningStage.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemUiOverlayForBrightness(brightness),
        child: Scaffold(
          backgroundColor: tones.palette.canvas,
          body: OnboardingOpeningScene(
            controller: _controller,
            layout: layout,
            face: face,
            onDragged: _onDragged,
            onRelease: _onRelease,
            onSignOut: _signOut,
            welcome: OnboardingWelcomePanel(
              controller: _controller,
              metrics: metrics,
              tones: tones,
              onStart: _start,
            ),
            step: OnboardingSportPanel(
              controller: _controller,
              tones: tones,
              selectedId: draft.primarySportId,
              onSelected: _select,
              onBack: _goBack,
              onSignOut: _signOut,
              onContinue: () => context.go(AppRoutes.athleteOnboardingLevel),
            ),
          ),
        ),
      ),
    );
  }
}
