import 'package:flutter/material.dart';

import '../../../domain/agenda/agenda_pass_logic.dart';
import '../../../domain/agenda/athlete_agenda_models.dart';
import 'agenda_blank_pass.dart';
import 'agenda_pass_card_face.dart';
import 'agenda_pass_card_parts.dart';
import 'agenda_pass_palette.dart';

/// Os textos de um passe em branco: a aba, o botão laranja e a face.
class AgendaBlankPassCopy {
  const AgendaBlankPassCopy({
    required this.tab,
    required this.action,
    required this.color,
    required this.face,
  });

  final String tab;
  final String action;
  final Color color;
  final AgendaPassFaceData face;
}

/// [freeArenas] é a contagem real de arenas com horário livre hoje. Zero
/// (carregando, falha ou nenhuma): o passe de reservas fica sem número.
AgendaBlankPassCopy agendaBlankPassCopy(
  AgendaBlankPassKind kind, {
  int freeArenas = 0,
  String proximityPhrase = '',
}) => switch (kind) {
  AgendaBlankPassKind.rentals => _copy(
    AthleteAgendaItemKind.rental,
    tab: 'Reservas',
    action: 'Reservar quadra',
    title: 'Sem jogos marcados.',
    subtitle: 'Chame a galera pra jogar.',
    hero: _rentalsHero(freeArenas, proximityPhrase.trim()),
    fields: const [
      AgendaPassFieldSpec.blank('HORÁRIO', 72),
      AgendaPassFieldSpec.blank('QUADRA', 46),
      AgendaPassFieldSpec.blank('QUEM VAI', 64),
    ],
    note: 'Sua reserva vira um passe como este',
  ),
  AgendaBlankPassKind.tournaments => _copy(
    AthleteAgendaItemKind.tournament,
    tab: 'Torneios',
    action: 'Ver torneios',
    title: 'Entre na chave.',
    subtitle: 'Inscreva-se e acompanhe tudo por aqui.',
    hero: const AgendaPassHero(
      eyebrow: 'NO DIA DO EVENTO',
      value: 'Sua partida',
      isWord: true,
    ),
    fields: const [
      AgendaPassFieldSpec.blank('HORÁRIO', 46),
      AgendaPassFieldSpec.blank('QUADRA', 46),
      AgendaPassFieldSpec.blank('CONTRA', 92),
    ],
    note: 'Horário, quadra e chamada ao vivo',
  ),
  AgendaBlankPassKind.classes => _copy(
    AthleteAgendaItemKind.classSession,
    tab: 'Aulas',
    action: 'Ver treinos',
    title: 'Comece a treinar.',
    subtitle: 'Aulas com professor, na arena ou no CT.',
    hero: const AgendaPassHero(
      eyebrow: 'TODA SEMANA',
      value: 'Seu treino',
      isWord: true,
    ),
    fields: const [
      AgendaPassFieldSpec.blank('HORÁRIO', 72),
      AgendaPassFieldSpec.blank('QUADRA', 46),
      AgendaPassFieldSpec.blank('PROFESSOR', 72),
    ],
    note: 'Horário, quadra e presença em um lugar',
  ),
  AgendaBlankPassKind.friendly => _copy(
    AthleteAgendaItemKind.friendlyMatch,
    tab: 'Bora Jogar',
    action: 'Achar um jogo',
    title: 'Falta parceiro?',
    subtitle: 'Combine um jogo com outro atleta.',
    hero: const AgendaPassHero(
      eyebrow: 'JOGO COMBINADO',
      value: 'Bora Jogar',
      isWord: true,
    ),
    fields: const [
      AgendaPassFieldSpec.blank('HORÁRIO', 72),
      AgendaPassFieldSpec.blank('LOCAL', 62),
      AgendaPassFieldSpec.blank('COM QUEM', 72),
    ],
    note: 'Confirmou, entra na sua agenda',
  ),
};

AgendaPassHero _rentalsHero(int freeArenas, String proximityPhrase) {
  if (freeArenas <= 0) {
    return const AgendaPassHero(
      eyebrow: 'QUANDO QUISER',
      value: 'Sua quadra',
      isWord: true,
    );
  }
  return AgendaPassHero(
    eyebrow: proximityPhrase.isEmpty ? 'HOJE' : proximityPhrase.toUpperCase(),
    value: '$freeArenas',
    unit: freeArenas == 1 ? 'arena livre' : 'arenas livres',
  );
}

AgendaBlankPassCopy _copy(
  AthleteAgendaItemKind kind, {
  required String tab,
  required String action,
  required String title,
  required String subtitle,
  required AgendaPassHero hero,
  required List<AgendaPassFieldSpec> fields,
  required String note,
}) => AgendaBlankPassCopy(
  tab: tab,
  action: action,
  color: agendaPassKindColor(kind),
  face: AgendaPassFaceData(
    icon: agendaPassKindIcon(kind),
    kindLabel: tab,
    whenLabel: 'Agenda livre',
    title: title,
    subtitle: subtitle,
    hero: hero,
    fields: fields,
    footer: AgendaPassFooter(note: note),
  ),
);
