import 'package:flutter/foundation.dart';

import '../registration_partner_seat/partner_seat_person.dart';

/// O que já foi escolhido na troca, antes do convite.
@immutable
class PartnerSwapChoice {
  const PartnerSwapChoice({
    this.leavingUid,
    this.entering,
    this.reason,
    this.note = '',
  });

  /// `null` enquanto a equipe não aponta quem sai.
  final String? leavingUid;
  final PartnerSeatPerson? entering;

  /// Uma chave de `substitutionReasonLabels`.
  final String? reason;
  final String note;

  /// O limite do servidor.
  static const int noteLimit = 300;

  bool get hasNote => note.trim().isNotEmpty;

  /// Outra pessoa sai: o motivo era de quem saía antes.
  PartnerSwapChoice leave(String? uid, {bool keepsEntering = true}) =>
      PartnerSwapChoice(
        leavingUid: uid,
        entering: keepsEntering ? entering : null,
      );

  PartnerSwapChoice enter(PartnerSeatPerson? person) => PartnerSwapChoice(
    leavingUid: leavingUid,
    entering: person,
    reason: reason,
    note: note,
  );

  PartnerSwapChoice withReason(String? reason) => PartnerSwapChoice(
    leavingUid: leavingUid,
    entering: entering,
    reason: reason,
    note: note,
  );

  PartnerSwapChoice withNote(String note) => PartnerSwapChoice(
    leavingUid: leavingUid,
    entering: entering,
    reason: reason,
    note: note,
  );
}
