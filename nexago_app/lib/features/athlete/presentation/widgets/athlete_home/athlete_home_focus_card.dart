import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/domain/athlete_tournament_day_logic.dart';
import '../../../../tournaments/domain/athlete_tournament_day_providers.dart';
import '../../../../tournaments/domain/tournament_discovery_providers.dart';
import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../../../../tournaments/presentation/widgets/nexa_duo_avatars.dart';
import '../../../domain/athlete_home_focus_card_logic.dart';
import '../../../domain/athlete_profile_providers.dart';
import 'athlete_home_hero.dart' show athleteHomeHeroAssetFor;
import 'athlete_home_now_hero.dart'
    show AthleteHomeNowTopRow, kAthleteHomeNowHeroHeight;
import 'athlete_home_tour.dart';
import '../../../../tournaments/domain/tournament_matches_logic.dart';

/// Card do Modo Focus na Início, no dia do evento: o "Agora" do protótipo.
///
/// Foto do esporte do atleta de fundo, o torneio na pílula, a partida em
/// letra grande, o adversário, uma linha de estado (contagem, fila da mesa,
/// chamada, ao vivo) e o botão que leva ao Focus. Some quando [athleteFocusHomeTargetProvider] devolve null
/// (fora do dia do evento ou atleta eliminado no mata-mata).
class AthleteHomeFocusCard extends ConsumerWidget {
  const AthleteHomeFocusCard({
    super.key,
    this.bottomGap = AppSpacing.sectionGap,
    this.counterLabel,
    this.padded = true,
  });

  final double bottomGap;

  /// "1 de 3" no carrossel do "Agora".
  final String? counterLabel;

  /// `false` no carrossel: a página já dá as margens.
  final bool padded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(athleteFocusHomeTargetProvider).valueOrNull;
    if (target == null) return const SizedBox.shrink();
    final tournamentId = target.tournamentId;

    AthleteNextMatch? ofTarget(AthleteNextMatch? m) =>
        m?.tournamentId == tournamentId ? m : null;
    // A chamada vem do stream ao vivo; a próxima partida, da leitura do dia.
    final picked =
        ofTarget(ref.watch(athleteCourtCallMatchProvider).valueOrNull) ??
            ofTarget(ref.watch(athleteNextMatchProvider).valueOrNull);

    // Os cards do torneio trazem os nomes das duplas e a partida atualizada
    // (placar, status) — o mesmo stream que o Focus abre logo em seguida.
    TournamentMatchCardViewModel? card;
    if (picked != null) {
      final cards =
          ref.watch(tournamentMatchCardsProvider(tournamentId)).valueOrNull ??
              const <TournamentMatchCardViewModel>[];
      for (final c in cards) {
        if (c.match.id == picked.match.id) {
          card = c;
          break;
        }
      }
    }
    final match = card?.match ?? picked?.match;

    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final background = athleteHomeHeroAssetFor(
      profile?.gender,
      sport: profile?.primarySportFirestoreId ?? profile?.sport,
    );

    final registrations =
        ref.watch(athleteEventDayContextProvider).valueOrNull?.registrations ??
            const [];
    final myTeamIds = <String>{
      for (final r in registrations)
        if (r.tournamentId == tournamentId) r.teamId?.trim() ?? '',
    }..remove('');

    // Alvo do passo do Focus no tour, quando o tour cai no dia do torneio.
    final hero = AthleteHomeTourAnchor(
      target: AthleteHomeTourTarget.focus,
      child: AthleteHomeFocusCardBody(
        tournamentName: target.tournamentName,
        backgroundAsset: background,
        counterLabel: counterLabel,
        match: match,
        opponent: match == null ? null : _opponentOf(match, card, myTeamIds),
        onOpen: () => context.pushNamed(
          AppRouteNames.tournamentFocus,
          pathParameters: {'tournamentId': tournamentId},
        ),
      ),
    );
    if (!padded) return hero;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        bottomGap,
      ),
      child: hero,
    );
  }
}

TournamentMatchCardTeamViewModel? _opponentOf(
  TournamentMatch match,
  TournamentMatchCardViewModel? card,
  Set<String> myTeamIds,
) {
  // King of the Court não tem lado: "vs" uma dupla só seria mentira.
  if (!match.isDuel) return null;
  final iAmA = matchSideOfAnyTeam(match, myTeamIds) == 'A';
  if (card != null) return iAmA ? card.teamB : card.teamA;
  final description =
      (iAmA ? match.teamBDescription : match.teamADescription)?.trim() ?? '';
  if (description.isEmpty) return null;
  return TournamentMatchCardTeamViewModel(
    displayName: description,
    players: const [],
  );
}

/// Altura do card: a foto precisa de espaço acima do texto.
const double kAthleteHomeFocusCardHeight = kAthleteHomeNowHeroHeight;

/// O card é sempre escuro, como o próprio Focus: as cores são as do tema
/// escuro em qualquer tema.
const Color _ink = Color(0xFFF5F5F7);
const Color _inkSoft = Color(0xFFC9C9D0);
const Color _night = Color(0xFF050505);

/// O card em si, sem providers: recebe a partida já escolhida.
@visibleForTesting
class AthleteHomeFocusCardBody extends StatelessWidget {
  const AthleteHomeFocusCardBody({
    super.key,
    required this.tournamentName,
    required this.match,
    required this.opponent,
    required this.onOpen,
    this.backgroundAsset,
    this.counterLabel,
  });

  /// "1 de 3" no canto de cima, no carrossel do "Agora".
  final String? counterLabel;

  final String tournamentName;
  final TournamentMatch? match;
  final TournamentMatchCardTeamViewModel? opponent;
  final VoidCallback onOpen;

  /// Foto de fundo (arte do esporte do atleta). Sem ela, fundo liso escuro.
  final String? backgroundAsset;

  @override
  Widget build(BuildContext context) {
    final mode = homeFocusCardModeOf(match);
    final asset = backgroundAsset;

    final card = ClipRRect(
      key: ValueKey('home-focus-card-${mode.name}'),
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        height: kAthleteHomeFocusCardHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.surfaceCard),
            if (asset != null)
              Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0.24, 0),
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x8C050505),
                    Color(0x00050505),
                    Color(0x59050505),
                    Color(0xF5050505),
                  ],
                  stops: [0, 0.3, 0.5, 0.82],
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: AthleteHomeNowTopRow(
                counterLabel: counterLabel,
                chip: _TournamentPill(
                  mode: mode,
                  tournamentName: tournamentName,
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_eyebrowOf(mode), style: _eyebrowStyle),
                  const SizedBox(height: 6),
                  Text(
                    _titleOf(mode, match),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      letterSpacing: -0.5,
                      height: 34 / 30,
                    ),
                  ),
                  if (match != null) ...[
                    const SizedBox(height: 10),
                    _OpponentRow(opponent: opponent),
                  ],
                  const SizedBox(height: 12),
                  _StatusLine(mode: mode, match: match),
                  const SizedBox(height: 20),
                  _Cta(mode: mode, onPressed: onOpen),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    // O card inteiro abre o Modo Focus, não só o botão — igual aos cards de
    // reserva e treino do "Agora".
    return Semantics(
      button: true,
      label: 'Modo Focus: $tournamentName. Abrir o Modo Focus',
      child: GestureDetector(
        key: const Key('home-focus-card-tap'),
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: card,
      ),
    );
  }
}

String _eyebrowOf(HomeFocusCardMode mode) => switch (mode) {
      HomeFocusCardMode.called => 'A mesa chamou sua dupla',
      HomeFocusCardMode.live => 'Sua partida está rolando',
      HomeFocusCardMode.waiting => 'Modo Focus',
      _ => 'Sua próxima partida',
    };

String _titleOf(HomeFocusCardMode mode, TournamentMatch? match) {
  if (match == null) return 'Sem partida marcada agora';
  if (mode == HomeFocusCardMode.called) {
    final court = matchCourtLabelForCard(match);
    return court.isEmpty ? 'Vá para a quadra agora' : 'Vá para a $court agora';
  }
  return homeFocusHeroTitle(match);
}

final TextStyle _eyebrowStyle = AppTypography.ui(
  fontSize: 13,
  color: _inkSoft,
);

/// "🔥 Hoje · Nome do torneio" no canto de cima; vermelha quando chama.
class _TournamentPill extends StatelessWidget {
  const _TournamentPill({required this.mode, required this.tournamentName});

  final HomeFocusCardMode mode;
  final String tournamentName;

  @override
  Widget build(BuildContext context) {
    final urgent =
        mode == HomeFocusCardMode.called || mode == HomeFocusCardMode.live;
    final label = switch (mode) {
      HomeFocusCardMode.called => 'Chamado pela mesa',
      HomeFocusCardMode.live => 'Ao vivo · $tournamentName',
      _ => 'Hoje · $tournamentName',
    };
    final fg = urgent ? AppColors.white : _night;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color:
            urgent ? AppColors.live : AppColors.brand.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_rounded, size: 14, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.ui(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpponentRow extends StatelessWidget {
  const _OpponentRow({required this.opponent});

  final TournamentMatchCardTeamViewModel? opponent;

  @override
  Widget build(BuildContext context) {
    final players = opponent?.players ?? const [];
    final name = opponent?.displayName.trim() ?? '';
    return Row(
      children: [
        if (players.isNotEmpty) ...[
          NexaDuoAvatars(players: players),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(
            name.isEmpty
                ? 'Adversário a definir'
                : 'vs ${homeFocusOpponentName(name)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: _ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// Ponto colorido e o estado da partida. Com horário, a contagem anda a cada
/// segundo.
class _StatusLine extends StatefulWidget {
  const _StatusLine({required this.mode, required this.match});

  final HomeFocusCardMode mode;
  final TournamentMatch? match;

  @override
  State<_StatusLine> createState() => _StatusLineState();
}

class _StatusLineState extends State<_StatusLine> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(_StatusLine old) {
    super.didUpdateWidget(old);
    _syncTicker();
  }

  void _syncTicker() {
    final ticking = widget.mode == HomeFocusCardMode.countdown;
    if (ticking && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!ticking) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final mode = widget.mode;
    final time = widget.match?.scheduleTime;
    final overdue = mode == HomeFocusCardMode.countdown &&
        time != null &&
        time.isBefore(now);
    final color = switch (mode) {
      HomeFocusCardMode.called || HomeFocusCardMode.live => AppColors.live,
      HomeFocusCardMode.countdown when !overdue => AppColors.brand,
      HomeFocusCardMode.waiting => _inkSoft,
      _ => AppColors.pending,
    };
    return Row(
      key: const Key('home-focus-card-status'),
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            homeFocusStatusLine(mode, widget.match, now),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(fontSize: 14, color: color),
          ),
        ),
      ],
    );
  }
}

/// "Entrar no Modo Focus →". Chamado pela mesa, vira "Estou indo" em vermelho.
class _Cta extends StatelessWidget {
  const _Cta({required this.mode, required this.onPressed});

  final HomeFocusCardMode mode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final called = mode == HomeFocusCardMode.called;
    final fg = called ? AppColors.white : _night;
    return SizedBox(
      height: 52,
      child: FilledButton(
        key: const Key('home-focus-card-cta'),
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: called ? AppColors.live : AppColors.brand,
          foregroundColor: fg,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                called ? 'Estou indo' : 'Entrar no Modo Focus',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ui(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, size: 18, color: fg),
          ],
        ),
      ),
    );
  }
}
