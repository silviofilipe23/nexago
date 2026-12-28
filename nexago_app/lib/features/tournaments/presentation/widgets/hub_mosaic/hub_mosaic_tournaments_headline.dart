import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_tournaments_view.dart';

/// Texto secundário sobre a foto.
const Color _onPhotoSoft = Color(0xFFDAD5D2);

/// "Torneios e ligas", maior que o cabeçalho das outras peças e sem ícone.
class HubMosaicTournamentsTitle extends StatelessWidget {
  const HubMosaicTournamentsTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Torneios e ligas',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: AppColors.white,
        letterSpacing: -0.4,
        height: 22 / 17,
      ),
    );
  }
}

/// O número de inscrições abertas (ou a frase, sem número) e o selo de jogos
/// ao vivo.
class HubMosaicTournamentsHeadline extends StatelessWidget {
  const HubMosaicTournamentsHeadline({super.key, required this.view});

  final HubMosaicTournamentsView view;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: view.hasOpen
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: _OpenCount(count: view.openCount),
                )
              : _HeadlineText(view.message, maxLines: 3),
        ),
        if (view.hasLive) ...[
          const SizedBox(width: 10),
          _LivePill(label: view.liveLabel),
        ],
      ],
    );
  }
}

class _OpenCount extends StatelessWidget {
  const _OpenCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _BigNumber(value: count, fontSize: 66),
        const SizedBox(width: 10),
        _HeadlineText(
          count == 1 ? 'inscrição\naberta' : 'inscrições\nabertas',
        ),
      ],
    );
  }
}

/// Densidade compacta: o número vai para a linha do título.
class HubMosaicTournamentsCompactHeader extends StatelessWidget {
  const HubMosaicTournamentsCompactHeader({super.key, required this.view});

  final HubMosaicTournamentsView view;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (view.hasOpen) ...[
          _BigNumber(value: view.openCount, fontSize: 44),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const HubMosaicTournamentsTitle(),
              _CompactSubtitle(view: view),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactSubtitle extends StatelessWidget {
  const _CompactSubtitle({required this.view});

  static const String _openText = 'com inscrições abertas';
  static const double _dotSize = 6;
  static const double _dotGap = 5;
  static const double _partsGap = 7;

  final HubMosaicTournamentsView view;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: _onPhotoSoft,
      letterSpacing: -0.2,
      height: 16 / 12,
    );
    if (!view.hasLive) {
      return _text(view.hasOpen ? _openText : view.message, style);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = _fullWidth(context, style) <= constraints.maxWidth;
        return Row(
          children: [
            // Quem cede é este texto; a contagem ao vivo nunca corta.
            if (view.hasOpen) ...[
              Flexible(child: _text(_openText, style)),
              const SizedBox(width: _partsGap),
            ],
            const _LiveDot(size: _dotSize, halo: 0),
            const SizedBox(width: _dotGap),
            _text(
              fits ? view.liveLabel : view.liveLabelShort,
              style.copyWith(color: AppColors.white),
            ),
          ],
        );
      },
    );
  }

  Widget _text(String text, TextStyle style) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );

  /// Largura da linha com a contagem por extenso.
  double _fullWidth(BuildContext context, TextStyle style) {
    double measure(String text) => TextPainter.computeWidth(
          text: TextSpan(
            text: text,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        ).ceilToDouble();

    final open = view.hasOpen ? measure(_openText) + _partsGap : 0;
    return open + _dotSize + _dotGap + measure(view.liveLabel);
  }
}

class _BigNumber extends StatelessWidget {
  const _BigNumber({required this.value, required this.fontSize});

  final int value;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$value',
      maxLines: 1,
      style: AppTypography.mono(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: AppColors.white,
        letterSpacing: -fontSize * 0.06,
        height: 0.76,
      ).copyWith(leadingDistribution: TextLeadingDistribution.even),
    );
  }
}

class _HeadlineText extends StatelessWidget {
  const _HeadlineText(this.text, {this.maxLines = 2});

  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.white,
        letterSpacing: -0.2,
        height: 17 / 14,
      ),
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
      decoration: BoxDecoration(
        color: const Color(0xD1140807),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.live.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _LiveDot(size: 8, halo: 3),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.white,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Parado de propósito: um pulso sem fim gastaria bateria numa tela que fica
/// aberta.
class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.size, required this.halo});

  final double size;
  final double halo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size + 2 * halo,
      height: size + 2 * halo,
      padding: EdgeInsets.all(halo),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.live.withValues(alpha: 0.4),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.live,
        ),
      ),
    );
  }
}
