import { ChangeDetectionStrategy, Component, input, signal } from '@angular/core';
import { ladderInviteMessage, ladderInviteUrl, whatsAppShareUrl, type LadderStatus } from '@nexago/ladders';
import { environment } from '../../../environments/environment';
import type { LadderInvite } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';

const COPIED_FEEDBACK_MS = 2000;

/** Cartão "Convites pendentes" do Ranking Escada: o link de cada atleta sem conta, para copiar ou
 *  mandar no WhatsApp. Quando o navegador não deixa copiar (permissão negada, página fora de
 *  HTTPS, navegador embutido), o link aparece num campo para o organizador copiar à mão. */
@Component({
  selector: 'og-escada-convites',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgIconComponent],
  template: `
    <og-card title="Convites pendentes">
      <p class="og-escada-note">
        Estes atletas ainda não têm conta vinculada. Mande o link de cada um: quem abre cria a conta e aceita o convite.
        @if (status() === 'draft') {
          Quem não aceitar até a publicação da 1ª rodada perde a posição importada e, quando aceitar, entra no fim da
          lista.
        } @else {
          A 1ª rodada já saiu: quem aceitar agora entra no fim da lista e ganha um grupo na próxima rodada.
        }
      </p>
      <ul class="og-escada-invites">
        @for (i of invites(); track i.token) {
          <li>
            <div class="og-escada-invite-row">
              <span class="og-escada-invite-name">{{ i.name }}</span>
              <button
                type="button"
                class="og-mini-btn"
                [attr.aria-label]="'Copiar o link de convite de ' + i.name"
                (click)="copy(i)"
              >
                <og-icon name="copy" [size]="14" />{{ copiedToken() === i.token ? 'Copiado' : 'Copiar link' }}
              </button>
              <a
                class="og-mini-btn"
                [href]="whatsApp(i)"
                target="_blank"
                rel="noopener"
                [attr.aria-label]="'Mandar o convite de ' + i.name + ' no WhatsApp'"
              >
                <og-icon name="whatsapp" [size]="14" />WhatsApp
              </a>
            </div>
            @if (failedToken() === i.token) {
              <div class="og-escada-copy-failed" role="alert">
                <p>O navegador não deixou copiar. Selecione o link e copie à mão:</p>
                <input
                  type="text"
                  readonly
                  class="og-escada-copy-field"
                  [value]="url(i)"
                  [attr.aria-label]="'Link de convite de ' + i.name"
                  (focus)="selectAll($event)"
                />
              </div>
            }
          </li>
        }
      </ul>
    </og-card>
  `,
  styles: `
    .og-escada-note {
      margin: 0 0 12px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .og-escada-invites {
      margin: 0;
      padding: 0;
      list-style: none;
      display: flex;
      flex-direction: column;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-escada-invites li {
      padding: 8px 0;
    }
    .og-escada-invites li + li {
      border-top: 1px solid var(--nx-line);
    }
    .og-escada-invite-row {
      display: flex;
      align-items: center;
      gap: 8px;
    }
    .og-escada-invite-name {
      flex: 1 1 auto;
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-escada-copy-failed {
      margin-top: 8px;
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .og-escada-copy-failed p {
      margin: 0;
      font-size: 12.5px;
      color: var(--nx-pending);
    }
    .og-escada-copy-field {
      width: 100%;
      box-sizing: border-box;
      padding: 8px 10px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line-strong);
      background: var(--nx-surface-1);
      color: var(--nx-text);
      font-family: var(--nx-font-mono);
      font-size: 12px;
    }
  `,
})
export class EscadaConvitesComponent {
  readonly invites = input.required<readonly LadderInvite[]>();
  readonly ladderId = input.required<string>();
  readonly ladderName = input.required<string>();
  readonly status = input.required<LadderStatus>();

  /** Convite cujo link acabou de ir para a área de transferência. */
  protected readonly copiedToken = signal<string | null>(null);
  /** Convite cuja cópia o navegador recusou: mostra o link para copiar à mão. */
  protected readonly failedToken = signal<string | null>(null);

  protected url(invite: LadderInvite): string {
    return ladderInviteUrl(environment.athleteAppUrl, this.ladderId(), invite.token);
  }

  protected whatsApp(invite: LadderInvite): string {
    return whatsAppShareUrl(ladderInviteMessage(invite.name, this.ladderName(), this.url(invite)));
  }

  protected async copy(invite: LadderInvite): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.url(invite));
      this.failedToken.set(null);
      this.copiedToken.set(invite.token);
      setTimeout(() => {
        if (this.copiedToken() === invite.token) this.copiedToken.set(null);
      }, COPIED_FEEDBACK_MS);
    } catch {
      this.copiedToken.set(null);
      this.failedToken.set(invite.token);
    }
  }

  protected selectAll(event: FocusEvent): void {
    (event.target as HTMLInputElement).select();
  }
}
