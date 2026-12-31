/// Jornada do convite de substituição — lógica pura do lado do app: motivo e o
/// desfecho exibido.
///
/// Puro, sem Flutter/Firestore: `DateTime` entra por parâmetro (nunca
/// `DateTime.now()` interno) para os testes controlarem o relógio.
library;

/// Rótulo PT do motivo declarado — espelha `SUBSTITUTION_REASON_LABELS`
/// (functions/src/tournament-substitution.ts). Mudou lá, mude aqui.
const substitutionReasonLabels = <String, String>{
  'lesao': 'Lesão',
  'imprevisto': 'Imprevisto pessoal',
  'trabalho': 'Trabalho',
  'viagem': 'Viagem',
  'outro': 'Outro',
};

/// Desfecho do convite de substituição exibido na jornada.
enum SubstitutionInviteOutcome {
  pending,
  accepted,
  declined,
  expired,
  cancelled,

  /// Status que o app não reconhece (dado antigo/inesperado) — trata como
  /// encerrado sem inventar um rótulo de sucesso ou falha.
  stale,
}

/// Deriva o desfecho a partir do `status` gravado + do prazo. Pendente que já
/// venceu vira `expired` mesmo antes do backend flipar o campo (lazy expiry);
/// para os demais status, [status] manda sozinho.
SubstitutionInviteOutcome substitutionOutcomeOf(
  String status,
  DateTime expiresAt,
  DateTime now,
) {
  if (status == 'pending' && now.isAfter(expiresAt)) {
    return SubstitutionInviteOutcome.expired;
  }
  switch (status) {
    case 'pending':
      return SubstitutionInviteOutcome.pending;
    case 'accepted':
      return SubstitutionInviteOutcome.accepted;
    case 'declined':
      return SubstitutionInviteOutcome.declined;
    case 'expired':
      return SubstitutionInviteOutcome.expired;
    case 'cancelled':
      return SubstitutionInviteOutcome.cancelled;
    default:
      return SubstitutionInviteOutcome.stale;
  }
}

/// Fração 0..1 do TTL já consumido entre [createdAt] e [expiresAt] — alimenta
/// o anel do prazo. Clampada nos extremos (relógio do cliente pode
/// derivar um pouco do servidor).
double substitutionTtlProgress(
  DateTime createdAt,
  DateTime expiresAt,
  DateTime now,
) {
  final totalMs = expiresAt.difference(createdAt).inMilliseconds;
  if (totalMs <= 0) return 1.0;
  final elapsedMs = now.difference(createdAt).inMilliseconds;
  final fraction = elapsedMs / totalMs;
  if (fraction < 0) return 0.0;
  if (fraction > 1) return 1.0;
  return fraction;
}
