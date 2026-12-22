import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/nexa_share.dart';
import '../application/tournament_voting_actions.dart';
import '../application/tournament_voting_providers.dart';
import '../domain/tournament_voting.dart';
import '../domain/tournament_voting_card_logic.dart';
import '../domain/tournament_voting_logic.dart';
import '../domain/tournament_voting_page_logic.dart';
import '../domain/voting_share.dart';
import 'widgets/voting_choose_view.dart';
import 'widgets/tournament_voting_card_parts.dart';
import 'widgets/voting_final_stretch_view.dart';
import 'widgets/voting_header.dart';
import 'widgets/voting_page_parts.dart';
import 'widgets/voting_pending_phone_view.dart';
import 'widgets/voting_registered_view.dart';
import 'widgets/voting_result_view.dart';
import 'widgets/voting_status_views.dart';

const _pageTitle = 'Votação do destaque';

/// Votação do destaque de uma categoria (`/torneios/:tid/destaque/:cat`):
/// escolher (A2), voto registrado (A3), reta final (A4), celular (A5) e o
/// resultado (R1), escolhidos por `votingScreenState`. Tudo ao vivo: a fase
/// muda sem recarregar.
class TournamentVotingPage extends ConsumerStatefulWidget {
  const TournamentVotingPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
  });

  final String tournamentId;
  final String categoryId;

  @override
  ConsumerState<TournamentVotingPage> createState() =>
      _TournamentVotingPageState();
}

class _TournamentVotingPageState extends ConsumerState<TournamentVotingPage> {
  String? _selectedUid;
  bool _changing = false;
  bool _busy = false;
  String? _error;

  /// Voto que acabou de ser feito aqui, até o listener trazer o voto do
  /// servidor: a tela não volta a "escolher" enquanto o stream reabre (RD5).
  VotingBallot? _localBallot;

  /// Voto do servidor quando este voto começou: o mesmo voltando é eco velho;
  /// um diferente é estado novo (trocado em outro aparelho) e vence o local.
  VotingBallot? _remoteBeforeCast;

  VotingKey get _key =>
      (tournamentId: widget.tournamentId, categoryId: widget.categoryId);

  @override
  Widget build(BuildContext context) {
    ref.listen(myVotingBallotProvider(_key), (_, next) {
      // Recarregando guarda o valor de antes do voto: não decide nada.
      if (next.isLoading) return;
      final local = _localBallot;
      if (local == null) return;
      // Vale o servidor quando ele traz o mesmo candidato (A5 não sobrevive a
      // uma promoção feita em outro lugar) ou um voto novo de outro aparelho.
      if (votingLocalBallotSettled(
        local: local,
        remote: next.valueOrNull,
        remoteBeforeCast: _remoteBeforeCast,
      )) {
        setState(() => _localBallot = null);
      }
    });

    final standingsAsync = ref.watch(votingStandingProvider(_key));
    final ballotAsync = ref.watch(myVotingBallotProvider(_key));
    final standings = standingsAsync.valueOrNull;
    if (standingsAsync.hasError && standings == null) {
      return _scaffold(
        title: const Text(_pageTitle),
        body: VotingMessageView(
          title: _pageTitle,
          body: friendlyErrorMessage(
            standingsAsync.error!,
            action: 'Não foi possível carregar a votação',
          ),
          actionLabel: 'Tentar de novo',
          onAction: () => ref.invalidate(
            votingStandingsByCategoryProvider(widget.tournamentId),
          ),
        ),
      );
    }
    if (!standingsAsync.hasValue || !ballotAsync.hasValue) {
      return _scaffold(
        title: const Text(_pageTitle),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final ballot = _localBallot ?? ballotAsync.valueOrNull;
    final state = votingScreenState(standings: standings, myBallot: ballot);
    if (standings == null || state == VotingScreenState.unavailable) {
      return _scaffold(
        title: const Text(_pageTitle),
        body: const VotingMessageView(
          title: 'Esta votação não está disponível',
          body: 'O link pode estar incompleto, ou a votação desta categoria '
              'foi desligada.',
        ),
      );
    }
    return _stateScaffold(state, standings, ballot);
  }

  /// Tela de cada estado (A2–A5, encerrada, R1).
  Widget _stateScaffold(
    VotingScreenState state,
    VotingStandings standings,
    VotingBallot? ballot,
  ) {
    final categoryName = ref.watch(votingCategoryNameProvider(_key));
    final viewerUid = ref.watch(votingUidProvider);
    final counted = hasCountedBallot(standings, ballot) ? ballot : null;
    final currentVoteUid = votingPreselectedUid(
      standings: standings,
      viewerUid: viewerUid,
      ballot: counted,
    );
    final chosenUid = _selectedUid ?? currentVoteUid;
    const title = VotingAppBarText(_pageTitle);
    final isCandidate = viewerIsCandidate(standings, viewerUid);
    VotingHeader header(List<VotingTag> tags) => VotingHeader(
          standings: standings,
          categoryName: categoryName,
          awardLabel: _awardLabel(standings),
          tags: tags,
        );
    final weightTag = [
      if (isCandidate)
        const VotingTag(label: 'Seu voto vale 3', tone: VotingTagTone.weight),
    ];
    final openHeader = header([
      const VotingTag(label: 'Votação aberta', tone: VotingTagTone.open),
      ...weightTag,
    ]);

    switch (state) {
      case VotingScreenState.unavailable:
      case VotingScreenState.choose:
        return _scaffold(
          title: title,
          body: _chooseView(standings, viewerUid, chosenUid, null, openHeader),
        );
      case VotingScreenState.voted:
        return _scaffold(
          title: title,
          body: _changing
              ? _chooseView(
                  standings,
                  viewerUid,
                  chosenUid,
                  currentVoteUid,
                  openHeader,
                )
              : VotingRegisteredView(
                  header: openHeader,
                  standings: standings,
                  ballot: ballot!,
                  onShare: _share,
                  onChange: _startChange,
                ),
        );
      case VotingScreenState.finalStretch:
        return _scaffold(
          title: title,
          body: VotingFinalStretchView(
            header: header([
              const VotingTag(label: 'Reta final', tone: VotingTagTone.hidden),
              ...weightTag,
            ]),
            standings: standings,
            viewerUid: viewerUid,
            chosenUid: chosenUid,
            currentVoteUid: currentVoteUid,
            busy: _busy,
            error: _error,
            onChoose: _choose,
            onConfirm: () => _vote(chosenUid),
          ),
        );
      case VotingScreenState.pendingPhone:
        return _scaffold(
          title: const VotingAppBarTitle(
            kicker: 'Antes de votar',
            title: 'Confirme seu celular',
          ),
          body: VotingPendingPhoneView(
            candidateName:
                votingCandidateName(standings, ballot!.candidateUid) ?? '',
            candidatePhotoUrl:
                votingCandidate(standings, ballot.candidateUid)?.photoUrl,
            busy: _busy,
            notice: _error,
            onConfirmPhone: () => _confirmPhone(ballot.candidateUid),
          ),
        );
      case VotingScreenState.closedWaiting:
        return _scaffold(
          title: title,
          body: VotingClosedView(
            header: header(const [
              VotingTag(label: 'Votação encerrada', tone: VotingTagTone.hidden),
            ]),
            standings: standings,
            countedBallot: counted,
          ),
        );
      case VotingScreenState.result:
        return _scaffold(
          title: VotingAppBarTitle(
            kicker: categoryName,
            title: 'Resultado da votação',
          ),
          body: VotingResultView(
            standings: standings,
            categoryName: categoryName,
            countedBallot: counted,
            onOpenProfile: _openProfile,
            onShareCard:
                isVotingWinner(standings, viewerUid) ? _openShareCard : null,
          ),
        );
    }
  }

  String _awardLabel(VotingStandings standings) {
    if (standings.awardLabel.isNotEmpty) return standings.awardLabel;
    return ref
            .watch(votingConfigProvider(widget.tournamentId))
            .valueOrNull
            ?.awardName ??
        '';
  }

  Widget _scaffold({required Widget title, required Widget body}) {
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      appBar: AppBar(title: title),
      body: body,
    );
  }

  Widget _chooseView(
    VotingStandings standings,
    String viewerUid,
    String? chosenUid,
    String? currentVoteUid,
    Widget header,
  ) {
    return VotingChooseView(
      header: header,
      standings: standings,
      viewerUid: viewerUid,
      chosenUid: chosenUid,
      currentVoteUid: currentVoteUid,
      busy: _busy,
      error: _error,
      onChoose: _choose,
      onConfirm: () => _vote(chosenUid),
    );
  }

  void _choose(String uid) => setState(() {
        _selectedUid = uid;
        _error = null;
      });

  void _startChange() => setState(() {
        _changing = true;
        _selectedUid = null;
        _error = null;
      });

  Future<String?> _askPhone() async {
    if (!mounted) return null;
    return ref.read(votingPhoneVerifierProvider)(context);
  }

  Future<void> _vote(String? candidateUid) => _run(
        candidateUid,
        (uid) => castVoteWithPhone(
          service: ref.read(tournamentVotingServiceProvider),
          key: _key,
          candidateUid: uid,
          confirmPhone: _askPhone,
        ),
      );

  Future<void> _confirmPhone(String candidateUid) => _run(
        candidateUid,
        (uid) => confirmPhoneAndRevote(
          service: ref.read(tournamentVotingServiceProvider),
          key: _key,
          candidateUid: uid,
          confirmPhone: _askPhone,
        ),
      );

  /// Uma tentativa por vez: o botão não dispara de novo com o voto em curso.
  Future<void> _run(
    String? candidateUid,
    Future<VoteOutcome> Function(String uid) attempt,
  ) async {
    if (_busy || candidateUid == null) return;
    _remoteBeforeCast = ref.read(myVotingBallotProvider(_key)).valueOrNull;
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await attempt(candidateUid);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (outcome) {
        case VoteCounted(:final weight):
          _localBallot = VotingBallot(
            candidateUid: candidateUid,
            weight: weight,
          );
          _changing = false;
          _selectedUid = null;
        case VotePendingPhone(:final notice):
          _localBallot = VotingBallot(
            candidateUid: candidateUid,
            weight: _localBallot?.weight ?? 1,
            pendingPhone: true,
          );
          _changing = false;
          _selectedUid = null;
          _error = notice;
        case VoteFailed(:final message):
          _error = message;
      }
    });
    if (outcome is! VoteFailed) ref.invalidate(myVotingBallotProvider(_key));
  }

  Future<void> _share() async {
    await nexaShareUri(
      context,
      votingShareUri(widget.tournamentId, widget.categoryId),
    );
  }

  void _openShareCard() {
    context.pushNamed(
      AppRouteNames.tournamentVotingCard,
      pathParameters: {
        'tournamentId': widget.tournamentId,
        'categoryId': widget.categoryId,
      },
    );
  }

  void _openProfile(String uid) {
    context.pushNamed(
      AppRouteNames.athleteProfile,
      queryParameters: {'userId': uid},
    );
  }
}
