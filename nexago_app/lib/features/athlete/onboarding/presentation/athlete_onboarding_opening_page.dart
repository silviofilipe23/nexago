import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../../../core/media/profile_image_crop_config.dart';
import '../../../../core/media/profile_image_picker.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/system_ui_overlay_style.dart';
import '../../../auth/domain/credential_identity.dart';
import '../../../auth/presentation/widgets/auth_loading_credential/credential_handoff.dart';
import '../domain/athlete_onboarding_draft.dart';
import '../domain/athlete_onboarding_options.dart';
import '../domain/athlete_onboarding_providers.dart';
import '../domain/onboarding_credential_layout.dart';
import '../domain/onboarding_credential_motion.dart';
import 'steps/athlete_onboarding_profile_step.dart';
import 'widgets/onboarding_credential/onboarding_credential_controller.dart';
import 'widgets/onboarding_credential/onboarding_credential_exit.dart';
import 'widgets/onboarding_credential/onboarding_credential_face.dart';
import 'widgets/onboarding_credential/onboarding_credential_photo.dart';
import 'widgets/onboarding_credential/onboarding_credential_spot.dart';
import 'widgets/onboarding_credential/onboarding_credential_text.dart';
import 'widgets/onboarding_credential/onboarding_credential_tones.dart';
import 'widgets/onboarding_credential/onboarding_disc_button.dart';
import 'widgets/onboarding_credential/onboarding_level_panel.dart';
import 'widgets/onboarding_credential/onboarding_opening_scene.dart';
import 'widgets/onboarding_credential/onboarding_sport_card.dart';
import 'widgets/onboarding_credential/onboarding_sport_panel.dart';
import 'widgets/onboarding_credential/onboarding_welcome_panel.dart';

/// O cadastro do atleta: boas-vindas e os três passos, com a mesma credencial.
///
/// São quatro rotas e uma página só: o router as entrega com a mesma [pageKey],
/// então trocar de uma para a outra só muda [stage] e a peça anda de um lugar
/// ao outro sem ser remontada.
class AthleteOnboardingOpeningPage extends ConsumerStatefulWidget {
  const AthleteOnboardingOpeningPage({super.key, required this.stage});

  static const ValueKey<String> pageKey =
      ValueKey<String>('athlete-onboarding-opening');

  final OnboardingOpeningStage stage;

  /// A página das quatro rotas. Entra com um fade: a queda da peça já é a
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
  late final OnboardingCredentialPhoto _photo =
      OnboardingCredentialPhoto(onChanged: _onPhoto);
  bool _isArmed = false;

  /// O cadastro terminou e a credencial foi embora por cima da navegação.
  bool _isGone = false;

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
    _photo.dispose();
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

  static String _routeOf(OnboardingOpeningStage stage) => switch (stage) {
        OnboardingOpeningStage.welcome => AppRoutes.athleteOnboardingWelcome,
        OnboardingOpeningStage.primarySport =>
          AppRoutes.athleteOnboardingPrimarySport,
        OnboardingOpeningStage.level => AppRoutes.athleteOnboardingLevel,
        OnboardingOpeningStage.profile => AppRoutes.athleteOnboardingProfile,
      };

  /// A peça já sai andando; a rota chega logo depois e a encontra no caminho.
  void _open(OnboardingOpeningStage stage) {
    _moveTo(stage);
    context.go(_routeOf(stage));
  }

  void _start() => _open(OnboardingOpeningStage.primarySport);

  void _goBack() {
    final index = widget.stage.index;
    if (index == 0) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _open(OnboardingOpeningStage.values[index - 1]);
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

  void _selectLevel(String level) {
    if (ref.read(athleteOnboardingDraftProvider).level == level) return;
    unawaited(HapticFeedback.lightImpact());
    ref.read(athleteOnboardingDraftProvider.notifier).setLevel(level);
    _controller
        .apply((motion) => motion.write(OnboardingCredentialField.level));
  }

  Future<void> _pickPhoto() async {
    final result = await pickProfileImage(
      context: context,
      target: ProfileImageCropTarget.avatar,
    );
    if (result == null || !mounted) return;
    ref
        .read(athleteOnboardingDraftProvider.notifier)
        .setAvatar(bytes: result.bytes, contentType: result.contentType);
  }

  void _onPhoto() {
    if (!mounted) return;
    setState(() {});
    _controller.apply((motion) => motion.showPhoto());
  }

  void _onScrolled(double offset, double collapse) {
    if (collapse <= 0) return;
    _controller.nudge((motion) => motion.tuck = offset / collapse);
  }

  /// O perfil foi salvo: fura o último picote e a credencial se despede por
  /// cima da navegação, que já saiu e não espera por ela.
  void _onCompleted(OnboardingCredentialLayout layout) {
    final face = _faceOrNull;
    final overlay = Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (_controller.motion.still || face == null || overlay == null) return;
    startOnboardingCredentialExit(
      overlay,
      layout: layout,
      content: face.content,
      tones: face.tones,
      tuck: _controller.motion.tuck,
    );
    setState(() => _isGone = true);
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
    _photo.show(draft.avatarBytes);
    final face = _faceFor(
      OnboardingCredentialContent(
        identity: _identityOf(
          draft,
          ref.watch(authProvider).valueOrNull?.displayName,
        ),
        sport: draft.primarySportLabel,
        level: _levelOf(draft),
        photo: _photo.image,
      ),
      tones,
    );

    final size = MediaQuery.sizeOf(context);
    // Sem o teclado na conta: ele não muda o lugar da credencial.
    final padding = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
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

    final profilePanel = keyboard <= 0
        ? layout.profilePanel
        : Rect.fromLTRB(
            layout.profilePanel.left,
            layout.profilePanel.top,
            layout.profilePanel.right,
            math.max(
              layout.profilePanel.top,
              math.min(
                layout.profilePanel.bottom,
                size.height - keyboard - _keyboardGap,
              ),
            ),
          );

    return PopScope(
      canPop: widget.stage == OnboardingOpeningStage.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemUiOverlayForBrightness(brightness),
        child: Scaffold(
          backgroundColor: tones.palette.canvas,
          resizeToAvoidBottomInset: false,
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
            profilePanel: profilePanel,
            isGone: _isGone,
            discButton: OnboardingDiscButton(
              controller: _controller,
              layout: layout,
              hasPhoto: draft.avatarBytes != null,
              onPressed: _pickPhoto,
            ),
            steps: {
              OnboardingOpeningStage.primarySport: OnboardingSportPanel(
                controller: _controller,
                tones: tones,
                selectedId: draft.primarySportId,
                onSelected: _select,
                onBack: _goBack,
                onSignOut: _signOut,
                onContinue: () => _open(OnboardingOpeningStage.level),
              ),
              OnboardingOpeningStage.level: OnboardingLevelPanel(
                controller: _controller,
                tones: tones,
                sportLabel: draft.primarySportLabel,
                selectedLevel: _levelOf(draft),
                onSelected: _selectLevel,
                onBack: _goBack,
                onSignOut: _signOut,
                onContinue: () => _open(OnboardingOpeningStage.profile),
              ),
              OnboardingOpeningStage.profile: AthleteOnboardingProfileStep(
                controller: _controller,
                tones: tones,
                collapse: layout.profileCollapse,
                keyboardHeight: keyboard,
                onScrolled: (offset) =>
                    _onScrolled(offset, layout.profileCollapse),
                onPickPhoto: _pickPhoto,
                onBack: _goBack,
                onSignOut: _signOut,
                onCompleted: () => _onCompleted(layout),
              ),
            },
          ),
        ),
      ),
    );
  }

  static const double _keyboardGap = 10;

  /// O que a pessoa escreve vence o nome da conta, e o apelido vira o nome
  /// principal, como no resto do app.
  static CredentialIdentity _identityOf(
    AthleteOnboardingDraft draft,
    String? accountName,
  ) {
    final typed = draft.name.trim();
    final account = accountName?.trim() ?? '';
    final nickname = draft.nickname.trim();
    return CredentialIdentity(
      accountName: [typed, account, nickname]
          .firstWhere((name) => name.isNotEmpty, orElse: () => ''),
      displayName: nickname,
    );
  }
}
