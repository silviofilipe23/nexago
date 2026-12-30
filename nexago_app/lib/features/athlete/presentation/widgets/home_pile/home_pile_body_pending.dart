import 'package:flutter/material.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../tournaments/domain/tournament_partner_invite.dart';
import '../../../../tournaments/domain/tournament_review_models.dart';
import '../../../domain/athlete_home_pending_items.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_pair.dart';
import 'home_pile_body_photo.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_receipt.dart';
import 'home_pile_body_style.dart';
import 'home_pile_palette.dart';

/// Miolos de "Pra resolver": cobrança, convite de dupla, avaliação e, para os
/// outros tipos, o molde comum.
HomePileBodyPlan homePilePendingPlan(
  HomePilePendingCard card,
  HomePileBodyContext body, {
  required String viewerInitials,
  HomePilePairPhotos photos = const HomePilePairPhotos(),
}) => switch ((card.kind, card.item.source)) {
  (HomePendingKind.overdueCharges, _) when card.charges.isNotEmpty =>
    _chargePlan(card, body),
  (
    HomePendingKind.partnerInviteReceived ||
        HomePendingKind.partnerInviteWaiting ||
        HomePendingKind.partnerInvitePayment,
    final TournamentPartnerInvite invite,
  ) =>
    _partnerPlan(
      card,
      invite,
      body,
      viewerInitials: viewerInitials,
      photos: photos,
    ),
  (HomePendingKind.tournamentReview, final Object source) => _reviewPlan(
    card,
    body,
    coverUrl: source is TournamentReviewInvite ? source.coverUrl : null,
  ),
  _ => _genericPlan(card, body),
};

// ── Cobrança ─────────────────────────────────────────────────────────────

HomePileBodyPlan _chargePlan(
  HomePilePendingCard card,
  HomePileBodyContext body,
) {
  final ink = body.ink;
  final charges = card.charges;
  final amount = formatBRL(card.chargesTotal);
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      body.number(
        amount.replaceFirst(RegExp(r'^R\$\s*'), ''),
        color: ink.text,
        height: 74,
        prefix: TextSpan(
          text: r'R$',
          style: homePileText(24, ink.accent, weight: FontWeight.w700),
        ),
      ),
      HomePileSlot(
        height: 146,
        minHeight: body.metrics.line(16),
        maxHeight: 156,
        gap: 4,
        // Só no celular deitado: cortado ao meio seria pior.
        drop: 1,
        inset: 10,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxHeight < body.metrics.line(13) * 5.5
              ? _whoIsOwed(card, body)
              : HomePileReceipt(charges: charges, ink: ink),
        ),
      ),
    ],
  );
}

/// No lugar do recibo quando ele não cabe.
Widget _whoIsOwed(HomePilePendingCard card, HomePileBodyContext body) {
  final charges = card.charges;
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: kHomePileTextInset - 10),
    child: Text(
      charges.length == 1
          ? homePileJoined([charges.first.title, charges.first.payee])
          : '${charges.length} cobranças em atraso',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: homePileText(16, body.ink.text, weight: FontWeight.w700),
    ),
  );
}

// ── Convites de dupla ────────────────────────────────────────────────────

/// Recebido: falta só você. Enviado: falta o parceiro, até ele confirmar.
HomePileBodyPlan _partnerPlan(
  HomePilePendingCard card,
  TournamentPartnerInvite invite,
  HomePileBodyContext body, {
  required String viewerInitials,
  required HomePilePairPhotos photos,
}) {
  final ink = body.ink;
  final isReceived = card.kind == HomePendingKind.partnerInviteReceived;
  final viewer = HomePilePairSide(viewerInitials, photoUrl: photos.viewer);
  final HomePilePairSide first;
  final HomePilePairSide second;
  if (isReceived) {
    first = HomePilePairSide.named(
      invite.inviterName,
      photoUrl: photos.partner,
    );
    second = viewer.pending();
  } else {
    first = viewer;
    final partner = HomePilePairSide.named(
      invite.inviteeName,
      photoUrl: photos.partner,
    );
    second = card.kind == HomePendingKind.partnerInviteWaiting
        ? partner.pending()
        : partner;
  }
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      HomePileSlot(
        height: 112,
        minHeight: 60,
        maxHeight: 128,
        drop: 1,
        child: HomePilePair(
          first: first,
          second: second,
          color: body.palette.accent,
          ink: ink,
        ),
      ),
      ..._titleAndSupport(card, body, ink),
    ],
  );
}

List<HomePileSlot> _titleAndSupport(
  HomePilePendingCard card,
  HomePileBodyContext body,
  HomePileInk ink,
) => [
  body.title(
    card.item.title,
    color: ink.text,
    height: 66,
    minHeight: 30,
    maxHeight: 92,
    maxSize: 27,
    maxLines: 3,
    gap: 12,
    weight: FontWeight.w700,
  ),
  // O item separa por "·"; aqui a pontuação é a da frase.
  body.paragraph(
    homePilePlainSubtitle(card.item.subtitle),
    14,
    ink.accent,
    gap: 6,
    drop: 2,
  ),
];

/// "Falta só você · expira em 2 dias" vira "Falta só você, expira em 2 dias".
/// "Toque para ver" sai: aqui quem abre é o botão.
String homePilePlainSubtitle(String subtitle) {
  final parts = subtitle
      .split('·')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty && part != 'toque para ver');
  return [
    ...parts.take(1),
    ...parts.skip(1).map(homePileInSentence),
  ].join(', ');
}

// ── Avaliação ────────────────────────────────────────────────────────────

HomePileBodyPlan _reviewPlan(
  HomePilePendingCard card,
  HomePileBodyContext body, {
  required String? coverUrl,
}) {
  final ink = HomePileInk.onPhoto(AppColors.brand);
  return HomePileBodyPlan(
    ink: ink,
    backdrop: HomePilePhoto(
      asset: HomePilePhotoAsset.podium,
      coverUrl: coverUrl,
      surface: body.palette.surface,
    ),
    slots: [homePilePhotoWindow, ..._titleAndSupport(card, body, ink)],
  );
}

/// O pedaço do miolo em que só a foto aparece.
const HomePileSlot homePilePhotoWindow = HomePileSlot(
  height: 110,
  minHeight: 0,
  maxHeight: 190,
  drop: 1,
  child: SizedBox.shrink(),
);

// ── Molde comum ──────────────────────────────────────────────────────────

HomePileBodyPlan _genericPlan(
  HomePilePendingCard card,
  HomePileBodyContext body,
) {
  final ink = body.ink;
  return HomePileBodyPlan(
    ink: ink,
    slots: [
      HomePileSlot(
        height: 96,
        minHeight: 60,
        maxHeight: 108,
        drop: 1,
        child: _BigIcon(icon: homePileIconOf(card), color: ink.accent),
      ),
      ..._titleAndSupport(card, body, ink),
    ],
  );
}

class _BigIcon extends StatelessWidget {
  const _BigIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.16),
        ),
        child: FractionallySizedBox(
          widthFactor: 0.46,
          heightFactor: 0.46,
          child: FittedBox(child: Icon(icon, color: color)),
        ),
      ),
    ),
  );
}
