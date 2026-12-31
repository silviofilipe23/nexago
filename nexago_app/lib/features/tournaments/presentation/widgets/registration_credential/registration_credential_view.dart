import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/registration_credential/credential_actions.dart';
import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import '../../../domain/tournament_uniform_selection.dart';
import '../registration_spot/spot_photo.dart';
import 'credential_back_face.dart';
import 'credential_back_mode.dart';
import 'credential_behind.dart';
import 'credential_dock.dart';
import 'credential_front_face.dart';
import 'credential_lanyard.dart';
import 'credential_layout.dart';
import 'credential_look.dart';
import 'credential_motion.dart';
import 'credential_room.dart';
import 'credential_stage_view.dart';
import 'credential_top.dart';

/// O que a credencial pede à página.
@immutable
class CredentialHandlers {
  const CredentialHandlers({
    required this.onAction,
    required this.onPerson,
    required this.onSaveUniform,
    required this.onCancel,
    required this.onOther,
    required this.onExit,
  });

  final ValueChanged<CredentialAction> onAction;
  final ValueChanged<String> onPerson;
  final Future<bool> Function(TournamentUniformSelection) onSaveUniform;
  final Future<bool> Function(String reason) onCancel;

  /// Mostrar a outra inscrição deste torneio.
  final VoidCallback onOther;
  final VoidCallback onExit;
}

/// A tela "Minha inscrição": a credencial, o que está em volta e a doca.
class RegistrationCredentialView extends StatefulWidget {
  const RegistrationCredentialView({
    super.key,
    required this.scene,
    required this.cover,
    required this.handlers,
    this.other,
  });

  final CredentialScene scene;
  final SpotCover cover;
  final CredentialHandlers handlers;

  /// A próxima inscrição neste torneio, se houver mais de uma.
  final CredentialScene? other;

  @override
  State<RegistrationCredentialView> createState() =>
      _RegistrationCredentialViewState();
}

class _RegistrationCredentialViewState extends State<RegistrationCredentialView>
    with TickerProviderStateMixin {
  static const double _swapSwing = 2.6;

  late final CredentialMotion _motion = CredentialMotion(this, onSide: _onSide);
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: CredentialLook.enter,
    value: 1,
  );
  CredentialBackMode _mode = CredentialBackMode.summary;
  bool _hasArrived = false;

  /// Um envio de cada vez, e ninguém sai no meio dele.
  bool _isSending = false;

  bool get _isBack => _motion.isBack;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.isStill = CredentialLook.reducesMotion(context);
    if (_hasArrived) return;
    _hasArrived = true;
    _motion.arrive();
  }

  @override
  void didUpdateWidget(RegistrationCredentialView old) {
    super.didUpdateWidget(old);
    final id = widget.scene.credential.registrationId;
    if (id == old.scene.credential.registrationId) return;
    _mode = CredentialBackMode.summary;
    _motion.reset();
    if (_motion.isStill) return;
    _entrance.forward(from: 0);
    _motion.arrive(_swapSwing);
  }

  @override
  void dispose() {
    _motion.dispose();
    _entrance.dispose();
    super.dispose();
  }

  void _onSide(bool isBack) {
    HapticFeedback.lightImpact();
    if (!isBack) FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (!isBack) _mode = CredentialBackMode.summary;
    });
  }

  void _flip() => _motion.turnTo(back: !_isBack);

  void _setMode(CredentialBackMode mode) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _mode = mode);
  }

  /// Voltar desfaz um passo de cada vez: o formulário, o verso, a tela.
  void _goBack() {
    if (_isSending) return;
    if (_isBack && _mode != CredentialBackMode.summary) {
      _setMode(CredentialBackMode.summary);
    } else if (_isBack) {
      _flip();
    } else {
      widget.handlers.onExit();
    }
  }

  void _act(CredentialAction action) {
    if (action != CredentialAction.chooseUniform) {
      widget.handlers.onAction(action);
      return;
    }
    _motion.turnTo(back: true);
    setState(() => _mode = CredentialBackMode.uniform);
  }

  Future<bool> _send(Future<bool> Function() task) async {
    if (_isSending) return false;
    _isSending = true;
    try {
      return await task();
    } finally {
      _isSending = false;
    }
  }

  Future<bool> _cancel(String reason) async {
    final isDone = await _send(() => widget.handlers.onCancel(reason));
    // A credencial cancelada se mostra de frente.
    if (isDone && mounted && !widget.scene.cancel.isRequest) {
      _motion.turnTo(back: false);
    }
    return isDone;
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isBack,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _goBack();
    },
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(child: CredentialBackdrop(tone: widget.scene.tone)),
          Positioned.fill(
            child: CredentialCanvas(builder: (_, layout) => _column(layout)),
          ),
        ],
      ),
    ),
  );

  Widget _column(CredentialLayout layout) => Stack(
    clipBehavior: Clip.none,
    children: [
      if (widget.other case final other?) _mini(other, layout),
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _entrance,
          builder: (_, child) {
            final t = CredentialLook.curve.transform(_entrance.value);
            return Opacity(
              opacity: t,
              child: Transform.scale(
                scale: 0.86 + 0.14 * t,
                alignment: Alignment.topCenter,
                child: child,
              ),
            );
          },
          child: _hanging(layout),
        ),
      ),
      Positioned(left: 16, right: 16, top: layout.headerTop, child: _header()),
      _dock(layout),
    ],
  );

  Widget _hanging(CredentialLayout layout) {
    final scene = widget.scene;
    return CredentialHanging(
      motion: _motion,
      layout: layout,
      backHeight: layout.backHeight(hasUniform: scene.uniform != null),
      nudge: CredentialBehind.nudge(scene),
      // Com um formulário aberto, arrastar não joga fora o que foi escrito.
      canDrag: _mode == CredentialBackMode.summary,
      behind: CredentialBehind(
        scene: scene,
        height: layout.cardHeight - 42,
        onPerson: widget.handlers.onPerson,
        onAction: _act,
      ),
      front: CredentialFrontFace(
        scene: scene,
        cover: widget.cover,
        glare: _motion.glare,
        onFlip: _flip,
      ),
      back: CredentialBackFace(
        scene: scene,
        mode: _mode,
        onMode: _setMode,
        onFlip: _flip,
        onAction: _act,
        onSaveUniform: (uniform) =>
            _send(() => widget.handlers.onSaveUniform(uniform)),
        onCancel: _cancel,
        glare: _motion.glare,
      ),
      lanyard: CredentialLanyard(
        word: scene.lanyard,
        color: CredentialLook.tone(scene.tone),
      ),
    );
  }

  Widget _header() => Row(
    children: [
      CredentialGlassButton(
        glyph: CredentialGlyph.back,
        label: 'Voltar',
        onTap: _goBack,
      ),
      const Spacer(),
      CredentialGlassButton(
        glyph: CredentialGlyph.trophy,
        label: 'Abrir o torneio ${widget.scene.credential.tournamentName}',
        onTap: () => _act(CredentialAction.tournament),
      ),
      if (widget.other != null && !_isBack)
        const SizedBox(width: CredentialMini.width + 6),
    ],
  );

  Widget _mini(CredentialScene other, CredentialLayout layout) => Positioned(
    right: 14,
    top: 0,
    child: _WhileFront(
      isFront: !_isBack,
      child: CredentialMini(
        scene: other,
        top: layout.headerTop - 6,
        onTap: widget.handlers.onOther,
      ),
    ),
  );

  Widget _dock(CredentialLayout layout) => Positioned(
    left: 16,
    right: 16,
    top: layout.dockTop,
    child: AnimatedBuilder(
      animation: _motion,
      builder: (_, child) {
        final p = _motion.physics.turned;
        if (p > 0.34) return const SizedBox.shrink();
        return Transform.translate(
          offset: Offset(0, 70 * p),
          child: Opacity(opacity: (1 - p * 3).clamp(0.0, 1.0), child: child),
        );
      },
      child: CredentialDockBar(dock: widget.scene.dock, onAction: _act),
    ),
  );
}

/// Some sem deixar rastro para o toque nem para o leitor de tela.
class _WhileFront extends StatelessWidget {
  const _WhileFront({required this.isFront, required this.child});

  final bool isFront;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !isFront,
    child: ExcludeSemantics(
      excluding: !isFront,
      child: AnimatedOpacity(
        opacity: isFront ? 1 : 0,
        duration: CredentialLook.motion(context, CredentialLook.tint),
        child: child,
      ),
    ),
  );
}
