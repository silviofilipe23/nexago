import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/profiles/users_repository.dart';
import '../../../../tournaments/domain/focus/focus_views_logic.dart';
import '../../../../tournaments/domain/tournament_partner_invite.dart';
import '../../../domain/athlete_display_name.dart';
import '../../../domain/athlete_home_pending_items.dart';
import '../../../domain/athlete_profile_providers.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../../../domain/home_pile/home_pile_providers.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_style.dart';
import 'home_pile_palette.dart';

/// O que cada tipo de cartão põe no miolo: as faixas, o fundo e o que vai por
/// cima de tudo. Os botões e a conta da altura são do `HomePileCardBody`.
@immutable
class HomePileBodyPlan {
  const HomePileBodyPlan({
    required this.ink,
    required this.slots,
    this.backdrop,
    this.outline,
  });

  final HomePileInk ink;
  final List<HomePileSlot> slots;

  /// Foto atrás do miolo inteiro, botões incluídos.
  final Widget? backdrop;

  /// Traço em volta do cartão (a hora final do Focus).
  final Widget? outline;
}

/// O que um miolo precisa para se desenhar.
@immutable
class HomePileBodyContext {
  const HomePileBodyContext({required this.palette, required this.metrics});

  final HomePilePalette palette;
  final HomePileBodyMetrics metrics;

  HomePileInk get ink => HomePileInk.of(palette);

  /// Uma linha de texto que corta com reticências.
  HomePileSlot line(
    String text,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
    double gap = 0,
    int? drop,
  }) => HomePileSlot(
    height: metrics.line(size),
    gap: gap,
    drop: drop,
    child: HomePileLine(text, style: homePileText(size, color, weight: weight)),
  );

  /// Texto de apoio que quebra em até [maxLines].
  HomePileSlot paragraph(
    String text,
    double size,
    Color color, {
    int maxLines = 2,
    double gap = 0,
    int? drop,
  }) => HomePileSlot(
    height: metrics.line(size, 1.38) * maxLines,
    minHeight: metrics.line(size, 1.38),
    gap: gap,
    drop: drop,
    child: LayoutBuilder(
      builder: (context, constraints) => Text(
        text,
        maxLines: (constraints.maxHeight / metrics.line(size, 1.38))
            .floor()
            .clamp(1, maxLines),
        overflow: TextOverflow.ellipsis,
        style: homePileText(
          size,
          color,
          weight: FontWeight.w500,
          line: size * 1.34,
        ),
      ),
    ),
  );

  /// Título na maior letra que couber em [height].
  HomePileSlot title(
    String text, {
    required Color color,
    double height = 88,
    double minHeight = 30,
    double? maxHeight,
    double maxSize = 40,
    int maxLines = 2,
    double gap = 0,
    FontWeight weight = FontWeight.w800,
  }) => HomePileSlot(
    height: height,
    minHeight: minHeight,
    maxHeight: maxHeight,
    gap: gap,
    child: LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.bottomLeft,
        child: HomePileFitTitle(
          text,
          height: constraints.maxHeight,
          maxSize: maxSize * metrics.growth,
          maxLines: maxLines,
          color: color,
          weight: weight,
        ),
      ),
    ),
  );

  /// O número grande, do tamanho da faixa.
  HomePileSlot number(
    String text, {
    required Color color,
    double height = 76,
    double minHeight = 38,
    double maxHeight = 92,
    double gap = 0,
    FontWeight weight = FontWeight.w700,
    InlineSpan? prefix,
    InlineSpan? suffix,
  }) => HomePileSlot(
    height: height,
    minHeight: minHeight,
    maxHeight: maxHeight,
    gap: gap,
    // A Sora tem respiro à esquerda do algarismo: alinha com o texto.
    inset: kHomePileTextInset - 3,
    child: LayoutBuilder(
      builder: (context, constraints) => HomePileBigNumber(
        text,
        height: constraints.maxHeight,
        color: color,
        weight: weight,
        prefix: prefix,
        suffix: suffix,
      ),
    ),
  );
}

/// Texto que anda com o relógio. Só ele assiste o minuto: o resto do cartão
/// não é refeito.
class HomePileCountdown extends ConsumerWidget {
  const HomePileCountdown({
    super.key,
    required this.labelOf,
    required this.style,
  });

  final String Function(DateTime now) labelOf;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      HomePileLine(labelOf(ref.watch(homePileMinuteProvider)), style: style);
}

/// "Hoje, em 1h20"; fora de hoje, só o dia.
String homePileStartsInLabel(String dayLabel, DateTime startsAt, DateTime now) {
  if (!startsAt.isAfter(now)) return '$dayLabel, já começou';
  if (dayLabel != 'Hoje') return dayLabel;
  final label = countdownLabelOf(startsAt, now) ?? '';
  return label.startsWith('começa em ')
      ? '$dayLabel, em ${label.substring('começa em '.length)}'
      : '$dayLabel, começa agora';
}

/// "Quadra 2, confirmada": junta o que tiver.
String homePileJoined(Iterable<String?> parts) => [
  for (final part in parts)
    if (part != null && part.trim().isNotEmpty) part.trim(),
].join(', ');

/// Iniciais de quem está logado; vazio enquanto o perfil não chega.
String homePileViewerInitials(WidgetRef ref) {
  final profile = ref.watch(athleteProfileProvider).valueOrNull;
  if (profile == null) return '';
  final name = athleteDisplayName(profile, fallback: '');
  return name.isEmpty ? '' : initialsFromDisplayName(name);
}

/// As fotos dos dois lados de um convite de dupla.
@immutable
class HomePilePairPhotos {
  const HomePilePairPhotos({this.viewer, this.partner});

  final String? viewer;
  final String? partner;
}

/// O convite só guarda os nomes: a foto do parceiro vem do perfil público.
/// Em qualquer outro cartão não lê nada.
HomePilePairPhotos homePilePairPhotos(WidgetRef ref, HomePileCard card) {
  if (card is! HomePilePendingCard) return const HomePilePairPhotos();
  final invite = card.item.source;
  if (invite is! TournamentPartnerInvite) return const HomePilePairPhotos();
  final partnerUid = card.kind == HomePendingKind.partnerInviteReceived
      ? invite.inviterUid
      : invite.inviteeUid;
  final viewer = ref
      .watch(athleteProfileProvider)
      .valueOrNull
      ?.avatarUrl
      ?.trim();
  final partner = ref
      .watch(appUserPublicProfileProvider(partnerUid))
      .valueOrNull;
  return HomePilePairPhotos(
    viewer: viewer == null || viewer.isEmpty ? null : viewer,
    partner: appUserProfilePhotoUrl(partner),
  );
}
