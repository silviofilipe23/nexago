import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_back.dart';
import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import 'credential_atoms.dart';
import 'credential_look.dart';

/// Quanto cabe a cada um: até quatro numa linha; daí em diante, em linhas.
class CredentialParts extends StatelessWidget {
  const CredentialParts({
    super.key,
    required this.parts,
    required this.kind,
    required this.hasKit,
    required this.hasNotes,
  });

  final List<CredentialPart> parts;
  final CredentialKind kind;

  /// Com camisas em cima, a dupla fica mais baixa.
  final bool hasKit;
  final bool hasNotes;

  static const int _maxInRow = 4;
  static const double _gap = 4;

  static int rowsFor(int count) => (count / _maxInRow).ceil();

  /// Com camisas em cima.
  static double rowHeight({required bool isTeam}) => isTeam ? 92 : 60;

  double get _minHeight {
    if (kind == CredentialKind.team || hasKit) {
      return rowHeight(isTeam: kind == CredentialKind.team);
    }
    return hasNotes ? 142 : 176;
  }

  /// As linhas ficam o mais iguais possível: cinco são três e duas.
  List<List<CredentialPart>> get _rows {
    final each = (parts.length / rowsFor(parts.length)).ceil();
    return [
      for (var at = 0; at < parts.length; at += each)
        parts.sublist(at, math.min(at + each, parts.length)),
    ];
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Column(
      spacing: _gap,
      children: [
        for (final row in _rows)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: [
                for (final part in row)
                  Expanded(
                    child: _Part(
                      part: part,
                      isRow: hasKit && kind != CredentialKind.team,
                      isTeam: kind == CredentialKind.team,
                      hasKit: hasKit,
                      minHeight: _minHeight,
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Part extends StatelessWidget {
  const _Part({
    required this.part,
    required this.isRow,
    required this.isTeam,
    required this.hasKit,
    required this.minHeight,
  });

  final CredentialPart part;
  final bool isRow;
  final bool isTeam;
  final bool hasKit;
  final double minHeight;

  static const Color _pale = Color(0xFFC9C9D1);

  @override
  Widget build(BuildContext context) {
    final isGood = part.tone == CredentialTone.good;
    final avatar = CredentialAvatar(
      person: part.person,
      size: hasKit || isTeam ? 34 : 64,
      fill: [isGood ? Colors.white : _pale],
    );
    return Semantics(
      label: '${part.name}, ${part.status}',
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(horizontal: isTeam ? 4 : 8, vertical: 8),
        color: isGood ? CredentialLook.goodFill : CredentialLook.neutralFill,
        child: isRow
            ? Row(
                spacing: 8,
                children: [
                  avatar,
                  Expanded(child: _words()),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [avatar, _words()],
              ),
      ),
    );
  }

  Widget _words() {
    final align = isRow ? TextAlign.start : TextAlign.center;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isRow
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          part.name,
          // "Lugar aberto" quebra entre as palavras; um nome é cortado.
          maxLines: part.person == null ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: CredentialLook.sora(
            hasKit ? 14 : 16,
            color: CredentialLook.ink,
            spacing: -0.3,
            line: 18,
          ),
        ),
        Text(
          part.status,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: CredentialLook.sora(
            12,
            color: CredentialLook.inkTone(part.tone),
            spacing: -0.25,
            line: 16,
            hasFigures: true,
          ),
        ),
      ],
    );
  }
}
