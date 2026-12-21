import { InjectionToken } from '@angular/core';
import { environment } from '../../environments/environment';

/** Selo "Melhor jogador da competição" (`votingAwards/{tid}_{cat}_{uid}`), gravado pelo anúncio da votação. */
export interface VotingAwardDoc {
  id: string;
  uid: string;
  tournamentId: string;
  tournamentName: string;
  categoryId: string;
  categoryName: string;
  awardLabel: string;
  sharedPrize: boolean;
  announcedAtMs: number | null;
}

function text(v: unknown): string {
  return typeof v === 'string' ? v.trim() : '';
}

/** `announcedAt` chega como Timestamp do Firestore; tolera Date/milissegundos e devolve `null` no resto. */
function millisOf(v: unknown): number | null {
  if (v instanceof Date) return Number.isNaN(v.getTime()) ? null : v.getTime();
  if (typeof v === 'number') return Number.isFinite(v) ? v : null;
  const toDate = (v as { toDate?: unknown } | null)?.toDate;
  if (typeof toDate === 'function') {
    const date = (toDate as () => unknown).call(v);
    return date instanceof Date && !Number.isNaN(date.getTime()) ? date.getTime() : null;
  }
  return null;
}

/** `null` = doc sem o rótulo do prêmio (não dá para mostrar um selo sem nome). */
export function votingAwardFromRaw(id: string, raw: unknown): VotingAwardDoc | null {
  if (raw == null || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const d = raw as Record<string, unknown>;
  const awardLabel = text(d['awardLabel']);
  if (!awardLabel) return null;
  return {
    id,
    uid: text(d['uid']),
    tournamentId: text(d['tournamentId']),
    tournamentName: text(d['tournamentName']),
    categoryId: text(d['categoryId']),
    categoryName: text(d['categoryName']),
    awardLabel,
    sharedPrize: d['sharedPrize'] === true,
    announcedAtMs: millisOf(d['announcedAt']),
  };
}

/** "{prêmio} · {torneio} · {categoria} · {ano}", com " · Prêmio dividido" quando o prêmio foi dividido. */
export function awardTitle(award: VotingAwardDoc): string {
  const year = award.announcedAtMs == null ? '' : String(new Date(award.announcedAtMs).getFullYear());
  const parts = [award.awardLabel, award.tournamentName, award.categoryName, year].filter((p) => p.length > 0);
  if (award.sharedPrize) parts.push('Prêmio dividido');
  return parts.join(' · ');
}

export interface VotingAwardsApi {
  /** Mais recentes primeiro. */
  load(uid: string): Promise<VotingAwardDoc[]>;
}

/** Firestore só por `import()`: o bundle inicial não traz o SDK por causa do selo. */
export function firebaseVotingAwardsApi(): VotingAwardsApi {
  return {
    async load(uid) {
      const [sdk, { athleteFirestore }] = await Promise.all([
        import('firebase/firestore'),
        import('../data/firestore'),
      ]);
      const db = athleteFirestore();
      if (!db) throw new Error('Firebase não configurado.');
      const snap = await sdk.getDocs(
        sdk.query(sdk.collection(db, 'votingAwards'), sdk.where('uid', '==', uid), sdk.orderBy('announcedAt', 'desc')),
      );
      return snap.docs.map((d) => votingAwardFromRaw(d.id, d.data())).filter((a): a is VotingAwardDoc => a != null);
    },
  };
}

export const VOTING_AWARDS_API = new InjectionToken<VotingAwardsApi | null>('VOTING_AWARDS_API', {
  providedIn: 'root',
  factory: () => (environment.firebase.apiKey ? firebaseVotingAwardsApi() : null),
});
