import { InjectionToken } from '@angular/core';
import { environment } from '../../../environments/environment';
import {
  votingBallotFromRaw,
  votingConfigFromRaw,
  votingStandingsFromRaw,
  type VotingConfig,
  type VotingMyBallot,
  type VotingStandings,
} from '../voting.logic';
import { votingTournamentInfoFromRaw, type VotingTournamentInfo } from '../voting-view.logic';

type Unsubscribe = () => void;
/** Erro do listener (rules, rede). Sem ele a tela ficaria carregando para sempre. */
type OnError = (e: unknown) => void;

/**
 * As portas da votação do destaque no portal. Leituras ao vivo dos docs públicos
 * (`tournamentVoting/{tid}`, `votingStandings`) e o voto do próprio atleta; o voto é pela callable
 * `castTournamentVote`. Interface para as telas serem testadas sem Firebase (token `null` sem chave).
 */
export interface VotingApi {
  watchConfig(tid: string, cb: (config: VotingConfig | null) => void, onError?: OnError): Promise<Unsubscribe>;
  /** Todas as categorias do torneio, por `categoryId`. */
  watchStandings(
    tid: string,
    cb: (byCat: Record<string, VotingStandings>) => void,
    onError?: OnError,
  ): Promise<Unsubscribe>;
  /** `null` = não existe (sem votação nesta categoria). */
  watchStanding(
    tid: string,
    cat: string,
    cb: (s: VotingStandings | null) => void,
    onError?: OnError,
  ): Promise<Unsubscribe>;
  /** `votingBallots/{cat}_{uid}`; as rules deixam só o dono ler. */
  watchMyBallot(
    tid: string,
    cat: string,
    uid: string,
    cb: (b: VotingMyBallot | null) => void,
    onError?: OnError,
  ): Promise<Unsubscribe>;
  /** Nome do torneio e das categorias (`tournaments/{tid}`, leitura pública). `null` = não existe. */
  fetchTournamentInfo(tid: string): Promise<VotingTournamentInfo | null>;
  castVote(tid: string, cat: string, candidateUid: string): Promise<{ status: 'counted' | 'pending_phone'; weight: 1 | 3 }>;
}

/** Firestore e Functions entram só por `import()`: nada do bundle inicial traz o SDK. */
export function firebaseVotingApi(): VotingApi {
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
    async watchConfig(tid, cb, onError) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.doc(db, 'tournamentVoting', tid),
        (snap) => cb(snap.exists() ? votingConfigFromRaw(snap.data()) : null),
        onError,
      );
    },

    async watchStandings(tid, cb, onError) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.collection(db, 'tournamentVoting', tid, 'votingStandings'),
        (snap) => {
          const byCat: Record<string, VotingStandings> = {};
          for (const d of snap.docs) {
            const s = votingStandingsFromRaw(d.data());
            if (s) byCat[d.id] = s;
          }
          cb(byCat);
        },
        onError,
      );
    },

    async watchStanding(tid, cat, cb, onError) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.doc(db, 'tournamentVoting', tid, 'votingStandings', cat),
        (snap) => cb(snap.exists() ? votingStandingsFromRaw(snap.data()) : null),
        onError,
      );
    },

    async watchMyBallot(tid, cat, uid, cb, onError) {
      const { sdk, db } = await firestore();
      return sdk.onSnapshot(
        sdk.doc(db, 'tournamentVoting', tid, 'votingBallots', `${cat}_${uid}`),
        (snap) => cb(snap.exists() ? votingBallotFromRaw(snap.data()) : null),
        onError,
      );
    },

    async fetchTournamentInfo(tid) {
      const { sdk, db } = await firestore();
      const snap = await sdk.getDoc(sdk.doc(db, 'tournaments', tid));
      return snap.exists() ? votingTournamentInfoFromRaw(snap.data()) : null;
    },

    async castVote(tid, cat, candidateUid) {
      const [{ httpsCallable }, { athleteFunctions }] = await Promise.all([
        import('firebase/functions'),
        import('../../data/functions'),
      ]);
      const res = await httpsCallable(athleteFunctions(), 'castTournamentVote')({
        tournamentId: tid,
        categoryId: cat,
        candidateUid,
      });
      const d = (res.data ?? {}) as Record<string, unknown>;
      return {
        status: d['status'] === 'pending_phone' ? 'pending_phone' : 'counted',
        weight: d['weight'] === 3 ? 3 : 1,
      };
    },
  };
}

export const VOTING_API = new InjectionToken<VotingApi | null>('VOTING_API', {
  providedIn: 'root',
  factory: () => (environment.firebase.apiKey ? firebaseVotingApi() : null),
});
