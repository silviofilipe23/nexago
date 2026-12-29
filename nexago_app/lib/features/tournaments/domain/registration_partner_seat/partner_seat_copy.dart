import '../../../../core/search/search_keywords.dart';

/// O que a vaga já é antes do convite.
enum PartnerSeatReservation {
  /// Ainda não existe inscrição: ela nasce no aceite.
  none,

  /// A atleta guardou a vaga e falta pagar.
  held,

  /// A vaga já foi paga por inteiro.
  paid,
}

/// Uma saída além de sentar alguém.
enum PartnerSeatExitKind { link, hold, payFull }

class PartnerSeatExit {
  const PartnerSeatExit({
    required this.kind,
    required this.title,
    required this.note,
  });

  static const link = PartnerSeatExit(
    kind: PartnerSeatExitKind.link,
    title: 'Convidar por link',
    note: 'Para quem ainda não tem conta',
  );

  static const hold = PartnerSeatExit(
    kind: PartnerSeatExitKind.hold,
    title: 'Guardar minha vaga',
    note: 'Reserve agora e encontre sua dupla depois',
  );

  static PartnerSeatExit payFull(String total) => PartnerSeatExit(
    kind: PartnerSeatExitKind.payFull,
    title: 'Garantir vaga pagando o valor integral',
    note: '$total e sua dupla entra sem taxa',
  );

  final PartnerSeatExitKind kind;
  final String title;
  final String note;
}

/// As frases da tela que dependem da variante. "Dupla" só aparece fora da
/// equipe, e nenhuma frase presume o gênero de ninguém.
class PartnerSeatCopy {
  const PartnerSeatCopy({
    required this.isTeam,
    required this.reservation,
    required this.hasFee,
    this.size = 2,
    this.hasPendingInvite = false,
  });

  final bool isTeam;
  final PartnerSeatReservation reservation;
  final bool hasFee;
  final int size;

  /// Já há convite sem resposta nesta vaga.
  final bool hasPendingInvite;

  /// O passo do wizard, no cabeçalho.
  String get step => isTeam ? 'Elenco' : 'Parceiro';

  String get title =>
      isTeam ? 'Quem completa a equipe?' : 'Quem joga com você?';

  /// O botão de convidar. [hasFailed]: a tentativa anterior não chegou.
  String inviteLabel(String firstName, {bool hasFailed = false}) {
    if (isTeam) return 'Convidar para a equipe';
    return hasFailed ? 'Convidar $firstName de novo' : 'Convidar $firstName';
  }

  String inviteNote(String firstName) {
    if (isTeam) return '$firstName entra no elenco ao aceitar';
    if (reservation != PartnerSeatReservation.none) {
      return '$firstName entra na vaga que você guardou';
    }
    return hasFee
        ? 'Vaga e pagamento só depois do aceite'
        : 'A vaga nasce no aceite';
  }

  static const String sending = 'Enviando o convite';
  static const String failed = 'Não foi possível enviar o convite.';
  static const String failedHint = 'Tente novamente.';

  /// O que acontece depois do convite.
  List<({String title, String note})> get steps => [
    (title: 'Convite', note: 'chega um aviso'),
    (title: 'Aceite', note: isTeam ? 'entra no elenco' : 'a vaga nasce'),
    if (hasFee)
      (title: 'Pagamento', note: 'em ${size == 2 ? 'duas' : size} partes'),
  ];

  /// A nota verde de quem já tem a vaga; `null` quando ela não existe.
  ({String title, String note})? get reservationNote {
    if (isTeam || reservation == PartnerSeatReservation.none) return null;
    if (hasPendingInvite) {
      return (
        title: 'Convite enviado!',
        note: 'Agora é só aguardar a resposta.',
      );
    }
    return reservation == PartnerSeatReservation.paid
        ? (title: 'Vaga garantida!', note: 'Sua dupla entra sem taxa.')
        : (title: 'Vaga reservada!', note: 'Agora busque e convide sua dupla.');
  }

  /// A despedida depois do envio. Com [missingSteps] quem foi convidado ainda
  /// não consegue aceitar: a tela espera a atleta ler.
  PartnerSeatSent sent(String firstName, {String? missingSteps}) {
    if (missingSteps != null) {
      final missing = missingSteps.trim();
      return PartnerSeatSent(
        title: 'Convite enviado!',
        body:
            'Avise $firstName: falta completar '
            '${missing.isEmpty ? 'o cadastro' : missing} no perfil para poder '
            'aceitar.',
        needsReading: true,
      );
    }
    return PartnerSeatSent(
      title: 'Convite enviado para $firstName.',
      body: isTeam
          ? '$firstName entra no elenco ao aceitar.'
          : reservation == PartnerSeatReservation.none
          ? 'A vaga nasce quando $firstName aceitar.'
          : '$firstName entra na vaga que você guardou.',
    );
  }
}

class PartnerSeatSent {
  const PartnerSeatSent({
    required this.title,
    required this.body,
    this.needsReading = false,
  });

  final String title;
  final String body;

  /// Há recado para ler: quem segue é a atleta, e não o relógio.
  final bool needsReading;
}

/// "falta 1 letra" enquanto o texto não chega a [minimum]; `null` vazio ou
/// quando já dá para buscar.
String? partnerSearchMissingLetters(String text, {required int minimum}) {
  final typed = normalizeSearchTerm(text).length;
  final missing = minimum - typed;
  if (typed == 0 || missing <= 0) return null;
  return missing == 1 ? 'falta 1 letra' : 'faltam $missing letras';
}
