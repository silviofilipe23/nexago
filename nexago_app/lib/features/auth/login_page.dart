import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_providers.dart';
import '../../core/auth/firebase_auth_error_mapper.dart';
import '../../core/observability/analytics_service.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/system_ui_overlay_style.dart';
import '../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import 'domain/login_credential_layout.dart';
import 'domain/login_credential_motion.dart';
import 'domain/login_credential_shape.dart';
import 'domain/login_form_check.dart';
import 'presentation/widgets/login_credential/login_backdrop.dart';
import 'presentation/widgets/login_credential/login_cover_panel.dart';
import 'presentation/widgets/login_credential/login_credential_arrival.dart';
import 'presentation/widgets/login_credential/login_credential_face.dart';
import 'presentation/widgets/login_credential/login_credential_fields.dart';
import 'presentation/widgets/login_credential/login_credential_measures.dart';
import 'presentation/widgets/login_credential/login_credential_painter.dart';
import 'presentation/widgets/login_credential/login_credential_scene.dart';

enum _Sending { none, password, google }

/// Login: a credencial pendurada, ainda em branco. Puxada, ela vira de frente e
/// a pessoa escreve nela; jogada de lado, mostra a de quem vai criar conta.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage>
    with SingleTickerProviderStateMixin {
  static const String _unknownFailure =
      'Não foi possível entrar. Tente novamente.';
  static const LoginMessages _noMessages =
      (email: null, password: null, failure: null);

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _scroll = ScrollController();
  late final LoginCredentialController _credential = LoginCredentialController(
    this,
    LoginCredentialMotion(still: MediaQuery.disableAnimationsOf(context)),
  )..addListener(_onTick);

  LoginCredentialFace? _faceOrNull;
  LoginCredentialLayout? _layoutOrNull;
  LoginMessages _messages = _noMessages;
  _Sending _sending = _Sending.none;
  bool _isPunched = true;
  bool _isArmed = false;
  bool _isLeavingToSignUp = false;

  /// O login deu certo; daqui em diante quem troca de tela é o router.
  bool _hasEntered = false;

  /// A credencial já voa por cima da navegação.
  bool _isGone = false;

  /// Sem o voo, quem percebe que o router não saiu daqui é este prazo.
  Timer? _rescue;

  LoginCredentialMotion get _motion => _credential.motion;
  bool get _isBusy => _sending != _Sending.none || _isLeavingToSignUp;

  @override
  void initState() {
    super.initState();
    _email.addListener(_onEmailChanged);
    _password.addListener(_onPasswordChanged);
    _emailFocus.addListener(_onFocusChanged);
    _passwordFocus.addListener(_onFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = MediaQuery.disableAnimationsOf(context);
    _credential.run();
    if (Theme.of(context).brightness == Brightness.dark) {
      unawaited(precacheImage(const AssetImage(kLoginBackdropAsset), context));
    }
  }

  @override
  void dispose() {
    _rescue?.cancel();
    _credential.dispose();
    _faceOrNull?.dispose();
    _scroll.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // --- o que se escreve ---

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onEmailChanged() {
    final isValid = isLoginEmailValid(_email.text);
    if (isValid != _motion.isMailValid) {
      _credential.apply((motion) => motion.setMail(isValid: isValid));
    }
    _clearMessages(email: true);
  }

  void _onPasswordChanged() {
    final length = _password.text.characters.length;
    if (length != _motion.holes) {
      _credential.apply((motion) => motion.punch(length));
    }
    _clearMessages(password: true);
  }

  String _lastEmail = '';
  String _lastPassword = '';

  /// Escrever tira o recado daquele campo; mover o cursor, não.
  void _clearMessages({bool email = false, bool password = false}) {
    if (_email.text == _lastEmail && _password.text == _lastPassword) return;
    _lastEmail = _email.text;
    _lastPassword = _password.text;
    if (_messages == _noMessages) return;
    setState(
      () => _messages = (
        email: email ? null : _messages.email,
        password: password ? null : _messages.password,
        failure: null,
      ),
    );
  }

  // --- a credencial ---

  void _openForm() {
    if (_isBusy || _motion.isOpen) return;
    unawaited(HapticFeedback.lightImpact());
    _credential.apply((motion) => motion.openForm());
    setState(() => _messages = _noMessages);
    final next = isLoginEmailValid(_email.text) ? _passwordFocus : _emailFocus;
    // Os campos só aceitam foco depois de abertos, no próximo quadro.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _motion.isOpen) next.requestFocus();
    });
  }

  void _closeForm() {
    if (_isBusy || !_motion.isOpen) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
    _credential.apply((motion) => motion.closeForm());
    setState(() => _messages = _noMessages);
  }

  void _onDragged() {
    final isArmed = _motion.isArmed;
    if (isArmed == _isArmed) return;
    setState(() => _isArmed = isArmed);
    if (isArmed) unawaited(HapticFeedback.mediumImpact());
  }

  void _onRelease({required bool cancelled}) {
    var asked = LoginCredentialRelease.none;
    _credential.apply(
      (motion) => asked = motion.release(cancelled: cancelled),
    );
    if (_isArmed) setState(() => _isArmed = false);
    switch (asked) {
      case LoginCredentialRelease.openForm:
        _openForm();
      case LoginCredentialRelease.signUp:
        _signUp();
      case LoginCredentialRelease.submit:
        unawaited(_submit());
      case LoginCredentialRelease.none:
        break;
    }
  }

  /// A peça vira e, com o verso à vista, o cadastro entra.
  void _signUp() {
    if (_isBusy) return;
    setState(() => _isLeavingToSignUp = true);
    _credential.apply((motion) => motion.toss());
  }

  void _onTick() {
    if (!_isLeavingToSignUp || !_motion.isTossed) return;
    if (_motion.turn.abs() < LoginCredentialMotion.turnedOver) return;
    _credential.removeListener(_onTick);
    context.go(AppRoutes.register);
  }

  // --- o login ---

  void _start(_Sending sending) {
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _sending = sending;
      _messages = _noMessages;
    });
    _credential.apply((motion) => motion.startSending());
  }

  void _stop([LoginMessages messages = _noMessages]) {
    setState(() {
      _sending = _Sending.none;
      _messages = messages;
    });
    _credential.apply((motion) => motion.stopSending());
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    final email = _email.text.trim();
    final password = _password.text;
    final errors = checkLoginForm(email: email, password: password);
    if (errors.email != null || errors.password != null) {
      _refuse((
        email: errors.email,
        password: errors.password,
        failure: null,
      ));
      return;
    }

    _start(_Sending.password);
    final analytics = ref.read(analyticsServiceProvider);
    try {
      final credential = await ref
          .read(authServiceProvider)
          .signInWithEmailAndPassword(email: email, password: password);
      unawaited(analytics.logLogin('password'));
      if (mounted) _enter(credential.user);
    } on FirebaseAuthException catch (error) {
      if (mounted) _refuse(_messagesFor(error));
    } catch (_) {
      if (mounted) {
        _refuse((email: null, password: null, failure: _unknownFailure));
      }
    }
  }

  static LoginMessages _messagesFor(FirebaseAuthException error) {
    final message = tryMapFirebaseAuthException(error) ?? _unknownFailure;
    return switch (classifyFirebaseAuthError(error).field) {
      AuthErrorField.email => (email: message, password: null, failure: null),
      AuthErrorField.password => (
          email: null,
          password: message,
          failure: null,
        ),
      AuthErrorField.form => (email: null, password: null, failure: message),
    };
  }

  /// O que foi escrito fica: corrigir uma letra é mais rápido que refazer tudo.
  void _refuse(LoginMessages messages) {
    _stop(messages);
    unawaited(HapticFeedback.heavyImpact());
    _credential.apply((motion) => motion.refuse());
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealMessage());
    if (messages.email != null) {
      _emailFocus.requestFocus();
    } else if (messages.password != null) {
      _passwordFocus.requestFocus();
    }
  }

  /// Com a letra grande o recado pode nascer atrás do teclado.
  void _revealMessage() {
    final layout = _layoutOrNull;
    if (!mounted || !_motion.isOpen || layout == null || !_scroll.hasClients) {
      return;
    }
    final target = math.min(
      loginMessageReveal(
        layout,
        isEmail: _messages.email != null,
        visibleHeight: _scroll.position.viewportDimension,
      ),
      _scroll.position.maxScrollExtent,
    );
    if (target <= _scroll.offset) return;
    if (_motion.still) return _scroll.jumpTo(target);
    unawaited(
      _scroll.animateTo(
        target,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    if (_isBusy) return;
    _start(_Sending.google);
    final analytics = ref.read(analyticsServiceProvider);
    try {
      final credential = await ref.read(authServiceProvider).signInWithGoogle();
      if (credential == null) {
        if (mounted) _stop();
        return;
      }
      unawaited(analytics.logLogin('google'));
      if (mounted) _enter(credential.user);
    } on FirebaseAuthException catch (error) {
      if (mounted) _refuseGoogle(tryMapFirebaseAuthException(error));
    } catch (_) {
      if (mounted) _refuseGoogle(null);
    }
  }

  void _refuseGoogle(String? message) => _refuse(
        (email: null, password: null, failure: message ?? kLoginGoogleFailure),
      );

  /// A credencial sai do cordão e vai para o carregamento, sem que o router
  /// espere por ela.
  void _enter(User? user) {
    final layout = _layoutOrNull;
    final face = _faceOrNull;
    if (_hasEntered || layout == null || face == null) return;
    _hasEntered = true;
    TextInput.finishAutofillContext();
    FocusManager.instance.primaryFocus?.unfocus();
    final overlay = Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (_motion.still || overlay == null) {
      _rescue = Timer(kLoginArrivalPatience, _comeBack);
      return;
    }
    startLoginCredentialArrival(
      overlay,
      from: (
        layout: layout,
        motion: _motion,
        tones: face.tones,
        marks: face.marks,
        scroll: _scroll.hasClients ? _scroll.offset : 0,
        email: _email.text,
      ),
      accountName: user?.displayName,
      onAbandoned: _comeBack,
    );
    setState(() => _isGone = true);
  }

  /// O router não saiu do login: a sessão não valeu, e a tela volta a servir.
  void _comeBack() {
    _rescue?.cancel();
    if (!mounted) return;
    _hasEntered = false;
    setState(() => _isGone = false);
    _stop((email: null, password: null, failure: _unknownFailure));
  }

  // --- a tela ---

  LoginCredentialFace _faceFor(
    LoginCredentialShape shape,
    OnboardingCredentialTones tones,
    LoginCredentialMarks marks,
  ) {
    final current = _faceOrNull;
    if (current != null &&
        current.shape == shape &&
        identical(current.tones, tones) &&
        current.marks == marks) {
      return current;
    }
    current?.dispose();
    return _faceOrNull =
        LoginCredentialFace(shape: shape, tones: tones, marks: marks);
  }

  LoginCredentialMarks get _marks => (
        focus: _emailFocus.hasFocus
            ? LoginField.email
            : _passwordFocus.hasFocus
                ? LoginField.password
                : null,
        emailFailed: _messages.email != null,
        passwordFailed: _messages.password != null,
        isPunched: _isPunched,
      );

  @override
  Widget build(BuildContext context) {
    // O SDK avisa da sessão antes de a chamada do login voltar, e o router sai
    // daqui nesse aviso: a credencial tem de sair junto.
    ref.listen(authProvider, (_, next) {
      final user = next.valueOrNull;
      if (user != null && _sending != _Sending.none) _enter(user);
      // Com a peça no ar, quem percebe que ninguém a recebeu é ela.
      if (user == null && _hasEntered && !_isGone) _comeBack();
    });

    final brightness = Theme.of(context).brightness;
    final tones = OnboardingCredentialTones.of(brightness);
    final size = MediaQuery.sizeOf(context);
    // Sem o teclado na conta: ele não muda o lugar da credencial.
    final padding = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final shape = loginShapeFor(context);
    final metrics = LoginCoverMetrics.of(
      context,
      width: LoginCredentialLayout.footerWidthOf(size, padding),
      isShort: size.height < _shortHeight,
    );
    final layout = _layoutOrNull = LoginCredentialLayout.of(
      size: size,
      padding: padding,
      shape: shape,
      footerHeight: metrics.height,
    );
    final face = _faceFor(shape, tones, _marks);

    return PopScope(
      canPop: !_motion.isOpen && !_isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeForm();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemUiOverlayForBrightness(brightness),
        child: Scaffold(
          backgroundColor: tones.palette.canvas,
          resizeToAvoidBottomInset: false,
          body: LoginCredentialScene(
            controller: _credential,
            scroll: _scroll,
            layout: layout,
            face: face,
            keyboard: keyboard,
            isBusy: _isBusy,
            isGone: _isGone,
            onDragged: _onDragged,
            onRelease: _onRelease,
            onBack: _closeForm,
            cover: _cover(metrics, tones),
            fields: _fields(layout, face, size.height - keyboard),
            submit: OnboardingPrimaryButton(
              label: _isArmed && _motion.isOpen ? 'Solte para entrar' : 'Entrar',
              busyLabel: 'Entrando…',
              isBusy: _sending == _Sending.password,
              onPressed: _submit,
              tones: tones,
            ),
          ),
        ),
      ),
    );
  }

  static const double _shortHeight = 700;

  Widget _cover(LoginCoverMetrics metrics, OnboardingCredentialTones tones) =>
      LoginCoverPanel(
        controller: _credential,
        metrics: metrics,
        tones: tones,
        failure: _motion.isOpen ? null : _messages.failure,
        isGoogleBusy: _sending == _Sending.google,
        onOpen: _isBusy ? null : _openForm,
        onGoogle: _isBusy ? null : _signInWithGoogle,
        onSignUp: _isBusy ? null : _signUp,
      );

  Widget _fields(
    LoginCredentialLayout layout,
    LoginCredentialFace face,
    double visibleHeight,
  ) =>
      AutofillGroup(
        // Sair sem entrar não é hora de oferecer para guardar a senha.
        onDisposeAction: AutofillContextAction.cancel,
        child: LoginCredentialFields(
          controller: _credential,
          shape: face.shape,
          tones: face.tones,
          marks: face.marks,
          // Na capa a falha é dita embaixo da peça.
          messages: _motion.isOpen ? _messages : _noMessages,
          scale: layout.form.scale,
          reach: math.max(0, loginSubmitReach(layout, visibleHeight)),
          email: _email,
          password: _password,
          emailFocus: _emailFocus,
          passwordFocus: _passwordFocus,
          onSubmit: _submit,
          onTogglePassword: _isBusy ? null : _togglePassword,
          onForgotPassword:
              _isBusy ? null : () => context.push(AppRoutes.forgotPassword),
        ),
      );

  void _togglePassword() {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _isPunched = !_isPunched);
  }
}
