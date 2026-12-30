import 'wallet_scene.dart';

/// A luz da tela: diz quanto falta sem precisar ler.
enum WalletLight {
  /// Contando, com folga.
  counting,

  /// Contando, no fim.
  low,

  /// Sem contagem.
  open,

  /// Uma parte já está paga: a vaga não vence.
  secured,

  /// Acabou.
  out,
}

/// O que a faixa do prazo mostra.
class WalletDeadline {
  const WalletDeadline({
    required this.light,
    required this.title,
    required this.detail,
    this.litSegments = 0,
    this.clock,
    this.spoken,
  });

  final WalletLight light;

  /// "27:44"; `null` sem contagem.
  final String? clock;

  /// O que o leitor de tela diz do relógio.
  final String? spoken;
  final String title;
  final String detail;

  /// Quantos dos [segments] gomos da fenda estão acesos.
  final int litSegments;

  static const int segments = 30;
  static const Duration lowThreshold = Duration(minutes: 10);
}

/// Monta a faixa do prazo.
///
/// [deadline] é o prazo efetivo (o menor entre a vaga e a cobrança), já nulo
/// quando não há contagem para mostrar. "Não vence mais" só com parcela paga
/// de verdade ([paidParts] > 0).
WalletDeadline walletDeadline({
  required WalletStage stage,
  required DateTime? deadline,
  required DateTime now,
  required Duration window,
  required int parts,
  required int paidParts,
  bool isFullyPaid = false,
  bool isSolo = false,
  bool isWaitingInvite = false,
}) {
  const all = WalletDeadline.segments;
  final paidSegments = isFullyPaid
      ? all
      : (all * paidParts / (parts < 1 ? 1 : parts)).round().clamp(0, all);
  switch (stage) {
    case WalletStage.confirmed:
      return WalletDeadline(
        light: WalletLight.secured,
        title: 'Tudo pago',
        detail: parts < 2 || isSolo
            ? 'Vaga garantida'
            : '$parts de $parts partes',
        litSegments: all,
      );
    case WalletStage.paid:
      return _secured(paidSegments);
    case WalletStage.expired:
      return const WalletDeadline(
        light: WalletLight.out,
        title: '00:00',
        detail: 'Tempo esgotado',
      );
    case WalletStage.cancelled:
      return const WalletDeadline(
        light: WalletLight.out,
        title: 'Vaga liberada',
        detail: 'Nada foi cobrado',
      );
    case WalletStage.choosing:
    case WalletStage.generating:
    case WalletStage.pix:
    case WalletStage.card:
      break;
  }
  if (deadline != null) return _counting(deadline.difference(now), window);
  if (paidParts > 0) return _secured(paidSegments);
  return WalletDeadline(
    light: WalletLight.open,
    title: isWaitingInvite ? 'Vaga reservada' : 'Sem prazo',
    detail: isWaitingInvite ? 'Convite sem resposta' : 'Pague quando puder',
    litSegments: all,
  );
}

WalletDeadline _secured(int lit) => WalletDeadline(
  light: WalletLight.secured,
  title: 'Vaga guardada',
  detail: 'Não vence mais',
  litSegments: lit,
);

WalletDeadline _counting(Duration remaining, Duration window) {
  final left = remaining.isNegative ? Duration.zero : remaining;
  final isLow = left < WalletDeadline.lowThreshold;
  const all = WalletDeadline.segments;
  final lit = (all * left.inSeconds / window.inSeconds).ceil().clamp(0, all);
  return WalletDeadline(
    light: isLow ? WalletLight.low : WalletLight.counting,
    clock: walletClock(left),
    spoken: _spoken(left),
    title: 'para pagar',
    detail: isLow ? 'Resta pouco' : 'e garantir a vaga',
    litSegments: lit,
  );
}

String _spoken(Duration left) {
  final minutes = (left.inSeconds / 60).ceil();
  if (minutes <= 1) return 'Falta menos de 1 minuto para pagar';
  if (minutes < 120) return 'Faltam $minutes minutos para pagar';
  return 'Faltam ${left.inHours} horas para pagar';
}

/// "27:44"; acima de uma hora, "1:12:05"; acima de um dia, "2d 03h".
String walletClock(Duration left) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (left.inDays > 0) return '${left.inDays}d ${two(left.inHours % 24)}h';
  final tail = '${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
  return left.inHours > 0 ? '${left.inHours}:$tail' : tail;
}
