import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_avatars.dart';
import 'album_palette.dart';
import 'album_pressable.dart';

/// Um atleta de pé: disco, nome e as linhas de apoio. Usado no bloco aberto, na
/// visão "Atletas" e na busca. Sem uid não há perfil, então não é botão.
class AlbumPersonCell extends StatelessWidget {
  const AlbumPersonCell({
    super.key,
    required this.person,
    required this.discSize,
    required this.onOpenPerson,
    this.showsWhere = false,
    this.invertsViewer = false,
    this.nameWeight = FontWeight.w600,
    this.padding = EdgeInsets.zero,
  });

  final EnrolledAlbumPerson person;
  final double discSize;
  final ValueChanged<String> onOpenPerson;

  /// Busca: "Em 3 categorias" no lugar de nível e cidade.
  final bool showsWhere;

  /// Disco claro para quem olha.
  final bool invertsViewer;
  final FontWeight nameWeight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final level = showsWhere ? person.whereLine : person.levelLabel;
    final city = showsWhere ? null : person.city;
    return AlbumPressable(
      semanticLabel: person.semanticLabel,
      onTap: person.uid.isEmpty ? null : () => onOpenPerson(person.uid),
      child: Padding(
        padding: padding,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AlbumDisc(
                person: person,
                size: discSize,
                inverted: invertsViewer && person.isViewer,
              ),
              const SizedBox(height: 10),
              Text(
                person.name,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: nameWeight,
                  color: palette.ink,
                  height: 19 / 15,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              if (level != null) _support(level, palette.inkSoft),
              if (city != null) _support(city, palette.inkMuted),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _support(String text, Color color) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: color,
      height: 18 / 13,
    ),
  );
}
