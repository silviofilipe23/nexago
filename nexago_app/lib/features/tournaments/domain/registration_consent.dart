/// Regras da tela de consentimento (LGPD) da inscrição em torneio.
library;

import 'package:flutter/foundation.dart';

import '../../../core/formatting/br_phone_format.dart';
import '../../athlete/domain/athlete_display_name.dart';
import '../../athlete/domain/athlete_profile.dart';
import '../../athlete/domain/athlete_profile_options.dart';
import 'category_level_eligibility.dart';

/// Os dois aceites obrigatórios: as duas METADES do mesmo termo. [title] e
/// [body] são o texto jurídico, na íntegra; [missing] é o que a doca diz que
/// falta.
enum ConsentTerm {
  data(
    title: 'Autorizo o uso dos meus dados para esta inscrição',
    body: 'Inclui cadastro na chave, súmulas e ranking da competição.',
    missing: 'Uso dos meus dados',
  ),
  image(
    title: 'Autorizo o uso da minha imagem nos jogos',
    body: 'Fotos e vídeos da competição em canais do organizador e da nexaGO.',
    missing: 'Uso da minha imagem',
  );

  const ConsentTerm({
    required this.title,
    required this.body,
    required this.missing,
  });

  final String title;
  final String body;
  final String missing;
}

/// O que ainda falta autorizar, na ordem da tela. Vazio libera a inscrição.
List<ConsentTerm> missingConsents(Set<ConsentTerm> given) => [
  for (final term in ConsentTerm.values)
    if (!given.contains(term)) term,
];

/// O que a doca diz enquanto há aceite em [missing]. Com [calling] (o atleta
/// tocou nela assim mesmo), diz por que não segue.
({String title, String subtitle}) consentPrompt(
  List<ConsentTerm> missing, {
  bool calling = false,
}) => missing.length > 1
    ? (
        title: 'Faltam ${missing.length} autorizações',
        subtitle: calling
            ? 'Sem elas, a inscrição não segue'
            : 'Uso dos meus dados e da minha imagem',
      )
    : (
        title: 'Falta 1 autorização',
        subtitle: calling ? 'Necessária para seguir' : missing.single.missing,
      );

/// O opt-in de marketing na tela: o valor salvo no perfil e o que o atleta
/// escolheu por cima dele. O toque sempre vence a leitura, chegue ela quando
/// chegar.
@immutable
class MarketingOptInChoice {
  const MarketingOptInChoice({this.saved, this.chosen});

  /// `null` enquanto a leitura não chegou (ou falhou).
  final bool? saved;

  /// `null` enquanto o atleta não tocou no interruptor.
  final bool? chosen;

  bool get value => chosen ?? saved ?? false;

  /// O que confirmar deve gravar; `null` = nada mudou.
  bool? get pendingWrite => chosen == saved ? null : chosen;

  MarketingOptInChoice toggled() =>
      MarketingOptInChoice(saved: saved, chosen: !value);
}

/// Os dados do atleta que o organizador recebe, como a tela os mostra. Campo
/// nulo = o perfil não tem (ou ainda carrega): a tela mostra só o rótulo.
///
/// Lista fechada: CPF e nascimento não chegam ao organizador (CPF é dado de
/// pagador, vai só ao gateway) e o cartão é pago no checkout do Asaas.
@immutable
class OrganizerSharedData {
  const OrganizerSharedData({
    this.displayName,
    this.names,
    this.phone,
    this.maskedPhone,
    this.level,
  });

  factory OrganizerSharedData.of(
    AthleteProfile? profile, {
    String? tournamentSport,
  }) {
    if (profile == null) return const OrganizerSharedData();
    final displayName = athleteDisplayName(profile, fallback: '');
    final fullName = athleteSecondaryLine(profile);
    final phone = formatPhoneBrDisplay(profile.phoneNumber);
    final rank = CategoryLevelEligibility.declaredAthleteLevelRank(
      profile,
      tournamentSport: tournamentSport,
    );
    return OrganizerSharedData(
      displayName: displayName.isEmpty ? null : displayName,
      names: displayName.isEmpty ? null : [displayName, ?fullName].join(' · '),
      phone: phone,
      maskedPhone: phone == null ? null : _maskPhone(phone),
      level: rank == null ? null : AthleteProfileOptions.labelForRank(rank),
    );
  }

  /// O apelido; sem ele, o nome.
  final String? displayName;

  /// "Bia · Beatriz Martins".
  final String? names;
  final String? phone;

  /// "(48) •••••-0142".
  final String? maskedPhone;

  /// Nível no esporte do torneio.
  final String? level;
}

/// Esconde o miolo de "(48) 99999-0142": sobram o DDD e os quatro do fim.
String _maskPhone(String phone) {
  final start = phone.indexOf(' ') + 1;
  final end = phone.length - 4;
  return phone.replaceRange(
    start,
    end,
    phone.substring(start, end).replaceAll(RegExp(r'\d'), '•'),
  );
}
