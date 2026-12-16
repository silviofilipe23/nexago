import { provideZonelessChangeDetection, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { AuthService } from '../../auth/auth.service';
import { ManagerPhotoService, PROFILE_PHOTO_READER, profilePhotoFromDoc } from './manager-photo.service';

interface FakeUser {
  uid: string;
  photoURL: string | null;
}

function setup(user: FakeUser | null, read: (uid: string) => Promise<string | null>) {
  const userSignal = signal<FakeUser | null>(user);
  const reader = jasmine.createSpy('read').and.callFake(read);
  TestBed.configureTestingModule({
    providers: [
      provideZonelessChangeDetection(),
      { provide: AuthService, useValue: { user: userSignal } },
      { provide: PROFILE_PHOTO_READER, useValue: reader },
    ],
  });
  return { service: TestBed.inject(ManagerPhotoService), userSignal, reader };
}

async function settle(): Promise<void> {
  TestBed.tick();
  await Promise.resolve();
  await Promise.resolve();
}

describe('ManagerPhotoService', () => {
  afterEach(() => TestBed.resetTestingModule());

  it('usa a foto do perfil público quando existe', async () => {
    const { service, reader } = setup({ uid: 'u1', photoURL: 'https://auth/foto.png' }, () =>
      Promise.resolve('https://perfil/foto.png'),
    );
    await settle();

    expect(reader).toHaveBeenCalledOnceWith('u1');
    expect(service.photoUrl()).toBe('https://perfil/foto.png');
  });

  it('sem perfil público cai no photoURL do Firebase Auth', async () => {
    const { service } = setup({ uid: 'u1', photoURL: 'https://auth/foto.png' }, () => Promise.resolve(null));
    await settle();

    expect(service.photoUrl()).toBe('https://auth/foto.png');
  });

  it('leitura que falha não derruba: fica no photoURL', async () => {
    const { service } = setup({ uid: 'u1', photoURL: null }, () => Promise.reject(new Error('permission-denied')));
    await settle();

    expect(service.photoUrl()).toBeNull();
  });

  it('não mostra a foto de quem saiu', async () => {
    const { service, userSignal } = setup({ uid: 'u1', photoURL: null }, () =>
      Promise.resolve('https://perfil/u1.png'),
    );
    await settle();
    userSignal.set(null);

    expect(service.photoUrl()).toBeNull();
  });
});

describe('profilePhotoFromDoc', () => {
  it('segue a ordem profilePhotoUrl → avatarUrl → photoURL', () => {
    expect(profilePhotoFromDoc({ profilePhotoUrl: 'a', avatarUrl: 'b', photoURL: 'c' })).toBe('a');
    expect(profilePhotoFromDoc({ profilePhotoUrl: ' ', avatarUrl: 'b', photoURL: 'c' })).toBe('b');
    expect(profilePhotoFromDoc({ photoURL: 'c' })).toBe('c');
    expect(profilePhotoFromDoc({})).toBeNull();
    expect(profilePhotoFromDoc(undefined)).toBeNull();
  });
});
