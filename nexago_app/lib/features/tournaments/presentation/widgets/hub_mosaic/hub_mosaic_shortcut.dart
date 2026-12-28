import 'package:flutter/material.dart';

/// Um atalho do menu que a peça abre no toque longo (ou no "⋯").
///
/// CONTRATO: só entra atalho que leva a um destino ou filtro que o app já
/// tem. Peça com menos de dois atalhos reais não ganha menu.
@immutable
class HubMosaicShortcut {
  const HubMosaicShortcut({
    required this.label,
    required this.icon,
    required this.onTap,
    this.value,
    this.valueColor,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  /// Dado curto à direita da linha ("4", "#12", "2 jogos"). Sem dado, some.
  final String? value;
  final Color? valueColor;

  /// Como o leitor de tela anuncia a linha.
  String get semanticsLabel => value == null ? label : '$label, $value';
}
