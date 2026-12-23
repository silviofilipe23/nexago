import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import '../tournament_cover_image.dart';
import '../tournament_match_live_badge.dart';
import 'poster_atoms.dart';
import 'poster_ticket_stub.dart';

/// Capa do dia do jogo: a foto do torneio vira o ingresso do atleta, com o
/// horário enorme, a quadra e quem está do outro lado. Embaixo, o canhoto.
class PosterTicketHero extends StatelessWidget {
  const PosterTicketHero({
    super.key,
    required this.header,
    required this.ticket,
    required this.onOpenMatch,
    this.onOpenGroup,
  });

  static const double _heightFactor = 0.56;
  static const double _minCoverHeight = 380;
  static const double _maxCoverHeight = 520;

  /// Barra do topo (voltar, nome, compartilhar), abaixo da barra de status.
  static const double _topBarHeight = 68;

  final PosterHeader header;
  final PosterTicket ticket;

  /// Recebe o `matchId` do jogo tocado (o de agora, o anterior ou o próximo).
  final ValueChanged<String> onOpenMatch;
  final ValueChanged<PosterTicketGroup>? onOpenGroup;

  /// Altura da parte com foto. Com texto muito grande ela cresce para caber.
  static double coverHeightFor(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * _heightFactor;
    return height.clamp(_minCoverHeight, _maxCoverHeight).roundToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final hasStub = PosterTicketStub.hasContent(ticket);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: hasStub
              ? BorderRadius.zero
              : const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadii.xl),
                ),
          child: _TicketCover(
            header: header,
            ticket: ticket,
            minHeight: coverHeightFor(context),
            topInset: MediaQuery.paddingOf(context).top + _topBarHeight,
            onTap: () => onOpenMatch(ticket.matchId),
          ),
        ),
        if (hasStub)
          PosterTicketStub(
            ticket: ticket,
            onOpenMatch: onOpenMatch,
            onOpenGroup: onOpenGroup,
          ),
      ],
    );
  }
}

/// A parte com foto. É escura nos dois temas, por isso o conteúdo usa o tema
/// escuro do app (avatares e ponto de "ao vivo" incluídos).
class _TicketCover extends StatelessWidget {
  const _TicketCover({
    required this.header,
    required this.ticket,
    required this.minHeight,
    required this.topInset,
    required this.onTap,
  });

  static final ThemeData _photoTheme = AppTheme.dark;

  /// Teto de decodificação da capa (iPad em 2x não precisa de mais).
  static const int _maxCacheWidth = 1600;

  final PosterHeader header;
  final PosterTicket ticket;
  final double minHeight;
  final double topInset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: _photoTheme,
        child: ColoredBox(
          color: AppColors.surfaceRaised,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Stack(
              alignment: Alignment.bottomLeft,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: TournamentCoverImage(
                      coverUrl: header.coverUrl,
                      sport: header.sport,
                      artAlignment: const Alignment(0.9, 0),
                      memCacheWidth: math.min(cacheWidth, _maxCacheWidth),
                      placeholder: (_) => const _CoverFallback(),
                    ),
                  ),
                ),
                const Positioned.fill(child: _TicketScrim()),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    topInset,
                    AppSpacing.screenH,
                    20,
                  ),
                  child: PosterPressable(
                    onTap: onTap,
                    semanticLabel: _ticketSemantics(ticket),
                    child: _TicketFace(ticket: ticket),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O ingresso lido de uma vez só: "Você joga às 15:40, em 30 min, Quadra 3,
/// contra Carol Nunes e Dani Farias".
String _ticketSemantics(PosterTicket ticket) {
  final time = ticket.timeLabel;
  final isClock = RegExp(r'^\d{1,2}:\d{2}$').hasMatch(time);
  final lead = ticket.isLive
      ? '${ticket.eyebrow}, placar ${time.replaceAll(' × ', ' a ')}'
      : isClock && ticket.eyebrow == 'Você joga'
      ? '${ticket.eyebrow} às $time'
      : '${ticket.eyebrow}, ${isClock ? time : time.toLowerCase()}';
  final countdown = ticket.countdown ?? '';
  final court = ticket.courtLabel ?? '';
  return [
    lead,
    if (countdown.isNotEmpty) countdown,
    if (court.isNotEmpty) court,
    'contra ${ticket.opponentsLabel}',
  ].join(', ');
}

class _TicketFace extends StatelessWidget {
  const _TicketFace({required this.ticket});

  final PosterTicket ticket;

  @override
  Widget build(BuildContext context) {
    final court = ticket.courtLabel ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Eyebrow(ticket: ticket),
        const SizedBox(height: 4),
        _BigTime(label: ticket.timeLabel),
        if (court.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            court,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: AppColors.white,
              height: 40 / 32,
              letterSpacing: -0.8,
            ),
          ),
        ],
        const SizedBox(height: 16),
        _Opponents(ticket: ticket),
      ],
    );
  }
}

/// "Você joga" e a contagem; em quadra, o ponto vermelho pulsando.
class _Eyebrow extends StatelessWidget {
  const _Eyebrow({required this.ticket});

  final PosterTicket ticket;

  @override
  Widget build(BuildContext context) {
    final countdown = ticket.countdown ?? '';
    return Row(
      children: [
        if (ticket.isLive) ...[
          const TournamentMatchCardLiveDot(size: 8),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            ticket.eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 18,
              color: AppColors.white,
              height: 24 / 18,
            ),
          ),
        ),
        if (countdown.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(minHeight: 24),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const BoxDecoration(
              color: AppColors.onSurface,
              borderRadius: AppRadii.pillAll,
            ),
            child: Text(
              countdown,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 12,
                color: AppColors.canvas,
                height: 16 / 12,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// O horário (ou o placar) em 96. É arte de pôster: não segue a escala de
/// texto do aparelho e encolhe sozinho quando a largura não dá.
class _BigTime extends StatelessWidget {
  const _BigTime({required this.label});

  /// O desenho do primeiro número já vem com folga à esquerda.
  static const Offset _opticalNudge = Offset(-5, 0);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: _opticalNudge,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            textHeightBehavior: const TextHeightBehavior(
              leadingDistribution: TextLeadingDistribution.even,
            ),
            style: AppTypography.soraRegular(
              fontSize: 96,
              fontWeight: FontWeight.w800,
              color: AppColors.white,
              height: 1,
              letterSpacing: -3,
            ),
          ),
        ),
      ),
    );
  }
}

class _Opponents extends StatelessWidget {
  const _Opponents({required this.ticket});

  static const Color _leadInk = Color(0xFFC2C2CA);

  final PosterTicket ticket;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (ticket.opponents.isNotEmpty) ...[
          PosterAvatarStack(
            avatars: ticket.opponents,
            size: 44,
            // Equipe grande não pode empurrar o nome para fora.
            overlap: ticket.opponents.length > 2 ? 16 : 4,
            ringColor: AppColors.surfaceRaised,
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ticket.versusLead,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _leadInk,
                  height: 16 / 13,
                ),
              ),
              Text(
                ticket.opponentsLabel,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 16,
                  color: AppColors.white,
                  height: 20 / 16,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Escurece o topo (barra) e a metade de baixo (textos) e termina na cor do
/// canhoto escuro. Mais forte que o do protótipo no meio porque a capa do
/// organizador pode ser clara.
class _TicketScrim extends StatelessWidget {
  const _TicketScrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.06, 0.28, 0.44, 0.60, 0.78, 1],
          colors: [
            AppColors.canvas,
            AppColors.canvas.withValues(alpha: 0.88),
            AppColors.canvas.withValues(alpha: 0.12),
            AppColors.canvas.withValues(alpha: 0.32),
            AppColors.canvas.withValues(alpha: 0.56),
            AppColors.surfaceCard.withValues(alpha: 0.84),
            AppColors.surfaceRaised,
          ],
        ),
      ),
    );
  }
}

/// Sem capa e sem arte do esporte.
class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1A08), AppColors.surfaceCard],
        ),
      ),
    );
  }
}
