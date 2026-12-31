import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_scene.dart';
import '../registration_spot/spot_photo.dart';
import '../tournament_cover_image.dart';
import 'credential_atoms.dart';
import 'credential_dashed_border.dart';
import 'credential_front_parts.dart';
import 'credential_hero_block.dart';
import 'credential_look.dart';

/// A frente: a capa do torneio, o estado e o destaque. Tocar vira.
class CredentialFrontFace extends StatelessWidget {
  const CredentialFrontFace({
    super.key,
    required this.scene,
    required this.cover,
    required this.glare,
    required this.onFlip,
  });

  final CredentialScene scene;
  final SpotCover cover;
  final ValueListenable<double> glare;
  final VoidCallback onFlip;

  /// Altura em que o desenho cabe inteiro, com o texto no tamanho normal.
  static const double _comfortable = 510;

  /// Quanto cresce o que é texto, por unidade de fonte aumentada.
  static const double _textBulk = 190;

  static const double _stripInset = 14;
  static const double _bodyBottom = 84;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final bulk =
          (MediaQuery.textScalerOf(context).scale(100) / 100 - 0.9) * _textBulk;
      final shortage = (_comfortable + bulk - box.maxHeight).clamp(0.0, 200.0);
      return Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Frente da credencial',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onFlip,
          child: Stack(
            children: [
              Positioned.fill(
                child: _Card(scene: scene, cover: cover),
              ),
              const Positioned(left: 121, top: 13, child: CredentialSlot()),
              Positioned(
                left: CredentialLook.frontInset,
                right: CredentialLook.frontInset,
                top: 42,
                bottom: _bodyBottom,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CredentialHeading(scene: scene),
                    const SizedBox(height: 12),
                    Expanded(child: _body(shortage)),
                  ],
                ),
              ),
              Positioned(
                left: _stripInset,
                right: _stripInset,
                bottom: _stripInset,
                child: CredentialStripButton(strip: scene.strip, onTap: onFlip),
              ),
              Positioned.fill(child: _plastic(context)),
            ],
          ),
        ),
      );
    },
  );

  Widget _body(double shortage) => Align(
    alignment: Alignment.bottomLeft,
    // Rede de segurança: com fonte muito grande encolhe em vez de estourar.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: SizedBox(
        width: CredentialLook.front.width - CredentialLook.frontInset * 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CredentialBadgeChip(badge: scene.badge),
            CredentialHeroBlock(hero: scene.hero, shortage: shortage),
            CredentialPeopleRow(scene: scene),
          ],
        ),
      ),
    ),
  );

  Widget _plastic(BuildContext context) => IgnorePointer(
    child: scene.isLaminated
        ? ClipRRect(
            borderRadius: BorderRadius.circular(CredentialLook.frontRadius),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CredentialLook.frontRadius),
                border: Border.all(color: const Color(0x8CFFFFFF), width: 1.5),
              ),
              child: CredentialGlare(
                position: glare,
                colors: _sheen,
                stops: _sheenStops,
              ),
            ),
          )
        : Padding(
            padding: const EdgeInsets.all(3),
            child: CredentialDashedBorder(
              color: CredentialLook.tone(scene.tone),
              radius: 27,
            ),
          ),
  );

  static const List<Color> _sheen = [
    Color(0x00FFFFFF),
    Color(0x21FFFFFF),
    Color(0x0DFFFFFF),
    Color(0x1AB4E1FF),
    Color(0x14FFCDA0),
    Color(0x00FFFFFF),
  ];
  static const List<double> _sheenStops = [.435, .484, .516, .532, .554, .586];
}

/// O corpo da credencial: o aro e, dentro dele, a capa que escurece.
class _Card extends StatelessWidget {
  const _Card({required this.scene, required this.cover});

  final CredentialScene scene;
  final SpotCover cover;

  static const double _coverHeight = 432;
  static const int _cacheWidth = 900;

  static const List<Color> _rim = [
    Color(0xFF7C7C86),
    Color(0xFF3B3B42),
    Color(0xFF2A2A2F),
    Color(0xFF6A6A74),
  ];
  static const Color _bareRim = Color(0xFF0E0E10);

  /// Preto e branco, e mais escuro: não há vaga, ou não há torneio.
  static const List<double> _faded = [
    .128, .429, .043, 0, 0, //
    .128, .429, .043, 0, 0, //
    .128, .429, .043, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    Widget art = TournamentCoverImage(
      coverUrl: cover.url,
      sport: cover.sport,
      memCacheWidth: _cacheWidth,
      artAlignment: Alignment.centerRight,
      placeholder: (_) => const _Dusk(),
    );
    if (scene.isFaded) {
      art = ColorFiltered(
        colorFilter: const ColorFilter.matrix(_faded),
        child: art,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CredentialLook.frontRadius),
        boxShadow: [
          BoxShadow(
            color: CredentialRoom.of(context).shadow,
            offset: const Offset(0, 26),
            blurRadius: 50,
          ),
        ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .3, .7, 1],
          colors: scene.isLaminated ? _rim : List.filled(4, _bareRim),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(CredentialLook.rim),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            CredentialLook.frontRadius - CredentialLook.rim,
          ),
          child: ColoredBox(
            color: const Color(0xFF131316),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: _coverHeight,
                  child: ExcludeSemantics(child: art),
                ),
                const Positioned.fill(child: _Scrim()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Scrim extends StatelessWidget {
  const _Scrim();

  static const List<double> _at = [0, 78, 128, 250, 350, 566];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Proporcional: o texto sobe junto quando a credencial é mais baixa.
          stops: [for (final y in _at) y / _at.last],
          colors: const [
            Color(0xD6080809),
            Color(0x99080809),
            Color(0x1F080809),
            Color(0xB80A0A0C),
            Color(0xFF0E0E10),
            Color(0xFF131316),
          ],
        ),
      ),
    ),
  );
}

/// Um fim de tarde, quando não há capa nem arte.
class _Dusk extends StatelessWidget {
  const _Dusk();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, .55, 1],
        colors: [Color(0xFFB4521C), Color(0xFF5A2A12), Color(0xFF0D0D0F)],
      ),
    ),
  );
}
