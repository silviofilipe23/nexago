import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_actions.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import '../../../domain/tournament_uniform_selection.dart';
import 'credential_atoms.dart';
import 'credential_back_header.dart';
import 'credential_back_mode.dart';
import 'credential_back_summary.dart';
import 'credential_cancel_form.dart';
import 'credential_look.dart';
import 'credential_uniform_editor.dart';

/// O verso: uniformes, dinheiro e saídas; ou um dos dois formulários.
class CredentialBackFace extends StatefulWidget {
  const CredentialBackFace({
    super.key,
    required this.scene,
    required this.mode,
    required this.onMode,
    required this.onFlip,
    required this.onAction,
    required this.onSaveUniform,
    required this.onCancel,
    required this.glare,
  });

  final CredentialScene scene;
  final CredentialBackMode mode;
  final ValueChanged<CredentialBackMode> onMode;
  final VoidCallback onFlip;
  final ValueChanged<CredentialAction> onAction;

  /// Falso quando não salvou: o que foi digitado continua na tela.
  final Future<bool> Function(TournamentUniformSelection) onSaveUniform;

  /// Falso quando não enviou. O motivo é vazio na saída direta.
  final Future<bool> Function(String reason) onCancel;
  final ValueListenable<double> glare;

  @override
  State<CredentialBackFace> createState() => _CredentialBackFaceState();
}

class _CredentialBackFaceState extends State<CredentialBackFace> {
  static const double _contentTop = 44;
  static const double _contentBottom = 18;

  bool _isBusy = false;

  /// O formulário só vale enquanto a inscrição ainda deixa.
  CredentialBackMode get _mode {
    final scene = widget.scene;
    final isAllowed = switch (widget.mode) {
      CredentialBackMode.summary => true,
      CredentialBackMode.uniform =>
        _isBusy || (scene.uniform?.isOpen ?? false) && _hasMe,
      CredentialBackMode.cancel =>
        _isBusy ||
            scene.back.exits.any((e) => e.action == CredentialAction.cancel),
    };
    return isAllowed ? widget.mode : CredentialBackMode.summary;
  }

  bool get _hasMe => widget.scene.credential.me != null;

  /// Trava o verso até a resposta e, se deu certo, volta ao começo.
  Future<void> _send(Future<bool> Function() task) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    var isDone = false;
    try {
      isDone = await task();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
    if (isDone && mounted) widget.onMode(CredentialBackMode.summary);
  }

  void _act(CredentialAction action) => action == CredentialAction.cancel
      ? widget.onMode(CredentialBackMode.cancel)
      : widget.onAction(action);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Verso da credencial',
    child: _Paper(
      glare: widget.glare,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: _contentTop),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CredentialLook.backInset,
            ),
            child: CredentialBackHeader(
              scene: widget.scene,
              mode: _mode,
              onTap: _isBusy
                  ? null
                  : _mode == CredentialBackMode.summary
                  ? widget.onFlip
                  : () => widget.onMode(CredentialBackMode.summary),
            ),
          ),
          Expanded(
            child: _Arrive(
              key: ValueKey(_mode),
              rise: _mode == CredentialBackMode.summary ? 0 : 12,
              child: LayoutBuilder(
                builder: (context, box) =>
                    _scroll(math.max(0, box.maxHeight - _contentBottom)),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// Ocupa a altura toda quando cabe e rola quando não cabe.
  Widget _scroll(double height) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      CredentialLook.backInset,
      0,
      CredentialLook.backInset,
      _contentBottom,
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: IntrinsicHeight(child: _body(height)),
    ),
  );

  Widget _body(double height) {
    final scene = widget.scene;
    return switch (_mode) {
      CredentialBackMode.summary => CredentialBackSummary(
        scene: scene,
        height: height,
        onUniform: () => widget.onMode(CredentialBackMode.uniform),
        onAction: _act,
      ),
      CredentialBackMode.uniform => CredentialUniformEditor(
        person: scene.credential.me!,
        rules: scene.credential.uniformRules!,
        isBusy: _isBusy,
        onSave: (selection) => _send(() => widget.onSaveUniform(selection)),
      ),
      CredentialBackMode.cancel => CredentialCancelForm(
        copy: scene.cancel,
        isBusy: _isBusy,
        onSend: (reason) => _send(() => widget.onCancel(reason)),
        onKeep: () => widget.onMode(CredentialBackMode.summary),
      ),
    };
  }
}

/// O papel claro, com a fenda do cordão e o reflexo por baixo do texto.
class _Paper extends StatelessWidget {
  const _Paper({required this.glare, required this.child});

  final ValueListenable<double> glare;
  final Widget child;

  static const List<Color> _sheen = [
    Color(0x00FFFFFF),
    Color(0xBFFFFFFF),
    Color(0x00FFFFFF),
  ];
  static const List<double> _sheenStops = [0.42, 0.489, 0.57];

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(CredentialLook.backRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment(-0.2, -1),
          end: Alignment(0.2, 1),
          stops: [0, 0.45, 1],
          colors: CredentialLook.paper,
        ),
        boxShadow: [
          BoxShadow(
            color: CredentialRoom.of(context).shadow,
            offset: const Offset(0, 26),
            blurRadius: 50,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: CredentialGlare(
                position: glare,
                colors: _sheen,
                stops: _sheenStops,
                direction: -1,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              top: 20,
              child: Center(child: _Slot()),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: Material(type: MaterialType.transparency, child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot();

  @override
  Widget build(BuildContext context) => Container(
    width: 58,
    height: 12,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      color: CredentialLook.slot,
      boxShadow: const [BoxShadow(color: Color(0x24000000), spreadRadius: 1.5)],
    ),
  );
}

/// Aparece, subindo [rise], uma vez.
class _Arrive extends StatelessWidget {
  const _Arrive({super.key, required this.rise, required this.child});

  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: CredentialLook.motion(context, CredentialLook.enter),
    curve: CredentialLook.curve,
    child: child,
    builder: (context, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, rise * (1 - t)),
        child: child,
      ),
    ),
  );
}
