import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';
import 'package:nexago_app/features/class_directory/domain/class_provider_palco.dart';

const _mid = 'intermediario';

DirectoryClass _class(
  String id, {
  String? name,
  String level = '',
  List<int> weekdays = const [1],
  String start = '19:00',
  int capacity = 12,
  int taken = 0,
  String? programId,
}) =>
    DirectoryClass(
      classId: id,
      name: name ?? 'Turma $id',
      level: level,
      weekdays: weekdays,
      startTime: start,
      capacity: capacity,
      taken: taken,
      programId: programId,
    );

DirectoryPlan _plan(
  String name,
  double price, {
  String kind = 'monthly',
  int? perWeek,
  int? credits,
  String description = '',
  List<String> programIds = const [],
}) =>
    DirectoryPlan(
      name: name,
      kind: kind,
      priceReais: price,
      classesPerWeek: perWeek,
      credits: credits,
      description: description,
      programIds: programIds,
    );

/// Os dois locais do protótipo aprovado.
final _cfc = ClassProviderDetail(
  kind: ClassProviderKind.arena,
  id: 'cfc',
  name: 'Arena CFC',
  city: 'Porto Alegre',
  makeupNoticeHours: 12,
  trial: const DirectoryTrial(),
  classes: [
    _class(
      't1',
      name: 'Vôlei Iniciante',
      level: 'iniciante',
      weekdays: [2, 4],
      start: '18:00',
      taken: 7,
    ),
    _class(
      't2',
      name: 'Vôlei Intermediário A',
      level: _mid,
      weekdays: [1, 5],
      taken: 9,
    ),
    _class(
      't3',
      name: 'Vôlei Intermediário B',
      level: _mid,
      weekdays: [3],
      taken: 12,
    ),
    _class(
      't4',
      name: 'Vôlei Avançado',
      level: 'avancado',
      weekdays: [4],
      start: '20:00',
      capacity: 10,
      taken: 9,
    ),
    _class(
      't5',
      name: 'Futevôlei Iniciante',
      level: 'iniciante',
      weekdays: [6],
      start: '09:00',
      capacity: 10,
      taken: 10,
    ),
    _class(
      't6',
      name: 'Vôlei Kids',
      level: 'kids',
      weekdays: [6],
      start: '10:00',
      capacity: 8,
      taken: 8,
    ),
  ],
  plans: [
    _plan('Mensal 1×', 180, perWeek: 1),
    _plan('Mensal 2×', 260, perWeek: 2),
    _plan('Mensal 3×', 330, perWeek: 3),
    _plan('Aula avulsa', 60, kind: 'single'),
  ],
  places: const [DirectoryPlace(name: 'Arena CFC', distanceKm: 1.2)],
);

final _sul = ClassProviderDetail(
  kind: ClassProviderKind.arena,
  id: 'sul',
  name: 'Arena Sul Beach',
  city: 'Porto Alegre',
  classes: [
    _class(
      's1',
      name: 'Beach Iniciante',
      level: 'iniciante',
      start: '18:00',
      capacity: 8,
      taken: 8,
    ),
    _class('s2', level: 'avancado', weekdays: [2], capacity: 6, taken: 6),
    _class('s3', level: _mid, weekdays: [3], capacity: 8, taken: 8),
    _class('s4', level: _mid, weekdays: [5], capacity: 8, taken: 8),
    _class('s5', level: 'iniciante', weekdays: [6], taken: 12),
  ],
);

ClassProviderDetail _local({
  ClassProviderKind kind = ClassProviderKind.arena,
  List<DirectoryClass> classes = const [],
  List<DirectoryPlan> plans = const [],
  List<DirectoryPlace> places = const [],
  String city = '',
  int? makeupNoticeHours,
  DirectoryTrial? trial,
}) =>
    ClassProviderDetail(
      kind: kind,
      id: 'x',
      name: 'Local X',
      classes: classes,
      plans: plans,
      places: places,
      city: city,
      makeupNoticeHours: makeupNoticeHours,
      trial: trial,
    );

DirectoryClass _byId(ClassProviderDetail d, String id) =>
    d.classes.firstWhere((c) => c.classId == id);

PalcoDockState _dock(
  ClassProviderDetail d, {
  DirectoryClass? selected,
  int weekday = 1,
  bool hasContact = true,
}) =>
    palcoDock(
      d,
      classes: d.classes,
      selected: selected,
      weekday: weekday,
      hasContact: hasContact,
    );

void main() {
  group('palcoRailWeekdays', () {
    test('vai de segunda a sábado mesmo sem turma', () {
      expect(palcoRailWeekdays(const []), [1, 2, 3, 4, 5, 6]);
      expect(palcoRailWeekdays(_cfc.classes), [1, 2, 3, 4, 5, 6]);
    });

    test('ganha o domingo quando há turma nele', () {
      expect(
        palcoRailWeekdays([
          _class('a', weekdays: [7]),
        ]),
        [1, 2, 3, 4, 5, 6, 7],
      );
    });
  });

  group('palcoIsAthleteLevel', () {
    test('casa o código da arena e o texto livre do CT', () {
      expect(palcoIsAthleteLevel(_class('a', level: _mid), _mid), isTrue);
      expect(
        palcoIsAthleteLevel(_class('a', level: 'Intermediário A'), _mid),
        isTrue,
      );
      expect(palcoIsAthleteLevel(_class('a', level: 'kids'), _mid), isFalse);
      expect(palcoIsAthleteLevel(_class('a'), _mid), isFalse);
    });

    test('atleta sem nível não casa com turma nenhuma', () {
      expect(palcoIsAthleteLevel(_class('a', level: _mid), null), isFalse);
      expect(palcoIsAthleteLevel(_class('a', level: _mid), ' '), isFalse);
      expect(palcoIsAthleteLevel(_class('a'), null), isFalse);
    });
  });

  group('palcoDefaultClass', () {
    final thursday = directoryClassesOn(_cfc.classes, 4);

    test('escolhe a primeira com vaga', () {
      expect(palcoDefaultClass(thursday, _mid)?.classId, 't1');
      expect(palcoDefaultClass(thursday, null)?.classId, 't1');
    });

    test('a do nível do atleta passa na frente', () {
      expect(palcoDefaultClass(thursday, 'avancado')?.classId, 't4');
    });

    test('a do nível lotada não passa na frente de uma com vaga', () {
      final day = [
        _class('cheia', level: _mid, taken: 12),
        _class('livre', level: 'iniciante'),
      ];
      expect(palcoDefaultClass(day, _mid)?.classId, 'livre');
    });

    test('lotada, capacidade 0 e dia vazio não abrem escolhidos', () {
      expect(
        palcoDefaultClass(directoryClassesOn(_cfc.classes, 6), _mid),
        isNull,
      );
      expect(palcoDefaultClass([_class('a', capacity: 0)], null), isNull);
      expect(palcoDefaultClass(const [], _mid), isNull);
    });
  });

  group('palcoDays', () {
    test('escreve a semana da Arena CFC', () {
      final days = palcoDays(_cfc.classes, today: 1, athleteLevel: _mid);
      expect([
        for (final d in days) d.label
      ], [
        'Seg',
        'Ter',
        'Qua',
        'Qui',
        'Sex',
        'Sáb',
      ]);
      expect([
        for (final d in days) d.signal
      ], [
        '3 vagas',
        '5 vagas',
        'Lotada',
        '6 vagas',
        '3 vagas',
        'Lotada',
      ]);
      expect(
        [
          for (final d in days)
            if (d.hasAthleteLevel) d.weekday,
        ],
        [1, 3, 5],
      );
      expect(
        [
          for (final d in days)
            if (d.isToday) d.weekday,
        ],
        [1],
      );
    });

    test('fala o dia inteiro numa frase', () {
      final days = palcoDays(_cfc.classes, today: 1, athleteLevel: _mid);
      expect(
        days[0].semanticLabel,
        'Segunda, hoje. 3 vagas. Tem turma do seu nível',
      );
      expect(days[1].semanticLabel, 'Terça. 5 vagas');
      expect(days[5].semanticLabel, 'Sábado. Lotada');
      expect(days[5].longLabel, 'Sábado');
    });

    test('dia sem turma fica apagado, mesmo sendo hoje', () {
      final days = palcoDays(_sul.classes, today: 4);
      expect(days[3].hasClass, isFalse);
      expect(days[3].openSpots, 0);
      expect(days[3].semanticLabel, 'Quinta, hoje. Sem aula');
      expect(days.any((d) => d.hasAthleteLevel), isFalse);
    });

    test('uma vaga no singular; capacidade 0 é lotada', () {
      final days = palcoDays(
        [
          _class('a', taken: 11),
          _class('b', weekdays: [7], capacity: 0),
        ],
        today: 2,
      );
      expect(days.first.signal, '1 vaga');
      expect(days.last.label, 'Dom');
      expect(days.last.signal, 'Lotada');
    });

    test('sem turma nenhuma, a semana toda fica sem aula', () {
      final days = palcoDays(const [], today: 7);
      expect(days, hasLength(6));
      expect(days.every((d) => d.signal == 'Sem aula'), isTrue);
    });
  });

  group('palcoSummary', () {
    test('Arena CFC: 9 vagas e os dias do nível', () {
      final s = palcoSummary(_cfc.classes, athleteLevel: _mid);
      expect(s.title, '9 vagas abertas');
      expect(s.short, '9 vagas');
      expect(s.hasOpening, isTrue);
      expect(s.subtitle, 'Seu nível: Seg, Qua e Sex');
      expect(s.subtitleIsLevel, isTrue);
    });

    test('Arena Sul Beach: tudo lotado', () {
      final s = palcoSummary(_sul.classes, athleteLevel: _mid);
      expect(s.title, 'Turmas lotadas');
      expect(s.short, 'Lotada');
      expect(s.hasOpening, isFalse);
      expect(s.subtitle, 'Seu nível: Qua e Sex');
    });

    test('um dia só do nível', () {
      expect(
        palcoSummary(_cfc.classes, athleteLevel: 'avancado').subtitle,
        'Seu nível: Qui',
      );
    });

    test('sem nível, ou sem turma do nível, conta as turmas', () {
      for (final level in [null, 'livre']) {
        final s = palcoSummary(_cfc.classes, athleteLevel: level);
        expect(s.subtitle, '6 turmas · 8 aulas por semana');
        expect(s.subtitleIsLevel, isFalse);
      }
    });

    test('uma vaga no singular', () {
      final s = palcoSummary([_class('a', taken: 11)]);
      expect(s.title, '1 vaga aberta');
      expect(s.short, '1 vaga');
    });

    test('capacidade 0 conta como lotada', () {
      expect(palcoSummary([_class('a', capacity: 0)]).title, 'Turmas lotadas');
    });

    test('sem turma nenhuma', () {
      final s = palcoSummary(const [], athleteLevel: _mid);
      expect(s.title, 'Sem turmas abertas');
      expect(s.short, 'Sem turmas');
      expect(s.hasOpening, isFalse);
      expect(s.subtitle, '0 turmas · 0 aulas por semana');
      expect(s.subtitleIsLevel, isFalse);
    });
  });

  test('palcoCountLine acerta singular e plural', () {
    expect(palcoCountLine([_class('a')]), '1 turma · 1 aula por semana');
    expect(
      palcoCountLine([
        _class('a', weekdays: [1, 3]),
      ]),
      '1 turma · 2 aulas por semana',
    );
    expect(palcoCountLine(_cfc.classes), '6 turmas · 8 aulas por semana');
  });

  test('palcoStageMeta traz só o que existe', () {
    expect(palcoStageMeta(_cfc), ['1,2 km', 'Porto Alegre']);
    expect(palcoStageMeta(_sul), ['Porto Alegre']);
    expect(palcoStageMeta(_local()), isEmpty);
    expect(
      palcoStageMeta(
        _local(
          places: const [
            DirectoryPlace(name: 'A', distanceKm: 0.8),
            DirectoryPlace(name: 'B', distanceKm: 0.2),
          ],
        ),
      ),
      ['800 m'],
    );
    expect(
      palcoStageMeta(
        _local(
          city: 'Canoas',
          places: const [DirectoryPlace(name: 'A')],
        ),
      ),
      ['Canoas'],
    );
  });

  group('palcoPriceFrom', () {
    test('é o menor mensal, mesmo com avulsa mais barata', () {
      expect(palcoPriceFrom(_cfc.plans), (price: r'R$ 180', unit: '/mês'));
      expect(
        palcoPriceFrom(_cfc.plans.reversed.toList()),
        (price: r'R$ 180', unit: '/mês'),
      );
    });

    test('sem mensal, o menor de todos com a unidade dele', () {
      expect(
        palcoPriceFrom([
          _plan('Pacote', 400, kind: 'package'),
          _plan('Avulsa', 59.9, kind: 'single'),
        ]),
        (price: r'R$ 59,90', unit: '/aula'),
      );
    });

    test('plano de preço 0 vale; sem plano, nada', () {
      expect(
        palcoPriceFrom([_plan('Social', 0), _plan('Mensal', 180)]),
        (price: r'R$ 0', unit: '/mês'),
      );
      expect(palcoPriceFrom(const []), isNull);
    });
  });

  test('palcoPlanDetail: frequência, créditos, descrição ou vazio', () {
    expect(
      palcoPlanDetail(_plan('a', 1, perWeek: 2, credits: 8)),
      '2× por semana',
    );
    expect(palcoPlanDetail(_plan('a', 1, perWeek: 0, credits: 8)), '8 aulas');
    expect(palcoPlanDetail(_plan('a', 1, credits: 1)), '1 aula');
    expect(
      palcoPlanDetail(_plan('a', 1, credits: 0, description: 'Uso livre')),
      'Uso livre',
    );
    expect(palcoPlanDetail(_plan('a', 1)), '');
  });

  test('palcoPlansNote diz quem cobra e o prazo da reposição', () {
    expect(
      palcoPlansNote(_cfc),
      'Cobrado pela arena. Falta avisada com 12h de antecedência vira '
      'crédito de reposição.',
    );
    expect(palcoPlansNote(_sul), 'Cobrado pela arena.');
    expect(
      palcoPlansNote(
        _local(kind: ClassProviderKind.center, makeupNoticeHours: 0),
      ),
      'Cobrado pelo centro de treinamento.',
    );
  });

  test('programa escolhido filtra turmas e planos', () {
    final d = _local(
      kind: ClassProviderKind.center,
      classes: [
        _class('a', programId: 'p1'),
        _class('b', programId: 'p2'),
        _class('c'),
      ],
      plans: [
        _plan('Geral', 100),
        _plan('Só p1', 120, programIds: ['p1']),
        _plan('Só p2', 140, programIds: ['p2']),
      ],
    );
    List<String> classes(String? p) =>
        [for (final c in palcoClassesOf(d, p)) c.classId];
    List<String> plans(String? p) =>
        [for (final x in palcoPlansOf(d, p)) x.name];

    expect(classes(null), ['a', 'b', 'c']);
    expect(classes('p1'), ['a']);
    expect(classes('sumiu'), isEmpty);
    expect(plans(null), ['Geral', 'Só p1', 'Só p2']);
    expect(plans('p1'), ['Geral', 'Só p1']);
    expect(plans('sumiu'), ['Geral']);
  });

  group('palcoClassesOf sem dia válido', () {
    final d = _local(
      classes: [
        _class('sem-dia', weekdays: const [], programId: 'p1'),
        _class('fora', weekdays: [0, 8], programId: 'p1'),
        _class('mista', weekdays: [0, 3], programId: 'p1'),
        _class('domingo', weekdays: [7], programId: 'p2'),
      ],
    );

    test('tira a turma sem dia e a que só tem dia fora de 1 a 7', () {
      List<String> ids(String? p) =>
          [for (final c in palcoClassesOf(d, p)) c.classId];
      expect(ids(null), ['mista', 'domingo']);
      expect(ids('p1'), ['mista']);
    });

    test('só com turmas assim, a tela inteira diz que não há turma', () {
      final classes = palcoClassesOf(
        _local(
          classes: [
            _class('a', weekdays: const []),
            _class('b', weekdays: [8]),
          ],
        ),
        null,
      );
      final dock = palcoDock(
        _local(),
        classes: classes,
        selected: null,
        weekday: 1,
        hasContact: true,
      );
      expect(palcoSummary(classes).title, 'Sem turmas abertas');
      expect(dock.condition, 'Nenhuma turma aberta no momento');
    });
  });

  group('palcoDock com turma escolhida', () {
    test('com vaga e experimental: agenda, com ou sem telefone', () {
      for (final hasContact in [true, false]) {
        final s = _dock(
          _cfc,
          selected: _byId(_cfc, 't2'),
          hasContact: hasContact,
        );
        expect(s.title, 'Vôlei Intermediário A');
        expect(s.when, 'Seg 19:00');
        expect(s.condition, 'Experimental grátis');
        expect(s.tone, PalcoDockTone.open);
        expect(s.action, PalcoDockAction.bookTrial);
        expect(s.actionLabel, 'Agendar');
        expect(s.enabled, isTrue);
        expect(
          s.semanticLabel,
          'Agendar experimental em Vôlei Intermediário A',
        );
      }
    });

    test('o "quando" segue o dia aberto, não o primeiro da turma', () {
      expect(
        _dock(_cfc, selected: _byId(_cfc, 't2'), weekday: 5).when,
        'Sex 19:00',
      );
      final noTime = _class('a', start: '');
      expect(_dock(_local(classes: [noTime]), selected: noTime).when, 'Seg');
    });

    test('experimental paga mostra o preço', () {
      final c = _class('a');
      final d = _local(
        classes: [c],
        trial: const DirectoryTrial(priceReais: 50),
      );
      expect(_dock(d, selected: c).condition, r'Experimental R$ 50');
    });

    test('lotada: lista de espera, mesmo com experimental', () {
      final s = _dock(_cfc, selected: _byId(_cfc, 't3'), weekday: 3);
      expect(s.when, 'Qua 19:00');
      expect(s.condition, 'Turma lotada');
      expect(s.tone, PalcoDockTone.full);
      expect(s.action, PalcoDockAction.waitlist);
      expect(s.actionLabel, 'Lista de espera');
      expect(s.enabled, isTrue);
      expect(
        s.semanticLabel,
        'Pedir lista de espera de Vôlei Intermediário B pelo WhatsApp',
      );
    });

    test('capacidade 0 também vai para a lista de espera', () {
      final c = _class('a', capacity: 0);
      final d = _local(classes: [c], trial: const DirectoryTrial());
      expect(_dock(d, selected: c).action, PalcoDockAction.waitlist);
    });

    test('com vaga e sem experimental: quero entrar', () {
      final c = _class('a', name: 'Funcional', taken: 11);
      final s = _dock(_local(classes: [c]), selected: c);
      expect(s.condition, '1 vaga');
      expect(s.tone, PalcoDockTone.open);
      expect(s.action, PalcoDockAction.join);
      expect(s.actionLabel, 'Quero entrar');
      expect(s.semanticLabel, 'Quero entrar em Funcional, pelo WhatsApp');
    });

    test('pelo WhatsApp sem telefone: desligado, com o motivo', () {
      final open = _class('a');
      final full = _class('b', taken: 12);
      final d = _local(classes: [open, full]);
      for (final c in [open, full]) {
        final s = _dock(d, selected: c, hasContact: false);
        expect(s.enabled, isFalse);
        expect(s.condition, 'Sem contato publicado');
        expect(s.tone, PalcoDockTone.neutral);
      }
    });
  });

  group('palcoDock sem turma escolhida', () {
    test('dia lotado numa semana com vaga', () {
      final s = _dock(_cfc, weekday: 6);
      expect(s.title, 'Sem vaga no sábado');
      expect(s.when, '');
      expect(s.condition, 'Escolha a turma e peça a lista de espera');
      expect(s.tone, PalcoDockTone.neutral);
      expect(s.action, PalcoDockAction.contact);
      expect(s.actionLabel, 'Fale com a arena');
      expect(s.enabled, isTrue);
      expect(s.semanticLabel, 'Fale com a arena pelo WhatsApp');

      expect(_dock(_cfc, weekday: 3).title, 'Sem vaga na quarta');
      expect(_dock(_cfc, weekday: 7).title, 'Sem vaga no domingo');
      expect(_dock(_cfc).title, 'Sem vaga na segunda');
    });

    test('semana toda lotada', () {
      expect(_dock(_sul).title, 'Sem vaga na semana');
    });

    test('sem turma nenhuma: o nome do local; no CT, "o centro"', () {
      final s = _dock(_local(kind: ClassProviderKind.center));
      expect(s.title, 'Local X');
      expect(s.condition, 'Nenhuma turma aberta no momento');
      expect(s.actionLabel, 'Fale com o centro');
      expect(s.semanticLabel, 'Fale com o centro pelo WhatsApp');
    });

    test('olha as turmas do programa, não as do local inteiro', () {
      final s = palcoDock(
        _cfc,
        classes: const [],
        selected: null,
        weekday: 1,
        hasContact: true,
      );
      expect(s.title, 'Arena CFC');
      expect(s.condition, 'Nenhuma turma aberta no momento');
    });

    test('sem telefone: desligado', () {
      final s = _dock(_sul, hasContact: false);
      expect(s.enabled, isFalse);
      expect(s.condition, 'Sem contato publicado');
      expect(s.title, 'Sem vaga na semana');
    });
  });
}
