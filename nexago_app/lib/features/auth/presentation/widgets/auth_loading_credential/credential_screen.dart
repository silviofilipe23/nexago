import 'package:flutter/material.dart';

import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_clock.dart';
import 'credential_footer.dart';
import 'credential_home_landing.dart';
import 'credential_layout.dart';
import 'credential_name.dart';
import 'credential_palette.dart';
import 'credential_view.dart';

/// Acha onde a peça pousa na Início; `null` quando ela só se desfaz.
typedef CredentialLandingFinder = CredentialHomeLanding? Function(
  BuildContext context,
  CredentialLayout layout,
);

/// Acha onde a credencial das boas-vindas espera; `null` fora delas.
typedef CredentialWelcomeFinder = CredentialWelcomeTarget? Function(
  CredentialLayout layout,
);

/// A tela toda num instante do [clock]: fundo, credencial e texto de apoio.
class CredentialScreen extends StatelessWidget {
  const CredentialScreen({
    super.key,
    required this.clock,
    required this.progress,
    required this.identity,
    required this.still,
    this.findLanding,
    this.findWelcome,
    this.onRetry,
    this.onSignOut,
  });

  final CredentialClock clock;
  final CredentialProgress progress;
  final CredentialIdentity identity;

  /// "Reduzir movimento" ligado no aparelho.
  final bool still;
  final CredentialLandingFinder? findLanding;
  final CredentialWelcomeFinder? findWelcome;
  final VoidCallback? onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = CredentialPalette.of(Theme.of(context).brightness);
    final size = MediaQuery.sizeOf(context);
    final layout = CredentialLayout.of(
      size: size,
      padding: MediaQuery.paddingOf(context),
      textHeight: credentialFooterTextHeight(context, size.width),
    );
    final nameSize = credentialNameSizeOf(identity);
    return ListenableBuilder(
      listenable: clock,
      builder: (context, _) {
        final landing = findLanding?.call(context, layout);
        final pose = CredentialPose.at(
          progress,
          clock.now,
          still: still,
          hasName: identity.hasName,
          nameSize: nameSize,
          systemMarkSide: CredentialStage.systemMarkSide / layout.scale,
          lift: layout.lift,
          home: landing?.target,
          welcome: findWelcome?.call(layout),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: palette.canvas.withValues(alpha: pose.exit.backdrop),
            ),
            if (landing != null)
              Positioned.fromRect(
                rect: landing.covered,
                child: _Cover(
                  palette.canvas.withValues(alpha: pose.exit.cover),
                ),
              ),
            CredentialView(
              pose: pose,
              progress: progress,
              identity: identity,
              nameSize: nameSize,
              layout: layout,
            ),
            CredentialFooter(
              pose: pose,
              progress: progress,
              layout: layout,
              onRetry: onRetry,
              onSignOut: onSignOut,
            ),
          ],
        );
      },
    );
  }
}

/// Cobre o cabeçalho de verdade com a cor do fundo, sem borda marcada: por
/// baixo há o clarão da Início.
class _Cover extends StatelessWidget {
  const _Cover(this.color);

  static const double _softness = 14;

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          color: color,
          shape: const StadiumBorder(),
          shadows: [BoxShadow(color: color, blurRadius: _softness)],
        ),
      );
}
