import { Injectable } from '@angular/core';
import type { Unsubscribe } from 'firebase/firestore';
import { announceTournamentVoting } from '../data/organizer-ops.service';
import type { VotingConfig, VotingStandings, VotingTally } from '../data/tournament-voting';
import { watchVotingConfig, watchVotingStanding, watchVotingStandings, watchVotingTallies } from '../data/tournament-voting-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { watchTournament } from '../data/tournaments-repository';

type OnError = (e: unknown) => void;

/** Fronteira de dados das telas O2 (acompanhar) e O3 (categoria) — existe pra elas serem
 *  testáveis sem Firebase, como a `DestaqueConfigApi` do O1. */
@Injectable({ providedIn: 'root' })
export class DestaqueApi {
  watchTournament(id: string, onChange: (t: OrganizerTournament | null) => void, onError: OnError): Unsubscribe {
    return watchTournament(id, onChange, onError);
  }

  watchConfig(id: string, onChange: (c: VotingConfig | null) => void, onError: OnError): Unsubscribe {
    return watchVotingConfig(id, onChange, onError);
  }

  watchStandings(id: string, onChange: (s: Record<string, VotingStandings>) => void, onError: OnError): Unsubscribe {
    return watchVotingStandings(id, onChange, onError);
  }

  watchStanding(id: string, categoryId: string, onChange: (s: VotingStandings | null) => void, onError: OnError): Unsubscribe {
    return watchVotingStanding(id, categoryId, onChange, onError);
  }

  watchTallies(id: string, onChange: (t: Record<string, VotingTally>) => void, onError: OnError): Unsubscribe {
    return watchVotingTallies(id, onChange, onError);
  }

  announce(tournamentId: string, categoryId: string): Promise<void> {
    return announceTournamentVoting(tournamentId, categoryId);
  }
}
