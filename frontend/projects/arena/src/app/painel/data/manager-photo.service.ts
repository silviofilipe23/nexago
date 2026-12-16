import { Injectable, InjectionToken, computed, effect, inject, signal } from '@angular/core';
import { doc, getDoc } from 'firebase/firestore';
import { AuthService } from '../../auth/auth.service';
import { arenaFirestore } from './firestore';

/** Foto de perfil de um uid, ou `null` quando não há. */
export type ProfilePhotoReader = (uid: string) => Promise<string | null>;

function str(data: Record<string, unknown>, key: string): string {
  const value = data[key];
  return typeof value === 'string' ? value.trim() : '';
}

/** Mesma ordem de campos do `resolveAthleteProfile`: `profilePhotoUrl` é o atual, os outros são
 *  legado. Lê direto (sem passar pelo repositório de reservas) para o shell, que está em toda tela,
 *  não arrastar aquele módulo junto. */
export function profilePhotoFromDoc(data: Record<string, unknown> | undefined): string | null {
  if (!data) return null;
  return str(data, 'profilePhotoUrl') || str(data, 'avatarUrl') || str(data, 'photoURL') || null;
}

export const PROFILE_PHOTO_READER = new InjectionToken<ProfilePhotoReader>('PROFILE_PHOTO_READER', {
  providedIn: 'root',
  factory: () => async (uid) => {
    const snap = await getDoc(doc(arenaFirestore(), 'public_profiles', uid));
    return profilePhotoFromDoc(snap.data() as Record<string, unknown> | undefined);
  },
});

interface LoadedPhoto {
  uid: string;
  url: string | null;
}

/** Foto da pessoa logada no painel (o gestor, não a arena). Vem do perfil público do nexaGO —
 *  quem administra a arena costuma ter conta de atleta — e cai no `photoURL` do Firebase Auth.
 *  Sem nenhum dos dois, quem mostra cai nas iniciais.
 *
 *  `root` e lido uma vez por login: o shell é recriado a cada navegação e não pode refazer a
 *  leitura (nem piscar iniciais → foto) a cada clique no menu. */
@Injectable({ providedIn: 'root' })
export class ManagerPhotoService {
  private readonly auth = inject(AuthService);
  private readonly read = inject(PROFILE_PHOTO_READER);
  private readonly loaded = signal<LoadedPhoto | null>(null);
  private loadingUid: string | null = null;

  readonly photoUrl = computed(() => {
    const user = this.auth.user();
    if (!user) return null;
    const loaded = this.loaded();
    const fromProfile = loaded && loaded.uid === user.uid ? loaded.url : null;
    return fromProfile ?? user.photoURL ?? null;
  });

  constructor() {
    effect(() => {
      const uid = this.auth.user()?.uid;
      if (uid) void this.load(uid);
    });
  }

  private async load(uid: string): Promise<void> {
    if (this.loaded()?.uid === uid || this.loadingUid === uid) return;
    this.loadingUid = uid;
    try {
      const url = await this.read(uid);
      if (this.auth.user()?.uid === uid) this.loaded.set({ uid, url });
    } catch {
      // permission-denied ou rede: fica no `photoURL` / iniciais, sem derrubar o menu.
    } finally {
      if (this.loadingUid === uid) this.loadingUid = null;
    }
  }
}
