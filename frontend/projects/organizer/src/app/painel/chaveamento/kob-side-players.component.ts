import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { initialsOf } from '../data/mock-data';
import { OgAvatarComponent } from '../ui/avatar.component';
import type { KobSidePlayer } from './kob-match-view';

/** Os dois atletas de um lado na mesa ao vivo, um por linha. No Rei/Rainha da Praia a dupla
 *  só existe naquele jogo, então quem saca é marcado na pessoa, com texto e não só com cor. */
@Component({
  selector: 'og-kob-side-players',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAvatarComponent],
  template: `
    @for (player of players(); track player.teamId; let i = $index) {
      <span class="linha" [class.sacando]="servingSlot() === i + 1">
        <og-avatar [initials]="initialsOf(player.name)" [photoUrl]="player.photoUrl" [size]="42" />
        <span class="nome">{{ player.name }}</span>
        @if (servingSlot() === i + 1) {
          <span class="saque"><i aria-hidden="true"></i>Sacando</span>
        }
      </span>
    }
  `,
  styles: `
    :host {
      display: grid;
      gap: 4px;
      min-width: 0;
    }
    .linha {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 4px 12px;
      min-height: 54px;
      box-sizing: border-box;
      padding: 6px 12px 6px 8px;
      border-radius: var(--nx-r-3);
    }
    .linha.sacando {
      background: var(--nx-orange-tint);
    }
    og-avatar {
      flex: none;
    }
    .nome {
      flex: 1;
      min-width: 0;
      overflow-wrap: anywhere;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      line-height: 1.25;
      color: var(--nx-text);
    }
    .saque {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 12.5px;
      color: var(--nx-orange-500);
    }
    .saque i {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--nx-orange-500);
    }
  `,
})
export class OgKobSidePlayersComponent {
  readonly players = input.required<readonly KobSidePlayer[]>();
  /** Posição (1 ou 2) de quem está no saque; 0 = ninguém deste lado. */
  readonly servingSlot = input(0);

  protected readonly initialsOf = initialsOf;
}
