import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/text/safe_display_text.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/presentation/widgets/athlete_profile_avatar.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_motion.dart';
import '../../../domain/credential_pose.dart';
import 'credential_palette.dart';

/// O disco da credencial: vulto, depois foto ou iniciais. Na ida para a Início
/// vira o avatar do cabeçalho.
class CredentialDisc extends StatelessWidget {
  const CredentialDisc({
    super.key,
    required this.pose,
    required this.identity,
    required this.palette,
  });

  final CredentialDiscPose pose;
  final CredentialIdentity identity;
  final CredentialPalette palette;

  static const double _faceSide = 90;

  /// O avatar do cabeçalho, no tamanho em que ele é desenhado lá.
  static const double _headerAvatarSide = 38;

  @override
  Widget build(BuildContext context) {
    final initials = identity.initials;
    return SizedBox.square(
      dimension: CredentialStage.discSide,
      child: CustomPaint(
        painter: CredentialDiscPainter(palette: palette, ringWidth: pose.ringWidth),
        child: initials == null || pose.filled <= 0
            ? null
            : Center(
                child: SizedBox.square(
                  dimension: _faceSide,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: credentialUnit(pose.filled * 1.6),
                        child: Transform.scale(
                          scale: credentialLerp(0.7, 1, pose.filled),
                          child: _face(initials),
                        ),
                      ),
                      if (pose.avatar > 0)
                        Opacity(
                          opacity: pose.avatar,
                          child: FittedBox(
                            clipBehavior: Clip.none,
                            child: AthleteProfileAvatar(
                              size: _headerAvatarSide,
                              initials: initials,
                              imageUrl: identity.photoUrl,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _face(String initials) {
    final badge = DecoratedBox(
      decoration: BoxDecoration(color: palette.badge, shape: BoxShape.circle),
      child: Center(
        child: Text(
          sanitizeUtf16(initials),
          textScaler: TextScaler.noScaling,
          style: AppTypography.soraRegular(
            fontSize: 33,
            color: palette.text,
            letterSpacing: -0.8,
          ),
        ),
      ),
    );
    final url = identity.photoUrl?.trim() ?? '';
    if (url.isEmpty) return badge;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, _) => badge,
        errorWidget: (_, _, _) => badge,
      ),
    );
  }
}

/// O rebaixo com o vulto e o anel, num quadro de [CredentialStage.discSide].
class CredentialDiscPainter extends CustomPainter {
  const CredentialDiscPainter({
    required this.palette,
    required this.ringWidth,
  });

  final CredentialPalette palette;
  final double ringWidth;

  static const double _faceRadius = CredentialDisc._faceSide / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // O anel do cabeçalho tem a borda de fora no limite do disco.
    final unit = size.width / 44;
    canvas
      ..drawCircle(
        center,
        20.5 * unit,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth * unit
          ..color = palette.ring,
      )
      ..drawCircle(
        center + const Offset(0, 1),
        _faceRadius,
        Paint()..color = palette.recessLip,
      );
    final face = Path()
      ..addOval(Rect.fromCircle(center: center, radius: _faceRadius));
    canvas
      ..drawPath(face, Paint()..color = palette.recess)
      ..save()
      ..clipPath(face)
      ..translate(center.dx - _faceRadius, center.dy - _faceRadius)
      ..drawPath(_silhouette, Paint()..color = palette.silhouette)
      ..drawPath(
        _recessShade,
        Paint()
          ..color = palette.recessShade
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      )
      ..restore();
  }

  /// Cabeça e ombros, num quadro de 90.
  static final Path _silhouette = Path()
    ..addOval(Rect.fromCircle(center: const Offset(45, 38), radius: 13))
    ..moveTo(20, 72.5)
    ..cubicTo(22, 61, 32, 56.5, 45, 56.5)
    ..cubicTo(58, 56.5, 68, 61, 70, 72.5)
    ..arcToPoint(const Offset(20, 72.5), radius: const Radius.circular(37))
    ..close();

  /// Tudo menos o rebaixo, deslocado: a sombra que cai dentro dele.
  static final Path _recessShade = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(const Rect.fromLTRB(-20, -20, 110, 110))
    ..addOval(Rect.fromCircle(center: const Offset(45, 48), radius: 45));

  @override
  bool shouldRepaint(CredentialDiscPainter old) =>
      old.palette != palette || old.ringWidth != ringWidth;
}
