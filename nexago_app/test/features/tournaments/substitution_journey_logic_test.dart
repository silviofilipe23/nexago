import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/substitution_journey_logic.dart';

void main() {
  group('substitutionReasonLabels', () {
    test('cobre os 5 motivos do backend', () {
      expect(substitutionReasonLabels, {
        'lesao': 'Lesão',
        'imprevisto': 'Imprevisto pessoal',
        'trabalho': 'Trabalho',
        'viagem': 'Viagem',
        'outro': 'Outro',
      });
    });
  });

  group('substitutionOutcomeOf', () {
    test('pending + vencido => expired', () {
      final expiresAt = DateTime.utc(2026, 8, 31, 10, 0);
      final now = expiresAt.add(const Duration(minutes: 1));
      expect(
        substitutionOutcomeOf('pending', expiresAt, now),
        SubstitutionInviteOutcome.expired,
      );
    });

    test('pending + dentro do prazo => pending', () {
      final expiresAt = DateTime.utc(2026, 8, 31, 10, 0);
      final now = expiresAt.subtract(const Duration(minutes: 1));
      expect(
        substitutionOutcomeOf('pending', expiresAt, now),
        SubstitutionInviteOutcome.pending,
      );
    });

    test('status manda nos demais, mesmo vencido', () {
      final expiresAt = DateTime.utc(2026, 8, 31, 10, 0);
      final now = expiresAt.add(const Duration(days: 1));
      expect(
        substitutionOutcomeOf('accepted', expiresAt, now),
        SubstitutionInviteOutcome.accepted,
      );
      expect(
        substitutionOutcomeOf('declined', expiresAt, now),
        SubstitutionInviteOutcome.declined,
      );
      expect(
        substitutionOutcomeOf('cancelled', expiresAt, now),
        SubstitutionInviteOutcome.cancelled,
      );
      expect(
        substitutionOutcomeOf('expired', expiresAt, now),
        SubstitutionInviteOutcome.expired,
      );
    });

    test('status desconhecido => stale', () {
      final expiresAt = DateTime.utc(2026, 8, 31, 10, 0);
      final now = expiresAt.subtract(const Duration(minutes: 1));
      expect(
        substitutionOutcomeOf('qualquer-coisa', expiresAt, now),
        SubstitutionInviteOutcome.stale,
      );
    });
  });
}
