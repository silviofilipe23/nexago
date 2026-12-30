import 'package:flutter/material.dart';

import '../../../domain/lgpd_term.dart';
import '../../../domain/partner_invite_seat/partner_invite_scene.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import '../registration_spot/spot_recess.dart';
import '../registration_spot/spot_text.dart';
import '../registration_waiting_ring/waiting_ring_button.dart';
import 'partner_invite_look.dart';

/// O painel que sobe do pé da tela.
class PartnerInviteSheet extends StatelessWidget {
  const PartnerInviteSheet({
    super.key,
    required this.label,
    required this.child,
  });

  /// O nome do painel para o leitor de tela.
  final String label;
  final Widget child;

  static const double _rise = 80;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    const corner = Radius.circular(PartnerInviteLook.sheetRadius);
    const shape = BorderRadius.vertical(top: corner);
    return SpotEntrance(
      duration: PartnerInviteLook.move,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, _rise * (1 - t)),
          child: child,
        ),
      ),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: label,
        child: CustomPaint(
          foregroundPainter: palette.edge(
            PartnerInviteLook.sheetRadius,
            top: PartnerInviteLook.sheetEdge(palette),
            bottom: Colors.transparent,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: SpotPalette.down(
                PartnerInviteLook.sheet(palette),
                stops: const [0, 0.5],
              ),
              boxShadow: [
                BoxShadow(
                  color: PartnerInviteLook.sheetShadow(palette),
                  offset: const Offset(0, -22),
                  blurRadius: 44,
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// O termo inteiro, a marca de aceite e a confirmação.
class PartnerInviteTermPanel extends StatelessWidget {
  const PartnerInviteTermPanel({
    super.key,
    required this.scene,
    required this.bottom,
    required this.onToggle,
    required this.onBack,
    required this.onConfirm,
  });

  final PartnerInviteScene scene;

  /// A folga até o pé da tela.
  final double bottom;
  final VoidCallback onToggle;
  final VoidCallback onBack;
  final VoidCallback onConfirm;

  static const double _inset = 22;
  static const double _fade = 44;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    return PartnerInviteSheet(
      label: lgpdTermTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(_inset, _inset, _inset, 12),
            child: Semantics(
              header: true,
              child: Text(
                lgpdTermTitle,
                style: SpotText.sora(
                  19,
                  weight: FontWeight.w800,
                  color: palette.text,
                  spacing: -0.7,
                  line: 25,
                ),
              ),
            ),
          ),
          Expanded(child: _text(palette)),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, bottom),
            child: Column(
              children: [
                _Checkbox(
                  isChecked: scene.isTermChecked,
                  isAsked: scene.isTermAsked,
                  onTap: scene.isBusy ? null : onToggle,
                ),
                const SizedBox(height: 18),
                _buttons(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _text(SpotPalette palette) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, (1 - _fade / bounds.height).clamp(0.0, 1.0), 1],
      colors: const [Colors.white, Colors.white, Colors.transparent],
    ).createShader(bounds),
    child: SingleChildScrollView(
      key: const Key('partner-invite-term'),
      padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, _fade),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          for (final paragraph in lgpdTermParagraphs)
            Text(
              paragraph,
              style: SpotText.sora(
                14,
                weight: FontWeight.w500,
                color: PartnerInviteLook.reading(palette),
                spacing: -0.15,
                line: 22,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _buttons() => Row(
    spacing: 10,
    children: [
      SizedBox(
        width: 92,
        child: WaitingRingButton(
          key: const Key('partner-invite-term-back'),
          label: 'Voltar',
          kind: WaitingRingButtonKind.quiet,
          height: PartnerInviteLook.buttonHeight,
          radius: PartnerInviteLook.buttonRadius,
          onTap: scene.isBusy ? null : onBack,
        ),
      ),
      Expanded(
        child: WaitingRingButton(
          key: const Key('partner-invite-confirm'),
          label: scene.copy.confirmLabel,
          kind: scene.isTermChecked
              ? WaitingRingButtonKind.accent
              : WaitingRingButtonKind.muted,
          height: PartnerInviteLook.buttonHeight,
          radius: PartnerInviteLook.buttonRadius,
          textSize: 16,
          isBusy: scene.isBusy,
          onTap: scene.isBusy ? null : onConfirm,
        ),
      ),
    ],
  );
}

/// "Li e aceito", com um furo que o disco preenche.
class _Checkbox extends StatelessWidget {
  const _Checkbox({
    required this.isChecked,
    required this.isAsked,
    required this.onTap,
  });

  final bool isChecked;

  /// Tentou seguir sem marcar.
  final bool isAsked;
  final VoidCallback? onTap;

  static const double _radius = 26;
  static const double _height = 72;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final accent = PartnerInviteLook.chevron(palette);
    final text = isAsked
        ? 'Marque aqui para seguir. $lgpdCheckboxLabel'
        : lgpdCheckboxLabel;
    return Semantics(
      container: true,
      checked: isChecked,
      enabled: onTap != null,
      liveRegion: isAsked,
      label: text,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('partner-invite-term-check'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(_radius),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: SpotRecess(
            radius: _radius,
            depth: 2,
            child: Container(
              constraints: const BoxConstraints(minHeight: _height),
              padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(
                  width: 1.5,
                  color: isAsked ? accent : Colors.transparent,
                ),
              ),
              child: Row(
                spacing: 14,
                children: [
                  _hole(palette, isAsked ? accent : null),
                  Expanded(
                    child: Text(
                      text,
                      style: SpotText.sora(
                        13.5,
                        weight: FontWeight.w600,
                        color: palette.text,
                        spacing: -0.25,
                        line: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hole(SpotPalette palette, Color? accent) => Container(
    width: 40,
    height: 40,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: palette.isDark ? const Color(0xFF060506) : palette.plate.first,
      border: Border.all(
        width: 2,
        color: accent ?? palette.text.withValues(alpha: 0.5),
      ),
    ),
    child: isChecked
        ? const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment(-0.42, -0.91),
                end: Alignment(0.42, 0.91),
                colors: [Color(0xFFFFFFFF), Color(0xFFC9C9D0)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x66000000),
                  offset: Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: Center(
              child: SpotIcon(
                SpotGlyph.check,
                size: 20,
                color: Color(0xFF141416),
                stroke: 3.4,
              ),
            ),
          )
        : null,
  );
}
