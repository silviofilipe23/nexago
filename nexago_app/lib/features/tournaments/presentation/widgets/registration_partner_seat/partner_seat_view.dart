import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import '../../../domain/registration_partner_seat/partner_seat_copy.dart';
import '../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../domain/registration_partner_seat/partner_seat_spot.dart';
import '../registration_spot/registration_spot_view.dart';
import '../registration_spot/spot_look.dart';
import 'partner_seat_case.dart';
import 'partner_seat_done.dart';
import 'partner_seat_exits.dart';
import 'partner_seat_flight.dart';
import 'partner_seat_layout.dart';
import 'partner_seat_list.dart';
import 'partner_seat_look.dart';
import 'partner_seat_people.dart';
import 'partner_seat_scaffold.dart';
import 'partner_seat_search.dart';
import 'partner_seat_search_field.dart';
import 'partner_seat_title.dart';

/// O que está no ar agora; com qualquer uma, a tela trava.
enum PartnerSeatBusy { invite, hold, link }

/// Escolher com quem jogar: a vaga em cima, as pessoas no meio e a busca no
/// pé. Escolher é sentar alguém no lugar aberto.
class PartnerSeatView extends StatefulWidget {
  const PartnerSeatView({
    super.key,
    required this.tournament,
    required this.spot,
    required this.copy,
    required this.search,
    required this.toPeople,
    required this.resultsLabel,
    required this.recents,
    required this.chosen,
    required this.exits,
    required this.formedPairNote,
    required this.onChoose,
    required this.onInvite,
    required this.onExit,
    required this.onContinue,
    required this.onBack,
    this.busy,
    this.hasFailed = false,
    this.sent,
  });

  final SpotTournament tournament;
  final PartnerSeatSpot spot;
  final PartnerSeatCopy copy;
  final PartnerSeatSearch search;

  /// Dos perfis achados, quem pode sentar aqui.
  final List<PartnerSeatPerson> Function(List<AppUserProfile>) toPeople;
  final String Function(int count) resultsLabel;

  /// `null` enquanto não chegam.
  final List<PartnerSeatPerson>? recents;
  final PartnerSeatPerson? chosen;
  final List<PartnerSeatExit> exits;
  final String? formedPairNote;
  final PartnerSeatBusy? busy;

  /// O último envio não chegou.
  final bool hasFailed;

  /// O convite saiu: a tela se despede.
  final PartnerSeatSent? sent;

  /// `null` esvazia o lugar.
  final ValueChanged<PartnerSeatPerson?> onChoose;
  final VoidCallback onInvite;
  final ValueChanged<PartnerSeatExitKind> onExit;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  State<PartnerSeatView> createState() => _PartnerSeatViewState();
}

class _PartnerSeatViewState extends State<PartnerSeatView> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _stage = GlobalKey();
  PartnerSeatFlight? _flight;
  Timer? _guard;

  bool get _isLocked => widget.busy != null || widget.sent != null;

  @override
  void initState() {
    super.initState();
    _field.text = widget.search.value.text;
    _focus.addListener(_refresh);
  }

  @override
  void dispose() {
    _guard?.cancel();
    _scroll.dispose();
    _focus.dispose();
    _field.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  // ── sentar, trocar, esvaziar ─────────────────────────────────────────────

  void _seat(PartnerSeatPerson person, GlobalKey disc) {
    if (_isLocked) return;
    _guard?.cancel();
    _guard = Timer(PartnerSeatLook.guard, () => _guard = null);
    final flight = _takeOff(person, disc);
    HapticFeedback.selectionClick();
    _focus.unfocus();
    setState(() => _flight = flight);
    widget.onChoose(person);
  }

  /// `null` para quem pediu menos movimento: a escolhida já aparece sentada.
  PartnerSeatFlight? _takeOff(PartnerSeatPerson person, GlobalKey disc) {
    if (MediaQuery.disableAnimationsOf(context)) return null;
    final from = disc.currentContext?.findRenderObject();
    final stage = _stage.currentContext?.findRenderObject();
    if (from is! RenderBox || stage is! RenderBox) return null;
    return PartnerSeatFlight(
      person: person,
      from: from.localToGlobal(Offset.zero, ancestor: stage) & from.size,
    );
  }

  void _clear() {
    if (_isLocked) return;
    setState(() => _flight = null);
    widget.onChoose(null);
  }

  void _invite() {
    if (_isLocked || _guard != null) return;
    _focus.unfocus();
    widget.onInvite();
  }

  void _exit(PartnerSeatExitKind kind) {
    if (_isLocked) return;
    _focus.unfocus();
    widget.onExit(kind);
  }

  // ── busca ────────────────────────────────────────────────────────────────

  void _type(String text) {
    widget.search.type(text);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clearSearch() {
    _field.clear();
    _type('');
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.search,
    builder: (context, search, _) {
      final people = widget.toPeople(search.results);
      final results = _resultsOf(search, people);
      final isSent = widget.sent != null;
      final mode = isSent
          ? PartnerSeatMode.done
          : _focus.hasFocus
          ? PartnerSeatMode.band
          : results == PartnerSeatResults.idle ||
                results == PartnerSeatResults.nobody
          ? PartnerSeatMode.stage
          : PartnerSeatMode.list;
      // A altura sem o teclado: enquanto ele desce, a vaga já vai para a medida
      // final em vez de mudar no meio do caminho.
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      return PartnerSeatScaffold(
        tournament: widget.tournament,
        step: widget.copy.step,
        onBack: widget.busy == null ? widget.onBack : null,
        isLit: mode != PartnerSeatMode.band,
        isAmber: isSent,
        isSearching: mode == PartnerSeatMode.band,
        body: (context, width) => LayoutBuilder(
          builder: (context, box) => _body(
            search: search,
            people: people,
            results: results,
            mode: mode,
            width: width,
            height: box.maxHeight,
            available: box.maxHeight + keyboard,
          ),
        ),
        footer: isSent
            ? null
            : PartnerSeatSearchField(
                controller: _field,
                focusNode: _focus,
                isLoading: search.isLoading,
                isLocked: _isLocked,
                onChanged: _type,
                onClear: _clearSearch,
              ),
      );
    },
  );

  PartnerSeatResults _resultsOf(
    PartnerSeatSearchState search,
    List<PartnerSeatPerson> people,
  ) {
    if (search.hasFailed) return PartnerSeatResults.failed;
    if (!search.isActive) return PartnerSeatResults.idle;
    if (people.isNotEmpty) return PartnerSeatResults.found;
    return search.isLoading
        ? PartnerSeatResults.waiting
        : PartnerSeatResults.nobody;
  }

  Widget _body({
    required PartnerSeatSearchState search,
    required List<PartnerSeatPerson> people,
    required PartnerSeatResults results,
    required PartnerSeatMode mode,
    required double width,
    required double height,
    required double available,
  }) {
    final textScale = SpotLook.systemScale(
      context,
    ).clamp(1.0, PartnerSeatLook.maxTextScale);
    final caseWidth = width - SpotLook.margin * 2;
    final chosen = widget.chosen;
    final isIdle = results == PartnerSeatResults.idle;
    final stage = PartnerSeatStage.of(
      available: available,
      seatCount: widget.spot.size,
      width: caseWidth,
      textScale: textScale,
    );
    final foot = _footOf(mode, isIdle: isIdle, hasSteps: stage.hasSteps);
    final hasError = widget.hasFailed && foot == PartnerSeatFoot.invite;
    final layout = PartnerSeatLayout.of(
      mode: mode,
      seatCount: widget.spot.size,
      width: caseWidth,
      hasChosen: chosen != null,
      hasError: hasError,
      foot: foot,
      textScale: textScale,
    );
    final hasTitle = stage.hasTitle && isIdle && mode == PartnerSeatMode.stage;
    final top = switch (mode) {
      PartnerSeatMode.done => (available * 0.13).clamp(24.0, 92.0),
      _ => hasTitle ? stage.titleHeight : 0.0,
    };
    final target = widget.spot.targetIndex;
    final flight = _flight;
    final motion = SpotLook.motion(context, PartnerSeatLook.reshape);
    final sent = widget.sent;

    return Stack(
      key: _stage,
      clipBehavior: Clip.none,
      children: [
        PartnerSeatTitle(
          copy: widget.copy,
          subtitle: widget.spot.isTeam
              ? '${widget.spot.rosterLabel}. Convide os atletas que faltam.'
              : null,
          isShown: hasTitle,
        ),
        AnimatedPositioned(
          duration: motion,
          curve: SpotLook.curve,
          left: SpotLook.margin,
          width: caseWidth,
          top: top,
          height: layout.height,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: PartnerSeatLook.maxTextScale,
            child: PartnerSeatCase(
              spot: widget.spot,
              copy: widget.copy,
              cover: widget.tournament.cover,
              layout: layout,
              foot: foot,
              width: caseWidth,
              hasTitle: hasTitle,
              chosen: chosen,
              isLanding: flight != null,
              isInviting: widget.busy == PartnerSeatBusy.invite,
              isHolding: widget.busy == PartnerSeatBusy.hold,
              isLocked: _isLocked,
              hasFailed: hasError,
              onOpen: _focus.requestFocus,
              onClear: _clear,
              onInvite: _invite,
            ),
          ),
        ),
        // Depois do estojo, para a sombra dele não escurecer o que vem embaixo.
        if (sent == null)
          AnimatedPositioned(
            duration: motion,
            curve: SpotLook.curve,
            left: 0,
            right: 0,
            top: top + layout.height + PartnerSeatStage.listGap,
            bottom: 0,
            child: PartnerSeatList(
              controller: _scroll,
              results: results,
              people: people,
              resultsLabel: widget.resultsLabel(people.length),
              isRefreshing: search.isLoading,
              recents: widget.recents,
              isTeam: widget.spot.isTeam,
              picking: PartnerSeatPicking(
                chosen: chosen,
                isLocked: _isLocked,
                onPick: _seat,
                onClear: _clear,
              ),
              exits: PartnerSeatExits(
                items: widget.exits,
                busy: _busyExit,
                isLocked: _isLocked,
                onTap: _exit,
              ),
              hasHint: _focus.hasFocus,
              hasRoomForBlocks: hasTitle,
              formedPairNote: widget.formedPairNote,
              tailX: chosen == null && mode == PartnerSeatMode.stage
                  ? layout.seatCenter(target).dx
                  : null,
              onRetry: widget.search.retry,
            ),
          )
        else
          Positioned(
            left: 0,
            right: 0,
            top: top + layout.height + 32,
            bottom: 0,
            child: SingleChildScrollView(
              child: PartnerSeatDone(sent: sent, onContinue: widget.onContinue),
            ),
          ),
        if (flight != null)
          PartnerSeatFlyingDisc(
            key: ValueKey('flight-${flight.person.userId}'),
            flight: flight,
            to: layout.seatRect(target).translate(SpotLook.margin, top),
            onLanded: () => setState(() => _flight = null),
          ),
      ],
    );
  }

  PartnerSeatFoot _footOf(
    PartnerSeatMode mode, {
    required bool isIdle,
    required bool hasSteps,
  }) {
    if (mode == PartnerSeatMode.band || mode == PartnerSeatMode.done) {
      return PartnerSeatFoot.none;
    }
    if (widget.chosen != null) return PartnerSeatFoot.invite;
    if (!isIdle || mode != PartnerSeatMode.stage) return PartnerSeatFoot.none;
    if (widget.copy.reservationNote != null) return PartnerSeatFoot.reservation;
    return hasSteps ? PartnerSeatFoot.steps : PartnerSeatFoot.none;
  }

  PartnerSeatExitKind? get _busyExit => switch (widget.busy) {
    PartnerSeatBusy.hold => PartnerSeatExitKind.hold,
    PartnerSeatBusy.link => PartnerSeatExitKind.link,
    PartnerSeatBusy.invite || null => null,
  };
}
