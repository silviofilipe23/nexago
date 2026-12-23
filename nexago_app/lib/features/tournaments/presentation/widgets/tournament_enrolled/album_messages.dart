import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'album_palette.dart';

/// Recado no lugar da grade, no centro do espaço que receber. Sem o laranja do
/// `AppEmptyView`: nesta tela ele é só do botão do polegar.
class AlbumMessage extends StatelessWidget {
  const AlbumMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  static const double _maxWidth = 320;

  /// Mais estreito que o texto: o título quebra sem deixar palavra sozinha.
  static const double _titleMaxWidth = 260;
  static const double _discSize = 72;
  static const double _iconSize = 30;

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return Center(
      // Rola só quando a fonte grande não deixa caber.
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _discSize,
                height: _discSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.disc,
                ),
                child: Icon(icon, size: _iconSize, color: palette.inkSoft),
              ),
              const SizedBox(height: AppSpacing.xl),
              Semantics(
                header: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _titleMaxWidth),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTypography.soraRegular(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: palette.ink,
                      height: 28 / 20,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: palette.inkSoft,
                  height: 22 / 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O organizador não está exibindo as inscrições.
class AlbumRosterHiddenMessage extends StatelessWidget {
  const AlbumRosterHiddenMessage({super.key});

  @override
  Widget build(BuildContext context) => const AlbumMessage(
    icon: Icons.visibility_off_outlined,
    title: 'O organizador ainda não abriu a lista',
    message: 'As equipes inscritas aparecem aqui quando a lista for aberta.',
  );
}

/// O torneio ainda não tem categoria.
class AlbumNoCategoriesMessage extends StatelessWidget {
  const AlbumNoCategoriesMessage({super.key});

  @override
  Widget build(BuildContext context) => const AlbumMessage(
    icon: Icons.groups_outlined,
    title: 'Ainda não há categorias',
    message: 'As equipes aparecem aqui quando o organizador criar a primeira.',
  );
}
