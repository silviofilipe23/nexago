import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import {
  invitedEntryIdOf,
  isValidInviteToken,
  isValidLadderId,
  ladderPublicPath,
  ladderSportLabel,
  type LadderEntry,
  type LadderSummary,
} from '@nexago/ladders';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { APP_DOWNLOAD_URL } from '../shared/app-download';
import { LADDER_API } from './data/ladder-api';
import { joinErrorKind, joinedMessage, ladderErrorMessage } from './escada.logic';

type InviteOutcome = { kind: 'joined'; note: string } | { kind: 'already_member' };

/**
 * `/ranking-escada/:ladderId/convite/:token` — o link que o organizador manda no WhatsApp para
 * quem estava na lista e ainda não tinha conta nexaGO. Os guards garantem sessão e cadastro
 * completo (o link é para quem ainda não tem conta: sem sessão, a porta é o cadastro).
 *
 * O atleta confere o ranking, o nome com que foi importado e a conta com que vai entrar, e aceita.
 * O token só o servidor lê (`ladderInvites`): é a callable que diz se o convite vale.
 */
@Component({
  selector: 'app-escada-invite',
  imports: [RouterLink, AtPanelShellComponent],
  templateUrl: './escada-invite.component.html',
  styleUrl: './escada-invite.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class EscadaInviteComponent {
  private readonly api = inject(LADDER_API);
  private readonly auth = inject(AuthService);

  private readonly params = inject(ActivatedRoute).snapshot.paramMap;
  protected readonly ladderId = this.params.get('ladderId') ?? '';
  private readonly token = this.params.get('token') ?? '';

  /** `undefined` = carregando; `null` = link inválido ou ranking que não existe. */
  protected readonly ladder = signal<LadderSummary | null | undefined>(undefined);
  /** A linha importada pelo organizador, para mostrar com que nome e posição o atleta está. */
  protected readonly invited = signal<LadderEntry | null>(null);
  protected readonly loadError = signal<string | null>(null);

  protected readonly accepting = signal(false);
  protected readonly acceptError = signal<string | null>(null);
  protected readonly outcome = signal<InviteOutcome | null>(null);

  protected readonly joinedNote = computed(() => {
    const outcome = this.outcome();
    return outcome?.kind === 'joined' ? outcome.note : null;
  });

  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');
  protected readonly accountEmail = computed(() => this.auth.user()?.email ?? null);
  protected readonly kicker = computed(() => {
    const ladder = this.ladder();
    return ladder ? ['Ranking Escada', ladderSportLabel(ladder.sport)].join(' · ') : 'Ranking Escada';
  });
  protected readonly divisionLabel = computed(() => {
    const entry = this.invited();
    return this.ladder()?.divisions.find((d) => d.id === entry?.divisionId)?.label ?? null;
  });
  protected readonly ended = computed(() => {
    const status = this.ladder()?.status;
    return status === 'closed' || status === 'cancelled';
  });
  protected readonly publicPath = ladderPublicPath(this.ladderId);
  protected readonly appDownloadUrl = APP_DOWNLOAD_URL;

  constructor() {
    void this.load();
  }

  private async load(): Promise<void> {
    if (!isValidLadderId(this.ladderId) || !isValidInviteToken(this.token)) {
      this.ladder.set(null);
      return;
    }
    if (!this.api) {
      this.loadError.set('O convite não está disponível por aqui agora.');
      return;
    }
    try {
      const [ladder, entry] = await Promise.all([
        this.api.fetchLadder(this.ladderId),
        // Sem a linha (convite já aceito, ou outro formato de id) o convite ainda pode valer.
        this.api.fetchEntry(this.ladderId, invitedEntryIdOf(this.token)).catch(() => null),
      ]);
      this.ladder.set(ladder);
      this.invited.set(entry?.status === 'invited' ? entry : null);
    } catch (e) {
      this.loadError.set(ladderErrorMessage(e, 'Não foi possível abrir o convite. Tente de novo.'));
    }
  }

  protected reload(): void {
    location.reload();
  }

  protected async accept(): Promise<void> {
    if (!this.api || this.accepting()) return;
    this.accepting.set(true);
    this.acceptError.set(null);
    try {
      const result = await this.api.join({ token: this.token });
      this.outcome.set({ kind: 'joined', note: joinedMessage(result.newcomer) });
    } catch (e) {
      if (joinErrorKind(e) === 'already_member') {
        this.outcome.set({ kind: 'already_member' });
        return;
      }
      this.acceptError.set(ladderErrorMessage(e, 'Não foi possível aceitar o convite. Tente de novo.'));
    } finally {
      this.accepting.set(false);
    }
  }
}
