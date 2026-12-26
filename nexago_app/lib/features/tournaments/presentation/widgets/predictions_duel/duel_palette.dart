import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Cores de uma quadra do Duelo: a areia comum ou a dourada da final.
@immutable
class DuelCourtTones {
  const DuelCourtTones({
    required this.far,
    required this.near,
    required this.dimmed,
    required this.face,
    required this.preview,
    required this.tape,
  });

  /// Lado do fundo (A) e lado da frente (B), sem palpite.
  final Color far;
  final Color near;

  /// O lado em que eu não fui.
  final Color dimmed;

  /// A espessura da quadra, embaixo.
  final Color face;

  /// O lado sobre o qual a bola está sendo puxada.
  final Color preview;

  /// A fita da rede.
  final Color tape;
}

/// Cores da seção "Meus palpites" (visual "Duelo"). Fixas: a tela de Palpites
/// vive sobre a foto escura nos dois temas. Superfícies, tintas e folhas vêm
/// de `RankingPalette`, para as duas seções serem a mesma família.
abstract final class DuelPalette {
  static const DuelCourtTones sand = DuelCourtTones(
    far: Color(0xFF5C4A3A),
    near: Color(0xFF6D5743),
    dimmed: Color(0xFF2E261F),
    face: Color(0xFF3A2D21),
    preview: Color(0xFF8A5C3C),
    tape: AppColors.onSurface,
  );

  static const DuelCourtTones gold = DuelCourtTones(
    far: Color(0xFFD9A93F),
    near: Color(0xFFE9BB4E),
    dimmed: Color(0xFF4A3A17),
    face: Color(0xFFB5852A),
    preview: Color(0xFFEE9334),
    tape: Color(0xFFFFF3CF),
  );

  /// O lado em que fui, e a tinta sobre ele.
  static const Color pick = AppColors.brand;
  static const Color onPick = AppColors.canvas;

  /// Jogo ao vivo: ponto, segmento e etiqueta. O vermelho do app, não o
  /// âmbar de `RankingPalette.live`.
  static const Color live = AppColors.live;

  /// Texto e contornos da final.
  static const Color finalInk = Color(0xFFF2C14E);

  /// Nome do lado em que não fui, em jogo aberto.
  static const Color dimmedInk = Color(0xFFCFC6BC);

  /// Linhas da quadra.
  static const Color line = Color(0x8CF5F5F7);

  /// Disco de atleta e o aro dele, com e sem destaque.
  static const Color disc = Color(0xFF1B1B1F);
  static const Color discRing = Color(0xD9F5F5F7);
  static const Color discRingDimmed = Color(0x47F5F5F7);

  /// Segmento da fila sem palpite.
  static const Color segmentTrack = Color(0x42F5F5F7);

  /// Conferido errado e conferido sem palpite, no traço dos resultados.
  static const Color missMark = Color(0xFF5A5A64);
  static const Color noPickMark = Color(0xFF2A2A30);

  /// Barra da torcida, o lado em que não fui.
  static const Color crowdOther = Color(0xFF4A4A54);
}
