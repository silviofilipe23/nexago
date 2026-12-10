import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/ui/nexa_share.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../domain/arena_booking_allocation.dart';
import '../../cashback/presentation/widgets/cashback_earned_note.dart';
import '../domain/arena_booking_labels.dart';
import '../domain/arena_booking_success_actions.dart';
import '../domain/arena_booking_success_args.dart';
import '../domain/arenas_providers.dart';
import '../domain/booking_story.dart';
import 'arena_booking_navigation.dart';
import 'booking_story_page.dart';
import 'widgets/booking_success/booking_success_action_grid.dart';
import 'widgets/booking_success/booking_success_confetti.dart';
import 'widgets/booking_success/booking_success_header.dart';
import 'widgets/booking_success/booking_success_ticket_card.dart';

export '../domain/arena_booking_success_args.dart' show BookingSuccessArgs;

/// Confirmação após `createBookingAtomically` ou PIX pago.
class BookingSuccessPage extends ConsumerWidget {
  const BookingSuccessPage({super.key, this.args});

  final BookingSuccessArgs? args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = GoRouterState.of(context);
    final q = state.uri.queryParameters;
    final extraFromState = state.extra is BookingSuccessArgs
        ? state.extra! as BookingSuccessArgs
        : null;
    final resolved = _resolveArgs(
      extra: extraFromState ?? args,
      query: q,
      pathArenaId: state.pathParameters['arenaId'],
    );

    if (resolved == null) {
      return _successScaffold(
        body: Center(
          child: TextButton(
            onPressed: () => context.go(AppRoutes.discover),
            child: Text('Voltar ao início'),
          ),
        ),
      );
    }

    final arenaAsync = resolved.arenaId.isNotEmpty
        ? ref.watch(arenaByIdProvider(resolved.arenaId))
        : null;
    final arena = arenaAsync?.valueOrNull;

    final bookingId = resolved.primaryBookingId ?? '';
    final paymentSubtitle = ArenaBookingSuccessActions.formatPaymentSubtitle(
      paymentApproved: resolved.paymentApproved,
      amountReais: resolved.amountReais,
      bookingId: bookingId.isEmpty ? '—' : bookingId,
    );
    final ticketDate = formatTicketDateCompact(resolved.dateKey);
    final ticketTime = _ticketTimeRange(resolved.startTime, resolved.endTime);
    final locationLabel = '${resolved.arenaName} · ${resolved.courtName}';
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    final confettiFallHeight = statusBarHeight + 300;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: 0,
            right: 0,
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topCenter,
                  radius: 1.2,
                  colors: [
                    AppColors.win.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: confettiFallHeight,
            child: IgnorePointer(
              child: BookingSuccessConfetti(statusBarHeight: statusBarHeight),
            ),
          ),
          SafeArea(
            child: FadeSlideIn(
              child: NexaReadableInset(builder: (_, inset) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 28),
                child: Column(
                  children: [
                    BookingSuccessHeader(paymentSubtitle: paymentSubtitle),
                    SizedBox(height: 24),
                    BookingSuccessTicketCard(
                      dateCompact: ticketDate,
                      timeRange: ticketTime,
                      locationLabel: locationLabel,
                      qrPayload: bookingId,
                    ),
                    if (resolved.courtName == kCourtOnArrivalLabel) ...[
                      SizedBox(height: 16),
                      const CourtOnArrivalNote(),
                    ],
                    // Só PIX pago pelo app tem lote de cashback para ouvir.
                    if (resolved.paymentId != null)
                      CashbackEarnedNote(paymentId: resolved.paymentId!),
                    SizedBox(height: 20),
                    BookingSuccessActionGrid(
                      onStory: () => openBookingStory(
                        context,
                        BookingStoryArgs.fromSuccess(resolved),
                      ),
                      onShare: () => _shareBooking(context, resolved),
                      onDirections: () => _openMaps(
                        context,
                        arenaName: resolved.arenaName,
                        locationLabel: arena?.locationLabel,
                        addressLine: arena?.addressLine,
                      ),
                    ),
                    SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () =>
                            openDiscoverAgendaTab(context, ref: ref),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.brand,
                          foregroundColor: AppColors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Ver na agenda',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.discover),
                      child: Text(
                        'Voltar ao início',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.onSurfaceMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              )),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _successScaffold({required Widget body}) {
    return Scaffold(backgroundColor: AppColors.canvas, body: body);
  }

  static String _ticketTimeRange(String start, String end) {
    final s = start.length >= 5 ? start.substring(0, 5) : start;
    final e = end.length >= 5 ? end.substring(0, 5) : end;
    if (s.isEmpty && e.isEmpty) return '—';
    return '$s - $e'.trim();
  }

  Future<void> _shareBooking(
    BuildContext context,
    BookingSuccessArgs resolved,
  ) async {
    final id = resolved.primaryBookingId ?? '';
    final text = ArenaBookingSuccessActions.buildBookingShareMessage(
      arenaName: resolved.arenaName,
      courtName: resolved.courtName,
      dateLabel: resolved.dateLabel,
      timeRangeLabel: resolved.timeRangeLabel,
      bookingId: id,
    );
    await nexaShareText(context, text);
  }

  Future<void> _openMaps(
    BuildContext context, {
    required String arenaName,
    String? locationLabel,
    String? addressLine,
  }) async {
    final query = ArenaBookingSuccessActions.mapsQueryFromArena(
      arenaName: arenaName,
      locationLabel: locationLabel,
      addressLine: addressLine,
    );
    final uri = Uri.parse(ArenaBookingSuccessActions.buildMapsSearchUrl(query));
    if (!await canLaunchUrl(uri)) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          'Não foi possível abrir o Google Maps.',
          isError: true,
        );
      }
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// `paymentId` da query (rota restaurada / deep link); vazio = nenhum.
  static String? _paymentIdFrom(Map<String, String> query) {
    final id = query['paymentId']?.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  static BookingSuccessArgs? _resolveArgs({
    required BookingSuccessArgs? extra,
    required Map<String, String> query,
    String? pathArenaId,
  }) {
    if (extra != null && extra.arenaName.isNotEmpty) {
      return _fillFromQuery(extra, query, pathArenaId);
    }

    final arenaId = (query['arenaId'] ?? pathArenaId ?? '').trim();
    final arenaName = query['arenaName'] ?? 'Arena';
    final courtName = query['courtName'] ?? 'Quadra';
    final dateRaw = query['date'] ?? '';
    final start = query['startTime'] ?? '';
    final end = query['endTime'] ?? '';
    final bookingId = query['bookingId']?.trim();
    final amountRaw = query['amountReais'];
    final payment = query['payment'] ?? '';

    if (dateRaw.length < 10) return null;

    final dateKey = dateRaw.length >= 10 ? dateRaw.substring(0, 10) : dateRaw;
    String dateLabel = dateRaw;
    final d = DateTime.tryParse(dateKey);
    if (d != null) {
      dateLabel = DateFormat('d MMM yyyy', 'pt_BR').format(d);
    }
    final timeRangeLabel = (start.isNotEmpty && end.isNotEmpty)
        ? '$start – $end'
        : '';
    final amount = amountRaw != null ? double.tryParse(amountRaw) : null;
    final paymentApproved = payment == 'pix_ok' || payment == 'mp_ok';

    return BookingSuccessArgs(
      arenaId: arenaId,
      arenaName: arenaName,
      courtName: courtName,
      dateKey: dateKey,
      startTime: start.length >= 5 ? start.substring(0, 5) : start,
      endTime: end.length >= 5 ? end.substring(0, 5) : end,
      dateLabel: dateLabel,
      timeRangeLabel: timeRangeLabel,
      bookingIds: bookingId != null && bookingId.isNotEmpty
          ? <String>[bookingId]
          : const [],
      amountReais: amount,
      paymentApproved: paymentApproved,
      paymentId: _paymentIdFrom(query),
    );
  }

  static BookingSuccessArgs _fillFromQuery(
    BookingSuccessArgs extra,
    Map<String, String> query,
    String? pathArenaId,
  ) {
    final bookingId = extra.primaryBookingId ?? query['bookingId'];
    final payment = query['payment'] ?? '';
    final paymentApproved =
        extra.paymentApproved || payment == 'pix_ok' || payment == 'mp_ok';
    final amountRaw = query['amountReais'];
    final amount =
        extra.amountReais ??
        (amountRaw != null ? double.tryParse(amountRaw) : null);

    return BookingSuccessArgs(
      arenaId: extra.arenaId.isNotEmpty
          ? extra.arenaId
          : (query['arenaId'] ?? pathArenaId ?? ''),
      arenaName: extra.arenaName,
      courtName: extra.courtName,
      dateKey: extra.dateKey.isNotEmpty
          ? extra.dateKey
          : (query['date']?.length == 10 ? query['date']! : ''),
      startTime: extra.startTime,
      endTime: extra.endTime,
      dateLabel: extra.dateLabel,
      timeRangeLabel: extra.timeRangeLabel,
      bookingIds: extra.bookingIds.isNotEmpty
          ? extra.bookingIds
          : (bookingId != null && bookingId.isNotEmpty
                ? <String>[bookingId]
                : const []),
      amountReais: amount,
      paymentApproved: paymentApproved,
      amountLabel: extra.amountLabel,
      paymentLabel: extra.paymentLabel,
      headline: extra.headline,
      paymentId: extra.paymentId ?? _paymentIdFrom(query),
    );
  }
}

/// Arena "a arena define a quadra": orienta o atleta a procurar a recepção na chegada.
class CourtOnArrivalNote extends StatelessWidget {
  const CourtOnArrivalNote({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pending.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.pending.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.place_outlined, color: AppColors.pending, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kCourtOnArrivalLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.pending,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ao chegar, fale com a recepção: ela indica a sua quadra.',
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onSurfaceMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
