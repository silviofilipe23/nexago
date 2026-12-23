import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'album_dock.dart';
import 'album_dock_rail.dart';
import 'album_mode_toggle.dart';
import 'album_palette.dart';
import 'album_top_bar.dart';

/// Carregando no formato da tela: topo, título, contagem, blocos e base. O
/// voltar já funciona.
class AlbumSkeleton extends StatelessWidget {
  const AlbumSkeleton({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return TickerMode(
      // O bloco de skeleton pulsa sempre; parado quando o aparelho pede menos
      // movimento.
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            label: 'Carregando',
            child: const ExcludeSemantics(child: _Content()),
          ),
          const Align(
            alignment: Alignment.bottomCenter,
            child: ExcludeSemantics(child: _Dock()),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: AlbumTopBar(onBack: onBack),
          ),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content();

  static const double _gridTop = 12;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      child: NexaContentWidth(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AlbumTopBar.heightOf(context),
            AppSpacing.screenH,
            0,
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: AlbumModeToggle.height,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: NexaSkeleton(width: 232, height: 26),
                ),
              ),
              SizedBox(height: 2),
              _CountsRow(),
              SizedBox(height: _gridTop),
              _Tile(isWide: true),
              SizedBox(height: AppSpacing.sm),
              _Grid(),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountsRow extends StatelessWidget {
  const _CountsRow();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: AlbumModeToggle.height,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NexaSkeleton(width: 112),
                SizedBox(height: AppSpacing.sm),
                NexaSkeleton(width: 88, height: 12),
              ],
            ),
          ),
          NexaSkeleton(
            width: AlbumModeToggle.width,
            height: 40,
            radius: AppRadii.mdAll,
          ),
        ],
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid();

  static const int _rows = 6;
  static const int _minColumns = 2;
  static const double _maxTileWidth = 200;
  static const double _gap = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final fitting = ((constraints.maxWidth + _gap) / (_maxTileWidth + _gap))
            .ceil();
        final columns = fitting < _minColumns ? _minColumns : fitting;
        return Column(
          spacing: _gap,
          children: [
            for (var row = 0; row < _rows; row++)
              Row(
                spacing: _gap,
                children: [
                  for (var i = 0; i < columns; i++)
                    const Expanded(child: _Tile()),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Um bloco: dois discos e as linhas dos nomes. Largo, os nomes ao lado.
class _Tile extends StatelessWidget {
  const _Tile({this.isWide = false});

  static const double _discSize = 64;
  static const double _wideHeight = 88;
  static const double _height = 136;

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    const discs = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NexaSkeleton.circle(size: _discSize),
        NexaSkeleton.circle(size: _discSize),
      ],
    );
    final palette = AlbumPalette.of(context);
    return Container(
      height: isWide ? _wideHeight : _height,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isWide ? palette.tileMine : palette.tile,
        borderRadius: isWide ? AppRadii.xlAll : AppRadii.lgAll,
      ),
      child: isWide
          ? const Row(
              children: [
                discs,
                SizedBox(width: AppSpacing.lg),
                NexaSkeleton(width: 128),
              ],
            )
          : const Column(
              children: [
                FittedBox(fit: BoxFit.scaleDown, child: discs),
                Spacer(),
                NexaSkeleton(width: 92, height: 12),
                SizedBox(height: AppSpacing.sm),
                NexaSkeleton(width: 76, height: 12),
              ],
            ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock();

  @override
  Widget build(BuildContext context) {
    return AlbumDockSurface(
      height: AlbumDock.fullHeightOf(context),
      child: const NexaContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: AppSpacing.sm),
            SizedBox(height: AlbumDockRail.height, child: _RailSkeleton()),
            SizedBox(height: AppSpacing.md),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
              child: NexaSkeleton(height: 56, radius: AppRadii.pillAll),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          NexaSkeleton(
            width: 160,
            height: AlbumDockRail.height,
            radius: AppRadii.lgAll,
          ),
          _RailLabel(width: 136),
          _RailLabel(width: 112),
        ],
      ),
    );
  }
}

class _RailLabel extends StatelessWidget {
  const _RailLabel({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexaSkeleton(width: width, height: 12),
          const SizedBox(height: AppSpacing.sm),
          NexaSkeleton(width: width * 0.7, height: 11),
        ],
      ),
    );
  }
}
