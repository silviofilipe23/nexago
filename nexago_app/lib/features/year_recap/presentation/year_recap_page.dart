import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/brand/nexa_hashtag.dart';
import '../../../core/deep_link/app_domains.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/nexa_share.dart';
import '../../arenas/presentation/widgets/booking_story/booking_story_editor.dart';
import '../data/year_recap_repository.dart';
import '../domain/year_recap.dart';
import '../domain/year_recap_slides.dart';
import 'widgets/year_recap_atoms.dart';
import 'widgets/year_recap_slide_art.dart';

/// "Seu ano na areia": a retrospectiva do atleta em stories. Toque à direita
/// avança, à esquerda volta, e cada tela sai como PNG 1080×1920 pelo botão
/// Compartilhar. Sempre escura, como stories.
class YearRecapPage extends ConsumerWidget {
  const YearRecapPage({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recap = ref.watch(yearRecapProvider(year));
    return Theme(
      data: AppTheme.dark,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemUiOverlayForBrightness(Brightness.dark),
        child: Scaffold(
          backgroundColor: AppColors.canvas,
          body: recap.when(
            loading: () => const _Message(
              title: 'Montando o seu ano…',
              body: 'Somando quadra, torneio e resenha.',
              loading: true,
            ),
            error: (error, _) => _Message(
              title: 'Não deu para abrir',
              body: friendlyErrorMessage(
                error,
                action: 'Não foi possível montar a sua retrospectiva',
                logReason: 'year_recap_load',
              ),
              actionLabel: 'Tentar de novo',
              onAction: () => ref.invalidate(yearRecapProvider(year)),
            ),
            data: (bundle) {
              final slides = yearRecapSlides(bundle.recap);
              if (slides.isEmpty) {
                return _Message(
                  title: 'Seu $year ainda está em branco',
                  body: 'Reserve uma quadra ou entre num torneio: a '
                      'retrospectiva se monta com o que você joga.',
                );
              }
              return _Stories(bundle: bundle, slides: slides);
            },
          ),
        ),
      ),
    );
  }
}

class _Stories extends StatefulWidget {
  const _Stories({required this.bundle, required this.slides});

  final YearRecapBundle bundle;
  final List<YearRecapSlide> slides;

  @override
  State<_Stories> createState() => _StoriesState();
}

class _StoriesState extends State<_Stories> {
  final _artKey = GlobalKey();
  int _index = 0;
  bool _busy = false;

  bool get _isLast => _index >= widget.slides.length - 1;

  void _next() {
    if (_isLast) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _index++);
  }

  void _previous() {
    if (_index > 0) setState(() => _index--);
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final year = widget.bundle.recap.year;
      final fileName = 'nexago_retrospectiva_$year.png';
      final file = await captureBookingStoryPng(_artKey, fileName);
      if (!mounted) return;
      if (file == null) {
        showAppSnackBar(
          context,
          'Não foi possível gerar a imagem. Tente de novo.',
        );
        return;
      }
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png', name: fileName)],
        text: withNexaHashtag(yearRecapShareText(year, AppDomains.site)),
        sharePositionOrigin: nexaSharePositionOrigin(context),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final slide = widget.slides[_index];
    return Stack(
      fit: StackFit.expand,
      children: [
        // A arte mede 360×640 dentro do FittedBox: a captura em 3× sai em
        // 1080×1920 qualquer que seja o tamanho da tela.
        Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: RepaintBoundary(
              key: _artKey,
              child: SizedBox.fromSize(
                size: YearRecapArt.size,
                child: YearRecapSlideArt(
                  key: ValueKey(slide),
                  slide: slide,
                  bundle: widget.bundle,
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              flex: 35,
              child: Semantics(
                button: true,
                label: 'Tela anterior',
                child: GestureDetector(
                  key: const Key('year-recap-previous'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _previous,
                ),
              ),
            ),
            Expanded(
              flex: 65,
              child: Semantics(
                button: true,
                label: _isLast ? 'Fechar retrospectiva' : 'Próxima tela',
                child: GestureDetector(
                  key: const Key('year-recap-next'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _next,
                ),
              ),
            ),
          ],
        ),
        Positioned(
          top: padding.top + 8,
          left: 12,
          right: 4,
          child: Row(
            children: [
              for (var k = 0; k < widget.slides.length; k++) ...[
                if (k > 0) const SizedBox(width: 3),
                Expanded(
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.white
                          .withValues(alpha: k <= _index ? 1 : 0.32),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
              IconButton(
                key: const Key('year-recap-close'),
                tooltip: 'Fechar',
                icon: const Icon(Icons.close_rounded, color: AppColors.white),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: padding.bottom + 16,
          child: FilledButton.icon(
            key: const Key('year-recap-share'),
            onPressed: _busy ? null : _share,
            style: FilledButton.styleFrom(
              backgroundColor: _isLast ? AppColors.brand : AppColors.white,
              foregroundColor: const Color(0xFF140A03),
              disabledBackgroundColor: AppColors.white.withValues(alpha: 0.6),
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              textStyle: AppTypography.soraRegular(fontSize: 14),
            ),
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(
              _isLast
                  ? 'Postar meu ${widget.bundle.recap.year}'
                  : 'Compartilhar',
            ),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.body,
    this.loading = false,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String body;
  final bool loading;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final action = onAction;
    return SafeArea(
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              tooltip: 'Fechar',
              icon: const Icon(Icons.close_rounded, color: AppColors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading) ...[
                    const CircularProgressIndicator(color: AppColors.brand),
                    const SizedBox(height: 24),
                  ],
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTypography.soraRegular(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      height: 1.45,
                      color: AppColors.onSurfaceMuted,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: action,
                      child: Text(actionLabel ?? 'Tentar de novo'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
