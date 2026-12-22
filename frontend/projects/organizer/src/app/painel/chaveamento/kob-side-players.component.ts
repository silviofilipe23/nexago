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
        <span class="quem">
          <span class="nome" [title]="player.name">{{ player.name }}</span>
          @if (servingSlot() === i + 1) {
            <span class="saque"><i aria-hidden="true"></i>Sacando</span>
          }
        </span>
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
      align-items: center;
      gap: 12px;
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
    .quem {
      flex: 1;
      display: grid;
      justify-items: start;
      gap: 2px;
      min-width: 0;
    }
    /* Duas linhas no máximo: na mesa a altura não pode crescer com o nome. O inteiro fica no title. */
    .nome {
      display: -webkit-box;
      -webkit-box-orient: vertical;
      -webkit-line-clamp: 2;
      overflow: hidden;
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
