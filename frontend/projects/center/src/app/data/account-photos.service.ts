import { Injectable, InjectionToken, computed, inject, signal } from '@angular/core';
import { collection, documentId, getDocs, query, where } from 'firebase/firestore';
import { CenterStore } from './center-store.service';
import { db } from './firebase';

/** Limite de valores de um `in` no Firestore. */
export const PROFILE_BATCH = 30;

/** Mesmos campos (e ordem) da busca de conta: `profilePhotoUrl` é o canônico, os outros são legado. */
const PHOTO_FIELDS = ['profilePhotoUrl', 'avatarUrl', 'photoURL'] as const;

export function photoFromProfile(data: Record<string, unknown> | undefined): string | null {
  if (!data) return null;
  for (const k of PHOTO_FIELDS) {
    const v = data[k];
    if (typeof v === 'string' && v.trim()) return v.trim();
  }
  return null;
}

export function chunk<T>(items: readonly T[], size: number): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

/** Busca as fotos de um lote de contas. Uid sem perfil (ou sem foto) volta `null`. */
export type ProfilePhotoLoader = (uids: readonly string[]) => Promise<Map<string, string | null>>;

async function loadFromPublicProfiles(uids: readonly string[]): Promise<Map<string, string | null>> {
  const out = new Map<string, string | null>(uids.map((u) => [u, null]));
  // Lotes em paralelo: em série cada `in` soma a latência inteira de uma ida ao servidor.
  const snaps = await Promise.all(
    chunk(uids, PROFILE_BATCH).map((part) => getDocs(query(collection(db(), 'public_profiles'), where(documentId(), 'in', part)))),
  );
  for (const snap of snaps) {
    for (const d of snap.docs) out.set(d.id, photoFromProfile(d.data()));
  }
  return out;
}

export const PROFILE_PHOTO_LOADER = new InjectionToken<ProfilePhotoLoader>('PROFILE_PHOTO_LOADER', {
  providedIn: 'root',
  factory: () => loadFromPublicProfiles,
});

/**
 * Foto de quem tem conta NexaGO no portal — aluno, interessado, professor ou equipe. A foto mora
 * na conta, e o centro só a lê pelo espelho público `public_profiles/{uid}` (sem PII) — nunca por
 * `users`. Aluno só convidado por e-mail e convite de equipe ainda não aceito não têm conta, então
 * ficam com as iniciais.
 *
 * Leitura preguiçosa: quem pede um uid ainda não visto agenda a busca, e os pedidos da mesma
 * passada de renderização (uma lista inteira) saem juntos em lotes. Cada uid é buscado uma vez
 * por sessão — a foto trocada no app aparece na próxima abertura do portal.
 */
@Injectable({ providedIn: 'root' })
export class AccountPhotosService {
  private readonly store = inject(CenterStore);
  private readonly load = inject(PROFILE_PHOTO_LOADER);
  private readonly photos = signal<ReadonlyMap<string, string | null>>(new Map());
  private readonly requested = new Set<string>();
  private pending: string[] = [];
  private readonly studentsById = computed(() => new Map(this.store.students().map((s) => [s.id, s])));

  /** Foto da conta `uid`; `null` enquanto carrega ou quando não há foto. */
  byUid(uid: string | null | undefined): string | null {
    if (!uid) return null;
    this.request(uid);
    return this.photos().get(uid) ?? null;
  }

  /** Foto do aluno do centro (doc `students/{id}`), pela conta vinculada a ele. */
  byStudent(studentId: string | null | undefined): string | null {
    return studentId ? this.byUid(this.studentsById().get(studentId)?.uid) : null;
  }

  /**
   * Foto de quem aparece como pagador. Menor paga pelo responsável: o nome na linha é o do
   * responsável, e a foto do aluno ao lado seria de outra pessoa — então só quando o pagador é o
   * próprio aluno.
   */
  byPayer(studentId: string | null | undefined, payerName: string): string | null {
    if (!studentId) return null;
    const s = this.studentsById().get(studentId);
    if (!s || s.name.trim() !== payerName.trim()) return null;
    return this.byUid(s.uid);
  }

  private request(uid: string): void {
    if (this.requested.has(uid)) return;
    this.requested.add(uid);
    this.pending.push(uid);
    // Fora do contexto reativo do template: aqui só se enfileira; a escrita no signal vem depois.
    if (this.pending.length === 1) queueMicrotask(() => void this.flush());
  }

  private async flush(): Promise<void> {
    const uids = this.pending;
    this.pending = [];
    let found: Map<string, string | null>;
    try {
      found = await this.load(uids);
    } catch (err) {
      // Sem foto não quebra nada (fica a inicial); o uid não é pedido de novo nesta sessão.
      console.warn('[fotos] public_profiles', (err as { code?: string }).code ?? err);
      found = new Map(uids.map((u) => [u, null]));
    }
    this.photos.update((prev) => {
      const next = new Map(prev);
      for (const u of uids) next.set(u, found.get(u) ?? null);
      return next;
    });
  }
}
