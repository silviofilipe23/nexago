import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/benefits_club/application/benefits_club_providers.dart';
import 'package:nexago_app/features/benefits_club/domain/benefit_event.dart';
import 'package:nexago_app/features/benefits_club/domain/partner.dart';
import 'package:nexago_app/features/benefits_club/presentation/benefits_club_navigation.dart';
import 'package:nexago_app/features/benefits_club/presentation/widgets/benefits_club_hub_card.dart';
import 'package:nexago_app/features/benefits_club/presentation/widgets/partner_visuals.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';

const String _name = 'Clube de Vantagens Nexa';
const String _description = 'Descontos dos parceiros NexaGO';

/// Peça do Clube de Vantagens Nexa: dourada, com o logo e o nome do
/// patrocinador quando há um visível, senão a descrição de sempre.
class HubMosaicExtraBenefits extends ConsumerStatefulWidget {
  const HubMosaicExtraBenefits({super.key, required this.wide});

  final bool wide;

  @override
  ConsumerState<HubMosaicExtraBenefits> createState() =>
      _HubMosaicExtraBenefitsState();
}

class _HubMosaicExtraBenefitsState
    extends ConsumerState<HubMosaicExtraBenefits> {
  @override
  void initState() {
    super.initState();
    // Visto = desenhado. O tracker garante uma vez por sessão do app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(benefitsClubTrackerProvider).hubCardViewed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final sponsor = ref.watch(benefitsHubSponsorProvider);
    void open() => openBenefitsClub(context, BenefitSource.hubCard);
    return HubMosaicTile(
      key: BenefitsClubHubCard.cardKey,
      name: _name,
      semanticsLabel: sponsor == null
          ? '$_name, novo. $_description'
          : '$_name, novo, oferecido por ${sponsor.name}. $_description',
      height: HubMosaicMetrics.extraTileHeight,
      gradient: HubMosaicExtraFills.benefitsClub(palette),
      accent: palette.gold,
      onTap: open,
      shortcuts: [
        HubMosaicShortcut(
          label: 'Ver parceiros',
          icon: Icons.view_list_outlined,
          onTap: open,
        ),
        HubMosaicShortcut(
          label: 'Meus benefícios',
          icon: Icons.local_activity_outlined,
          onTap: () => openMyBenefits(context),
        ),
        HubMosaicShortcut(
          label: 'Buscar parceiros',
          icon: Icons.search_rounded,
          onTap: () => openBenefitsSearch(context),
        ),
      ],
      child: _BenefitsContent(sponsor: sponsor, wide: widget.wide),
    );
  }
}

class _BenefitsContent extends StatelessWidget {
  const _BenefitsContent({required this.sponsor, required this.wide});

  final Partner? sponsor;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final sponsor = this.sponsor;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        HubMosaicMetrics.tilePadTop,
        HubMosaicMetrics.tilePadH,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset),
            child: _ClubTitle(wide: wide),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: switch (sponsor) {
                null => const _Description(),
                _ when wide => _WideSponsor(sponsor),
                _ => _NarrowSponsor(sponsor),
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// O nome do clube nunca se corta. Na meia largura ele ocupa duas linhas, sem
/// ícone, e a linha que ainda não couber encolhe.
class _ClubTitle extends StatelessWidget {
  const _ClubTitle({required this.wide});

  final bool wide;

  static const List<String> _narrowLines = ['Clube de', 'Vantagens Nexa'];

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final style = AppTypography.soraRegular(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: palette.ink,
      letterSpacing: -0.3,
      height: 17 / 13,
    );
    Widget line(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, maxLines: 1, style: style),
        );
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final text in _narrowLines) line(text)],
      );
    }
    return Row(
      children: [
        Icon(Icons.local_activity_outlined, size: 16, color: palette.gold),
        const SizedBox(width: 6),
        Flexible(child: line(_name)),
      ],
    );
  }
}

TextStyle _smallStyle(HubMosaicPalette palette) => AppTypography.soraRegular(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: palette.inkMuted,
      height: 15 / 11,
    );

class _Description extends StatelessWidget {
  const _Description();

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: HubMosaicExtraFittedText(
              _description,
              style: _smallStyle(HubMosaicPalette.of(context)),
            ),
          ),
          const SizedBox(width: 6),
          const HubMosaicBadge(),
        ],
      );
}

/// Largura inteira: o logo ao lado das duas linhas.
class _WideSponsor extends StatelessWidget {
  const _WideSponsor(this.sponsor);

  final Partner sponsor;

  static const double _logoSize = 36;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _SponsorLogo(sponsor, size: _logoSize),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [const _OfferedBy(), _SponsorName(sponsor)],
            ),
          ),
          const SizedBox(width: 6),
          const HubMosaicBadge(),
        ],
      );
}

/// Meia largura: o logo sobe para a linha do "Oferecido por" e deixa a de
/// baixo para o nome e o selo.
class _NarrowSponsor extends StatelessWidget {
  const _NarrowSponsor(this.sponsor);

  final Partner sponsor;

  static const double _logoSize = 20;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SponsorLogo(sponsor, size: _logoSize),
              const SizedBox(width: 6),
              const Expanded(child: _OfferedBy()),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(child: _SponsorName(sponsor)),
              const SizedBox(width: 6),
              const HubMosaicBadge(),
            ],
          ),
        ],
      );
}

/// O mesmo logo do card antigo: imagem no quadro branco e, sem imagem (ou
/// enquanto carrega), as iniciais na cor da marca.
class _SponsorLogo extends StatelessWidget {
  const _SponsorLogo(this.sponsor, {required this.size});

  final Partner sponsor;
  final double size;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        // O quadro é fixo: com a letra do sistema maior, as iniciais sairiam.
        child: PartnerLogo(
          partner: sponsor,
          size: size,
          borderRadius: AppRadii.smAll,
          onBrandSurface: true,
        ),
      );
}

class _OfferedBy extends StatelessWidget {
  const _OfferedBy();

  @override
  Widget build(BuildContext context) => Text(
        'Oferecido por',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _smallStyle(HubMosaicPalette.of(context)),
      );
}

/// Nome na cor da marca quando ela se lê sobre a peça; senão, a tinta do tema
/// (a mesma regra do card antigo).
class _SponsorName extends StatelessWidget {
  const _SponsorName(this.sponsor);

  final Partner sponsor;

  @override
  Widget build(BuildContext context) {
    final fill = HubMosaicExtraFills.benefitsClub(HubMosaicPalette.of(context));
    return Text(
      sponsor.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: partnerInkOnSurface(
          partnerBrandColor(sponsor),
          fill.colors.first,
        ),
        letterSpacing: -0.35,
        height: 18 / 14,
      ),
    );
  }
}
