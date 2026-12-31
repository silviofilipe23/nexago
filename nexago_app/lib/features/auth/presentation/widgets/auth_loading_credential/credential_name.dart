import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/credential_identity.dart';
import '../../../domain/credential_pose.dart';
import 'credential_palette.dart';

const double _largest = 52;
const double _smallest = 20;
const double _nameless = 38;
const double _maxWidth = 270;
const double _tracking = -0.035;

/// Tamanho da letra em que as linhas do nome cabem na peça: palavra longa
/// encolhe, não corta.
double credentialNameSizeOf(
  CredentialIdentity identity, {
  double largest = _largest,
  double nameless = _nameless,
  double maxWidth = _maxWidth,
}) {
  final wanted = identity.hasName ? largest : nameless;
  final widest = identity.nameLines
      .map((line) => credentialTextWidth(line, credentialNameStyle(wanted)))
      .fold<double>(0, math.max);
  if (widest <= maxWidth) return wanted;
  return math.max(_smallest, wanted * maxWidth / widest);
}

double credentialTextWidth(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

TextStyle credentialNameStyle(double size, [Color? color]) =>
    AppTypography.soraRegular(
      fontSize: size,
      color: color,
      letterSpacing: size * _tracking,
      height: CredentialNamePose.lineHeight,
    );

/// O nome grande da peça; na ida para a Início vira o "Oi, nome".
class CredentialName extends StatelessWidget {
  const CredentialName({
    super.key,
    required this.identity,
    required this.size,
    required this.pose,
    required this.palette,
  });

  /// A saudação do cabeçalho, com o espaço antes do nome.
  static const String greeting = 'Oi, ';

  final CredentialIdentity identity;
  final double size;
  final CredentialNamePose pose;
  final CredentialPalette palette;

  @override
  Widget build(BuildContext context) {
    final style = credentialNameStyle(size, palette.text);
    final lines = identity.nameLines;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (pose.greeting > 0)
          Positioned(
            left: -credentialTextWidth(greeting, style),
            top: 0,
            child: Opacity(
              opacity: pose.greeting,
              child: _line(greeting, style),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _line(lines.first, style),
            for (final line in lines.skip(1))
              Opacity(
                opacity: pose.lastName,
                child: _line(
                  line,
                  style.copyWith(
                    color: Color.lerp(
                      palette.text,
                      palette.textDim,
                      pose.lastNameDim,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _line(String text, TextStyle style) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth + 4),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          // A peça é arte de tamanho fixo; a frase inteira vai para o leitor de
          // tela e o texto de apoio, fora dela, acompanha a letra do aparelho.
          textScaler: TextScaler.noScaling,
          style: style,
        ),
      );
}
