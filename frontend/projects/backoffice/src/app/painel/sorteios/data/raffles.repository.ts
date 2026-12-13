import { Injectable } from '@angular/core';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  orderBy,
  query,
  startAfter,
  type DocumentData,
  type QueryDocumentSnapshot,
} from 'firebase/firestore';
import { httpsCallable } from 'firebase/functions';
import { getDownloadURL, ref as storageRef, uploadBytesResumable } from 'firebase/storage';
import { environment } from '../../../../environments/environment';
import { backofficeDb, backofficeFunctions, backofficeStorage } from '../../data/firebase';
import {
  contactFromEntry,
  contactFromUser,
  entryFromDoc,
  raffleFromDoc,
  type EntryMode,
  type Raffle,
  type RaffleContact,
  type RaffleEntry,
} from './raffle';
import type { UpsertRafflePayload } from './raffle-form';
import { raffleImageExtension } from './raffle-image';

/** Página da tabela de participantes do console. */
export const ENTRIES_PAGE_SIZE = 100;

export interface EntriesPage {
  entries: RaffleEntry[];
  /** Cursor da próxima página; `null` = acabou. */
  cursor: QueryDocumentSnapshot<DocumentData> | null;
}

export type WinnerOutcome = 'delivered' | 'disqualified';

function rafflesPath(): string {
  return `artifacts/${environment.firebase.projectId}/public/data/raffles`;
}

/**
 * Sorteios nexaGO para atletas. Leitura direto do Firestore (a equipe lê rascunho e entradas pelas
 * rules); toda escrita pelas callables de `functions/src/raffles.ts`.
 */
@Injectable({ providedIn: 'root' })
export class RafflesRepository {
  /** Todos os sorteios, do mais novo ao mais antigo. Poucos por natureza: lê a coleção inteira. */
  async list(): Promise<Raffle[]> {
    const snap = await getDocs(collection(backofficeDb(), rafflesPath()));
    return snap.docs
      .map((d) => raffleFromDoc(d.id, d.data()))
      .sort((a, b) => (b.createdAtMs ?? 0) - (a.createdAtMs ?? 0));
  }

  async get(raffleId: string): Promise<Raffle | null> {
    const snap = await getDoc(doc(backofficeDb(), rafflesPath(), raffleId));
    return snap.exists() ? raffleFromDoc(snap.id, snap.data()) : null;
  }

  /** Doc ao vivo (console). `next(null)` = não existe. Devolve o `unsubscribe`. */
  watch(raffleId: string, next: (raffle: Raffle | null) => void, fail: (error: unknown) => void): () => void {
    return onSnapshot(
      doc(backofficeDb(), rafflesPath(), raffleId),
      (snap) => next(snap.exists() ? raffleFromDoc(snap.id, snap.data()) : null),
      fail,
    );
  }

  /** Participantes por número da sorte, em páginas de `ENTRIES_PAGE_SIZE`. */
  async entries(raffleId: string, after: QueryDocumentSnapshot<DocumentData> | null): Promise<EntriesPage> {
    const base = collection(backofficeDb(), rafflesPath(), raffleId, 'entries');
    const q = after
      ? query(base, orderBy('luckyNumber'), startAfter(after), limit(ENTRIES_PAGE_SIZE))
      : query(base, orderBy('luckyNumber'), limit(ENTRIES_PAGE_SIZE));
    const snap = await getDocs(q);
    return {
      entries: snap.docs.map((d) => entryFromDoc(d.id, d.data())),
      cursor: snap.docs.length === ENTRIES_PAGE_SIZE ? snap.docs[snap.docs.length - 1]! : null,
    };
  }

  /** Todas as entradas (sorteio `selected`: são os atletas escolhidos, que o editor mostra marcados). */
  async allEntries(raffleId: string): Promise<RaffleEntry[]> {
    const snap = await getDocs(collection(backofficeDb(), rafflesPath(), raffleId, 'entries'));
    return snap.docs.map((d) => entryFromDoc(d.id, d.data()));
  }

  /** Entradas de uids específicos (ganhadores e suplentes: contato para a entrega). */
  async entriesOf(raffleId: string, uids: readonly string[]): Promise<Map<string, RaffleEntry>> {
    const unique = [...new Set(uids.filter(Boolean))];
    const snaps = await Promise.all(
      unique.map((uid) => getDoc(doc(backofficeDb(), rafflesPath(), raffleId, 'entries', uid))),
    );
    const found = new Map<string, RaffleEntry>();
    for (const snap of snaps) {
      if (snap.exists()) found.set(snap.id, entryFromDoc(snap.id, snap.data()));
    }
    return found;
  }

  /**
   * Contato de ganhadores e suplentes para a entrega. `signup`: da entrada no sorteio. `everyone`
   * (sem entradas) e `selected` (entrada criada pela equipe, sem o @ do atleta): de `users/{uid}`,
   * que a equipe lê pelas rules e tem o WhatsApp. Quem não achar fica de fora (a
   * tela mostra o nome público).
   */
  async contactsOf(raffleId: string, mode: EntryMode, uids: readonly string[]): Promise<Map<string, RaffleContact>> {
    if (mode === 'signup') {
      const entries = await this.entriesOf(raffleId, uids);
      return new Map([...entries].map(([uid, entry]) => [uid, contactFromEntry(entry)]));
    }
    const unique = [...new Set(uids.filter(Boolean))];
    const snaps = await Promise.all(
      unique.map((uid) => getDoc(doc(backofficeDb(), 'users', uid)).catch(() => null)),
    );
    const found = new Map<string, RaffleContact>();
    for (const snap of snaps) {
      if (snap?.exists()) found.set(snap.id, contactFromUser(snap.data()));
    }
    return found;
  }

  /** Cria (rascunho) ou edita. Devolve o id. */
  async upsert(payload: UpsertRafflePayload): Promise<string> {
    const r = await this.call<UpsertRafflePayload, { raffleId: string }>('upsertRaffle', payload);
    return r.raffleId;
  }

  async publish(raffleId: string): Promise<void> {
    await this.call('publishRaffle', { raffleId });
  }

  async close(raffleId: string): Promise<void> {
    await this.call('closeRaffle', { raffleId });
  }

  async cancel(raffleId: string, reason: string): Promise<void> {
    await this.call('cancelRaffle', { raffleId, reason });
  }

  /** Sorteia ganhadores e suplentes; o resultado chega pelo doc ao vivo. */
  async draw(raffleId: string): Promise<{ skipped: number }> {
    const r = await this.call<{ raffleId: string }, { skipped?: number }>('drawRaffle', { raffleId });
    return { skipped: typeof r.skipped === 'number' ? r.skipped : 0 };
  }

  async resolveWinner(raffleId: string, slot: number, outcome: WinnerOutcome, reason: string | null): Promise<void> {
    await this.call('resolveRaffleWinner', { raffleId, slot, outcome, ...(reason ? { reason } : {}) });
  }

  /**
   * Sobe a capa ou a foto de um prêmio em `raffles/{raffleId}/` (leitura pública) com nome único por
   * envio; `onProgress` recebe 0–100. Quem liga a URL ao sorteio é o `upsertRaffle` seguinte.
   */
  async uploadImage(raffleId: string, file: File, onProgress: (percent: number) => void): Promise<string> {
    const path = `raffles/${raffleId}/${crypto.randomUUID()}.${raffleImageExtension(file.type)}`;
    const task = uploadBytesResumable(storageRef(backofficeStorage(), path), file, { contentType: file.type });
    await new Promise<void>((resolve, reject) => {
      task.on(
        'state_changed',
        (snap) => onProgress(Math.round((snap.bytesTransferred / snap.totalBytes) * 100)),
        reject,
        () => resolve(),
      );
    });
    return getDownloadURL(task.snapshot.ref);
  }

  private async call<I, O = unknown>(name: string, data: I): Promise<O> {
    const r = await httpsCallable<I, O>(backofficeFunctions(), name)(data);
    return r.data;
  }
}
