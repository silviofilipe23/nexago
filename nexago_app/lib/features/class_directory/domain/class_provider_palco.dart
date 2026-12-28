import '../../arena/domain/aulas/arena_class_logic.dart'
    show arenaClassWeekdayShort;
import '../../schedule_plans/domain/schedule_plan_logic.dart'
    show scheduleWeekdayLong, scheduleWeekdaysList;
import 'class_directory.dart';
import 'class_directory_logic.dart';

/// Lógica do detalhe de aulas no desenho "Palco" (arena H4 e CT H5): o que a
/// tela escreve e escolhe, em Dart puro. Os rótulos básicos ("3 vagas",
/// "Experimental grátis", "R$ 180", "1,2 km") seguem em
/// `class_directory_logic.dart`.

/// Dias da régua, em ISO: segunda a sábado sempre; domingo só com turma.
List<int> palcoRailWeekdays(List<DirectoryClass> classes) => [
      for (var d = DateTime.monday; d <= DateTime.saturday; d++) d,
      if (directoryWeekdays(classes).contains(DateTime.sunday)) DateTime.sunday,
    ];

/// A turma é do nível do atleta? [athleteLevel] é o código de turma
/// (`intermediario`); `null` = atleta sem nível no perfil. O CT grava texto
/// livre, então compara como `directoryLevelMatches`.
bool palcoIsAthleteLevel(DirectoryClass c, String? athleteLevel) {
  // Sem código, `directoryLevelMatches` casaria com qualquer turma.
  final code = athleteLevel?.trim() ?? '';
  return code.isNotEmpty && directoryLevelMatches(c.level, {code});
}

/// Turma que o dia abre escolhida: a primeira com vaga, e a do nível do atleta
/// passa na frente. `null` quando o dia não tem turma com vaga (lotada nunca
/// entra escolhida: o atleta toca nela para pedir a lista de espera).
/// [dayClasses] já vem em ordem de horário.
DirectoryClass? palcoDefaultClass(
  List<DirectoryClass> dayClasses,
  String? athleteLevel,
) {
  // Pela vaga, e não por `isFull`: turma com capacidade 0 também não tem lugar.
  final open = dayClasses.where((c) => c.openSpots > 0);
  return open.where((c) => palcoIsAthleteLevel(c, athleteLevel)).firstOrNull ??
      open.firstOrNull;
}

/// Um dia na régua.
class PalcoDay {
  const PalcoDay({
    required this.weekday,
    required this.hasClass,
    required this.openSpots,
    required this.hasAthleteLevel,
    required this.isToday,
  });

  /// ISO: 1 = segunda … 7 = domingo.
  final int weekday;

  /// Sem turma o dia aparece apagado ("Sem aula") e não é tocável.
  final bool hasClass;

  /// Soma das vagas das turmas do dia.
  final int openSpots;

  /// Tem turma do nível do atleta (o ponto na cor da origem).
  final bool hasAthleteLevel;
  final bool isToday;

  /// "Seg".
  String get label => arenaClassWeekdayShort(weekday);

  /// "Segunda", para o leitor de tela.
  String get longLabel => scheduleWeekdayLong(weekday);

  /// "3 vagas", "1 vaga", "Lotada" ou "Sem aula".
  String get signal => hasClass ? directorySpotsLabel(openSpots) : 'Sem aula';

  /// "Segunda, hoje. 3 vagas. Tem turma do seu nível".
  String get semanticLabel => [
        isToday ? '$longLabel, hoje' : longLabel,
        signal,
        if (hasAthleteLevel) 'Tem turma do seu nível',
      ].join('. ');
}

/// Os dias de [palcoRailWeekdays], prontos para a régua.
List<PalcoDay> palcoDays(
  List<DirectoryClass> classes, {
  required int today,
  String? athleteLevel,
}) =>
    [
      for (final weekday in palcoRailWeekdays(classes))
        _palcoDay(
          weekday,
          directoryClassesOn(classes, weekday),
          today: today,
          athleteLevel: athleteLevel,
        ),
    ];

PalcoDay _palcoDay(
  int weekday,
  List<DirectoryClass> dayClasses, {
  required int today,
  required String? athleteLevel,
}) =>
    PalcoDay(
      weekday: weekday,
      hasClass: dayClasses.isNotEmpty,
      openSpots: _openSpots(dayClasses),
      hasAthleteLevel:
          dayClasses.any((c) => palcoIsAthleteLevel(c, athleteLevel)),
      isToday: weekday == today,
    );

int _openSpots(List<DirectoryClass> classes) =>
    classes.fold(0, (sum, c) => sum + c.openSpots);

/// Cabeçalho da folha e cápsula do topo.
class PalcoSummary {
  const PalcoSummary({
    required this.title,
    required this.short,
    required this.hasOpening,
    required this.subtitle,
    required this.subtitleIsLevel,
  });

  /// "9 vagas abertas", "1 vaga aberta", "Turmas lotadas" ou, sem turma
  /// nenhuma, "Sem turmas abertas".
  final String title;

  /// Na cápsula: "9 vagas", "1 vaga", "Lotada" ou "Sem turmas".
  final String short;

  /// Verde com vaga; âmbar sem.
  final bool hasOpening;

  /// "Seu nível: Seg, Qua e Sex" quando há turma do nível do atleta; senão
  /// [palcoCountLine].
  final String subtitle;

  /// O subtítulo fala do nível (leva o ponto na cor da origem).
  final bool subtitleIsLevel;
}

PalcoSummary palcoSummary(
  List<DirectoryClass> classes, {
  String? athleteLevel,
}) {
  final spots = _openSpots(classes);
  final levelDays = directoryWeekdays([
    for (final c in classes)
      if (palcoIsAthleteLevel(c, athleteLevel)) c,
  ]);
  final (title, short) = switch (spots) {
    _ when classes.isEmpty => ('Sem turmas abertas', 'Sem turmas'),
    0 => ('Turmas lotadas', directorySpotsLabel(0)),
    1 => ('1 vaga aberta', directorySpotsLabel(1)),
    _ => ('${directorySpotsLabel(spots)} abertas', directorySpotsLabel(spots)),
  };
  return PalcoSummary(
    title: title,
    short: short,
    hasOpening: spots > 0,
    subtitle: levelDays.isEmpty
        ? palcoCountLine(classes)
        : 'Seu nível: ${scheduleWeekdaysList(levelDays)}',
    subtitleIsLevel: levelDays.isNotEmpty,
  );
}

/// "6 turmas · 8 aulas por semana" (singular: "1 turma · 1 aula por semana").
String palcoCountLine(List<DirectoryClass> classes) {
  final lessons = classes.fold(0, (sum, c) => sum + c.weekdays.length);
  return '${_count(classes.length, 'turma', 'turmas')} · '
      '${_count(lessons, 'aula', 'aulas')} por semana';
}

String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

/// Linha em caixa-alta sob o nome, depois da etiqueta da origem: a distância
/// do primeiro local (quando há) e a cidade (quando há). Ex.: `['1,2 km',
/// 'Porto Alegre']`. A tela põe em maiúsculas e junta com " · ".
List<String> palcoStageMeta(ClassProviderDetail d) {
  final km = d.places.firstOrNull?.distanceKm;
  return [
    if (km != null) directoryDistance(km),
    if (d.city.isNotEmpty) d.city,
  ];
}

/// "A partir de": o menor plano mensal; sem mensal, o menor de todos. `null`
/// sem plano. Ex.: `(price: 'R$ 180', unit: '/mês')`.
({String price, String unit})? palcoPriceFrom(List<DirectoryPlan> plans) {
  if (plans.isEmpty) return null;
  // Mesma regra do servidor para o "a partir de" da lista (`priceFrom`).
  final monthly = plans.where((p) => p.kind == 'monthly');
  final pool = monthly.isEmpty ? plans : monthly;
  final cheapest = pool.reduce((a, b) => b.priceReais < a.priceReais ? b : a);
  return (price: directoryPrice(cheapest.priceReais), unit: cheapest.unit);
}

/// Linha de apoio do cartão de plano: "2× por semana", "8 aulas" (pacote com
/// créditos) ou a descrição do plano; vazio sem nada disso.
String palcoPlanDetail(DirectoryPlan p) {
  final perWeek = p.classesPerWeek ?? 0;
  if (perWeek > 0) return '$perWeek× por semana';
  final credits = p.credits ?? 0;
  if (credits > 0) return _count(credits, 'aula', 'aulas');
  return p.description;
}

/// "Cobrado pela arena. Falta avisada com 12h de antecedência vira crédito de
/// reposição." ("pelo centro de treinamento" no CT; sem a 2ª frase quando não
/// há prazo de aviso).
String palcoPlansNote(ClassProviderDetail d) {
  final who = d.isCenter
      ? 'Cobrado pelo centro de treinamento.'
      : 'Cobrado pela arena.';
  final hours = d.makeupNoticeHours ?? 0;
  if (hours <= 0) return who;
  return '$who Falta avisada com ${hours}h de antecedência vira crédito de '
      'reposição.';
}

/// Turmas do programa escolhido (CT); `null` = todas. É a lista de onde partem
/// todas as contas da tela, então deixa de fora a turma sem nenhum dia entre 1
/// e 7: ela somaria vagas no cabeçalho sem aparecer em dia nenhum.
List<DirectoryClass> palcoClassesOf(ClassProviderDetail d, String? programId) =>
    [
      for (final c in d.classes)
        if ((programId == null || c.programId == programId) &&
            c.weekdays.any(_isWeekday))
          c,
    ];

bool _isWeekday(int day) => day >= DateTime.monday && day <= DateTime.sunday;

/// Planos que valem para o programa escolhido (plano sem programa vale para
/// todos); `null` = todos.
List<DirectoryPlan> palcoPlansOf(ClassProviderDetail d, String? programId) =>
    programId == null
        ? d.plans
        : [
            for (final p in d.plans)
              if (p.programIds.isEmpty || p.programIds.contains(programId)) p,
          ];

/// O que o botão da doca faz.
enum PalcoDockAction {
  /// Abre o calendário "Agendar experimental" na turma escolhida.
  bookTrial,

  /// WhatsApp: turma lotada, pedir a lista de espera.
  waitlist,

  /// WhatsApp: turma com vaga num local sem experimental.
  join,

  /// WhatsApp sem turma escolhida.
  contact,
}

/// Cor da condição na doca.
enum PalcoDockTone { open, full, neutral }

/// A doca do pé da tela.
class PalcoDockState {
  const PalcoDockState({
    required this.title,
    required this.when,
    required this.condition,
    required this.tone,
    required this.action,
    required this.actionLabel,
    required this.enabled,
    required this.semanticLabel,
  });

  /// Nome da turma; sem turma escolhida, "Sem vaga na segunda" / "Sem vaga
  /// no sábado" (o dia está lotado mas a semana tem vaga), "Sem vaga na
  /// semana" (nenhuma vaga) ou o nome do local (não há turma nenhuma).
  final String title;

  /// "Seg 19:00" com turma escolhida; vazio sem.
  final String when;

  /// "Experimental grátis", "3 vagas", "Turma lotada", "Escolha a turma e
  /// peça a lista de espera", "Nenhuma turma aberta no momento" ou, quando a
  /// ação é pelo WhatsApp e o local não publicou telefone, "Sem contato
  /// publicado".
  final String condition;
  final PalcoDockTone tone;
  final PalcoDockAction action;

  /// "Agendar", "Lista de espera", "Quero entrar", "Fale com a arena" ou
  /// "Fale com o centro".
  final String actionLabel;

  /// Falso só quando a ação é pelo WhatsApp e não há telefone publicado.
  final bool enabled;

  /// Frase do botão para o leitor de tela, ex.: "Agendar experimental em
  /// Vôlei Intermediário A", "Pedir lista de espera de Beach Iniciante pelo
  /// WhatsApp".
  final String semanticLabel;
}

/// Estado da doca.
///
/// | situação                                        | ação      |
/// |-------------------------------------------------|-----------|
/// | turma com vaga, local com experimental          | bookTrial |
/// | turma com vaga, local sem experimental          | join      |
/// | turma lotada                                    | waitlist  |
/// | nenhuma turma escolhida (dia lotado, sem turma) | contact   |
///
/// [selected] é a turma escolhida no dia [weekday] (ou `null`); [classes] são
/// as turmas em jogo (as do programa escolhido, no CT); [hasContact] diz se o
/// local tem telefone publicado.
PalcoDockState palcoDock(
  ClassProviderDetail d, {
  required List<DirectoryClass> classes,
  required DirectoryClass? selected,
  required int weekday,
  required bool hasContact,
}) {
  final trial = d.trial;
  if (selected == null) {
    return _contactDock(d, classes, weekday, hasContact: hasContact);
  }
  final when = [arenaClassWeekdayShort(weekday), selected.startTime]
      .where((s) => s.isNotEmpty)
      .join(' ');
  if (selected.openSpots == 0) {
    return _whatsAppDock(
      title: selected.name,
      when: when,
      condition: 'Turma lotada',
      tone: PalcoDockTone.full,
      action: PalcoDockAction.waitlist,
      actionLabel: 'Lista de espera',
      semanticLabel: 'Pedir lista de espera de ${selected.name} pelo WhatsApp',
      hasContact: hasContact,
    );
  }
  if (trial == null) {
    return _whatsAppDock(
      title: selected.name,
      when: when,
      condition: directorySpotsLabel(selected.openSpots),
      tone: PalcoDockTone.open,
      action: PalcoDockAction.join,
      actionLabel: 'Quero entrar',
      semanticLabel: 'Quero entrar em ${selected.name}, pelo WhatsApp',
      hasContact: hasContact,
    );
  }
  return PalcoDockState(
    title: selected.name,
    when: when,
    condition: directoryTrialLabel(trial),
    tone: PalcoDockTone.open,
    action: PalcoDockAction.bookTrial,
    actionLabel: 'Agendar',
    enabled: true,
    semanticLabel: 'Agendar experimental em ${selected.name}',
  );
}

/// Doca sem turma escolhida: diz por que não há o que escolher.
PalcoDockState _contactDock(
  ClassProviderDetail d,
  List<DirectoryClass> classes,
  int weekday, {
  required bool hasContact,
}) {
  final actionLabel = 'Fale com ${d.isCenter ? 'o centro' : 'a arena'}';
  return _whatsAppDock(
    title: switch (classes) {
      [] => d.name,
      _ when _openSpots(classes) == 0 => 'Sem vaga na semana',
      _ => 'Sem vaga ${_onWeekday(weekday)}',
    },
    when: '',
    condition: classes.isEmpty
        ? 'Nenhuma turma aberta no momento'
        : 'Escolha a turma e peça a lista de espera',
    tone: PalcoDockTone.neutral,
    action: PalcoDockAction.contact,
    actionLabel: actionLabel,
    semanticLabel: '$actionLabel pelo WhatsApp',
    hasContact: hasContact,
  );
}

/// Ação pelo WhatsApp: sem telefone publicado o botão fica desligado e a
/// condição diz o motivo.
PalcoDockState _whatsAppDock({
  required String title,
  required String when,
  required String condition,
  required PalcoDockTone tone,
  required PalcoDockAction action,
  required String actionLabel,
  required String semanticLabel,
  required bool hasContact,
}) =>
    PalcoDockState(
      title: title,
      when: when,
      condition: hasContact ? condition : 'Sem contato publicado',
      tone: hasContact ? tone : PalcoDockTone.neutral,
      action: action,
      actionLabel: actionLabel,
      enabled: hasContact,
      semanticLabel: semanticLabel,
    );

/// "na segunda", "no sábado".
String _onWeekday(int weekday) =>
    '${weekday >= DateTime.saturday ? 'no' : 'na'} '
    '${scheduleWeekdayLong(weekday).toLowerCase()}';
