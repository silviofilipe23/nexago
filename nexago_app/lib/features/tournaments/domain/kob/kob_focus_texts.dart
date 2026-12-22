import 'kob_athlete_focus.dart';
import 'kob_athletes.dart';
import 'kob_category.dart';
import 'kob_labels.dart';
import 'kob_match_info.dart';
import 'kob_words.dart';

/// As frases do Rei/Rainha da Praia no Modo Focus. Aqui só há texto: a situação
/// vem pronta de `kobAthleteFocusOf`.

/// "Você joga com Ana contra Bia e Carla."; `null` se o atleta não está no jogo.
String? kobLineupSentence(
  KobMatchInfo info,
  Set<String> myTeamIds,
  KobAthletes athletes,
) {
  for (final id in myTeamIds) {
    final partner = info.partnerOf(id);
    if (partner == null) continue;
    final rivals = athletes.namesOf(info.opponentsOf(id), separator: ' e ');
    return 'Você joga com ${athletes.nameOf(partner)} contra $rivals.';
  }
  return null;
}

/// A frase do próximo jogo. Na final diz também o que está em jogo, que muda
/// conforme o atleta é finalista ou parceiro escolhido.
String? kobNextMatchSentence(
  KobMatchInfo info,
  Set<String> myTeamIds,
  KobAthletes athletes,
  KobWords words,
) {
  final lineup = kobLineupSentence(info, myTeamIds, athletes);
  if (lineup == null || !info.isFinal) return lineup;
  final article = words.isFemale ? 'a' : 'o';
  final isFinalist =
      myTeamIds.contains(info.finalistA) || myTeamIds.contains(info.finalistB);
  if (isFinalist) {
    return '$lineup Se vencer, você é $article ${words.fullTitle}.';
  }
  final finalist = myTeamIds.any((id) => info.sideOf(id) == 'A')
      ? info.finalistA
      : info.finalistB;
  if (finalist.isEmpty) return lineup;
  return '$lineup Se vocês vencerem, o título é de '
      '${athletes.nameOf(finalist)}.';
}

/// "Você terminou a classificatória em 2º lugar no Grupo A."; `null` antes do
/// primeiro jogo do grupo, quando a colocação é só a semeadura.
String? kobStandingSentence(KobAthleteStanding standing) {
  if (!standing.started) return null;
  final group = standing.hasManyGroups ? ' no Grupo ${standing.groupId}' : '';
  final place = 'em ${standing.place}º lugar$group';
  return standing.complete
      ? 'Você terminou a ${kobStageName(standing.stage).toLowerCase()} $place.'
      : 'Você está $place.';
}

/// Quem passa da fase [stage].
String kobCutSentence({
  required KobConfig config,
  required int stage,
  required int groupCount,
  required KobWords words,
}) {
  if (stage >= config.decisiveStage) {
    return '${words.finalistsSentence(
      decisiveGroups: config.decisiveGroupCount,
    )}.';
  }
  final f = words.isFemale;
  final the = f ? 'as' : 'os';
  final total = config.qualifiersOf(stage);
  final next = kobStageName(stage + 1).toLowerCase();
  final perGroup = total ~/ groupCount;
  final extra = total % groupCount;

  if (groupCount == 1) {
    return 'Passam $the $total ${f ? 'primeiras' : 'primeiros'} para a $next.';
  }
  if (perGroup == 0) {
    return 'Passam $the $total melhores entre $the '
        '${f ? 'primeiras colocadas' : 'primeiros colocados'} dos grupos para '
        'a $next.';
  }
  final direct = perGroup == 1
      ? (f ? 'a primeira' : 'o primeiro')
      : '$the $perGroup ${f ? 'primeiras' : 'primeiros'}';
  final wildcards = switch (extra) {
    0 => '',
    1 => ' e ${f ? 'a' : 'o'} melhor entre $the '
        '${words.ordinal(perGroup + 1)}s',
    _ => ' e $the $extra melhores entre $the ${words.ordinal(perGroup + 1)}s',
  };
  final verb = perGroup == 1 && extra == 0 ? 'Passa' : 'Passam';
  return '$verb $direct de cada grupo$wildcards para a $next.';
}

/// "Você folga na rodada 3."; `null` sem folga pela frente.
String? kobRestSentence(List<int> rounds) => switch (rounds) {
      [] => null,
      [final round] => 'Você folga na rodada $round.',
      _ => 'Você folga nas rodadas '
          '${rounds.sublist(0, rounds.length - 1).join(', ')} e ${rounds.last}.',
    };

/// O que o card "Onde você está" diz enquanto há jogo pela frente.
List<String> kobStandingLines(KobAthleteFocus focus, KobWords words) {
  final standing = focus.standing;
  if (standing == null) return const [];
  return [
    if (kobStandingSentence(standing) case final line?) line,
    kobCutSentence(
      config: focus.config,
      stage: standing.stage,
      groupCount: standing.groupCount,
      words: words,
    ),
    if (kobRestSentence(standing.pendingRests) case final line?) line,
  ];
}

class KobFocusMessage {
  const KobFocusMessage({required this.title, required this.body});

  final String title;
  final String body;
}

/// O herói do "Agora" quando não há jogo do atleta pela frente. `null` enquanto
/// ele ainda joga: aí o herói é o próprio jogo.
KobFocusMessage? kobFocusMessage(
  KobAthleteFocus focus,
  KobAthletes athletes,
  KobWords words,
) {
  final f = words.isFemale;
  final standing = focus.standing;
  final podium = focus.podium;
  final partnerId = focus.finalPartnerId;
  final place = standing == null ? null : kobStandingSentence(standing);
  final cut = standing == null
      ? null
      : kobCutSentence(
          config: focus.config,
          stage: standing.stage,
          groupCount: standing.groupCount,
          words: words,
        );
  final titleGoesTo = podium == null
      ? null
      : '${f ? 'A' : 'O'} ${words.fullTitle} é '
          '${athletes.nameOf(podium.champion)}.';
  String join(List<String?> parts) => parts.whereType<String>().join(' ');

  return switch (focus.status) {
    KobCampaignStatus.playing => null,
    KobCampaignStatus.notDrawn => const KobFocusMessage(
        title: 'Seus jogos ainda não saíram',
        body: 'Eles aparecem aqui assim que o organizador montar os grupos.',
      ),
    KobCampaignStatus.waiting => KobFocusMessage(
        title: 'Seus jogos desta fase acabaram',
        body: join([
          place,
          cut,
          switch (standing?.gamesLeft ?? 0) {
            0 => null,
            1 => 'Falta 1 jogo para a fase fechar.',
            final left => 'Faltam $left jogos para a fase fechar.',
          },
        ]),
      ),
    KobCampaignStatus.tied => KobFocusMessage(
        title: 'Empate na linha de corte',
        body: join([place, 'O organizador decide quem passa.']),
      ),
    KobCampaignStatus.advanced => KobFocusMessage(
        title: 'Você passou de fase',
        body: join([
          place,
          'Seus jogos da ${kobStageName((standing?.stage ?? 1) + 1).toLowerCase()} '
              'aparecem aqui quando o organizador montar a fase.',
        ]),
      ),
    KobCampaignStatus.finalist => KobFocusMessage(
        title: 'Você está na final',
        body: 'Escolha ${f ? 'a parceira' : 'o parceiro'} para a final e avise '
            'o organizador: é ele quem registra. O título é só '
            '${f ? 'da finalista' : 'do finalista'} que vencer.',
      ),
    KobCampaignStatus.out => KobFocusMessage(
        title: 'Sua campanha terminou',
        body: join([
          place,
          cut,
          if (focus.isPartnerChoiceOpen)
            '${f ? 'Uma' : 'Um'} finalista ainda pode escolher você para a '
                'final.',
        ]),
      ),
    KobCampaignStatus.finalPartner => KobFocusMessage(
        title: 'Você jogou a final',
        body: join([
          if (partnerId != null) 'Ao lado de ${athletes.nameOf(partnerId)}.',
          titleGoesTo,
        ]),
      ),
    KobCampaignStatus.champion => KobFocusMessage(
        title: 'Você é ${f ? 'a' : 'o'} ${words.fullTitle}!',
        body: partnerId == null
            ? 'O título é seu.'
            : 'Título conquistado ao lado de ${athletes.nameOf(partnerId)}.',
      ),
    KobCampaignStatus.runnerUp => KobFocusMessage(
        title: 'Você ficou com o vice',
        body: titleGoesTo ?? '',
      ),
    KobCampaignStatus.third => KobFocusMessage(
        title: 'Você ficou em 3º lugar',
        body: titleGoesTo ?? 'Só faltou a final.',
      ),
  };
}
