import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/presentation/widgets/athlete_home/athlete_home_tour.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import 'credential_layout.dart';
import 'credential_name.dart';

/// O cabeçalho da Início (`AthleteHomeTopBar`) onde o disco e o nome pousam.
@immutable
class CredentialHomeLanding {
  const CredentialHomeLanding._({required this.target, required this.covered});

  final CredentialHomeTarget target;

  /// O avatar e a saudação de verdade, em coordenadas da tela: ficam cobertos
  /// até os da credencial chegarem, para nada aparecer em dobro.
  final Rect covered;

  static const double _ringSide = 48;
  static const double _ringToName = 12;
  static const double _greetingSize = 22;
  static const double _greetingTracking = -0.3;

  /// A seta depois do nome.
  static const double _arrowWidth = 24;

  static const double _sideInset = 16;
  static const double _headerToCard = 9;
  static const double _cardHeight = 440;

  /// `null` enquanto a Início não estiver montada.
  static CredentialHomeLanding? find(
    BuildContext context,
    CredentialLayout layout,
    CredentialIdentity identity,
  ) {
    final avatar = AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.account);
    if (avatar == null) return null;
    final ring = Rect.fromCenter(
      center: avatar.center,
      width: _ringSide,
      height: _ringSide,
    );
    final size = MediaQuery.textScalerOf(context).scale(_greetingSize);
    final style = AppTypography.soraRegular(
      fontSize: size,
      letterSpacing: _greetingTracking,
    );
    final textLeft = ring.right + _ringToName;
    final nameLeft =
        textLeft + credentialTextWidth(CredentialName.greeting, style);
    final nameWidth = credentialTextWidth(identity.nameLines.first, style);
    final screen = MediaQuery.sizeOf(context);
    final cardTop = ring.bottom + _headerToCard;
    return CredentialHomeLanding._(
      target: CredentialHomeTarget(
        avatarRing: layout.rectToStage(ring),
        name: layout.toStage(Offset(nameLeft, ring.center.dy)),
        nameSize: size / layout.scale,
        card: layout.rectToStage(
          Rect.fromLTWH(
            ring.left,
            cardTop,
            screen.width - 2 * _sideInset,
            math.min(_cardHeight, screen.height - cardTop),
          ),
        ),
      ),
      covered: Rect.fromLTRB(
        ring.left,
        ring.top,
        nameLeft + nameWidth + _arrowWidth,
        ring.bottom,
      ),
    );
  }
}
