import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../../../domain/class_directory_logic.dart';
import '../class_directory_widgets.dart';
import '../imersiva/class_look.dart';
import 'palco_glyph.dart';
import 'palco_look.dart';

const double _side = 16;
const double _mark = 44;
const double _gap = PalcoMarked.gap;

/// Onde fica (um ou vários locais) e a linha do WhatsApp.
class PalcoPlaces extends StatelessWidget {
  const PalcoPlaces({
    super.key,
    required this.detail,
    required this.tone,
    required this.onContact,
  });

  final ClassProviderDetail detail;
  final ClassOriginTone tone;

  /// `null` sem telefone publicado: a linha não aparece.
  final VoidCallback? onContact;

  @override
  Widget build(BuildContext context) {
    final contact = onContact;
    final places = detail.places;
    if (places.isEmpty && contact == null) return const SizedBox.shrink();
    final rows = [
      for (final place in places)
        _PlaceRow(
          place: place,
          // Com vários locais a marca não diz qual é qual.
          mark: places.length == 1
              ? _BrandMark(detail: detail, tone: tone)
              : const _PinMark(),
        ),
      if (contact != null) _ContactRow(detail: detail, onTap: contact),
    ];

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Onde fica e contato',
      child: PalcoPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const _Line(),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        margin: const EdgeInsets.only(left: _side + _mark + _gap, right: _side),
        color: PalcoLook.divider(context.themeColors),
      );
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.mark});

  final DirectoryPlace place;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final km = place.distanceKm;
    final distance = km == null ? '' : directoryDistance(km);
    final notes = [place.address, place.notes].where((s) => s.isNotEmpty);
    return Semantics(
      container: true,
      label: [
        '${place.name}${distance.isEmpty ? '' : ', a $distance'}',
        ...notes,
      ].join('. '),
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 14),
        child: PalcoMarked(
          mark: mark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _title(colors, distance),
              if (notes.isNotEmpty) const SizedBox(height: 2),
              for (final note in notes)
                Text(
                  note,
                  style: SumulaType.sora(
                    12,
                    line: 17,
                    color: PalcoLook.quiet(colors),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Nome e distância; esta desce quando os dois não cabem na linha.
  Widget _title(AppThemeColors colors, String distance) {
    final name = Text(
      place.name,
      style: SumulaType.sora(
        14.5,
        line: 20,
        weight: FontWeight.w700,
        spacing: -0.3,
        color: colors.onSurface,
      ),
    );
    if (distance.isEmpty) return name;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      children: [
        name,
        Text(
          distance,
          style: SumulaType.sora(
            13,
            line: 20,
            weight: FontWeight.w600,
            spacing: -0.3,
            color: colors.onSurface,
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.detail, required this.onTap});

  final ClassProviderDetail detail;
  final VoidCallback onTap;

  static const String _channel = 'WhatsApp';

  String get _title => 'Fale com ${detail.isCenter ? 'o centro' : 'a arena'}';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SumulaPressable(
      key: const Key('class-provider-whatsapp'),
      label: '$_title pelo $_channel',
      radius: PalcoLook.cardRadius,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: _mark,
              child: Center(
                child: PalcoIcon(
                  PalcoGlyph.chat,
                  size: 22,
                  stroke: 2,
                  color: colors.onSurface,
                ),
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(child: _texts(colors)),
            const SizedBox(width: 8),
            PalcoIcon(
              PalcoGlyph.chevron,
              size: 18,
              color: PalcoLook.quiet(colors),
            ),
          ],
        ),
      ),
    );
  }

  /// Título e canal nas pontas; com fonte grande, um embaixo do outro.
  Widget _texts(AppThemeColors colors) {
    final title = TextSpan(
      text: _title,
      style: SumulaType.sora(
        14.5,
        line: 20,
        weight: FontWeight.w700,
        spacing: -0.3,
        color: colors.onSurface,
      ),
    );
    final channel = TextSpan(
      text: _channel,
      style: SumulaType.sora(12, line: 17, color: PalcoLook.quiet(colors)),
    );
    final texts = [Text.rich(title), Text.rich(channel)];
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = sumulaTextWidth(context, title) +
            _gap +
            sumulaTextWidth(context, channel);
        return needed <= constraints.maxWidth
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: texts,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: texts,
              );
      },
    );
  }
}

/// Marca do local: o logo, ou as iniciais na cor cheia da origem.
class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.detail, required this.tone});

  final ClassProviderDetail detail;
  final ClassOriginTone tone;

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.44, -1.2),
          end: const Alignment(0.44, 1.2),
          colors: tone.mark,
          stops: const [0, 0.7],
        ),
      ),
      child: Center(
        child: Text(
          classProviderInitials(detail.kind, detail.name),
          textScaler: TextScaler.noScaling,
          style: SumulaType.sora(
            14,
            line: 18,
            weight: FontWeight.w800,
            spacing: -0.3,
            color: JogarLook.onVivid,
          ),
        ),
      ),
    );
    final url = detail.logoUrl;
    return _MarkFrame(
      light: 0.42,
      child: url == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}

class _PinMark extends StatelessWidget {
  const _PinMark();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return _MarkFrame(
      light: 0.16,
      child: ColoredBox(
        color: PalcoLook.avatar(colors),
        child: Icon(
          Icons.location_on_outlined,
          size: 22,
          color: colors.onSurface,
        ),
      ),
    );
  }
}

/// Quadrado de canto redondo, com a luz [light] na quina de cima.
class _MarkFrame extends StatelessWidget {
  const _MarkFrame({required this.light, required this.child});

  final double light;
  final Widget child;

  static const double _corner = 14;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_corner);
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: radius,
        top: AppColors.white.withValues(alpha: light),
        bottom: AppColors.white.withValues(alpha: 0),
        reach: _corner,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox.square(dimension: _mark, child: child),
      ),
    );
  }
}
