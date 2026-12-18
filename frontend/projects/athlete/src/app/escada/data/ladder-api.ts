import { InjectionToken } from '@angular/core';
import {
  parseLadderEntry,
  parseLadderGroupRef,
  parseLadderRound,
  parseLadderSummary,
  type LadderEntry,
  type LadderGroupRef,
  type LadderRound,
  type LadderSummary,
} from '@nexago/ladders';
import { environment } from '../../../environments/environment';

export interface JoinLadderInput {
  /** Convite: o servidor acha o ranking e a entrada pelo token. */
  token?: string;
  /** Novato (sem convite): ranking e divisão escolhidos na página pública. */
  ladderId?: string;
  divisionId?: string;
}

export interface JoinLadderResult {
  ladderId: string;
  /** `false` = guardou a posição importada (convite aceito antes da 1ª rodada). */
  newcomer: boolean;
}

/**
 * As portas do Ranking Escada no portal do atleta. Os docs `ladders/**` são de leitura pública
 * (rules), então a página abre sem login; entrar no ranking é só pela callable
 * `ladderAthleteAction` (`join`), que confere convite, cadastro e divisão no servidor.
 *
 * Interface para as telas serem testadas sem Firebase (o token devolve `null` sem chave).
 */
export interface LadderApi {
  /** Escuta o doc do ranking. `null` = não existe. Devolve o `unsubscribe`. */
  watchLadder(
    ladderId: string,
    next: (ladder: LadderSummary | null) => void,
    error: (e: unknown) => void,
  ): Promise<() => void>;
  /** Escuta a lista inteira (todas as divisões). */
  watchEntries(
    ladderId: string,
    next: (entries: LadderEntry[]) => void,
    error: (e: unknown) => void,
  ): Promise<() => void>;
  /** Leitura única do ranking (o convite não precisa acompanhar mudanças). */
  fetchLadder(ladderId: string): Promise<LadderSummary | null>;
  fetchRound(ladderId: string, round: number): Promise<LadderRound | null>;
  fetchRoundGroups(ladderId: string, round: number): Promise<LadderGroupRef[]>;
  fetchEntry(ladderId: string, entryId: string): Promise<LadderEntry | null>;
  join(input: JoinLadderInput): Promise<JoinLadderResult>;
}

function joinResultFrom(raw: unknown): JoinLadderResult {
  const data = (raw ?? {}) as Record<string, unknown>;
  return {
    ladderId: typeof data['ladderId'] === 'string' ? data['ladderId'] : '',
    newcomer: data['newcomer'] !== false,
  };
}

/**
 * Implementação Firebase. O SDK do Firestore e o do Functions entram por `import()`: nada
 * alcançável do bundle inicial pode trazer o SDK.
 */
export function firebaseLadderApi(): LadderApi {
  const firestore = async () => {
    const [sdk, { athleteFirestore }] = await Promise.all([
      import('firebase/firestore'),
      import('../../data/firestore'),
    ]);
    const db = athleteFirestore();
    if (!db) throw new Error('Firebase não configurado.');
    return { sdk, db };
  };

  return {
    async watchLadder(ladderId, next, error) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.doc(db, 'ladders', ladderId),
        (snap) => next(snap.exists() ? parseLadderSummary(snap.id, snap.data()) : null),
        error,
      );
    },

    async watchEntries(ladderId, next, error) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.collection(db, 'ladders', ladderId, 'ladderEntries'),
        (snap) => next(snap.docs.map((d) => parseLadderEntry(d.id, d.data()))),
        error,
      );
    },

    async fetchLadder(ladderId) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDoc(sdk.doc(db, 'ladders', ladderId));
      return snap.exists() ? parseLadderSummary(snap.id, snap.data()) : null;
    },

    async fetchRound(ladderId, round) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDoc(sdk.doc(db, 'ladders', ladderId, 'ladderRounds', String(round)));
      return snap.exists() ? parseLadderRound(snap.id, snap.data()) : null;
    },

    async fetchRoundGroups(ladderId, round) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDocs(
        sdk.query(sdk.collection(db, 'ladders', ladderId, 'ladderGroups'), sdk.where('round', '==', round)),
      );
      return snap.docs.map((d) => parseLadderGroupRef(d.id, d.data()));
    },

    async fetchEntry(ladderId, entryId) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDoc(sdk.doc(db, 'ladders', ladderId, 'ladderEntries', entryId));
      return snap.exists() ? parseLadderEntry(snap.id, snap.data()) : null;
    },

    async join(input) {
      const [{ httpsCallable }, { athleteFunctions }] = await Promise.all([
        import('firebase/functions'),
        import('../../data/functions'),
      ]);
      const call = httpsCallable(athleteFunctions(), 'ladderAthleteAction');
      return joinResultFrom((await call({ action: 'join', ...input })).data);
    },
  };
}

export const LADDER_API = new InjectionToken<LadderApi | null>('LADDER_API', {
  providedIn: 'root',
  factory: () => (environment.firebase.apiKey ? firebaseLadderApi() : null),
});
