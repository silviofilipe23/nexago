import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/birthday_gift_providers.dart';
import '../domain/birthday_gift.dart';

/// "Meu presente": o cupom de aniversário (código, validade, usar na Loja) ou
/// só os parabéns. Abrir a tela marca o presente como aberto.
class BirthdayGiftPage extends ConsumerStatefulWidget {
  const BirthdayGiftPage({super.key, required this.year});

  final int year;

  @override
  ConsumerState<BirthdayGiftPage> createState() => _BirthdayGiftPageState();
}

class _BirthdayGiftPageState extends ConsumerState<BirthdayGiftPage> {
  bool _markedOpened = false;

  void _markOpenedOnce(BirthdayGift gift) {
    if (_markedOpened || gift.openedAt != null || !gift.isDelivered) return;
    _markedOpened = true;
    final uid = ref.read(birthdayGiftUidProvider);
    if (uid.isEmpty) return;
    unawaited(
      ref
          .read(birthdayGiftRepositoryProvider)
          .markOpened(uid, gift.year)
          .catchError((Object e) {
        // Só alimenta o número de "abertos" do backoffice: não incomoda o atleta.
        debugPrint('birthday gift markOpened failed: $e');
      }),
    );
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    showAppSnackBar(context, 'Código $code copiado');
  }

  Future<void> _useInStore(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    showAppSnackBar(context, 'Código copiado: cole no carrinho da Loja');
    context.push(AppRoutes.store);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(birthdayGiftProvider(widget.year));
    final gift = async.valueOrNull;
    if (gift != null) _markOpenedOnce(gift);
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PrizeDrawHeader(
              title: 'Meu presente',
              subtitle: 'Aniversário',
              fallbackLocation: AppRoutes.home,
            ),
            Expanded(
              child: NexaAsyncView<BirthdayGift?>(
                value: async,
                onRetry: () =>
                    ref.invalidate(birthdayGiftProvider(widget.year)),
                errorTitle: 'Não foi possível carregar',
                errorMessage: 'Não foi possível carregar o seu presente.',
                emptyWhen: (g) => g == null || !g.isDelivered,
                empty: const AppEmptyView(
                  icon: Icons.cake_outlined,
                  title: 'Nenhum presente por aqui',
                  subtitle:
                      'Quando for o seu aniversário, o presente da nexaGO '
                      'aparece nesta tela.',
                ),
                data: (g) => g == null ? const SizedBox.shrink() : _content(g),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BirthdayGift gift) {
    final colors = context.themeColors;
    final now = ref.watch(birthdayGiftClockProvider)();
    final coupon = gift.coupon;
    final daysLeft = gift.daysLeft(now);
    final expired = daysLeft != null && daysLeft <= 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        8,
        AppSpacing.screenH,
        32,
      ),
      children: [
        Text(
          gift.title.isEmpty ? 'Feliz aniversário!' : gift.title,
          style: AppTypography.soraRegular(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.1,
            color: colors.onSurface,
          ),
        ),
        if (gift.body.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            gift.body,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (coupon != null)
          _CouponCard(
            coupon: coupon,
            daysLeft: daysLeft,
            onCopy: expired ? null : () => _copy(coupon.code),
          )
        else
          const _GreetingCard(),
        if (coupon != null) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('birthday-gift-use-store'),
            onPressed: expired ? null : () => _useInStore(coupon.code),
            icon: const Icon(Icons.shopping_bag_outlined, size: 18),
            label: Text(expired ? 'Cupom vencido' : 'Usar na Loja'),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Você recebe um presente por ano, no dia do seu aniversário.',
          textAlign: TextAlign.center,
          style: AppTypography.soraRegular(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: colors.onSurfaceMuted,
          ),
        ),
      ],
    );
  }
}

class _CouponCard extends StatelessWidget {
  const _CouponCard({
    required this.coupon,
    required this.daysLeft,
    required this.onCopy,
  });

  final BirthdayCoupon coupon;
  final int? daysLeft;
  final VoidCallback? onCopy;

  static const Color _ink = Color(0xFFF4F4F5);

  @override
  Widget build(BuildContext context) {
    final min = coupon.minOrderCents;
    final details = [
      'Vale até ${birthdayDayMonth(coupon.expiresOn)}',
      birthdayDaysLeftLabel(daysLeft),
      'um uso',
      if (min != null) 'pedido a partir de ${birthdayBrl(min)}',
    ].where((s) => s.isNotEmpty).join(' · ');
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: AppRadii.xlAll,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brand, Color(0xFF7A2A05), Color(0xFF120703)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PRESENTE NEXAGO',
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
                color: _ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${coupon.percent}% off',
              style: AppTypography.soraRegular(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                height: 1,
                color: _ink,
              ),
            ),
            Text(
              'em toda a Loja nexaGO',
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _ink.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 18),
            Material(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: AppRadii.mdAll,
              child: InkWell(
                key: const Key('birthday-gift-copy'),
                borderRadius: AppRadii.mdAll,
                onTap: onCopy,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          coupon.code,
                          style: AppTypography.mono(
                            fontSize: 18,
                            letterSpacing: 2,
                            color: _ink,
                          ),
                        ),
                      ),
                      if (onCopy != null) ...[
                        const Icon(Icons.copy_rounded, color: _ink, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Copiar',
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            color: _ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              details,
              style: AppTypography.soraRegular(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: _ink.withValues(alpha: 0.86),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: AppRadii.xlAll,
      ),
      child: Column(
        children: [
          Icon(Icons.cake_rounded, size: 56, color: colors.brand),
          const SizedBox(height: 12),
          Text(
            'Parabéns da equipe nexaGO!',
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
