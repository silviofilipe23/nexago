import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_card_painter.dart';
import 'credential_disc.dart';
import 'credential_layout.dart';
import 'credential_name.dart';
import 'credential_palette.dart';
import 'credential_perspective.dart';

/// A credencial na tela inteira, numa [pose].
class CredentialView extends StatelessWidget {
  const CredentialView({
    super.key,
    required this.pose,
    required this.progress,
    required this.identity,
    required this.nameSize,
    required this.layout,
  });

  final CredentialPose pose;
  final CredentialProgress progress;
  final CredentialIdentity identity;
  final double nameSize;
  final CredentialLayout layout;

  static const double _lineWidth = 274;

  @override
  Widget build(BuildContext context) {
    final palette = CredentialPalette.of(Theme.of(context).brightness);
    final origin = layout.center - CredentialStage.center;
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: origin.dx,
            top: origin.dy,
            width: CredentialStage.width,
            height: CredentialStage.height,
            child: Transform(
              alignment: Alignment.center,
              transform: _placement(),
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: CredentialCardPainter(
                      pose: pose,
                      palette: palette,
                    ),
                  ),
                  Transform(
                    transform: credentialMatrixOf(pose),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _line(palette),
                        _placed(
                          pose.disc.origin,
                          pose.disc.scale,
                          pose.disc.opacity,
                          CredentialDisc(
                            pose: pose.disc,
                            identity: identity,
                            palette: palette,
                          ),
                        ),
                        _placed(
                          pose.name.origin,
                          pose.name.scale,
                          pose.name.opacity,
                          CredentialName(
                            identity: identity,
                            size: nameSize,
                            pose: pose.name,
                            palette: palette,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Matrix4 _placement() {
    final shift = pose.exit.shift * layout.scale;
    final scale = layout.scale * pose.exit.scale;
    return Matrix4.translationValues(shift.dx, shift.dy, 0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1));
  }

  Widget _line(CredentialPalette palette) {
    final line = credentialLineOf(progress, identity);
    return Positioned(
      left: pose.card.left + CredentialStage.nameLeft,
      top: pose.card.bottom - CredentialStage.lineFromBottom + pose.lineRise,
      width: _lineWidth,
      child: Opacity(
        opacity: pose.lineOpacity,
        child: Text(
          line.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 17,
            height: 24 / 17,
            letterSpacing: -0.3,
            fontWeight: line.tone == CredentialLineTone.fact
                ? FontWeight.w600
                : FontWeight.w500,
            color: switch (line.tone) {
              CredentialLineTone.working => palette.textSoft,
              CredentialLineTone.fact => palette.text,
              CredentialLineTone.missed => palette.missed,
            },
          ),
        ),
      ),
    );
  }

  Widget _placed(Offset origin, double scale, double opacity, Widget child) =>
      Positioned(
        left: origin.dx,
        top: origin.dy,
        child: Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.topLeft,
            child: child,
          ),
        ),
      );
}
