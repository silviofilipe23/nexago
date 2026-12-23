import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import 'album_palette.dart';

/// Um rosto: foto redonda ou iniciais. Decorativo, fora da leitura de tela.
///
/// Três usos: normal; [inverted], para quem olha se achar na visão "Atletas";
/// e [AlbumDisc.empty], o lugar vago de um bloco tracejado.
class AlbumDisc extends StatelessWidget {
  const AlbumDisc({
    super.key,
    required EnrolledAlbumPerson this.person,
    required this.size,
    this.inverted = false,
    this.ringColor,
  });

  const AlbumDisc.empty({super.key, required this.size, this.ringColor})
    : person = null,
      inverted = false;

  /// Maior disco da tela. A foto é sempre pedida ao cache neste tamanho, para
  /// não recarregar quando o bloco abre e o rosto cresce.
  static const double maxSize = 88;
  static const double _ringWidth = 3;
  static const double _initialsFactor = 0.325;
  static const double _initialsPadding = 0.12;

  final EnrolledAlbumPerson? person;
  final double size;
  final bool inverted;

  /// Anel de respiro na cor do bloco, por fora de [size]; separa discos
  /// sobrepostos. Nulo quando o disco está sozinho.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    final person = this.person;
    final ring = ringColor;
    final fill = switch (person) {
      null => palette.slotDisc,
      _ when inverted => palette.viewerDisc,
      _ => palette.disc,
    };
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          boxShadow: ring == null
              ? null
              : [BoxShadow(color: ring, spreadRadius: _ringWidth)],
        ),
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.discBorder),
        ),
        child: person == null
            ? null
            : _face(
                context,
                person,
                inverted ? palette.viewerDiscInk : palette.ink,
              ),
      ),
    );
  }

  Widget _face(BuildContext context, EnrolledAlbumPerson person, Color ink) {
    final initials = Center(
      child: Padding(
        padding: EdgeInsets.all(size * _initialsPadding),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            person.initials,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: size * _initialsFactor,
              color: ink,
              height: 1.2,
              letterSpacing: -0.4,
            ).copyWith(leadingDistribution: TextLeadingDistribution.even),
          ),
        ),
      ),
    );
    final url = person.photoUrl?.trim() ?? '';
    if (url.isEmpty) return initials;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: (maxSize * MediaQuery.devicePixelRatioOf(context))
            .round(),
        placeholder: (_, __) => initials,
        errorWidget: (_, __, ___) => initials,
      ),
    );
  }
}

/// Os rostos de uma inscrição, no arranjo do tamanho da equipe: um grande, a
/// dupla e o trio sobrepostos, 2 × 2 no quarteto, duas fileiras com cinco ou
/// seis. Mostra até [maxShown].
///
/// [compact] põe todos numa fila só, na altura fixa do bloco da busca.
/// Encolhe por igual se o espaço for menor.
class AlbumCrowd extends StatelessWidget {
  const AlbumCrowd({
    super.key,
    required List<EnrolledAlbumPerson> this.members,
    required this.ringColor,
    this.compact = false,
  }) : _emptyCount = 0;

  /// Lugares vagos de uma inscrição de [teamSize] atletas.
  const AlbumCrowd.empty({
    super.key,
    required int teamSize,
    required this.ringColor,
  }) : members = null,
       _emptyCount = teamSize,
       compact = false;

  static const int maxShown = 6;
  static const double compactHeight = 64;

  final List<EnrolledAlbumPerson>? members;
  final int _emptyCount;

  /// Cor do que está atrás: o bloco, ou o fundo da tela na vaga.
  final Color ringColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final members = this.members;
    final count = math.min(members?.length ?? _emptyCount, maxShown);
    if (count == 0) return const SizedBox.shrink();
    final spec = _CrowdSpec.of(count, compact: compact);

    final crowd = SizedBox.fromSize(
      size: spec.boundsOf(count),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned.fromRect(
              rect: spec.offsetOf(i, count) & Size.square(spec.size),
              child: members == null
                  ? AlbumDisc.empty(size: spec.size, ringColor: ringColor)
                  : AlbumDisc(
                      person: members[i],
                      size: spec.size,
                      ringColor: ringColor,
                    ),
            ),
        ],
      ),
    );
    return SizedBox(
      height: compact ? compactHeight : null,
      child: FittedBox(fit: BoxFit.scaleDown, child: crowd),
    );
  }
}

/// Diâmetro, passo entre um disco e o próximo e quantos por fileira.
class _CrowdSpec {
  const _CrowdSpec(this.size, {this.step = 0, this.perRow = 1});

  factory _CrowdSpec.of(int count, {required bool compact}) => compact
      ? switch (count) {
          1 => const _CrowdSpec(64),
          2 => const _CrowdSpec(64, step: 58, perRow: 2),
          3 => const _CrowdSpec(52, step: 44, perRow: 3),
          4 => const _CrowdSpec(42, step: 35, perRow: 4),
          _ => const _CrowdSpec(36, step: 27, perRow: maxPerCompactRow),
        }
      : switch (count) {
          1 => const _CrowdSpec(88),
          2 => const _CrowdSpec(64, step: 58, perRow: 2),
          3 => const _CrowdSpec(56, step: 42, perRow: 3),
          4 => const _CrowdSpec(48, step: 52, perRow: 2),
          _ => const _CrowdSpec(44, step: 48, perRow: 3),
        };

  static const int maxPerCompactRow = AlbumCrowd.maxShown;

  /// O 2 × 2 respira um pouco em cima e embaixo.
  static const double _gridPadding = 2;

  final double size;
  final double step;
  final int perRow;

  int _rows(int count) => (count / perRow).ceil();
  double _padding(int count) => _rows(count) > 1 ? _gridPadding : 0;
  double _rowWidth(int inRow) => size + (inRow - 1) * step;

  Size boundsOf(int count) => Size(
    _rowWidth(math.min(count, perRow)),
    size + (_rows(count) - 1) * step + 2 * _padding(count),
  );

  Offset offsetOf(int index, int count) {
    final row = index ~/ perRow;
    final inRow = math.min(perRow, count - row * perRow);
    final centering = (boundsOf(count).width - _rowWidth(inRow)) / 2;
    return Offset(
      centering + (index % perRow) * step,
      _padding(count) + row * step,
    );
  }
}
