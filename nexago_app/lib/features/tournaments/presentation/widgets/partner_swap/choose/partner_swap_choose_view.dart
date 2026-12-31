import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../../core/profiles/app_user_profile.dart';
import '../../../../data/partner_search_service.dart';
import '../../../../data/recent_partners_quick_repository.dart';
import '../../../../data/tournament_partner_invite_service.dart';
import '../../../../domain/partner_search_logic.dart';
import '../../../../domain/partner_swap/partner_swap_choice.dart';
import '../../../../domain/partner_swap/partner_swap_copy.dart';
import '../../../../domain/partner_swap/partner_swap_roster.dart';
import '../../../../domain/registration_partner_seat/partner_seat_person.dart';
import '../../../../domain/tournament_discovery_models.dart';
import '../../registration_partner_seat/partner_seat_flight.dart';
import '../../registration_partner_seat/partner_seat_look.dart';
import '../../registration_partner_seat/partner_seat_search.dart';
import '../../registration_partner_seat/partner_seat_search_field.dart';
import '../../registration_spot/spot_photo.dart';
import '../partner_swap_look.dart';
import '../partner_swap_shell.dart';
import 'partner_swap_offer.dart';
import 'partner_swap_plan.dart';
import 'partner_swap_reason_sheet.dart';
import 'partner_swap_results.dart';
import 'partner_swap_stage.dart';
import 'partner_swap_tray.dart';

/// Trocar alguém da inscrição numa tela só: quem sai, quem entra, o motivo e o
/// convite.
class PartnerSwapChooseView extends ConsumerStatefulWidget {
  const PartnerSwapChooseView({
    super.key,
    required this.registration,
    required this.roster,
    required this.profiles,
    required this.cover,
    required this.onBack,
    required this.onSent,
    this.start = const PartnerSwapStart(),
  });

  final MyTournamentRegistration registration;
  final PartnerSwapRoster roster;

  /// Os perfis de quem está na inscrição.
  final Map<String, AppUserProfile> profiles;
  final SpotCover cover;
  final PartnerSwapStart start;
  final VoidCallback onBack;
  final ValueChanged<String> onSent;

  @override
  ConsumerState<PartnerSwapChooseView> createState() =>
      _PartnerSwapChooseViewState();
}

class _PartnerSwapChooseViewState extends ConsumerState<PartnerSwapChooseView> {
  final _field = TextEditingController();
  final _note = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _stage = GlobalKey();
  late final PartnerSeatSearch _search = PartnerSeatSearch(_find);

  late PartnerSwapChoice _choice = PartnerSwapChoice(
    leavingUid: _roster.replaceable.contains(widget.start.leavingUid)
        ? widget.start.leavingUid
        : _roster.firstToLeave,
    entering: widget.start.entering,
  );
  PartnerSeatFlight? _flight;
  String? _error;
  bool _isSending = false;
  bool _isReasonOpen = false;

  PartnerSwapRoster get _roster => widget.roster;
  TournamentCategoryOffer? get _category => widget.registration.category;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(PartnerSwapChooseView old) {
    super.didUpdateWidget(old);
    // A inscrição mudou com a tela aberta: quem saía pode já não estar nela.
    final leaving = _choice.leavingUid;
    if (leaving != null && !_roster.replaceable.contains(leaving)) {
      _choice = PartnerSwapChoice(leavingUid: _roster.firstToLeave);
      _note.clear();
      _error = null;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    _focus.dispose();
    _note.dispose();
    _field.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  // ── quem cabe no lugar ───────────────────────────────────────────────────

  Future<List<AppUserProfile>> _find(String query) {
    final category = _category;
    return ref
        .read(partnerSearchServiceProvider)
        .searchPartners(
          currentUserId: _roster.myUid,
          categoryGenderType: category == null
              ? null
              : categoryGenderForPartnerFilter(category),
          query: query,
        );
  }

  /// O gênero que a categoria pede de quem entra no lugar de [leavingUid].
  String? _requiredGender(String? leavingUid) {
    final category = _category;
    if (category == null) return null;
    return requiredPartnerGenderTag(
      offer: category,
      currentGenders: [
        for (final person in _roster.without(leavingUid))
          widget.profiles[person.userId]?.gender,
      ],
    );
  }

  List<PartnerSeatPerson> _toPeople(List<AppUserProfile> profiles) {
    final required = _requiredGender(_choice.leavingUid);
    return [
      for (final profile in filterPartnersByRequiredGender(profiles, required))
        if (_roster.member(profile.uid) == null)
          PartnerSeatPerson.of(
            profile,
            tournamentSport: widget.cover.sport,
            requiredGender: required,
          ),
    ];
  }

  // ── escolher, trocar, desfazer ───────────────────────────────────────────

  void _point(String uid) => setState(() => _choice = _choice.leave(uid));

  void _otherLeaves() {
    final next = _roster.isTeam
        ? null
        : _roster.replaceable
              .where((uid) => uid != _choice.leavingUid)
              .firstOrNull;
    // Na dupla mista, quem cabia no lugar de uma pessoa não cabe no da outra.
    final keeps =
        next != null &&
        _requiredGender(next) == _requiredGender(_choice.leavingUid);
    HapticFeedback.selectionClick();
    _note.clear();
    setState(() {
      _choice = _choice.leave(next, keepsEntering: keeps);
      _error = null;
    });
  }

  void _pick(PartnerSeatPerson person, GlobalKey disc) {
    if (_isSending) return;
    _seat(person, _takeOff(person, disc));
  }

  void _seat(PartnerSeatPerson person, PartnerSeatFlight? flight) {
    HapticFeedback.selectionClick();
    _closeSearch();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _flight = flight;
      _choice = _choice.enter(person);
      _error = null;
    });
  }

  /// `null` para quem pediu menos movimento: a pessoa já aparece no lugar.
  PartnerSeatFlight? _takeOff(PartnerSeatPerson person, GlobalKey disc) {
    if (MediaQuery.disableAnimationsOf(context)) return null;
    final from = disc.currentContext?.findRenderObject();
    final screen = context.findRenderObject();
    if (from is! RenderBox || screen is! RenderBox) return null;
    return PartnerSeatFlight(
      person: person,
      from: from.localToGlobal(Offset.zero, ancestor: screen) & from.size,
    );
  }

  /// Onde o lugar fica na tela com a página no topo.
  Rect? get _seatRect {
    final stage = _stage.currentContext?.findRenderObject();
    final screen = context.findRenderObject();
    if (stage is! RenderBox || screen is! RenderBox) return null;
    final scale = stage.size.width / PartnerSwapLook.planWidth;
    final spot = PartnerSwapPlan.seat;
    final origin = stage.localToGlobal(Offset.zero, ancestor: screen);
    return Rect.fromCenter(
      center:
          origin +
          Offset(0, _scroll.hasClients ? _scroll.offset : 0) +
          spot.center * scale,
      width: spot.size * scale,
      height: spot.size * scale,
    );
  }

  void _clear() => setState(() {
    _choice = _choice.enter(null);
    _flight = null;
    _error = null;
  });

  // ── busca ────────────────────────────────────────────────────────────────

  bool get _isSearching => _focus.hasFocus || _field.text.isNotEmpty;

  void _type(String text) {
    _search.type(text);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _refresh();
  }

  void _closeSearch() {
    _focus.unfocus();
    _field.clear();
    _search.type('');
  }

  void _clearSearch() => setState(_closeSearch);

  // ── motivo e convite ─────────────────────────────────────────────────────

  void _openReason() => setState(() => _isReasonOpen = true);

  void _closeReason() {
    FocusScope.of(context).unfocus();
    setState(() => _isReasonOpen = false);
  }

  Future<void> _send() async {
    final leaving = _roster.member(_choice.leavingUid);
    final entering = _choice.entering;
    if (_isSending || _flight != null || leaving == null || entering == null) {
      return;
    }
    final me = _roster.member(_roster.myUid);
    setState(() {
      _isSending = true;
      _error = null;
    });
    String? error;
    try {
      final inviteId = await ref
          .read(tournamentPartnerInviteServiceProvider)
          .sendSubstitutionInvite(
            registrationId: widget.registration.registrationId,
            replacedUid: leaving.userId,
            replacedName: leaving.name,
            inviteeUid: entering.userId,
            inviteeName: entering.name,
            inviterName: me?.name ?? kPartnerSwapUnknownName,
            reason: _choice.reason,
            reasonNote: _choice.hasNote ? _choice.note.trim() : null,
          );
      if (mounted) widget.onSent(inviteId);
      return;
    } on TournamentPartnerInviteException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('Convite de troca não saiu: $e');
      error = PartnerSwapCopy.sendFailed;
    }
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _error = error;
    });
  }

  // ── voltar ───────────────────────────────────────────────────────────────

  bool get _canLeave => !_isSending && !_isReasonOpen && !_isSearching;

  void _back() {
    if (_isSending) return;
    if (_isReasonOpen) return _closeReason();
    if (_isSearching) return _clearSearch();
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    final recents = _toPeople(
      ref.watch(recentPartnersQuickProvider).valueOrNull ?? const [],
    );
    final leaving = _roster.member(_choice.leavingUid);
    final copy = leaving == null
        ? null
        : PartnerSwapCopy.of(
            widget.registration,
            roster: _roster,
            leaving: leaving,
            entering: _choice.entering,
          );
    final moment = _momentOf(copy);
    return PopScope(
      canPop: _canLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: ValueListenableBuilder(
        valueListenable: _search,
        builder: (context, search, _) => PartnerSwapShell(
          controller: _scroll,
          tone: moment == PartnerSwapMoment.point
              ? PartnerSwapTone.rest
              : PartnerSwapTone.open,
          glowAt: PartnerSwapPlan.glow(moment),
          header: _header(),
          stage: _stageOf(moment, copy),
          below: _below(moment, search, recents),
          footer: moment == PartnerSwapMoment.point
              ? null
              : _searchField(search),
          overlay: _overlay(copy),
        ),
      ),
    );
  }

  PartnerSwapMoment _momentOf(PartnerSwapCopy? copy) {
    if (copy == null) return PartnerSwapMoment.point;
    if (_isSearching) return PartnerSwapMoment.search;
    return copy.entering == null
        ? PartnerSwapMoment.open
        : PartnerSwapMoment.chosen;
  }

  PartnerSwapHeader _header() => PartnerSwapHeader(
    title: 'Trocar na ${_roster.unit}',
    tournament: widget.registration.tournamentName,
    category: _category?.name ?? '',
    cover: widget.cover,
    onBack: _isSending ? null : _back,
  );

  Widget _stageOf(PartnerSwapMoment moment, PartnerSwapCopy? copy) {
    final canChange = !_isSending;
    return DragTarget<PartnerSeatPerson>(
      onWillAcceptWithDetails: (_) => canChange && !_isSearching,
      onAcceptWithDetails: (drag) => _seat(drag.data, null),
      builder: (context, dragged, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyedSubtree(
            key: _stage,
            child: PartnerSwapStage(
              moment: moment,
              roster: _roster,
              copy: copy,
              cover: widget.cover,
              isNear: dragged.isNotEmpty,
              isLanding: _flight != null,
              hasFailed: _error != null,
              actions: canChange
                  ? PartnerSwapStageActions(
                      onPoint: _point,
                      onOtherLeaves: _roster.replaceable.length > 1
                          ? _otherLeaves
                          : null,
                      onReason: _openReason,
                      onSearch: _focus.requestFocus,
                      onClear: _clear,
                    )
                  : const PartnerSwapStageActions(),
            ),
          ),
          if (moment == PartnerSwapMoment.chosen && copy != null)
            PartnerSwapOffer(
              copy: copy,
              choice: _choice,
              isSending: _isSending,
              error: _error,
              onSend: _send,
              onClear: _clear,
              onReason: _openReason,
            ),
        ],
      ),
    );
  }

  Widget _below(
    PartnerSwapMoment moment,
    PartnerSeatSearchState search,
    List<PartnerSeatPerson> recents,
  ) => switch (moment) {
    PartnerSwapMoment.point => const PartnerSwapTrayNote(
      title: PartnerSwapCopy.pointCall,
      note: PartnerSwapCopy.pointNote,
    ),
    PartnerSwapMoment.search => PartnerSwapResults(
      search: search,
      found: _toPeople(search.results),
      recents: recents,
      onPick: _pick,
      onRetry: _search.retry,
    ),
    _ when recents.isNotEmpty => PartnerSwapTray(
      people: recents,
      entering: _choice.entering,
      onPick: _isSending ? null : _pick,
    ),
    // Enquanto não se sabe, nada: o recado apareceria só para sumir.
    _ when ref.watch(recentPartnersQuickProvider).isLoading =>
      const SizedBox.shrink(),
    PartnerSwapMoment.open => const PartnerSwapTrayNote(
      title: PartnerSwapCopy.searchCall,
      note: PartnerSwapCopy.searchNote,
    ),
    PartnerSwapMoment.chosen => const PartnerSwapTrayNote(
      note: PartnerSwapCopy.searchAgain,
    ),
  };

  Widget _searchField(PartnerSeatSearchState search) => PartnerSeatSearchField(
    controller: _field,
    focusNode: _focus,
    isLoading: search.isLoading,
    isLocked: _isSending,
    onChanged: _type,
    onClear: _clearSearch,
  );

  Widget? _overlay(PartnerSwapCopy? copy) {
    if (_isReasonOpen && copy != null) {
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: PartnerSeatLook.maxTextScale,
        child: PartnerSwapReasonSheet(
          copy: copy,
          choice: _choice,
          note: _note,
          onReason: (reason) =>
              setState(() => _choice = _choice.withReason(reason)),
          onNote: (note) => setState(() => _choice = _choice.withNote(note)),
          onClose: _closeReason,
        ),
      );
    }
    final flight = _flight;
    final to = flight == null ? null : _seatRect;
    if (flight == null || to == null) return null;
    return Stack(
      children: [
        PartnerSeatFlyingDisc(
          key: ValueKey('flight-${flight.person.userId}'),
          flight: flight,
          to: to,
          onLanded: () => setState(() => _flight = null),
        ),
      ],
    );
  }
}
