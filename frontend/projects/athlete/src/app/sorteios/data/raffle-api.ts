import { InjectionToken } from '@angular/core';
import { environment } from '../../../environments/environment';
import {
  eligibilityFrom,
  joinResultFrom,
  raffleFromDoc,
  type JoinRaffleResult,
  type Raffle,
  type RaffleEligibility,
} from '../raffle.model';

export interface JoinRaffleInput {
  raffleId: string;
  declaredRequirementIds: string[];
  instagramHandle: string | null;
  ref: string | null;
}

/**
 * As portas do sorteio no portal. O doc público é leitura direta (rules: sem login fora de
 * rascunho); a checagem dos requisitos e a entrada só pelas callables `getRaffleEligibility` e
 * `joinRaffle`, que conferem tudo no servidor.
 *
 * Interface para as telas serem testadas sem Firebase (o token devolve `null` sem chave).
 */
export interface RaffleApi {
  /** Escuta o doc público. `null` = não existe (ou é rascunho). Devolve o `unsubscribe`. */
  watchRaffle(
    raffleId: string,
    next: (raffle: Raffle | null) => void,
    error: (e: unknown) => void,
  ): Promise<() => void>;
  /** Abertos, aguardando sorteio e sorteados (a query precisa casar com a rule de `list`). */
  listRaffles(): Promise<Raffle[]>;
  getEligibility(raffleId: string): Promise<RaffleEligibility>;
  join(input: JoinRaffleInput): Promise<JoinRaffleResult>;
  /** `users/{uid}.instagramHandle` para pré-preencher o campo. */
  fetchInstagramHandle(uid: string): Promise<string | null>;
}

const LISTED_STATUSES = ['open', 'closed', 'drawn'];

/**
 * Implementação Firebase. O SDK do Firestore e o do Functions entram por `import()`: nada alcançável
 * do bundle inicial pode trazer o SDK.
 */
export function firebaseRaffleApi(): RaffleApi {
  const firestore = async () => {
    const [sdk, { athleteFirestore, athleteProjectId }] = await Promise.all([
      import('firebase/firestore'),
      import('../../data/firestore'),
    ]);
    const db = athleteFirestore();
    if (!db) throw new Error('Firebase não configurado.');
    const raffles = sdk.collection(db, 'artifacts', athleteProjectId(), 'public', 'data', 'raffles');
    return { sdk, db, raffles };
  };

  const callable = async (name: string, data: unknown): Promise<unknown> => {
    const [{ httpsCallable }, { athleteFunctions }] = await Promise.all([
      import('firebase/functions'),
      import('../../data/functions'),
    ]);
    return (await httpsCallable(athleteFunctions(), name)(data)).data;
  };

  return {
    async watchRaffle(raffleId, next, error) {
      const { sdk, raffles } = await firestore();
      return sdk.onSnapshot(
        sdk.doc(raffles, raffleId),
        (snap) => next(snap.exists() ? raffleFromDoc(snap.id, snap.data()) : null),
        error,
      );
    },

    async listRaffles() {
      const { sdk, raffles } = await firestore();
      const snap = await sdk.getDocs(sdk.query(raffles, sdk.where('status', 'in', LISTED_STATUSES)));
      return snap.docs.map((d) => raffleFromDoc(d.id, d.data())).filter((r): r is Raffle => r !== null);
    },

    async getEligibility(raffleId) {
      return eligibilityFrom(await callable('getRaffleEligibility', { raffleId }));
    },

    async join(input) {
      return joinResultFrom(await callable('joinRaffle', input));
    },

    async fetchInstagramHandle(uid) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDoc(sdk.doc(db, 'users', uid));
      if (!snap.exists()) return null;
      const data = snap.data() as Record<string, unknown>;
      const handle = data['instagramHandle'] ?? data['instagram'];
      return typeof handle === 'string' && handle.trim() ? handle.trim() : null;
    },
  };
}

export const RAFFLE_API = new InjectionToken<RaffleApi | null>('RAFFLE_API', {
  providedIn: 'root',
  factory: () => (environment.firebase.apiKey ? firebaseRaffleApi() : null),
});
