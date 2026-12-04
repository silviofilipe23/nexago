import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_share.dart';
import '../../arenas/data/booking_story_photo_picker.dart';
import '../../arenas/presentation/widgets/booking_story/booking_story_editor.dart';
import '../../tournaments/domain/tournament_discovery_providers.dart';
import '../application/prize_draw_providers.dart';
import '../domain/prize_draw_results.dart';
import '../domain/prize_story.dart';
import 'widgets/prize_draw_header.dart';
import 'widgets/prize_story_card.dart';
import 'widgets/prize_story_controls.dart';

/// Tela 06b: montar o story do brinde ganho (padrão ou com foto de fundo) e
/// compartilhar o PNG 1080×1920 pela folha nativa. A foto não sai do aparelho.
class PrizeStoryPage extends ConsumerStatefulWidget {
  const PrizeStoryPage({
    super.key,
    required this.tournamentId,
    required this.prizeId,
  });

  final String tournamentId;
  final String prizeId;

  @override
  ConsumerState<PrizeStoryPage> createState() => _PrizeStoryPageState();
}

class _PrizeStoryPageState extends ConsumerState<PrizeStoryPage> {
  final _cardKey = GlobalKey();
  final _transform = TransformationController();
  PrizeStoryVariant _variant = PrizeStoryVariant.standard;
  Uint8List? _photo;
  bool _busy = false;

  static const Duration _precacheTimeout = Duration(seconds: 8);

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  Future<void> _pick(BookingStoryPhotoSource source) async {
    Uint8List? bytes;
    try {
      bytes = await ref.read(bookingStoryPhotoPickerProvider)(source);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _variant = PrizeStoryVariant.standard);
      showAppSnackBar(
        context,
        source == BookingStoryPhotoSource.camera
            ? 'Não foi possível abrir a câmera. Confira a permissão nos '
                'ajustes do celular. Enquanto isso, use o story padrão.'
            : 'Não foi possível abrir a galeria. Confira a permissão nos '
                'ajustes do celular. Enquanto isso, use o story padrão.',
        isError: true,
      );
      return;
    }
    if (!mounted || bytes == null) return;
    _transform.value = Matrix4.identity();
    setState(() {
      _photo = bytes;
      _variant = PrizeStoryVariant.photo;
    });
  }

  /// A arte sai com o que estiver pintado: foto do brinde e do atleta
  /// precisam estar decodificadas antes da captura.
  Future<void> _precache(PrizeStoryData data) async {
    final urls = [data.prizeImageUrl, data.athletePhotoUrl].whereType<String>();
    await Future.wait([
      for (final url in urls)
        precacheImage(
          CachedNetworkImageProvider(url),
          context,
          onError: (_, _) {},
        ),
    ]).timeout(_precacheTimeout, onTimeout: () => const []);
  }

  Future<void> _share(PrizeStoryData data) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _precache(data);
      await WidgetsBinding.instance.endOfFrame;
      const fileName = 'nexago_brinde.png';
      final file = await captureBookingStoryPng(_cardKey, fileName);
      if (!mounted) return;
      if (file == null) {
        showAppSnackBar(
          context,
          'Não foi possível gerar a imagem. Tente de novo.',
          isError: true,
        );
        return;
      }
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png', name: fileName)],
        sharePositionOrigin: nexaSharePositionOrigin(context),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draw = ref.watch(prizeDrawProvider(widget.tournamentId)).valueOrNull;
    final entry =
        ref.watch(prizeDrawEntryProvider(widget.tournamentId)).valueOrNull;
    final name = ref
            .watch(tournamentDetailProvider(widget.tournamentId))
            .valueOrNull
            ?.name ??
        '';
    final win = draw == null
        ? null
        : myPrizeWins(draw, entry)
            .where((w) => w.prize.id == widget.prizeId && w.isStanding)
            .firstOrNull;
    final data =
        win == null ? null : prizeStoryDataFrom(win: win, tournamentName: name);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            PrizeDrawHeader(
              title: 'Compartilhar no story',
              subtitle: data?.prizeName ?? '',
              fallbackLocation: AppRoutes.tournamentPrizeDraw.replaceAll(
                ':tournamentId',
                widget.tournamentId,
              ),
            ),
            Expanded(
              child: data == null
                  ? (draw == null
                      ? const Center(child: CircularProgressIndicator())
                      : const AppEmptyView(
                          icon: Icons.card_giftcard_rounded,
                          title: 'Story indisponível',
                          subtitle: 'O story fica disponível para o brinde que '
                              'você ganhou.',
                        ))
                  : _editor(data),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor(PrizeStoryData data) {
    final withPhoto = _variant == PrizeStoryVariant.photo;
    return Column(
      children: [
        PrizeStoryVariantSwitch(
          variant: _variant,
          onChanged: (v) => setState(() => _variant = v),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: PrizeStoryPreview(
            cardKey: _cardKey,
            card: PrizeStoryCard(
              data: data,
              variant: _variant,
              photo: _photo,
              photoTransform: _transform,
            ),
          ),
        ),
        if (withPhoto)
          PrizeStoryPhotoControls(
            hasPhoto: _photo != null,
            onCamera: () => _pick(BookingStoryPhotoSource.camera),
            onGallery: () => _pick(BookingStoryPhotoSource.gallery),
          ),
        PrizeStoryShareBar(
          busy: _busy,
          onShare: () => _share(data),
          onSave: () => _share(data),
        ),
      ],
    );
  }
}
