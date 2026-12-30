import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import 'credential_look.dart';

/// O destaque da frente: o número gigante, a hora, o valor ou a frase.
class CredentialHeroBlock extends StatelessWidget {
  const CredentialHeroBlock({
    super.key,
    required this.hero,
    required this.shortage,
  });

  final CredentialHero hero;

  /// Quanto falta de altura na tela: sai do número, não do texto.
  final double shortage;

  @override
  Widget build(BuildContext context) => Semantics(
    label: hero.semantics,
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hero.over.isNotEmpty) ...[
          const SizedBox(height: 12),
          _line(hero.over, 18, 23, CredentialLook.text, spacing: -0.5),
        ],
        _Figure(hero: hero, shortage: shortage),
        if (hero.line.isNotEmpty)
          _line(hero.line, 17, 23, CredentialLook.text, spacing: -0.45),
        if (hero.support.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            hero.support,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: CredentialLook.sora(
              13,
              weight: FontWeight.w500,
              color: CredentialLook.support,
              spacing: -0.15,
              line: 18,
            ),
          ),
        ],
      ],
    ),
  );

  static Widget _line(
    String text,
    double px,
    double line,
    Color color, {
    required double spacing,
  }) => Text(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: CredentialLook.sora(px, color: color, spacing: spacing, line: line),
  );
}

/// Corpo, altura e respiro de cada tamanho de destaque.
typedef _Metrics = ({
  double px,
  double line,
  double spacing,
  double top,
  double bottom,
  double left,
  double sidePx,
  double sideGap,
});

class _Figure extends StatelessWidget {
  const _Figure({required this.hero, required this.shortage});

  final CredentialHero hero;
  final double shortage;

  static const double _minGiant = 64;

  _Metrics get _metrics => switch (hero.size) {
    CredentialHeroSize.giant => (
      px: 164,
      line: 128,
      spacing: -13,
      top: 6,
      bottom: 16,
      left: -7,
      sidePx: 25,
      sideGap: 19,
    ),
    CredentialHeroSize.money => (
      px: 142,
      line: 110,
      spacing: -11,
      top: 8,
      bottom: 16,
      left: 0,
      sidePx: 22,
      sideGap: 10,
    ),
    CredentialHeroSize.clock => (
      px: 86,
      line: 72,
      spacing: -4.5,
      top: 4,
      bottom: 14,
      left: -4,
      sidePx: 25,
      sideGap: 19,
    ),
    CredentialHeroSize.range => (
      px: 66,
      line: 58,
      spacing: -3.5,
      top: 4,
      bottom: 14,
      left: -4,
      sidePx: 22,
      sideGap: 10,
    ),
    CredentialHeroSize.phrase => (
      px: 46,
      line: 47,
      spacing: -2.6,
      top: 12,
      bottom: 12,
      left: -2,
      sidePx: 25,
      sideGap: 0,
    ),
  };

  double _scaleFor(_Metrics m) {
    final height = hero.size == CredentialHeroSize.phrase
        ? m.line * hero.big.split('\n').length
        : m.line;
    if (height <= _minGiant) return 1;
    return ((height - shortage).clamp(_minGiant, height)) / height;
  }

  @override
  Widget build(BuildContext context) {
    final m = _metrics;
    final scale = _scaleFor(m);
    final color = hero.isWarning ? CredentialLook.amber : CredentialLook.text;
    final isMoney = hero.size == CredentialHeroSize.money;
    Text side(String text, double px) => Text(
      text,
      textScaler: TextScaler.noScaling,
      style: _style(px, 30, -1, color),
    );
    return Padding(
      padding: EdgeInsets.only(top: m.top, bottom: m.bottom),
      child: Transform.translate(
        offset: Offset(m.left, 0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.bottomLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: isMoney
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            children: [
              if (hero.prefix.isNotEmpty) ...[
                side(hero.prefix, 26),
                const SizedBox(width: 5),
              ],
              // O destaque já é o maior texto da tela: não cresce mais.
              Text(
                hero.big,
                textScaler: TextScaler.noScaling,
                style: _style(
                  m.px * scale,
                  m.line * scale,
                  m.spacing * scale,
                  color,
                  hasFigures: hero.size != CredentialHeroSize.phrase,
                ),
              ),
              if (hero.suffix.isNotEmpty) ...[
                SizedBox(width: m.sideGap * scale),
                side(hero.suffix, m.sidePx),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Sem a correção do redutor geral do app, que aqui não atua.
  static TextStyle _style(
    double px,
    double line,
    double spacing,
    Color color, {
    bool hasFigures = false,
  }) => CredentialLook.sora(
    px,
    weight: FontWeight.w800,
    color: color,
    spacing: spacing,
    line: line,
    hasFigures: hasFigures,
  ).copyWith(fontSize: px, height: line / px);
}
