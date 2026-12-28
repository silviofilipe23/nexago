import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';

/// Rostos do bilhete: um só ou a pilha do grupo, cada um com o selo do seu
/// estado. Grupo com mais de [maxFaces] mostra os primeiros e "+N".
///
/// Decorativo: os nomes e o estado estão no texto ao lado.
class TicketFaces extends StatelessWidget {
  const TicketFaces({
    super.key,
    required this.faces,
    required this.size,
    this.maxFaces = 4,
  });

  static const double _overlap = 5;

  final List<InviteFaceView> faces;
  final double size;
  final int maxFaces;

  @override
  Widget build(BuildContext context) {
    final fits = faces.length <= maxFaces;
    final shown = fits ? faces : faces.take(maxFaces - 1).toList();
    final count = fits ? shown.length : maxFaces;
    if (count == 0) return const SizedBox.shrink();
    final step = size - _overlap;
    return ExcludeSemantics(
      child: Padding(
        // Espaço do selo, que passa um pouco do disco.
        padding: const EdgeInsets.only(right: 2, bottom: 2),
        child: SizedBox(
          width: step * (count - 1) + size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            // O primeiro rosto fica por cima: pinta por último.
            children: [
              if (!fits)
                Positioned(
                  left: step * (count - 1),
                  child: _MoreFaces(
                    count: faces.length - shown.length,
                    size: size,
                  ),
                ),
              for (var i = shown.length - 1; i >= 0; i--)
                Positioned(
                  left: step * i,
                  child: _Face(face: shown[i], size: size, covered: i > 0),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.face, required this.size, required this.covered});

  final InviteFaceView face;
  final double size;

  /// Tem outro disco por cima da borda esquerda.
  final bool covered;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final declined = face.state == InviteFaceState.declined;
    final tint =
        face.isViewer ? colors.ticketViewerFace : TicketFaceTint.of(face.uid);
    final seal = TicketSeal.of(face.state);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TicketDisc(
          size: size,
          colors: declined
              ? [colors.ticketQuietFace, colors.ticketQuietFace]
              : tint,
          child: _FaceContent(
            face: face,
            size: size,
            covered: covered,
            ink: declined ? colors.ticketQuietFaceInk : TicketFaceTint.ink,
          ),
        ),
        if (seal != null)
          Positioned(
            right: -4,
            bottom: -4,
            child: _Seal(icon: seal.icon, fill: seal.fill, ink: seal.ink),
          ),
      ],
    );
  }
}

/// Disco com o anel da cor do papel, que separa um rosto do outro.
class TicketDisc extends StatelessWidget {
  const TicketDisc({
    super.key,
    required this.size,
    required this.colors,
    required this.child,
    this.ring = true,
  });

  static const double _ringWidth = 2.5;

  final double size;
  final List<Color> colors;
  final Widget child;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
          boxShadow: [
            if (ring)
              BoxShadow(
                color: context.themeColors.ticketBody,
                spreadRadius: _ringWidth,
              ),
          ],
        ),
        child: child,
      );
}

/// Texto dentro de um disco: não cresce com a escala, porque o disco também
/// não cresce.
class TicketDiscText extends StatelessWidget {
  const TicketDiscText(
    this.text, {
    super.key,
    required this.size,
    required this.color,
  });

  static const double _lineShare = 1.26;

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        textScaler: TextScaler.noScaling,
        style: ticketSora(
          size,
          size * _lineShare,
          FontWeight.w700,
          color,
          spacing: -0.3,
        ),
      );
}

class _FaceContent extends StatelessWidget {
  const _FaceContent({
    required this.face,
    required this.size,
    required this.covered,
    required this.ink,
  });

  static const double _initialShare = 0.41;
  static const double _viewerShare = 0.27;
  static const double _declinedPhoto = 0.4;

  final InviteFaceView face;
  final double size;
  final bool covered;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    if (face.isViewer) return _viewer();
    final initial = TicketDiscText(
      _initialOf(face.name),
      size: size * _initialShare,
      color: ink,
    );
    final url = face.photoUrl?.trim() ?? '';
    if (url.isEmpty) return initial;
    final declined = face.state == InviteFaceState.declined;
    return ClipOval(
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        opacity: AlwaysStoppedAnimation(declined ? _declinedPhoto : 1),
        // A inicial segura o lugar até a foto chegar, e se ela não chegar.
        frameBuilder: (_, photo, frame, _) =>
            frame == null ? Center(child: initial) : photo,
        errorBuilder: (_, _, _) => Center(child: initial),
      ),
    );
  }

  /// Coberto pelo vizinho e pelo selo, o "Você" vai para o canto livre.
  Widget _viewer() => Padding(
        padding: covered
            ? const EdgeInsets.only(left: 5, bottom: 7)
            : EdgeInsets.zero,
        child: TicketDiscText('Você', size: size * _viewerShare, color: ink),
      );

  static String _initialOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

/// "+3": quem não coube na pilha.
class _MoreFaces extends StatelessWidget {
  const _MoreFaces({required this.count, required this.size});

  static const double _textShare = 0.33;
  static const double _minText = 13;

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TicketDisc(
      size: size,
      colors: [colors.ticketQuietFace, colors.ticketQuietFace],
      child: Padding(
        // O vizinho cobre a borda esquerda.
        padding: const EdgeInsets.only(left: 3),
        child: TicketDiscText(
          '+$count',
          size: math.max(_minText, size * _textShare),
          color: colors.ticketQuietFaceInk,
        ),
      ),
    );
  }
}

class _Seal extends StatelessWidget {
  const _Seal({required this.icon, required this.fill, required this.ink});

  static const double _size = 17;
  static const double _ring = 2;

  final IconData icon;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
                color: context.themeColors.ticketBody, spreadRadius: _ring),
          ],
        ),
        child: Icon(icon, size: 12, color: ink),
      );
}
