import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/errors/friendly_error_message.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/ui/app_snackbar.dart';
import '../../../../core/ui/app_status_views.dart';
import '../../../../core/ui/nexa_share.dart';
import '../../../arenas/presentation/widgets/booking_story/booking_story_editor.dart'
    show BookingStoryChip, captureBookingStoryPng;
import '../../application/tournament_voting_providers.dart';
import '../../domain/tournament_voting_page_logic.dart';
import '../../domain/voting_share.dart';
import '../widgets/voting_page_parts.dart';
import 'voting_share_card.dart';

/// R3 · "Seu destaque": prévia do card (Stories ou Feed), "Compartilhar"
/// (imagem + link da votação) e "Salvar imagem" (só a imagem: a folha nativa
/// tem "Salvar imagem"). Só quem está em `winners` tem card.
class VotingShareCardPage extends ConsumerStatefulWidget {
  const VotingShareCardPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
  });

  final String tournamentId;
  final String categoryId;

  @override
  ConsumerState<VotingShareCardPage> createState() =>
      _VotingShareCardPageState();
}

class _VotingShareCardPageState extends ConsumerState<VotingShareCardPage> {
  static const Duration _precacheTimeout = Duration(seconds: 8);

  final _cardKey = GlobalKey();
  var _format = VotingShareFormat.story;
  var _busy = false;

  VotingKey get _key =>
      (tournamentId: widget.tournamentId, categoryId: widget.categoryId);

  /// A arte sai com o que estiver pintado: a foto precisa estar decodificada
  /// antes da captura, senão o PNG sai com a estrela no lugar dela.
  Future<void> _precache(VotingShareCardData data) async {
    final url = data.photoUrl;
    if (url == null) return;
    await precacheImage(
      CachedNetworkImageProvider(url),
      context,
      onError: (_, _) {},
    ).timeout(_precacheTimeout, onTimeout: () {});
  }

  Future<void> _share(VotingShareCardData data,
      {required bool withLink}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _precache(data);
      await WidgetsBinding.instance.endOfFrame;
      const fileName = 'nexago_destaque.png';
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
        text: withLink
            ? votingShareUri(widget.tournamentId, widget.categoryId).toString()
            : null,
        sharePositionOrigin: nexaSharePositionOrigin(context),
      );
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        friendlyErrorMessage(
          e,
          action: 'Não foi possível compartilhar a imagem',
          logReason: 'tournament_voting_share_card',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _close() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    context.goNamed(
      AppRouteNames.tournamentVoting,
      pathParameters: {
        'tournamentId': widget.tournamentId,
        'categoryId': widget.categoryId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final standingsAsync = ref.watch(votingStandingProvider(_key));
    final standings = standingsAsync.valueOrNull;
    final data = standings == null
        ? null
        : votingShareCardData(
            standings: standings,
            viewerUid: ref.watch(votingUidProvider),
            tournamentName:
                ref.watch(votingTournamentNameProvider(widget.tournamentId)),
            categoryName: ref.watch(votingCategoryNameProvider(_key)),
          );

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Fechar',
          icon: const Icon(Icons.close_rounded),
          onPressed: _close,
        ),
        title: const VotingAppBarTitle(
          kicker: 'Compartilhar',
          title: 'Seu destaque',
        ),
      ),
      body: data != null
          ? _editor(
              data,
              ready: ref.watch(votingNamesReadyProvider(widget.tournamentId)),
            )
          : standingsAsync.isLoading && standings == null
              ? const Center(child: CircularProgressIndicator())
              : const AppEmptyView(
                  icon: Icons.star_outline_rounded,
                  title: 'Card indisponível',
                  subtitle: 'O card fica disponível para quem foi eleito na '
                      'votação.',
                ),
    );
  }

  /// [ready] = nomes do torneio carregados: antes disso o card sairia com o
  /// nome em branco, então compartilhar e salvar ficam desligados.
  Widget _editor(VotingShareCardData data, {required bool ready}) {
    final canShare = ready && !_busy;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.md,
          AppSpacing.screenH,
          AppSpacing.md,
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _Preview(
                  ratio: _format.size.aspectRatio,
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: VotingShareCard(data: data, format: _format),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final format in VotingShareFormat.values) ...[
                  if (format != VotingShareFormat.values.first)
                    const SizedBox(width: AppSpacing.sm),
                  BookingStoryChip(
                    key: Key('voting-share-format-${format.name}'),
                    label: format.label,
                    selected: format == _format,
                    onTap: () => setState(() => _format = format),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            VotingPrimaryButton(
              label: 'Compartilhar',
              icon: Icons.ios_share_rounded,
              onPressed: canShare ? () => _share(data, withLink: true) : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            VotingGhostButton(
              label: 'Salvar imagem',
              onPressed: canShare ? () => _share(data, withLink: false) : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// A arte inteira na prévia, no maior tamanho que couber.
class _Preview extends StatelessWidget {
  const _Preview({required this.ratio, required this.child});

  final double ratio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: ratio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: FittedBox(child: child),
      ),
    );
  }
}
