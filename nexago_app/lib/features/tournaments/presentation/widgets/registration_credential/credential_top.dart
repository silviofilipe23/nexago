import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import '../../../domain/registration_credential/credential_models.dart';
import '../../../domain/registration_credential/credential_scene.dart';
import 'credential_atoms.dart';
import 'credential_dashed_border.dart';
import 'credential_icon.dart';
import 'credential_look.dart';

/// Botão redondo do alto da tela.
class CredentialGlassButton extends StatelessWidget {
  const CredentialGlassButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final CredentialGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final room = CredentialRoom.of(context);
    return CredentialPressable(
      label: label,
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: room.glass,
          border: Border.all(color: room.glassEdge),
        ),
        child: CredentialIcon(glyph, size: 22, color: room.text, stroke: 2),
      ),
    );
  }
}

/// A outra inscrição no mesmo torneio, pendurada no canto.
class CredentialMini extends StatelessWidget {
  const CredentialMini({
    super.key,
    required this.scene,
    required this.top,
    required this.onTap,
  });

  final CredentialScene scene;

  /// Onde começa o cartão; a fita desce do topo até ele.
  final double top;
  final VoidCallback onTap;

  static const double width = 72;
  static const double _height = 88;

  @override
  Widget build(BuildContext context) {
    final c = scene.credential;
    final color = CredentialLook.tone(scene.tone);
    final face = c.others.firstOrNull ?? c.me;
    return CredentialPressable(
      label: 'Ver ${c.categoryName}. ${scene.badge.text}',
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: top + _height,
        child: Stack(
          children: [
            Positioned(
              left: 32,
              top: 0,
              width: 8,
              height: top + 6,
              child: ColoredBox(color: color),
            ),
            Positioned(
              left: 0,
              top: top,
              width: width,
              height: _height,
              child: _card(face, color, c.categoryName),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(CredentialPerson? face, Color color, String category) =>
      Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: scene.isLaminated
              ? Border.all(color: const Color(0x4DFFFFFF), width: 1.5)
              : null,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B2A2E), Color(0xFF151517)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              offset: Offset(0, 10),
              blurRadius: 20,
            ),
          ],
        ),
        child: Stack(
          children: [
            if (!scene.isLaminated)
              Positioned.fill(
                child: CredentialDashedBorder(
                  color: color,
                  radius: 14,
                  width: 1.5,
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: 5,
              child: Center(
                child: Container(
                  width: 16,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CredentialLook.slot,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              top: 15,
              child: Column(
                children: [
                  CredentialAvatar(person: face, size: 34),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Text(
                      category.split(' ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: CredentialLook.sora(
                        12,
                        color: CredentialLook.text,
                        line: 15,
                      ).copyWith(fontSize: 12, height: 15 / 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
