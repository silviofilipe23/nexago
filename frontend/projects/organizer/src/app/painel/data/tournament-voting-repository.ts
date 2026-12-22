import { collection, doc, getDoc, onSnapshot, type Unsubscribe } from 'firebase/firestore';
import { organizerFirestore } from './firestore';
import {
  votingConfigFromRaw,
  votingStandingsFromRaw,
  votingTallyFromRaw,
  type VotingConfig,
  type VotingStandings,
  type VotingTally,
} from './tournament-voting';

function configDoc(tournamentId: string) {
  return doc(organizerFirestore(), 'tournamentVoting', tournamentId);
}

/** Config da votação; doc ausente = `null` (votação desligada, sem erro). */
export function watchVotingConfig(
  tournamentId: string,
  onChange: (config: VotingConfig | null) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    configDoc(tournamentId),
    (snap) => onChange(snap.exists() ? votingConfigFromRaw(snap.data()) : null),
    (err) => onError?.(err),
  );
}

/** Todas as categorias do torneio por `categoryId`; coleção vazia = `{}` (votação desligada). */
export function watchVotingStandings(
  tournamentId: string,
  onChange: (byCategory: Record<string, VotingStandings>) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    collection(configDoc(tournamentId), 'votingStandings'),
    (snap) => {
      const byCategory: Record<string, VotingStandings> = {};
      for (const d of snap.docs) {
        const parsed = votingStandingsFromRaw(d.data());
        if (parsed != null) byCategory[d.id] = parsed;
      }
      onChange(byCategory);
    },
    (err) => onError?.(err),
  );
}

/** Uma categoria só (overlay/telão): doc ausente = `null`. */
export function watchVotingStanding(
  tournamentId: string,
  categoryId: string,
  onChange: (standings: VotingStandings | null) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    doc(configDoc(tournamentId), 'votingStandings', categoryId),
    (snap) => onChange(snap.exists() ? votingStandingsFromRaw(snap.data()) : null),
    (err) => onError?.(err),
  );
}

/** Apuração completa (só gestão), por `categoryId`. */
export function watchVotingTallies(
  tournamentId: string,
  onChange: (byCategory: Record<string, VotingTally>) => void,
  onError?: (error: unknown) => void,
): Unsubscribe {
  return onSnapshot(
    collection(configDoc(tournamentId), 'votingTallies'),
    (snap) => {
      const byCategory: Record<string, VotingTally> = {};
      for (const d of snap.docs) {
        const parsed = votingTallyFromRaw(d.data());
        if (parsed != null) byCategory[d.id] = parsed;
      }
      onChange(byCategory);
    },
    (err) => onError?.(err),
  );
}

/** `appConfig/tournamentVoting.enabled` — acende o item "Destaque" do menu. */
export async function loadVotingFlag(): Promise<boolean> {
  try {
    const snap = await getDoc(doc(organizerFirestore(), 'appConfig', 'tournamentVoting'));
    return snap.exists() && snap.data()['enabled'] === true;
  } catch {
    return false;
  }
}
