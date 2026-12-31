import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/system_ui_overlay_style.dart';
import '../../../tournaments/presentation/team_profile/widgets/team_profile_sheet_controller.dart';
import 'account_created_actions.dart';
import 'account_created_entrance.dart';
import 'account_created_headline.dart';
import 'account_created_look.dart';
import 'account_created_metrics.dart';
import 'account_created_photo.dart';
import 'account_created_photo_motion.dart';
import 'account_created_sheet.dart';

/// "Conta criada": o fim do cadastro por e-mail e a porta para o perfil de
/// atleta.
class AccountCreatedPage extends StatefulWidget {
  const AccountCreatedPage({
    super.key,
    required this.email,
    required this.onCompleteProfile,
    required this.onEnterLater,
    this.isLeaving = false,
    this.isCovered = false,
  });

  /// E-mail da sessão. Sem ele a tela fala da confirmação sem endereço.
  final String? email;
  final VoidCallback onCompleteProfile;
  final VoidCallback onEnterLater;

  /// A sessão está sendo encerrada.
  final bool isLeaving;

  /// Há algo por cima da tela (o portão de biometria, enquanto o perfil
  /// carrega): a entrada espera, para não tocar escondida.
  final bool isCovered;

  @override
  State<AccountCreatedPage> createState() => _AccountCreatedPageState();
}

class _AccountCreatedPageState extends State<AccountCreatedPage>
    with TickerProviderStateMixin {
  /// O sol respira algumas vezes e descansa: não vale gastar bateria sem fim.
  static const Duration _breath = Duration(milliseconds: 6500);
  static const int _breaths = 3;

  /// Distância em que o título some quando a folha chega por cima dele.
  static const double _headlineFade = 44;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: AccountCreatedEntrance.duration,
  );
  late final AccountCreatedEntrance _entrance = AccountCreatedEntrance(_clock);
  late final AnimationController _breathClock = AnimationController(
    vsync: this,
    duration: _breath * _breaths,
  );
  late final Animation<double> _breathing = _breathClock.drive(
    TweenSequence([
      for (var i = 0; i < _breaths; i++) ...[
        for (final (from, to) in const [(0.0, 1.0), (1.0, 0.0)])
          TweenSequenceItem(
            tween: Tween(begin: from, end: to)
                .chain(CurveTween(curve: Curves.easeInOut)),
            weight: 1,
          ),
      ],
    ]),
  );
  late final AccountCreatedPhotoMotion _photo = AccountCreatedPhotoMotion(this);
  final TeamProfileSheetController _sheet = TeamProfileSheetController();

  bool _still = false;

  /// O último endereço visto: ao sair, a sessão some antes da tela.
  String? _email;

  @override
  void initState() {
    super.initState();
    _keepEmail();
    _clock.addStatusListener((status) {
      if (status.isCompleted && !_still) _breathClock.forward();
    });
  }

  void _keepEmail() {
    final email = widget.email?.trim();
    if (email != null && email.isNotEmpty) _email = email;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _sheet.reduceMotion = _still;
    _enter();
  }

  @override
  void didUpdateWidget(AccountCreatedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _keepEmail();
    _enter();
  }

  void _enter() {
    if (_still) {
      _clock.value = 1;
      _breathClock.value = 0;
      _photo.rest();
    } else if (!widget.isCovered && !_clock.isAnimating && _clock.value == 0) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _breathClock.dispose();
    _photo.dispose();
    _sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Sobre a foto, sempre com ícones claros.
        value: systemUiOverlayForBrightness(Brightness.dark),
        child: Scaffold(
          backgroundColor: AccountCreatedLook.ground,
          resizeToAvoidBottomInset: false,
          // Dentro do Scaffold: a medida usa a letra que os textos herdam.
          body: Builder(builder: _body),
        ),
      );

  Widget _body(BuildContext context) {
    final address = _email ?? AccountCreatedCopy.unknownEmail;
    final metrics = AccountCreatedMetrics.of(context, address: address);
    _sheet.updateRange(metrics.travel);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: GestureDetector(
            key: const Key('account-created-photo'),
            onPanStart: _still ? null : (_) => _photo.start(),
            onPanUpdate: _still ? null : (d) => _photo.drag(d.delta),
            onPanEnd: _still ? null : (_) => _photo.release(),
            onPanCancel: _still ? null : _photo.release,
            child: AccountCreatedPhoto(
              metrics: metrics,
              entrance: _entrance,
              breath: _breathing,
              motion: _photo,
              sheet: _sheet.scroll,
              lift: () => _sheet.lift,
              openness: () => _sheet.progress,
            ),
          ),
        ),
        IgnorePointer(
          child: AccountCreatedSpark(metrics: metrics, entrance: _entrance),
        ),
        IgnorePointer(child: _headline(metrics)),
        AccountCreatedSheet(
          controller: _sheet,
          metrics: metrics,
          entrance: _entrance,
          address: address,
          actions: AccountCreatedActions(
            entrance: _entrance,
            showsArrow: !metrics.largeText,
            isLeaving: widget.isLeaving,
            onCompleteProfile: widget.onCompleteProfile,
            onEnterLater: widget.onEnterLater,
          ),
        ),
      ],
    );
  }

  Widget _headline(AccountCreatedMetrics metrics) => AnimatedBuilder(
        animation: Listenable.merge([_sheet.scroll, _photo.changes]),
        child: AccountCreatedHeadline(metrics: metrics, entrance: _entrance),
        builder: (context, child) {
          final covered =
              metrics.headlineBottom + 8 - (metrics.collapsedTop - _sheet.lift);
          return Opacity(
            opacity: 1 - (covered / _headlineFade).clamp(0.0, 1.0),
            alwaysIncludeSemantics: true,
            child: Transform.translate(
              offset: Offset(_photo.x * -5, _photo.y * -4),
              child: child,
            ),
          );
        },
      );
}
