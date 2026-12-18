import { provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import type { Student } from '../domain/models';
import { AccountPhotosService, PROFILE_PHOTO_LOADER, chunk, photoFromProfile, type ProfilePhotoLoader } from './account-photos.service';
import { CenterStore } from './center-store.service';

function student(id: string, name: string, uid: string | null): Student {
  return { id, name, uid } as Student;
}

const flush = (): Promise<void> => new Promise((r) => setTimeout(r));

describe('photoFromProfile', () => {
  it('usa profilePhotoUrl e cai nos campos legados', () => {
    expect(photoFromProfile({ profilePhotoUrl: ' https://x/a.jpg ', avatarUrl: 'https://x/b.jpg' })).toBe('https://x/a.jpg');
    expect(photoFromProfile({ avatarUrl: 'https://x/b.jpg' })).toBe('https://x/b.jpg');
    expect(photoFromProfile({ photoURL: 'https://x/c.jpg' })).toBe('https://x/c.jpg');
  });

  it('sem foto ou sem doc: null', () => {
    expect(photoFromProfile({ profilePhotoUrl: '  ' })).toBeNull();
    expect(photoFromProfile(undefined)).toBeNull();
  });
});

describe('chunk', () => {
  it('quebra em lotes do tamanho pedido', () => {
    expect(chunk([1, 2, 3, 4, 5], 2)).toEqual([[1, 2], [3, 4], [5]]);
    expect(chunk([], 30)).toEqual([]);
  });
});

describe('AccountPhotosService', () => {
  let calls: string[][];
  let loader: ProfilePhotoLoader;
  const students = signal<Student[]>([]);

  function setup(): AccountPhotosService {
    TestBed.configureTestingModule({
      providers: [
        provideZonelessChangeDetection(),
        { provide: PROFILE_PHOTO_LOADER, useValue: (uids: readonly string[]) => loader(uids) },
        { provide: CenterStore, useValue: { students } },
      ],
    });
    return TestBed.inject(AccountPhotosService);
  }

  beforeEach(() => {
    calls = [];
    loader = async (uids) => {
      calls.push([...uids]);
      return new Map(uids.map((u) => [u, u === 'uNoPhoto' ? null : `https://x/${u}.jpg`]));
    };
    students.set([
      student('s1', 'Ana Souza', 'uAna'),
      student('s2', 'Bia Lima', null),
      student('s3', 'Caio Reis', 'uCaio'),
    ]);
  });

  it('pedidos da mesma passada saem num lote só, e cada uid uma vez', async () => {
    const svc = setup();
    expect(svc.byUid('uAna')).toBeNull();
    expect(svc.byUid('uCaio')).toBeNull();
    expect(svc.byUid('uAna')).toBeNull();
    await flush();
    expect(calls).toEqual([['uAna', 'uCaio']]);
    expect(svc.byUid('uAna')).toBe('https://x/uAna.jpg');
    svc.byUid('uCaio');
    await flush();
    expect(calls.length).toBe(1);
  });

  it('aluno: foto pela conta vinculada; só convidado fica sem foto', async () => {
    const svc = setup();
    svc.byStudent('s1');
    expect(svc.byStudent('s2')).toBeNull();
    expect(svc.byStudent('inexistente')).toBeNull();
    await flush();
    expect(svc.byStudent('s1')).toBe('https://x/uAna.jpg');
    expect(calls).toEqual([['uAna']]);
  });

  it('pagador: só mostra a foto quando o pagador é o próprio aluno', async () => {
    const svc = setup();
    svc.byPayer('s3', 'Caio Reis');
    await flush();
    expect(svc.byPayer('s3', 'Caio Reis')).toBe('https://x/uCaio.jpg');
    expect(svc.byPayer('s3', 'Marta Reis')).toBeNull();
    expect(svc.byPayer(null, 'Caio Reis')).toBeNull();
  });

  it('falha na busca: fica sem foto e não pede de novo', async () => {
    loader = async (uids) => {
      calls.push([...uids]);
      throw Object.assign(new Error('offline'), { code: 'unavailable' });
    };
    spyOn(console, 'warn');
    const svc = setup();
    svc.byUid('uAna');
    await flush();
    expect(svc.byUid('uAna')).toBeNull();
    await flush();
    expect(calls).toEqual([['uAna']]);
    expect(console.warn).toHaveBeenCalled();
  });
});
