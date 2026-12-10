import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../application/prize_draw_providers.dart';
import '../domain/prize_draw.dart';
import '../domain/prize_draw_entry.dart';
import '../domain/prize_draw_logic.dart';
import 'widgets/prize_draw_atoms.dart';
import 'widgets/prize_draw_header.dart';
import 'widgets/requirement_row.dart';
import 'widgets/requirements_confirm_bar.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

/// Tela 02b: o atleta declara cada requisito do apoiador, informa o @ e
/// entra na lista. Não há verificação automática: a organização confere na
/// entrega.
class PrizeRequirementsPage extends ConsumerStatefulWidget {
  const PrizeRequirementsPage({
    super.key,
    required this.tournamentId,
    required this.prizeId,
  });

  final String tournamentId;
  final String prizeId;

  @override
  ConsumerState<PrizeRequirementsPage> createState() =>
      _PrizeRequirementsPageState();
}

class _PrizeRequirementsPageState extends ConsumerState<PrizeRequirementsPage> {
  final _handle = TextEditingController();
  Set<String>? _declared;
  bool _handleTouched = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      prizeDrawEntryProvider(widget.tournamentId),
      (_, _) => _prefill(),
      fireImmediately: true,
    );
    ref.listenManual(
      savedInstagramHandleProvider,
      (_, _) => _prefill(),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  /// Prefill do @: a entrada do sorteio, depois o perfil. Só enquanto o
  /// atleta não digitou nada.
  void _prefill() {
    if (_handleTouched || _handle.text.isNotEmpty) return;
    final value = ref
            .read(prizeDrawEntryProvider(widget.tournamentId))
            .valueOrNull
            ?.instagramHandle ??
        ref.read(savedInstagramHandleProvider).valueOrNull;
    if (value == null || value.isEmpty) return;
    // Sem setState: o build já observa as duas fontes e refaz a tela.
    _handle.text = normalizeInstagramHandle(value) ?? value;
  }

  void _toggle(String requirementId, Set<String> current) {
    setState(() {
      _declared = current.contains(requirementId)
          ? current.difference({requirementId})
          : {...current, requirementId};
    });
  }

  Future<void> _openLink(PrizeRequirement requirement) async {
    final link = instagramLinkFor(requirement);
    if (link == null) return;
    final opened = await ref.read(prizeDrawLinkOpenerProvider)(link);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'Não foi possível abrir o Instagram. Procure o perfil pelo app.',
        isError: true,
      );
    }
  }

  Future<void> _confirm(Prize prize, Set<String> declared) async {
    final handle = normalizeInstagramHandle(_handle.text);
    if (_busy || handle == null) return;
    setState(() => _busy = true);
    final feedback = await ref.read(prizeDrawActionsProvider).join(
          tournamentId: widget.tournamentId,
          prizeIds: [prize.id],
          declaredRequirementIds: {prize.id: declared.toList()},
          instagramHandle: handle,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
    if (!feedback.isError && context.canPop()) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final draw = ref.watch(prizeDrawProvider(widget.tournamentId)).valueOrNull;
    final entry =
        ref.watch(prizeDrawEntryProvider(widget.tournamentId)).valueOrNull;
    // Observado só para refazer a tela quando o @ salvo chega (o prefill é
    // feito pelo listener do initState).
    ref.watch(savedInstagramHandleProvider);
    final prize = draw?.prizeById(widget.prizeId);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            PrizeDrawHeader(
              title: 'Requisitos do brinde',
              subtitle: prize?.name ?? '',
              fallbackLocation: AppRoutes.tournamentPrizeDraw.replaceAll(
                ':tournamentId',
                widget.tournamentId,
              ),
            ),
            Expanded(
              child: draw == null || prize == null
                  ? const Center(child: CircularProgressIndicator())
                  : _body(draw, prize, entry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(PrizeDraw draw, Prize prize, PrizeDrawEntry? entry) {
    final declared = _declared ?? entry?.declaredFor(prize.id) ?? const {};
    final joined = entry?.isIn(prize.id) ?? false;
    final state = prizeTileState(
      draw: draw,
      prize: prize,
      entry: entry,
      isRegistered: ref.watch(
        prizeDrawIsRegisteredProvider(widget.tournamentId),
      ),
    );
    return Column(
      children: [
        Expanded(
          child: NexaReadableInset(
              builder: (context, inset) => ListView(
                    padding: EdgeInsets.fromLTRB(20 + inset, 0, 20 + inset, 20),
                    children: [
                      _SponsorIntro(prize: prize),
                      const SizedBox(height: 8),
                      for (var i = 0; i < prize.requirements.length; i++)
                        RequirementRow(
                          position: i + 1,
                          requirement: prize.requirements[i],
                          declared: declared.contains(prize.requirements[i].id),
                          onToggle: () =>
                              _toggle(prize.requirements[i].id, declared),
                          onOpenLink:
                              instagramLinkFor(prize.requirements[i]) == null
                                  ? null
                                  : () => _openLink(prize.requirements[i]),
                        ),
                      const SizedBox(height: 8),
                      _InstagramField(
                        controller: _handle,
                        onEdited: () => setState(() => _handleTouched = true),
                      ),
                      const SizedBox(height: 14),
                      const PrizeNotice(
                        icon: Icons.info_outline_rounded,
                        text:
                            'A organização confere na hora da entrega. Se não estiver '
                            'cumprido, o brinde é sorteado de novo.',
                      ),
                      if (state == PrizeTileState.locked) ...[
                        const SizedBox(height: 10),
                        const PrizeNotice(
                          icon: Icons.lock_outline_rounded,
                          text:
                              'Este brinde é só para quem está inscrito no torneio '
                              'com pagamento confirmado.',
                        ),
                      ],
                    ],
                  )),
        ),
        RequirementsConfirmBar(
          joined: joined,
          blocked:
              state == PrizeTileState.locked || state == PrizeTileState.closed,
          missing: missingRequirementCount(prize, declared),
          handleValid: normalizeInstagramHandle(_handle.text) != null,
          busy: _busy,
          onConfirm: () => _confirm(prize, declared),
        ),
      ],
    );
  }
}

class _SponsorIntro extends StatelessWidget {
  const _SponsorIntro({required this.prize});

  final Prize prize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final count = prize.requirements.length;
    final sponsor = prize.sponsorName;
    return PrizeCard(
      highlight: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrizeImage(imageUrl: prize.imageUrl, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count == 1
                      ? 'O apoiador pede 1 coisa'
                      : 'O apoiador pede $count coisas',
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sponsor == null
                      ? 'Faça agora para entrar na lista.'
                      : 'Oferecido por $sponsor. Faça agora para entrar na '
                          'lista.',
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InstagramField extends StatelessWidget {
  const _InstagramField({required this.controller, required this.onEdited});

  final TextEditingController controller;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PrizeSectionLabel('Seu @ no Instagram'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('prize-instagram-field'),
          controller: controller,
          onChanged: (_) => onEdited(),
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: '@seuperfil'),
        ),
        const SizedBox(height: 6),
        Text(
          'Aparece só para a organização conferir. Fica salvo para os '
          'próximos sorteios.',
          style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    );
  }
}
