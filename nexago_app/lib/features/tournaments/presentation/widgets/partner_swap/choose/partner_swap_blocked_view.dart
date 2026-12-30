import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../../core/ui/app_snackbar.dart';
import '../../../../../arenas/domain/arena_booking_success_actions.dart';
import '../../../../data/tournament_partner_invite_service.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/partner_swap/partner_swap_roster.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_spot/spot_glyph.dart';
import '../../registration_spot/spot_look.dart';
import '../follow/partner_swap_outcome_stage.dart';
import '../partner_swap_button.dart';
import '../partner_swap_look.dart';
import '../partner_swap_pieces.dart';
import '../partner_swap_shell.dart';
import 'partner_swap_plan.dart';
import 'partner_swap_stage_texts.dart';

/// A inscrição que não aceita troca: quem está nela, por que não, e com quem
/// falar.
class PartnerSwapBlockedView extends ConsumerStatefulWidget {
  const PartnerSwapBlockedView({
    super.key,
    required this.tournamentId,
    required this.roster,
    required this.block,
    required this.header,
  });

  final String tournamentId;
  final PartnerSwapRoster roster;
  final PartnerSwapBlock block;
  final PartnerSwapHeader header;

  @override
  ConsumerState<PartnerSwapBlockedView> createState() =>
      _PartnerSwapBlockedViewState();
}

class _PartnerSwapBlockedViewState
    extends ConsumerState<PartnerSwapBlockedView> {
  bool _isCalling = false;

  static const String _noContact = 'O organizador não deixou um WhatsApp.';
  static const String _noApp = 'Não foi possível abrir o WhatsApp.';
  static const String _noAnswer =
      'Não foi possível buscar o contato agora. Tente de novo.';

  Future<void> _callOrganizer() async {
    if (_isCalling) return;
    setState(() => _isCalling = true);
    String? problem;
    try {
      final contact = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .organizerContact(widget.tournamentId);
      final url = ArenaBookingSuccessActions.buildWhatsAppUrl(
        phone: contact.whatsappPhone,
        message:
            'Olá! Preciso trocar alguém da minha inscrição no '
            '${widget.header.tournament}.',
      );
      if (url == null) {
        problem = _noContact;
      } else if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        problem = _noApp;
      }
    } on TournamentPartnerInviteException catch (e) {
      problem = e.message;
    } catch (e) {
      debugPrint('Contato do organizador não abriu: $e');
      problem = _noAnswer;
    }
    if (!mounted) return;
    setState(() => _isCalling = false);
    if (problem != null) showAppSnackBar(context, problem, isError: true);
  }

  bool get _isPair => widget.roster.members.length == 2;
  bool get _isPublished => widget.block == PartnerSwapBlock.bracketPublished;

  @override
  Widget build(BuildContext context) {
    final copy = PartnerSwapBlockCopy.of(widget.block);
    final color = PartnerSwapTone.rest.ink(SpotPalette.of(context));
    return PartnerSwapShell(
      tone: PartnerSwapTone.rest,
      header: widget.header,
      stage: _isPair ? _pair(copy) : _everyone(copy),
      below: Padding(
        padding: const EdgeInsets.fromLTRB(
          SpotLook.textInset,
          20,
          SpotLook.textInset,
          0,
        ),
        child: Column(
          spacing: 12,
          children: [
            PartnerSwapNote(
              glyph: SpotGlyph.lock,
              text: copy.note,
              color: color,
              size: 13.5,
            ),
            if (_isPublished)
              PartnerSwapNote(
                glyph: SpotGlyph.ticket,
                text: _keptNote,
                color: color,
                size: 13.5,
              ),
          ],
        ),
      ),
      footer: SizedBox(
        width: double.infinity,
        child: _isPublished
            ? PartnerSwapButton(
                key: const Key('partner-swap-organizer'),
                label: 'Falar com o organizador',
                isBusy: _isCalling,
                onTap: _callOrganizer,
              )
            : PartnerSwapButton(
                label: 'Voltar',
                kind: PartnerSwapButtonKind.quiet,
                onTap: widget.header.onBack,
              ),
      ),
    );
  }

  String get _keptNote {
    final people = widget.roster.members;
    return _isPair
        ? '${people.first.firstName} e ${people.last.firstName} seguem na '
              'dupla, com a vaga mantida.'
        : 'A equipe segue como está, com a vaga mantida.';
  }

  Widget _pair(PartnerSwapBlockCopy copy) {
    const centers = [PartnerSwapOutcomePlan.left, PartnerSwapOutcomePlan.right];
    return PartnerSwapScene(
      height: 416,
      children: [
        const PartnerSwapGroove(rect: PartnerSwapOutcomePlan.groove),
        const PartnerSwapBar(rect: PartnerSwapOutcomePlan.bar),
        for (final (i, person) in widget.roster.members.indexed) ...[
          PartnerSwapPiece(
            person: person,
            center: centers[i],
            size: PartnerSwapOutcomePlan.restDisc,
          ),
          PartnerSwapStageCaption(
            center: centers[i].dx,
            top: 312,
            width: 96,
            name: person.firstName,
          ),
        ],
        const _Lock(),
        PartnerSwapStageTitle(lines: copy.title, isWide: true),
      ],
    );
  }

  Widget _everyone(PartnerSwapBlockCopy copy) {
    final people = widget.roster.members;
    final grid = PartnerSwapGrid.of(people.length);
    return PartnerSwapScene(
      height: grid.height,
      children: [
        PartnerSwapGroove(rect: grid.groove, radius: 92),
        for (final (i, person) in people.indexed) ...[
          PartnerSwapPiece(
            person: person,
            center: grid.centers[i],
            size: grid.size,
          ),
          PartnerSwapStageCaption(
            center: grid.centers[i].dx,
            top: grid.centers[i].dy + grid.size / 2 + 3,
            width: grid.size + 24,
            name: person.firstName,
            size: 15,
          ),
        ],
        PartnerSwapStageTitle(lines: copy.title, isWide: true),
      ],
    );
  }
}

/// O cadeado entre os dois discos.
class _Lock extends StatelessWidget {
  const _Lock();

  static const double _rim = 5;

  @override
  Widget build(BuildContext context) => Positioned.fromRect(
    rect: Rect.fromCenter(
      center: PartnerSwapOutcomePlan.seal,
      width: PartnerSwapOutcomePlan.sealSize + _rim * 2,
      height: PartnerSwapOutcomePlan.sealSize + _rim * 2,
    ),
    child: ExcludeSemantics(
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF2A2729),
          border: Border.all(
            color: SpotPalette.of(context).recess,
            width: _rim,
          ),
        ),
        child: const SpotIcon(
          SpotGlyph.lock,
          size: 22,
          color: PartnerSeatLook.onGraphite,
          stroke: 2.2,
        ),
      ),
    ),
  );
}
