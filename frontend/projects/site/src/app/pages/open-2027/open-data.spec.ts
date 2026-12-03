import {
  ATTRACTIONS,
  CATEGORIES,
  DRAW_RULES,
  EVENT_STARTS_AT,
  EXTRAS,
  FORMAT_STEPS,
  OPEN_CASH_PRIZES,
  PODIUM_BONUSES,
  EXTRA_KIND_LABEL,
  GAME_COURTS,
  JERSEY_NAME_MAX,
  COURT_PERKS,
  KIT_ITEMS,
  KIT_PICKUP,
  MAIN_DRAW_TEAMS,
  MANIFESTO,
  PODIUM_GIFTS,
  PODIUM_PLACES,
  QUALIFY_SPOTS,
  SCHEDULE,
  SECOND_BATCH_STARTS_AT,
  SIGNUP_CLOSES_AT,
  SIGNUP_OPENS_AT,
  SPONSORS,
  SPONSOR_TIERS,
  STATS,
  TICKER,
  type Sponsor,
  countdownTarget,
  countdownTo,
  instagramUrl,
  jerseyName,
  jerseyNumber,
  podiumGiftsFor,
  signupPhase,
  sponsorSlots,
} from './open-data';

describe('countdownTo', () => {
  it('quebra o tempo que falta em dias, horas, minutos e segundos', () => {
    const now = new Date('2027-01-08T20:58:57-03:00');

    expect(countdownTo(SIGNUP_OPENS_AT, now)).toEqual({ days: 2, hours: 3, minutes: 1, seconds: 3 });
  });

  it('zera depois que a data passa, sem ficar negativo', () => {
    const now = new Date('2027-01-12T00:00:00-03:00');

    expect(countdownTo(SIGNUP_OPENS_AT, now)).toEqual({ days: 0, hours: 0, minutes: 0, seconds: 0 });
  });
});

describe('signupPhase', () => {
  it('fica em pré-lançamento até a abertura', () => {
    expect(signupPhase(new Date('2026-12-01T12:00:00-03:00'))).toBe('before');
    expect(signupPhase(new Date('2027-01-10T23:59:59-03:00'))).toBe('before');
  });

  it('troca de lote na virada de cada data', () => {
    expect(signupPhase(SIGNUP_OPENS_AT)).toBe('first-batch');
    expect(signupPhase(new Date('2027-02-07T23:59:59-03:00'))).toBe('first-batch');
    expect(signupPhase(SECOND_BATCH_STARTS_AT)).toBe('second-batch');
    expect(signupPhase(new Date('2027-02-28T23:59:59-03:00'))).toBe('second-batch');
  });

  it('fecha no fim do dia 28/02', () => {
    expect(signupPhase(SIGNUP_CLOSES_AT)).toBe('closed');
  });
});

describe('countdownTarget', () => {
  it('conta para o próximo marco de cada fase', () => {
    expect(countdownTarget('before').target).toBe(SIGNUP_OPENS_AT);
    expect(countdownTarget('first-batch').target).toBe(SECOND_BATCH_STARTS_AT);
    expect(countdownTarget('second-batch').target).toBe(SIGNUP_CLOSES_AT);
    expect(countdownTarget('closed').label).toContain('saque');
  });
});

describe('jerseyName', () => {
  it('sobe para caixa alta e mantém acentos', () => {
    expect(jerseyName('joão')).toBe('JOÃO');
  });

  it('tira números e símbolos e corta no tamanho da regata', () => {
    expect(jerseyName('ana_2!')).toBe('ANA');
    expect(jerseyName('maria fernanda souza').length).toBe(JERSEY_NAME_MAX);
  });

  it('junta espaços repetidos e não começa com espaço', () => {
    expect(jerseyName('  ju   lima')).toBe('JU LIMA');
  });
});

describe('jerseyNumber', () => {
  it('aceita só dois dígitos', () => {
    expect(jerseyNumber('a1b23')).toBe('12');
    expect(jerseyNumber('')).toBe('');
  });
});

describe('conteúdo do torneio', () => {
  it('tem as quatro categorias, com prêmio em dinheiro só nos Open', () => {
    expect(CATEGORIES.length).toBe(4);
    for (const category of CATEGORIES) {
      expect(category.prize.includes('R$')).toBe(category.open);
    }
  });

  it('dá o anel só aos campeões dos Open; os Iniciantes ficam com as medalhas', () => {
    for (const category of CATEGORIES) {
      expect(category.prize.includes('anel')).toBe(category.open);
      expect(category.prize.toLowerCase()).toContain('medalha');
    }
    const ring = ATTRACTIONS.find((attraction) => attraction.art === 'ring');
    expect(ring?.text).toContain('Open Masculino e do Open Feminino');
  });

  it('descreve o anel: prata pura com cristais de zircônia', () => {
    const ring = ATTRACTIONS.find((attraction) => attraction.art === 'ring');

    expect(ring?.detail).toBe(
      'O anel será de prata pura com cristais de zircônia. Uma verdadeira joia que será a marca dos eventos da nexaGO. Só os melhores terão o prazer de usá-lo.',
    );
  });

  it('limita a chave principal a 16 duplas por categoria, 64 no total', () => {
    const main = DRAW_RULES.find((rule) => rule.kind === 'main');

    expect(MAIN_DRAW_TEAMS).toBe(16);
    expect(main?.figure).toBe('16');
    expect(main?.text).toContain('no máximo 16 duplas');
    expect(STATS.find((stat) => stat.label.startsWith('duplas'))?.value).toBe(MAIN_DRAW_TEAMS * CATEGORIES.length);
  });

  it('abre o qualify sozinho quando passa de 16 duplas, valendo 4 vagas na chave principal', () => {
    const qualify = DRAW_RULES.find((rule) => rule.kind === 'qualify');

    expect(QUALIFY_SPOTS).toBe(4);
    expect(qualify?.figure).toBe('4');
    expect(qualify?.text).toContain('mais de 16 duplas');
    expect(qualify?.text).toContain('automaticamente');
    expect(qualify?.text).toContain('4 vagas');
  });

  it('dá a preferência das outras 12 vagas do Open às duplas de nível Open', () => {
    const qualify = DRAW_RULES.find((rule) => rule.kind === 'qualify');

    expect(MAIN_DRAW_TEAMS - QUALIFY_SPOTS).toBe(12);
    expect(qualify?.text).toContain('As outras 12 vagas têm preferência para as duplas de nível Open.');
  });

  it('deixa claro que o qualify é só do Open; nos Iniciantes é lista de espera', () => {
    const openOnly = DRAW_RULES.find((rule) => rule.kind === 'open-only');

    expect(openOnly?.text).toContain('apenas para o Open Masculino e o Open Feminino');
    expect(openOnly?.text).toContain('lista de espera');
    for (const category of CATEGORIES) {
      expect(category.note.includes('Qualify')).toBe(category.open);
    }
    expect(DRAW_RULES.map((rule) => rule.kind)).toEqual(['main', 'qualify', 'open-only']);
  });

  it('fala em 4 quadras de jogo, mais 1 de aquecimento, nunca em 3', () => {
    const courts = STATS.find((stat) => stat.label.startsWith('quadras'));

    expect(GAME_COURTS).toBe(4);
    expect(courts?.value).toBe(GAME_COURTS);
    expect(courts?.label).toContain('mais 1 de aquecimento');
    expect(TICKER).toContain('4 quadras de jogo');
    expect(TICKER).not.toContain('3 quadras de jogo');
    expect(MANIFESTO.map((part) => part.word)).toContain('Quatro');
    expect(MANIFESTO.map((part) => part.word)).not.toContain('Três');
    expect(SCHEDULE.find((moment) => moment.title === 'Primeiro saque')?.note).toContain('4 quadras');
  });

  it('é num dia só, sábado 13/03, com o primeiro saque às 08h00', () => {
    expect(EVENT_STARTS_AT).toEqual(new Date('2027-03-13T08:00:00-03:00'));
    expect(TICKER).toContain('13 de março de 2027');
    expect(MANIFESTO.slice(0, 2).map((part) => part.word)).toEqual(['Um', 'dia.']);
    expect(SCHEDULE.every((moment) => moment.day === 'Sábado')).toBe(true);
    expect(SCHEDULE.find((moment) => moment.title === 'Primeiro saque')?.time).toBe('08h00');
  });

  it('não fala mais em dois dias nem em 128 jogos', () => {
    const texts = [
      ...TICKER,
      ...STATS.map((stat) => stat.label),
      ...ATTRACTIONS.map((attraction) => attraction.text),
      ...KIT_ITEMS.map((item) => item.text),
      ...SCHEDULE.map((moment) => moment.note ?? ''),
    ];

    expect(texts.filter((text) => /dois dias|13 e 14|domingo/i.test(text))).toEqual([]);
    expect(STATS.map((stat) => stat.value)).not.toContain(128);
    expect(TICKER).not.toContain('128 jogos');
  });

  it('as categorias são em dupla eliminatória, com dois jogos garantidos', () => {
    expect(FORMAT_STEPS).toEqual(['Chave dos vencedores', 'Repescagem', 'Final']);
    expect(TICKER).toContain('Dupla eliminatória');
    expect(STATS.find((stat) => stat.label.startsWith('jogos garantidos'))?.value).toBe(2);
  });

  it('segue a programação do sábado, do congresso técnico à resenha liberada, em ordem', () => {
    expect(SCHEDULE.map((moment) => [moment.time, moment.title])).toEqual([
      ['07h30', 'Congresso técnico'],
      ['08h00', 'Primeiro saque'],
      ['17h30', 'Semifinais da chave dos vencedores'],
      ['18h00', 'Finais'],
      ['19h00', 'Premiação e show ao vivo'],
      ['19h01', 'Resenha liberada'],
    ]);
  });

  it('tem as finais às 18h00, na quadra central, como o único momento com faíscas', () => {
    const finals = SCHEDULE.filter((moment) => moment.final);

    expect(finals.length).toBe(1);
    expect(finals[0].time).toBe('18h00');
    expect(finals[0].note).toContain('quadra central');
    expect(finals[0].note).toContain('pódio');
  });

  it('leva o espumante ao pódio', () => {
    const podium = ATTRACTIONS.find((attraction) => attraction.art === 'podium');

    expect(podium?.title).toContain('espumante');
    expect(podium?.text).toContain('espumante');
  });

  it('não repete arte entre as atrações', () => {
    expect(new Set(ATTRACTIONS.map((attraction) => attraction.art)).size).toBe(ATTRACTIONS.length);
  });
});

describe('SPONSORS', () => {
  it('põe a Fast Açaí e a Gelo Mineral nos dois primeiros espaços da cota Prata e deixa os outros 2 reservados', () => {
    const prata = SPONSOR_TIERS.find((tier) => tier.name === 'Prata');
    expect(prata).toBeDefined();
    const slots = sponsorSlots(prata!, SPONSORS);

    expect(slots.length).toBe(4);
    expect(slots[0].sponsor?.name).toBe('Fast Açaí');
    expect(slots[0].sponsor?.logo).toBe('img/patrocinadores/fast-acai.webp');
    expect(slots[1].sponsor?.name).toBe('Gelo Mineral');
    expect(slots[1].sponsor?.logo).toBe('img/patrocinadores/gelo-mineral.webp');
    expect(slots.slice(2).every((slot) => slot.sponsor === null)).toBe(true);
  });

  it('mostra só o logo de cada marca, sem frase', () => {
    for (const sponsor of SPONSORS) {
      expect(Object.keys(sponsor).sort()).toEqual(['logo', 'name', 'tier']);
    }
  });

  it('põe CT Goiânia Sports, Fast Salgados e Maximize Fisioterapia nos três primeiros espaços dos apoiadores', () => {
    const apoio = SPONSOR_TIERS.find((tier) => tier.name === 'Apoio');
    const slots = sponsorSlots(apoio!, SPONSORS);

    expect(slots[0].sponsor?.name).toBe('CT Goiânia Sports');
    expect(slots[0].sponsor?.logo).toBe('img/patrocinadores/ct-goiania-sports.webp');
    expect(slots[1].sponsor?.name).toBe('Fast Salgados');
    expect(slots[1].sponsor?.logo).toBe('img/patrocinadores/fast-salgados.webp');
    expect(slots[2].sponsor?.name).toBe('Maximize Fisioterapia');
    expect(slots[2].sponsor?.logo).toBe('img/patrocinadores/maximize-fisioterapia.webp');
    expect(slots.slice(3).every((slot) => slot.sponsor === null)).toBe(true);
  });

  it('só usa cotas que existem', () => {
    const tiers = SPONSOR_TIERS.map((tier) => tier.name);
    expect(SPONSORS.every((sponsor) => tiers.includes(sponsor.tier))).toBe(true);
  });
});

describe('sponsorSlots', () => {
  const ouro = SPONSOR_TIERS[1];
  const marca: Sponsor = { tier: ouro.name, name: 'Marca de teste', logo: 'img/teste.webp' };

  it('devolve só espaços reservados enquanto nenhuma marca foi confirmada', () => {
    const slots = sponsorSlots(ouro, []);

    expect(slots.length).toBe(ouro.slots);
    expect(slots.every((slot) => slot.sponsor === null)).toBe(true);
    expect(slots.map((slot) => slot.position)).toEqual([1, 2]);
  });

  it('põe a marca confirmada na frente e mantém o reservado que sobra', () => {
    const slots = sponsorSlots(ouro, [marca]);

    expect(slots[0].sponsor).toBe(marca);
    expect(slots[1].sponsor).toBeNull();
  });

  it('ignora marca de outra cota e não corta marcas além do previsto', () => {
    const outra: Sponsor = { ...marca, tier: 'Prata' };

    expect(sponsorSlots(ouro, [outra]).every((slot) => slot.sponsor === null)).toBe(true);
    expect(sponsorSlots(ouro, [marca, marca, marca]).length).toBe(3);
  });
});

describe('patrocinadores da página', () => {
  it('segue as cotas do plano: 1 Master, 2 Ouro e 4 Prata', () => {
    expect(SPONSOR_TIERS.slice(0, 3).map((tier) => [tier.name, tier.slots])).toEqual([
      ['Master', 1],
      ['Ouro', 2],
      ['Prata', 4],
    ]);
  });

  it('anuncia a Fast Açaí e a Gelo Mineral na Prata e três apoiadores', () => {
    expect(SPONSORS.map((sponsor) => [sponsor.tier, sponsor.name])).toEqual([
      ['Prata', 'Fast Açaí'],
      ['Prata', 'Gelo Mineral'],
      ['Apoio', 'CT Goiânia Sports'],
      ['Apoio', 'Fast Salgados'],
      ['Apoio', 'Maximize Fisioterapia'],
    ]);
  });
});

describe('kit do atleta', () => {
  it('tem os cinco itens definidos, nesta ordem', () => {
    expect(KIT_ITEMS.map((item) => item.name)).toEqual([
      'Uniforme',
      'Toalha personalizada',
      'Carbogel',
      'Açaí no tubo',
      'Brindes dos patrocinadores',
    ]);
  });

  it('traz o tubo de açaí da Fast Açaí, o único item com foto', () => {
    const withPhoto = KIT_ITEMS.filter((item) => item.photo);

    expect(withPhoto.map((item) => item.text)).toEqual(['Um tubo de açaí da Fast Açaí.']);
    expect(withPhoto[0].photo).toBe('img/patrocinadores/fast-acai-tubo.webp');
  });

  it('não repete ícone entre os itens', () => {
    expect(new Set(KIT_ITEMS.map((item) => item.icon)).size).toBe(KIT_ITEMS.length);
  });

  it('não promete quantidade nem valor em nenhum item', () => {
    for (const item of KIT_ITEMS) {
      expect(/\d|R\$/.test(item.name + item.text)).toBe(false);
    }
  });

  it('não tem mais o cartão da pulseira (decisão do dono em 03/12/2026)', () => {
    expect(KIT_ITEMS.some((item) => /pulseira/i.test(item.name + item.text))).toBe(false);
  });

  it('descreve os brindes sem citar marca: o nome de nenhum patrocinador aparece', () => {
    const gifts = KIT_ITEMS[KIT_ITEMS.length - 1];

    expect(SPONSORS.some((sponsor) => gifts.text.includes(sponsor.name))).toBe(false);
    expect(gifts.text).toContain('brindes');
  });

  it('traz os dois momentos de retirada do plano', () => {
    expect(KIT_PICKUP.map((pickup) => pickup.day)).toEqual(['Sexta, 12/03', 'Sábado, 13/03']);
  });

  it('avisa que tem água para os atletas em todas as quadras', () => {
    expect(COURT_PERKS).toEqual([{ title: 'Água', text: 'Para os atletas, em todas as quadras.' }]);
  });
});

describe('brindes do pódio', () => {
  it('dá sessão gratuita aos campeões, 50% ao segundo lugar e 30% ao terceiro', () => {
    const fromPartner = (place: 1 | 2 | 3) => podiumGiftsFor(place, PODIUM_GIFTS).filter((gift) => gift.partner);

    expect(fromPartner(1)[0].text).toBe('Uma sessão gratuita na Maximize Fisioterapia.');
    expect(fromPartner(2).map((gift) => gift.value)).toEqual(['50%']);
    expect(fromPartner(3).map((gift) => gift.value)).toEqual(['30%']);
  });

  it('dá aos campeões 1 mês de treinamento personal de vôlei de praia no CT Goiânia Sports', () => {
    const ct = PODIUM_GIFTS.filter((gift) => gift.partner?.name === 'CT Goiânia Sports');

    expect(ct.map((gift) => [gift.place, gift.text])).toEqual([
      [1, '1 mês de treinamento personal de vôlei de praia no CT Goiânia Sports.'],
    ]);
  });

  it('paga R$ 2.000, R$ 1.200 e R$ 800 no Open, primeiro vale de cada degrau', () => {
    const cash = PODIUM_PLACES.map(({ place }) => podiumGiftsFor(place, PODIUM_GIFTS)[0]);

    expect(cash.map((gift) => gift.value)).toEqual(['R$ 2.000', 'R$ 1.200', 'R$ 800']);
    expect(cash.every((gift) => gift.scope === 'Open' && !gift.partner)).toBe(true);
  });

  it('mostra o mesmo prêmio do Open nas atrações e nas categorias', () => {
    const texts = [
      ATTRACTIONS.find((attraction) => attraction.art === 'prize')?.text ?? '',
      ...CATEGORIES.filter((category) => category.open).map((category) => category.prize),
    ];

    for (const text of texts) {
      for (const prize of Object.values(OPEN_CASH_PRIZES)) {
        expect(text).toContain(prize);
      }
      expect(text).not.toContain('R$ 1.000');
    }
  });

  it('isenta a inscrição da próxima etapa para todos os pódios do Iniciante', () => {
    expect(PODIUM_BONUSES.length).toBe(1);
    expect(PODIUM_BONUSES[0].scope).toBe('Iniciante');
    expect(PODIUM_BONUSES[0].text).toBe('Todos os pódios da categoria Iniciante têm inscrição isenta na próxima etapa.');
  });

  it('tem vale para os três degraus, cada um de um parceiro ou de uma categoria', () => {
    for (const { place } of PODIUM_PLACES) {
      expect(podiumGiftsFor(place, PODIUM_GIFTS).length).toBeGreaterThan(0);
    }
    expect(PODIUM_GIFTS.every((gift) => Boolean(gift.partner?.name ?? gift.scope))).toBe(true);
  });

  it('empilha um brinde novo no degrau dele, sem mexer nos outros', () => {
    const extra = { ...PODIUM_GIFTS[0], value: 'Kit', partner: { name: 'Marca Teste' } };

    const gifts = [...PODIUM_GIFTS, extra];

    expect(podiumGiftsFor(1, gifts).length).toBe(podiumGiftsFor(1, PODIUM_GIFTS).length + 1);
    expect(podiumGiftsFor(2, gifts).length).toBe(podiumGiftsFor(2, PODIUM_GIFTS).length);
  });
});

describe('sorteios e atrações', () => {
  it('traz o sorteio do voucher de R$ 500 e a música ao vivo do Leduo', () => {
    const draw = EXTRAS.find((extra) => extra.kind === 'draw');
    const show = EXTRAS.find((extra) => extra.kind === 'show');

    expect(draw?.headline).toBe('R$ 500');
    expect(draw?.partner?.instagram).toBe('larissadioniziopmu');
    expect(show?.text).toContain('Música ao vivo');
    expect(show?.partner?.instagram).toBe('leduooficial');
  });

  it('avisa do uniforme personalizado para os 3 primeiros do ranking de equipes', () => {
    const ranking = EXTRAS.find((extra) => extra.kind === 'ranking');

    expect(ranking?.text).toBe('Os 3 primeiros colocados no ranking de equipes terão uniformes personalizados.');
    expect(ranking?.partner).toBeUndefined();
  });

  it('tem rótulo para o tipo de todo item', () => {
    for (const extra of EXTRAS) {
      expect(EXTRA_KIND_LABEL[extra.kind].length).toBeGreaterThan(0);
    }
  });

  it('guarda o Instagram sem arroba e monta o endereço do perfil', () => {
    for (const extra of EXTRAS) {
      expect(extra.partner?.instagram?.startsWith('@')).toBeFalsy();
    }
    expect(instagramUrl('leduooficial')).toBe('https://www.instagram.com/leduooficial/');
  });
});
