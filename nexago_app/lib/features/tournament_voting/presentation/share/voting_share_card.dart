import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../tournaments/presentation/team_profile/share/team_share_card_atoms.dart';
import '../../domain/voting_share.dart';

/// Arte do destaque para compartilhar (canvas R3): torneio · ano, a estrela
/// (ou a foto do vencedor único), o prêmio, o(s) nome(s), a categoria, "Eleito
/// por votação" e a marca. Base 360 de largura — 640 no Stories, 450 no Feed —
/// capturada em 3× por `captureBookingStoryPng`. Fundo fixo escuro, como os
/// outros cards do app.
class VotingShareCard extends StatelessWidget {
  const VotingShareCard({
    super.key,
    required this.data,
    this.format = VotingShareFormat.story,
  });

  /// Chave da caixa da arte (testes medem o tamanho por ela).
  static const cardKey = Key('voting-share-card');

  final VotingShareCardData data;
  final VotingShareFormat format;

  @override
  Widget build(BuildContext context) {
    final m = format == VotingShareFormat.feed ? _Metrics.feed : _Metrics.story;

    return MediaQuery.withNoTextScaling(
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox.fromSize(
          key: cardKey,
          size: format.size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _Palette.bg,
              border: Border.all(color: _Palette.gold.withValues(alpha: 0.5)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: _Palette.topBar,
                  child: ColoredBox(color: AppColors.brand),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(m.side, m.top, m.side, m.bottom),
                  child: _Content(data: data, metrics: m),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.data, required this.metrics});

  final VotingShareCardData data;
  final _Metrics metrics;

  @override
  Widget build(BuildContext context) {
    final m = metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.kicker.isNotEmpty)
          Text(
            data.kicker.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TeamShareTokens.label(m.kicker, color: _Palette.mute),
          ),
        const Spacer(),
        Center(child: _Emblem(photoUrl: data.photoUrl, size: m.emblem)),
        SizedBox(height: m.gap),
        Text(
          data.awardLabel.toUpperCase(),
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TeamShareTokens.label(m.award, color: _Palette.gold),
        ),
        SizedBox(height: m.gap),
        TeamShareFitText(
          spans: [TextSpan(text: data.namesText)],
          style: TeamShareTokens.display(m.names.first, height: 1.1),
          sizes: m.names,
          maxLines: data.names.length > 1 ? 3 : 2,
          textAlign: TextAlign.center,
        ),
        if (data.categoryName.isNotEmpty) ...[
          SizedBox(height: m.gap),
          Text(
            data.categoryName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: m.category,
              fontWeight: FontWeight.w500,
              height: 1.2,
              color: _Palette.mute,
            ),
          ),
        ],
        SizedBox(height: m.gap),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tag(label: 'Eleito por votação', size: m.tag),
            if (data.sharedPrize) _Tag(label: 'Prêmio dividido', size: m.tag),
          ],
        ),
        const Spacer(),
        Center(
          child: SizedBox(
            height: m.wordmark,
            child: const FittedBox(child: TeamShareWordmark()),
          ),
        ),
      ],
    );
  }
}

/// Estrela dourada; com a foto do vencedor, a foto no aro dourado e a
/// estrela no canto. Foto sem carregar = estrela (a captura espera a foto).
class _Emblem extends StatelessWidget {
  const _Emblem({required this.photoUrl, required this.size});

  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final star = _StarDisc(size: size);
    if (photoUrl == null) return star;
    final badge = size * 0.36;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _Palette.gold, width: 2),
            ),
            child: ClipOval(
              child: TeamSharePhoto(url: photoUrl, fallback: star),
            ),
          ),
          Positioned(
            right: -badge * 0.1,
            bottom: -badge * 0.1,
            child: _StarDisc(size: badge, solid: true),
          ),
        ],
      ),
    );
  }
}

class _StarDisc extends StatelessWidget {
  const _StarDisc({required this.size, this.solid = false});

  final double size;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid ? _Palette.gold : _Palette.gold.withValues(alpha: 0.16),
        border: Border.all(
          color: solid ? _Palette.bg : _Palette.gold.withValues(alpha: 0.5),
          width: solid ? 2 : 1,
        ),
      ),
      child: Icon(
        Icons.star_rounded,
        size: size * 0.53,
        color: solid ? _Palette.bg : _Palette.gold,
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.size});

  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: size * 0.9, vertical: size / 3),
      decoration: BoxDecoration(
        color: _Palette.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _Palette.gold.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppTypography.mono(
          fontSize: size,
          fontWeight: FontWeight.w600,
          letterSpacing: size * 0.04,
          color: _Palette.gold,
        ),
      ),
    );
  }
}

/// Medidas do canvas (270×480) na base 360: Stories e Feed.
class _Metrics {
  const _Metrics({
    required this.side,
    required this.top,
    required this.bottom,
    required this.kicker,
    required this.emblem,
    required this.award,
    required this.names,
    required this.category,
    required this.tag,
    required this.gap,
    required this.wordmark,
  });

  final double side;
  final double top;
  final double bottom;
  final double kicker;
  final double emblem;
  final double award;

  /// Tamanhos do nome, do maior ao menor (encolhe até caber).
  final List<double> names;
  final double category;
  final double tag;
  final double gap;
  final double wordmark;

  static const story = _Metrics(
    side: 24,
    top: 40,
    bottom: 30,
    kicker: 11,
    emblem: 96,
    award: 13,
    names: [40, 34, 28, 24],
    category: 16,
    tag: 12,
    gap: 13,
    wordmark: 27,
  );

  static const feed = _Metrics(
    side: 24,
    top: 28,
    bottom: 22,
    kicker: 10,
    emblem: 72,
    award: 11.5,
    names: [32, 28, 24, 20],
    category: 14,
    tag: 11,
    gap: 9,
    wordmark: 23,
  );
}

abstract final class _Palette {
  static const bg = Color(0xFF0B0B0C);
  static const gold = Color(0xFFFFC94A);
  static const mute = Color(0x9EF4F4F5);
  static const topBar = 10.0;
}
