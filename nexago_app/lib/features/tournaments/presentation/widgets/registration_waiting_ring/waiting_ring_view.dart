import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_waiting_ring/waiting_ring_copy.dart';
import '../registration_partner_seat/partner_seat_look.dart';
import '../registration_partner_seat/partner_seat_scaffold.dart';
import '../registration_spot/registration_spot_view.dart';
import '../registration_spot/spot_halo.dart';
import '../registration_spot/spot_header.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_text.dart';
import 'waiting_ring_case.dart';
import 'waiting_ring_dock.dart';
import 'waiting_ring_look.dart';
import 'waiting_ring_notices.dart';
import 'waiting_ring_panels.dart';
import 'waiting_ring_scene.dart';
import 'waiting_ring_window.dart';

/// A espera da dupla: a vaga com o disco de quem foi convidado dentro do anel
/// do tempo. É a mesma vaga no aceite, na recusa e no cancelamento.
class WaitingRingView extends StatefulWidget {
  const WaitingRingView({
    super.key,
    required this.scene,
    required this.actions,
  });

  final WaitingRingScene scene;
  final WaitingRingActions actions;

  @override
  State<WaitingRingView> createState() => _WaitingRingViewState();
}

class _WaitingRingViewState extends State<WaitingRingView> {
  final _case = GlobalKey();

  /// O anel fechou e abraçou os dois. Quem abre a tela já com o aceite dado
  /// vê a dupla pronta.
  late bool _isJoined = widget.scene.copy.stage.isAccepted;
  bool _isReleasing = false;
  Timer? _joinTimer;
  Timer? _revealTimer;

  static const double _titleGap = 12;
  static const double _joinedDrop = 82;

  WaitingRingScene get _scene => widget.scene;
  WaitingRingStage get _stage => _scene.copy.stage;

  @override
  void didUpdateWidget(WaitingRingView old) {
    super.didUpdateWidget(old);
    if (_stage.isAccepted && !old.scene.copy.stage.isAccepted) _join();
    final hasNewFoot =
        old.scene.panel != _scene.panel ||
        old.scene.copy.stage.isGone != _stage.isGone;
    if (hasNewFoot && (_scene.isPanelOpen || _stage.isGone)) _revealFoot();
  }

  @override
  void dispose() {
    _joinTimer?.cancel();
    _revealTimer?.cancel();
    super.dispose();
  }

  void _join() {
    final wait = SpotLook.motion(context, WaitingRingLook.join);
    if (wait == Duration.zero) {
      _isJoined = true;
      return;
    }
    _joinTimer = Timer(wait, () {
      if (mounted) setState(() => _isJoined = true);
    });
  }

  /// Em tela baixa os botões do pé nasceriam fora de vista.
  void _revealFoot() {
    final motion = SpotLook.motion(context, WaitingRingLook.move);
    void reveal() {
      final target = _case.currentContext;
      if (!mounted || target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: motion,
          curve: SpotLook.curve,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    }

    _revealTimer?.cancel();
    if (motion == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => reveal());
    } else {
      _revealTimer = Timer(motion, reveal);
    }
  }

  @override
  Widget build(BuildContext context) => PartnerSeatScaffold(
    // A data e o lugar vão dentro da vaga, junto da categoria.
    tournament: SpotTournament(
      name: _scene.tournament.name,
      details: '',
      cover: _scene.tournament.cover,
    ),
    step: _scene.copy.step,
    exit: _stage.isAccepted ? SpotHeaderExit.none : SpotHeaderExit.close,
    onBack: _scene.isBusy || _stage.isAccepted ? null : widget.actions.onExit,
    halo: _halo(context),
    footer: _Swap(child: _footer()),
    body: (context, width) => LayoutBuilder(
      builder: (context, box) =>
          WaitingRingWindow(child: _body(context, width, box.maxHeight)),
    ),
  );

  Widget _halo(BuildContext context) => WaitingRingToneBuilder(
    tone: WaitingRingTone.of(
      SpotPalette.of(context),
      stage: _stage,
      isLow: _scene.isLow,
      isDim: _scene.isConfirming || _isReleasing,
      isJoined: _isJoined,
    ),
    builder: (_, tone, _) => SpotHalo(
      isLit: true,
      color: tone.halo,
      shift: _isJoined ? 0 : _haloShift,
    ),
  );
  static const double _haloShift = 67;

  Widget _body(BuildContext context, double width, double height) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _top(context, height),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: SpotLook.margin),
        child: KeyedSubtree(
          key: _case,
          child: WaitingRingCase(
            scene: _scene,
            actions: widget.actions,
            width: width - SpotLook.margin * 2,
            isJoined: _isJoined,
            isReleasing: _isReleasing,
            onReleasing: (value) => setState(() => _isReleasing = value),
          ),
        ),
      ),
      _Swap(child: _below(context)),
    ],
  );

  /// O título, que no aceite dá lugar ao respiro em cima da vaga.
  Widget _top(BuildContext context, double height) {
    final titleHeight = _Title.line * SpotLook.systemScale(context);
    final joined = math.min(_joinedDrop, math.max(0.0, height - _joinedNeed));
    return AnimatedContainer(
      duration: SpotLook.motion(context, WaitingRingLook.move),
      curve: SpotLook.curve,
      height: _isJoined ? joined : titleHeight + _titleGap,
      padding: const EdgeInsets.symmetric(horizontal: SpotLook.textInset),
      alignment: Alignment.topLeft,
      child: AnimatedOpacity(
        opacity: _stage.isAccepted ? 0 : 1,
        duration: SpotLook.motion(context, WaitingRingLook.fade),
        child: ExcludeSemantics(
          excluding: _stage.isAccepted,
          child: _Title(
            _isReleasing ? WaitingRingCopy.release : _scene.copy.title,
          ),
        ),
      ),
    );
  }

  /// A vaga do aceite e a frase dela, para saber quanto sobra em cima.
  static const double _joinedNeed = 540;

  Widget _below(BuildContext context) {
    if (_isJoined) {
      return _Done(key: const ValueKey('done'), copy: _scene.copy);
    }
    if (!_stage.isWaiting || _scene.isPanelOpen) return const SizedBox.shrink();
    final canGuarantee = _scene.guaranteeTotal != null;
    return Padding(
      key: const ValueKey('notices'),
      padding: EdgeInsets.fromLTRB(
        SpotLook.margin,
        _scene.copy.notices.length > 2 || canGuarantee ? 12 : 18,
        SpotLook.margin,
        0,
      ),
      child: WaitingRingNotices(
        copy: _scene.copy,
        onMessage: canGuarantee ? null : widget.actions.onMessage,
      ),
    );
  }

  Widget _footer() {
    if (_stage.isAccepted || _scene.isConfirming) {
      return const SizedBox.shrink();
    }
    final isIdle = _stage.isWaiting && !_scene.isPanelOpen;
    final total = _scene.guaranteeTotal;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        if (isIdle && total != null)
          WaitingRingGuarantee(
            note: _scene.copy.guaranteeNote(total),
            onTap: widget.actions.onGuarantee,
          ),
        WaitingRingDock(
          onLeave: _scene.isBusy ? null : widget.actions.onExit,
          onAskCancel: isIdle ? widget.actions.onAskCancel : null,
        ),
      ],
    );
  }
}

/// "Falta Mari aceitar".
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  static const double line = 36;
  static const int _long = 25;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: PartnerSeatLook.maxTextScale,
    child: Semantics(
      header: true,
      liveRegion: true,
      child: PartnerSeatFitText(
        text,
        alignment: Alignment.centerLeft,
        smallest: 0.64,
        style: SpotText.sora(
          text.length > _long ? 23 : 27,
          weight: FontWeight.w800,
          color: SpotPalette.of(context).text,
          spacing: -1.1,
          line: line,
        ),
      ),
    ),
  );
}

/// "Mari aceitou", grande, enquanto o próximo passo abre.
class _Done extends StatelessWidget {
  const _Done({super.key, required this.copy});

  final WaitingRingCopy copy;

  static const Duration _delay = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return WaitingRingRise(
      delay: _delay,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 34, 24, 0),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: PartnerSeatLook.maxTextScale,
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Column(
              spacing: 6,
              children: [
                PartnerSeatFitText(
                  copy.doneTitle,
                  smallest: 0.5,
                  style: SpotText.sora(
                    34,
                    weight: FontWeight.w800,
                    color: palette.text,
                    spacing: -1.5,
                    line: 40,
                  ),
                ),
                Text(
                  copy.doneNote,
                  textAlign: TextAlign.center,
                  style: SpotText.sora(
                    15,
                    weight: FontWeight.w500,
                    color: PartnerSeatLook.value(palette),
                    spacing: -0.3,
                    line: 21,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Troca uma peça por outra no mesmo canto, sem centralizar a que sai.
class _Swap extends StatelessWidget {
  const _Swap({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: SpotLook.motion(context, WaitingRingLook.fade),
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [
        // O que sai já não responde ao toque nem ao leitor de tela.
        for (final child in previous)
          IgnorePointer(child: ExcludeSemantics(child: child)),
        ?current,
      ],
    ),
    child: child,
  );
}
