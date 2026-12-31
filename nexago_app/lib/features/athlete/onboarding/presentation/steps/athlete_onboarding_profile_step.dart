import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/deep_link/deep_link_providers.dart';
import '../../../../../core/formatting/br_phone_format.dart';
import '../../../../../core/observability/flow_error_log.dart';
import '../../../../../core/router/app_router.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../domain/athlete_profile_options.dart';
import '../../../presentation/widgets/br_state_city_fields.dart';
import '../../../phone_verification/presentation/phone_verification_field.dart';
import '../../data/twin_account_check_service.dart';
import '../../domain/athlete_onboarding_draft.dart';
import '../../domain/athlete_onboarding_providers.dart';
import '../../domain/onboarding_credential_motion.dart';
import '../utils/onboarding_input_formatters.dart';
import '../widgets/onboarding_credential/onboarding_credential_controller.dart';
import '../widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../widgets/onboarding_credential/onboarding_field_decoration.dart';
import '../widgets/onboarding_credential/onboarding_opening_controls.dart';
import '../widgets/onboarding_credential/onboarding_profile_fields.dart';
import '../widgets/onboarding_credential/onboarding_scroll_fade.dart';
import '../widgets/onboarding_credential/onboarding_step_actions.dart';
import '../widgets/onboarding_credential/onboarding_step_header.dart';
import '../widgets/twin_account_dialog.dart';
import '../../../../tournaments/domain/tournament_invite_links.dart';

const String kOnboardingPhotoUploadFailedMessage =
    'Não foi possível enviar sua foto. Verifique a conexão e tente de novo.';

const String kOnboardingSaveNetworkFailedMessage =
    'A conexão falhou ao salvar o perfil. Verifique a internet e toque em '
    'Concluir de novo: a foto já foi enviada.';

/// O passo 3: os campos que rolam por baixo da credencial, e o envio.
class AthleteOnboardingProfileStep extends ConsumerStatefulWidget {
  const AthleteOnboardingProfileStep({
    super.key,
    required this.controller,
    required this.tones,
    required this.collapse,
    required this.keyboardHeight,
    required this.onScrolled,
    required this.onPickPhoto,
    required this.onBack,
    required this.onSignOut,
    required this.onCompleted,
  });

  final OnboardingCredentialController controller;
  final OnboardingCredentialTones tones;

  /// Quanto rolar até a credencial terminar de encolher; zero com ela ao lado.
  final double collapse;
  final double keyboardHeight;
  final ValueChanged<double> onScrolled;
  final VoidCallback onPickPhoto;
  final VoidCallback onBack;
  final VoidCallback onSignOut;

  /// O perfil foi salvo e a navegação já saiu.
  final VoidCallback onCompleted;

  @override
  ConsumerState<AthleteOnboardingProfileStep> createState() =>
      _AthleteOnboardingProfileStepState();
}

class _AthleteOnboardingProfileStepState
    extends ConsumerState<AthleteOnboardingProfileStep> {
  final _nameCtrl = TextEditingController();
  final _nicknameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _birthCtrl = TextEditingController();
  final _referralCodeCtrl = TextEditingController();
  final _scroll = ScrollController();
  final _anchors = {
    for (final field in _ProfileField.values)
      field: GlobalKey(debugLabel: field.name),
  };
  _ProfileField? _focused;

  static const double _actionsGap = 17;
  static const double _groupGap = 26;
  static const double _bottomRoom = 16;
  static const double _breathing = 54;
  static const double _fade = 20;
  static const double _roomForActions = 300;

  static const double _firstAfterMs = 200;
  static const double _groupEveryMs = 45;
  static const double _actionsAfterMs = 340;

  /// Só o par UF/cidade vive num Form: `BrStateCityFields` traz os próprios
  /// validators e, sem um Form em volta, eles nunca rodariam — o erro apareceria
  /// solto embaixo do bloco em vez de no campo que falta.
  final _locationFormKey = GlobalKey<FormState>();
  bool _submitting = false;
  AthleteOnboardingSubmitStage? _stage;
  String? _nameError;
  String? _phoneError;
  String? _birthError;
  bool _genderMissing = false;
  bool _photoMissing = false;

  /// Número para o qual o atleta já respondeu "não é minha": não pergunta de novo.
  String? _twinAcknowledgedPhone;

  @override
  void initState() {
    super.initState();
    widget.controller.motion.tuck = 0;
    _scroll.addListener(_onScroll);
    final draft = ref.read(athleteOnboardingDraftProvider);
    _nameCtrl.text = draft.name;
    _nicknameCtrl.text = draft.nickname;
    _phoneCtrl.text =
        formatPhoneBrDisplay(draft.phoneNumber) ?? draft.phoneNumber;
    _birthCtrl.text = draft.birthDate;
    // Quem chegou por um convite de dupla já trouxe o código de indicação no
    // link; digitar de novo seria pedir algo que o app já sabe. O que o atleta
    // tiver escrito manda — só preenche campo vazio.
    _referralCodeCtrl.text = draft.referralCode.trim().isNotEmpty
        ? draft.referralCode
        : referralCodeFromDeepLinkPath(ref.read(pendingDeepLinkPathProvider)) ??
            '';
    // Foto da conta Google como ponto de partida. Mexe no provider, então sai
    // do initState (Riverpod não aceita mutação durante o build).
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(athleteOnboardingDraftProvider.notifier)
          .prefillAvatarFromAccount();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nicknameCtrl.dispose();
    _phoneCtrl.dispose();
    _birthCtrl.dispose();
    _referralCodeCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _syncDraftFromControllers() {
    final notifier = ref.read(athleteOnboardingDraftProvider.notifier);
    notifier.setName(_nameCtrl.text);
    notifier.setNickname(_nicknameCtrl.text);
    notifier.setBirthDate(_birthCtrl.text);
    notifier.setReferralCode(_referralCodeCtrl.text);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    _syncDraftFromControllers();
    final draft = ref.read(athleteOnboardingDraftProvider);
    if (!draft.isProfileValid) {
      // Erro inline por campo: o usuário vê exatamente o que falta, em vez de
      // um botão desabilitado mudo ou um aviso genérico.
      setState(() {
        _nameError = draft.isNameValid ? null : 'Informe seu nome';
        _phoneError = draft.isPhoneValid
            ? null
            : 'Informe um WhatsApp válido com DDD';
        _birthError = draft.isBirthDateValid
            ? null
            : 'Data inválida (dd/mm/aaaa)';
        _genderMissing = !draft.isGenderValid;
        _photoMissing = !draft.isPhotoValid;
      });
      _locationFormKey.currentState?.validate();
      _scrollToFirstProblem();
      return;
    }

    setState(() {
      _submitting = true;
      _stage = null;
    });
    // Capturados antes dos awaits: a navegação para a home não pode depender
    // deste State continuar vivo (o gate acima do router troca a árvore
    // quando o perfil é invalidado).
    final router = ref.read(goRouterProvider);
    // Deep link pendente (ex.: convite de dupla que trouxe o atleta pro
    // cadastro) é retomado no fim — concluir o onboarding e cair na home
    // perderia o convite que motivou tudo.
    final pendingDeepLink = ref.read(pendingDeepLinkPathProvider);
    final stopwatch = Stopwatch()..start();
    try {
      if (!await _confirmNoTwinAccount(draft)) return;
      await ref.read(athleteOnboardingDraftProvider.notifier).submit(
        onStage: (stage) {
          if (mounted) setState(() => _stage = stage);
        },
      );
      if (mounted) {
        ref.read(pendingDeepLinkPathProvider.notifier).state = null;
      }
      router.go(
        (pendingDeepLink == null || pendingDeepLink.isEmpty)
            ? AppRoutes.discover
            : pendingDeepLink,
      );
      // Só enfeite, e depois da navegação: ela não pode depender disto.
      if (mounted) widget.onCompleted();
    } on AthleteOnboardingSubmitException catch (e) {
      recordFlowError(
        'onboarding:${e.stage.name}',
        e.cause,
        e.stackTrace ?? StackTrace.current,
        information: [
          'elapsedMs=${stopwatch.elapsedMilliseconds}',
          'network=${e.isNetwork}',
        ],
      );
      if (!mounted) return;
      final cause = e.cause;
      showAppSnackBar(context, _submitErrorMessage(e), isError: true);
      if (cause is FirebaseException && cause.code == 'unauthenticated') {
        // Sessão sem conta por trás (token ainda válido, mas o usuário foi
        // apagado) — tentar de novo nunca vai funcionar. O GoRouter já manda
        // pro login sozinho assim que o auth zera (ver app_router.dart), daí
        // só disparar o signOut em vez de navegar na mão.
        await ref.read(appSignOutProvider)();
      }
    } catch (e, st) {
      recordFlowError(
        'onboarding:submit',
        e,
        st,
        information: ['elapsedMs=${stopwatch.elapsedMilliseconds}'],
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível salvar o perfil. Tente novamente.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _stage = null;
        });
      }
    }
  }

  /// A mesma pessoa com duas contas é o que duplica inscrição: avisa ANTES de
  /// salvar se o WhatsApp já está em outra conta. `false` = não enviar (o
  /// atleta foi entrar com a outra conta ou fechou o aviso).
  Future<bool> _confirmNoTwinAccount(AthleteOnboardingDraft draft) async {
    if (_twinAcknowledgedPhone == draft.phoneNumber) return true;
    final other = await ref
        .read(twinAccountCheckServiceProvider)
        .findOtherAccount(
          phoneNumber: draft.phoneNumber,
          birthDate: draft.birthDate,
        );
    if (other == null || !mounted) return true;
    final choice = await showTwinAccountDialog(context, other);
    if (choice == TwinAccountChoice.useOtherAccount) {
      // O GoRouter manda pro login assim que o auth zera.
      await ref.read(appSignOutProvider)();
      return false;
    }
    if (choice == TwinAccountChoice.continueHere) {
      _twinAcknowledgedPhone = draft.phoneNumber;
      return true;
    }
    return false;
  }

  String _submitErrorMessage(AthleteOnboardingSubmitException e) {
    if (e.stage == AthleteOnboardingSubmitStage.uploadAvatar) {
      return kOnboardingPhotoUploadFailedMessage;
    }
    final cause = e.cause;
    if (cause is FirebaseException) {
      if (cause.code == 'permission-denied') {
        return 'Sem permissão para salvar o perfil. Entre novamente e tente outra vez.';
      }
      if (cause.code == 'unauthenticated') {
        return 'Sua sessão expirou. Entre novamente para concluir o cadastro.';
      }
    }
    if (e.isNetwork) return kOnboardingSaveNetworkFailedMessage;
    return 'Não foi possível salvar o perfil. Tente novamente.';
  }

  String? get _stageLabel => switch (_stage) {
        null => null,
        AthleteOnboardingSubmitStage.uploadAvatar => 'Enviando foto…',
        AthleteOnboardingSubmitStage.grantAthleteRole =>
          'Liberando seu perfil de atleta…',
        AthleteOnboardingSubmitStage.saveProfile => 'Salvando perfil…',
      };

  /// Fecha o teclado antes: ele esconderia o erro ou o aviso.
  void _onSubmitPressed() {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(_submit());
  }

  /// O primeiro campo com problema, na ordem da tela.
  _ProfileField? _firstProblem() {
    final draft = ref.read(athleteOnboardingDraftProvider);
    if (_photoMissing && !draft.isPhotoValid) return _ProfileField.photo;
    if (_nameError != null) return _ProfileField.name;
    if (_phoneError != null) return _ProfileField.phone;
    if (_birthError != null) return _ProfileField.birth;
    if (_genderMissing) return _ProfileField.gender;
    if (!draft.isStateValid || !draft.isCityValid) {
      return _ProfileField.location;
    }
    return null;
  }

  void _scrollToFirstProblem() {
    final problem = _firstProblem();
    if (problem == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reveal(problem, isTop: true);
    });
  }

  /// Traz o campo para a parte à vista. [isTop]: para o alto dela, mesmo que já
  /// apareça embaixo.
  void _reveal(_ProfileField field, {bool isTop = false}) {
    final target = _anchors[field]?.currentContext?.findRenderObject();
    if (target == null || !_scroll.hasClients) return;
    final viewport = RenderAbstractViewport.maybeOf(target);
    if (viewport == null) return;
    final position = _scroll.position;
    final highest = viewport.getOffsetToReveal(target, 0).offset - _breathing;
    final lowest = viewport.getOffsetToReveal(target, 1).offset + _bottomRoom;
    final offset = isTop
        ? highest
        // Sem lugar para tudo, vale a linha onde a pessoa escreve.
        : position.pixels.clamp(lowest, math.max(lowest, highest));
    final to = offset
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((to - position.pixels).abs() < 1) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(to);
      return;
    }
    unawaited(
      _scroll.animateTo(
        to,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      ),
    );
  }

  /// Com o teclado aberto o campo em uso fica inteiro à vista, com o erro dele.
  void _revealFocused() {
    final field = _focused;
    if (field == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focused == field) _reveal(field);
    });
  }

  void _onScroll() => widget.onScrolled(_scroll.offset);

  @override
  void didUpdateWidget(AthleteOnboardingProfileStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.keyboardHeight > oldWidget.keyboardHeight) _revealFocused();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          // Com o teclado numa tela baixa, o lugar é do campo em uso.
          final hasActions = widget.keyboardHeight == 0 ||
              constraints.maxHeight >= _roomForActions;
          return Column(
            children: [
              Expanded(
                child: OnboardingScrollFade(
                  // Os campos passam por baixo da credencial.
                  top: widget.collapse == 0 ? 0 : _fade,
                  child: _form(),
                ),
              ),
              if (hasActions) ...[
                const SizedBox(height: _actionsGap),
                _enters(
                  _actionsAfterMs,
                  OnboardingStepActions(
                    tones: widget.tones,
                    label: 'Concluir cadastro',
                    isBusy: _submitting,
                    busyLabel: _submitting ? _stageLabel : null,
                    onPressed: _onSubmitPressed,
                    onBack: widget.onBack,
                  ),
                ),
              ],
            ],
          );
        },
      );

  Widget _enters(double after, Widget child) => OnboardingEntrance(
        controller: widget.controller,
        progress: () => widget.controller.motion
            .enteredOn(OnboardingOpeningStage.profile, after),
        child: child,
      );

  Widget _form() {
    final groups = [
      OnboardingCredentialStepHeader(
        step: AthleteOnboardingStep.profile,
        title: 'Perfil básico',
        subtitle: 'Preenche o essencial pra liberar sua conta.',
        tones: widget.tones,
        onSignOut: widget.onSignOut,
      ),
      _credentialGroup(),
      _contactGroup(),
      _aboutGroup(),
      _locationGroup(),
      _referralGroup(),
    ];
    return SingleChildScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        OnboardingStepActions.side,
        widget.collapse + (widget.collapse == 0 ? 14 : 24),
        OnboardingStepActions.side,
        _bottomRoom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, group) in groups.indexed) ...[
            if (index > 0) SizedBox(height: index == 1 ? 18 : _groupGap),
            _enters(_firstAfterMs + index * _groupEveryMs, group),
          ],
        ],
      ),
    );
  }

  /// Marca o lugar do campo e avisa quando ele está em uso.
  Widget _anchored(_ProfileField field, Widget child) => Focus(
        key: _anchors[field],
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (hasFocus) {
          if (hasFocus) {
            _focused = field;
            if (widget.keyboardHeight > 0) _revealFocused();
          } else if (_focused == field) {
            _focused = null;
          }
        },
        child: child,
      );

  Widget _credentialGroup() {
    final draft = ref.watch(athleteOnboardingDraftProvider);
    final notifier = ref.read(athleteOnboardingDraftProvider.notifier);
    return OnboardingFieldGroup(
      title: 'Na credencial',
      tones: widget.tones,
      children: [
        _anchored(
          _ProfileField.photo,
          OnboardingPhotoRow(
            hasPhoto: draft.avatarBytes != null,
            isFromAccount: draft.avatarFromAccount,
            isMissing: _photoMissing && !draft.isPhotoValid,
            tones: widget.tones,
            onPick: widget.onPickPhoto,
          ),
        ),
        _anchored(
          _ProfileField.name,
          OnboardingTextField(
            controller: _nameCtrl,
            label: 'Nome *',
            hintText: 'Seu nome completo',
            tones: widget.tones,
            textInputAction: TextInputAction.next,
            errorText: _nameError,
            onChanged: (v) {
              notifier.setName(v);
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
        ),
        _anchored(
          _ProfileField.nickname,
          OnboardingTextField(
            controller: _nicknameCtrl,
            label: 'Apelido (opcional)',
            hintText: 'Como prefere ser chamado',
            tones: widget.tones,
            textInputAction: TextInputAction.next,
            onChanged: notifier.setNickname,
          ),
        ),
      ],
    );
  }

  Widget _contactGroup() {
    final draft = ref.watch(athleteOnboardingDraftProvider);
    final notifier = ref.read(athleteOnboardingDraftProvider.notifier);
    return OnboardingFieldGroup(
      title: 'Contato',
      note: 'É por aqui que o organizador fala com você sobre a inscrição.',
      tones: widget.tones,
      children: [
        _anchored(
          _ProfileField.phone,
          PhoneVerificationField(
            controller: _phoneCtrl,
            verified: draft.phoneVerified,
            errorText: _phoneError,
            decoration: onboardingFieldDecoration(
              widget.tones,
              label: 'WhatsApp *',
            ),
            textStyle: onboardingFieldTextStyle(widget.tones),
            actionColor: widget.tones.accentText,
            onChanged: (v) {
              notifier.setPhoneNumber(v);
              if (_phoneError != null) setState(() => _phoneError = null);
            },
            onVerified: (phone) {
              notifier.setVerifiedPhoneNumber(phone);
              _phoneCtrl.text = formatPhoneBrDisplay(phone) ?? phone;
              if (_phoneError != null) setState(() => _phoneError = null);
            },
          ),
        ),
      ],
    );
  }

  Widget _aboutGroup() {
    final draft = ref.watch(athleteOnboardingDraftProvider);
    final notifier = ref.read(athleteOnboardingDraftProvider.notifier);
    return OnboardingFieldGroup(
      title: 'Sobre você',
      tones: widget.tones,
      children: [
        _anchored(
          _ProfileField.birth,
          OnboardingTextField(
            controller: _birthCtrl,
            label: 'Data de nascimento *',
            hintText: 'dd/mm/aaaa',
            tones: widget.tones,
            keyboardType: TextInputType.number,
            inputFormatters: [BrDateInputFormatter()],
            errorText: _birthError,
            onChanged: (v) {
              notifier.setBirthDate(v);
              if (_birthError != null) setState(() => _birthError = null);
            },
          ),
        ),
        _anchored(
          _ProfileField.gender,
          OnboardingChoiceRow(
            label: 'Gênero *',
            options: AthleteProfileOptions.genders,
            selected: draft.gender,
            errorText: _genderMissing ? 'Selecione o gênero' : null,
            tones: widget.tones,
            onSelected: (gender) {
              notifier.setGender(gender);
              if (_genderMissing) setState(() => _genderMissing = false);
            },
          ),
        ),
      ],
    );
  }

  Widget _locationGroup() {
    final draft = ref.watch(athleteOnboardingDraftProvider);
    final notifier = ref.read(athleteOnboardingDraftProvider.notifier);
    return OnboardingFieldGroup(
      title: 'Sua cidade',
      tones: widget.tones,
      children: [
        _anchored(
          _ProfileField.location,
          Form(
            key: _locationFormKey,
            // Sem isto o erro só sairia da tela no próximo envio: com o modo
            // padrão o campo revalida apenas em `validate()`, e escolher a UF
            // deixaria o "Selecione o estado" vermelho embaixo do campo já
            // preenchido; os outros campos do passo limpam o erro na hora.
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: BrStateCityFields(
              selectedState: draft.state.isEmpty ? null : draft.state,
              selectedCity: draft.city.isEmpty ? null : draft.city,
              onStateChanged: notifier.setUf,
              onCityChanged: notifier.setCity,
              textStyle: onboardingFieldTextStyle(widget.tones),
              decorationBuilder: ({
                required label,
                required hintText,
                suffixIcon,
              }) =>
                  onboardingFieldDecoration(
                widget.tones,
                label: '$label *',
                hintText: hintText,
                suffixIcon: suffixIcon,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _referralGroup() => OnboardingFieldGroup(
        title: 'Indicação',
        tones: widget.tones,
        children: [
          _anchored(
            _ProfileField.referral,
            OnboardingTextField(
              controller: _referralCodeCtrl,
              label: 'Código de indicação (opcional)',
              hintText: 'Código de quem te indicou',
              tones: widget.tones,
              textInputAction: TextInputAction.done,
              onChanged: ref
                  .read(athleteOnboardingDraftProvider.notifier)
                  .setReferralCode,
            ),
          ),
        ],
      );
}

/// Os campos, na ordem da tela.
enum _ProfileField {
  photo,
  name,
  nickname,
  phone,
  birth,
  gender,
  location,
  referral,
}
