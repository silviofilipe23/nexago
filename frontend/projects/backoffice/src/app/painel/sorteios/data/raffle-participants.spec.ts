import type { AthleteBaseRow } from '../../atletas/data/athletes.repository';
import {
  filterPicker,
  fold,
  pickerAthletes,
  selectAll,
  toggleParticipant,
  unselectAll,
  type PickerAthlete,
} from './raffle-participants';

function row(uid: string, over: Partial<AthleteBaseRow> = {}): AthleteBaseRow {
  return {
    uid,
    email: `${uid}@x.com`,
    displayName: null,
    fullName: null,
    roles: [],
    disabled: false,
    emailVerified: true,
    nickname: null,
    photoUrl: null,
    createdAtMs: null,
    lastSignInMs: null,
    lastSeenMs: null,
    profileComplete: true,
    isAthlete: true,
    inactive: null,
    sportCode: null,
    level: null,
    status: 'active',
    ...over,
  };
}

describe('raffle-participants', () => {
  const base = [
    row('u1', { fullName: 'Zuleica Prado', nickname: 'Zu' }),
    row('u2', { fullName: 'Ana Lima' }),
    row('u3', { fullName: 'Érica Souza', status: 'inactive' }),
    row('u4', { fullName: 'Organizador', isAthlete: false }),
  ];

  it('lista só atletas ativos, em ordem alfabética', () => {
    expect(pickerAthletes(base, [], new Map()).map((a) => a.uid)).toEqual(['u2', 'u1']);
  });

  it('escolhido fora da base ativa continua na lista, marcado', () => {
    const list = pickerAthletes(base, ['u3', 'gone'], new Map([['gone', { displayName: 'Bia Rocha', photoUrl: null }]]));
    const outside = list.filter((a) => a.outsideBase).map((a) => [a.uid, a.name]);
    expect(outside).toEqual([
      ['gone', 'Bia Rocha'],
      ['u3', 'Érica Souza'],
    ]);
  });

  it('busca sem acento por nome, apelido ou e-mail; filtro de escolhidos', () => {
    const list = pickerAthletes(base, ['u3'], new Map());
    const none = new Set<string>();
    expect(fold('Érica')).toBe('erica');
    expect(filterPicker(list, 'erica', none, false).map((a) => a.uid)).toEqual(['u3']);
    expect(filterPicker(list, 'zu', none, false).map((a) => a.uid)).toEqual(['u1']);
    expect(filterPicker(list, 'u2@x', none, false).map((a) => a.uid)).toEqual(['u2']);
    expect(filterPicker(list, '', new Set(['u1']), true).map((a: PickerAthlete) => a.uid)).toEqual(['u1']);
  });

  it('marca e desmarca sem repetir', () => {
    expect(toggleParticipant(['a'], 'b', true)).toEqual(['a', 'b']);
    expect(toggleParticipant(['a', 'b'], 'a', true)).toEqual(['b', 'a']);
    expect(toggleParticipant(['a', 'b'], 'a', false)).toEqual(['b']);
    expect(selectAll(['a'], ['a', 'b', 'c'])).toEqual(['a', 'b', 'c']);
    expect(unselectAll(['a', 'b', 'c'], ['a', 'c'])).toEqual(['b']);
  });
});
