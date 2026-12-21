import { Injectable } from '@angular/core';
import type { Unsubscribe } from 'firebase/firestore';
import { saveTournamentVotingConfig, type SaveTournamentVotingConfigInput } from '../data/organizer-ops.service';
import type { VotingConfig, VotingStandings } from '../data/tournament-voting';
import { watchVotingConfig, watchVotingStandings } from '../data/tournament-voting-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { watchTournament } from '../data/tournaments-repository';

/** Fronteira de dados da tela de configuração (existe pra a tela ser testável sem Firebase). */
@Injectable({ providedIn: 'root' })
export class DestaqueConfigApi {
  save(input: SaveTournamentVotingConfigInput): Promise<{ opened: string[]; cancelled: string[] }> {
    return saveTournamentVotingConfig(input);
  }

  watchTournament(id: string, onChange: (t: OrganizerTournament | null) => void, onError: (e: unknown) => void): Unsubscribe {
    return watchTournament(id, onChange, onError);
  }

  watchConfig(id: string, onChange: (c: VotingConfig | null) => void, onError: (e: unknown) => void): Unsubscribe {
    return watchVotingConfig(id, onChange, onError);
  }

  watchStandings(id: string, onChange: (s: Record<string, VotingStandings>) => void, onError: (e: unknown) => void): Unsubscribe {
    return watchVotingStandings(id, onChange, onError);
  }
}
