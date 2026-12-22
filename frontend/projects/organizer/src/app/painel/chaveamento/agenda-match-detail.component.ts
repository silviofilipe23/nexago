import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../ui/icon.component';
import { OgAgendaTeamComponent } from './agenda-team.component';
import type { BracketFace } from './bracket-faces';

/** Um lado da partida como a tela de agendamento o desenha. */
export interface AgendaSide {
  /** Vazio quando o lado não é uma equipe inscrita (dupla montada só para o jogo): sem "Ver jogos". */
  teamId: string;
  label: string;
  faces: readonly BracketFace[];
  /** Lado ainda não decidido — sem equipe pra mostrar. */
  pending: boolean;
}

/** Outro jogo de quem está na partida selecionada, já formatado. */
export interface AgendaRelatedView {
  matchId: string;
  /** "24/10 · 09:00 · Quadra 2" ou "Sem horário". */
  when: string;
  /** "Ana / Bia vs Cah / Dud". */
  title: string;
  /** "#12 · Grupo A · Feminino B". */
  meta: string;
  /** "Ana Souza" — quem as duas partidas têm em comum. */
  shared: string;
  scheduled: boolean;
}

/** Card da partida selecionada: quem joga (com foto), onde ela já está e onde essas
 *  mesmas pessoas já jogam — o que o organizador precisa ter à vista ao escolher o
 *  horário. Só apresenta; quem agenda é a tela. */
@Component({
  selector: 'og-agenda-match-detail',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgAgendaTeamComponent, OgIconComponent],
  template: `
    <div class="head">
      <span class="kicker">Partida selecionada</span>
      <button type="button" class="fechar" aria-label="Cancelar seleção" (click)="dismissed.emit()">
        <og-icon name="close" [size]="14" />
      </button>
    </div>
    <div class="meta">
      @if (categoryName(); as cat) {
        <span class="cat"><i class="dot" [style.background]="categoryTone()"></i>{{ cat }}</span>
      }
      <span>{{ meta() }}</span>
    </div>

    @if (sides().length > 0) {
      <div class="lados">
        @for (side of sides(); track $index) {
          <div class="lado">
            <og-agenda-team class="equipe" zoomable [faces]="side.faces" [label]="side.label" [pending]="side.pending" [size]="34" />
            @if (!side.pending) {
              <div class="lado-apoio">
                @if (rosterLine(side); as roster) {
                  <span class="elenco">{{ roster }}</span>
                }
                @if (side.teamId) {
                  <button type="button" class="foco" [attr.aria-label]="'Ver os jogos de ' + side.label" (click)="focusTeam.emit(side.teamId)">
                    <og-icon name="search" [size]="11" />
                    Ver jogos
                  </button>
                }
              </div>
            }
          </div>
        }
      </div>
    } @else {
      <p class="titulo">{{ title() }}</p>
    }

    <p class="quando" [class.sem]="!scheduleLabel()">
      <og-icon name="clock" [size]="13" />
      {{ scheduleLabel() || 'Sem horário' }}
    </p>

    @if (!scheduleLabel() && courts().length > 0) {
      <div class="quadras" role="group" aria-label="Quadra da partida">
        <span class="rel-titulo">Quadra</span>
        <div class="quadras-chips">
          @for (c of courts(); track c.id) {
            <button
              type="button"
              class="og-chip quadra"
              [class.active]="courtId() === c.id"
              [attr.aria-pressed]="courtId() === c.id"
              [disabled]="busy()"
              (click)="courtChange.emit(courtId() === c.id ? null : c.id)"
            >
              {{ c.name }}
            </button>
          }
        </div>
        <p class="quadras-dica">
          {{ courtId() ? 'As atletas já veem a quadra. O horário pode vir depois.' : 'Dá pra definir a quadra agora e o horário depois.' }}
        </p>
      </div>
    }

    @if (related().length > 0) {
      <div class="rel">
        <span class="rel-titulo">Também jogam</span>
        <ul>
          @for (r of related(); track r.matchId) {
            <li [class.sem]="!r.scheduled">
              <span class="rel-quando">{{ r.when }}</span>
              <span class="rel-jogo" [title]="r.title">{{ r.title }}</span>
              <span class="rel-meta">{{ r.shared }} · {{ r.meta }}</span>
            </li>
          }
        </ul>
      </div>
    }

    <p class="dica">Clique num horário livre da grade pra {{ scheduleLabel() ? 'reagendar' : 'agendar' }}.</p>
    <div class="acoes">
      @if (scheduleLabel()) {
        <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="unschedule.emit()">Remover horário</button>
      }
      <button type="button" class="og-ghost-btn" (click)="dismissed.emit()">Cancelar</button>
    </div>
  `,
  styles: `
    :host {
      display: block;
      flex: none;
      padding: 12px 14px;
      margin-bottom: 10px;
      border-radius: var(--nx-r-3);
      background: var(--nx-orange-tint);
      border: 1px solid rgba(255, 106, 26, 0.3);
      font-family: var(--nx-font-ui);
    }
    .head {
      display: flex;
      align-items: center;
      justify-content: space-between;
    }
    .kicker {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
    }
    .fechar {
      display: grid;
      place-items: center;
      width: 24px;
      height: 24px;
      border: none;
      border-radius: 999px;
      background: transparent;
      color: var(--nx-text-mute);
      cursor: pointer;
    }
    .fechar:hover {
      color: var(--nx-text);
    }
    .meta {
      display: flex;
      flex-wrap: wrap;
      gap: 4px 8px;
      margin-top: 4px;
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-text-mute);
    }
    .cat {
      display: inline-flex;
      align-items: center;
      gap: 5px;
      color: var(--nx-text);
    }
    .dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      flex: none;
    }
    .lados {
      display: flex;
      flex-direction: column;
      gap: 10px;
      margin-top: 10px;
    }
    .lado {
      display: flex;
      flex-direction: column;
      gap: 5px;
    }
    .equipe {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 13px;
      line-height: 1.25;
      color: var(--nx-text);
    }
    /* Alinhado ao nome: 34px do rosto mais sobreposto + o respiro do og-agenda-team. */
    .lado-apoio {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 4px 10px;
    }
    .elenco {
      font-size: 11px;
      line-height: 1.4;
      color: var(--nx-text-mute);
    }
    .foco {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 2px 0;
      border: none;
      background: transparent;
      color: var(--nx-orange-500);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 11px;
      white-space: nowrap;
      cursor: pointer;
    }
    .foco:hover {
      text-decoration: underline;
    }
    .titulo {
      margin: 10px 0 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .quando {
      display: flex;
      align-items: center;
      gap: 6px;
      margin: 10px 0 0;
      font-family: var(--nx-font-mono);
      font-size: 11.5px;
      font-weight: 600;
      color: var(--nx-text);
    }
    .quando.sem {
      color: var(--nx-text-mute);
    }
    .quadras {
      margin-top: 10px;
      padding-top: 10px;
      border-top: 1px solid rgba(255, 106, 26, 0.22);
    }
    .quadras-chips {
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
      margin-top: 6px;
    }
    .quadra {
      height: 28px;
      padding: 0 11px;
      font-size: 11.5px;
    }
    .quadras-dica {
      margin: 6px 0 0;
      font-size: 11px;
      color: var(--nx-text-mute);
    }
    .rel {
      margin-top: 10px;
      padding-top: 10px;
      border-top: 1px solid rgba(255, 106, 26, 0.22);
    }
    .rel-titulo {
      font-size: 10.5px;
      font-weight: 700;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .rel ul {
      list-style: none;
      margin: 6px 0 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 7px;
      max-height: 150px;
      overflow-y: auto;
      scrollbar-width: thin;
    }
    .rel li {
      display: flex;
      flex-direction: column;
      font-size: 11px;
      line-height: 1.4;
    }
    .rel-quando {
      font-family: var(--nx-font-mono);
      font-weight: 600;
      color: var(--nx-text);
    }
    .rel li.sem .rel-quando {
      color: var(--nx-text-mute);
    }
    .rel-jogo {
      color: var(--nx-text);
      font-weight: 600;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .rel-meta {
      color: var(--nx-text-mute);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .dica {
      margin: 10px 0 0;
      font-size: 11px;
      color: var(--nx-text-mute);
    }
    .acoes {
      display: flex;
      gap: 8px;
      margin-top: 6px;
    }
  `,
})
export class OgAgendaMatchDetailComponent {
  /** Os dois lados do duelo; vazio em rodada King of the Court (aí vale `title`). */
  readonly sides = input.required<readonly AgendaSide[]>();
  readonly title = input.required<string>();
  /** "#12 · Grupo A". */
  readonly meta = input.required<string>();
  readonly categoryName = input<string | null>(null);
  readonly categoryTone = input<string | null>(null);
  /** "24/10 · 09:00 · Quadra 2"; vazio quando a partida não tem horário. */
  readonly scheduleLabel = input('');
  readonly related = input<readonly AgendaRelatedView[]>([]);
  readonly busy = input(false);
  /** Quadras do torneio — a escolha só aparece enquanto a partida não tem horário
   *  (com horário, trocar de quadra é reagendar na grade). */
  readonly courts = input<readonly { id: string; name: string }[]>([]);
  readonly courtId = input('');

  readonly unschedule = output<void>();
  readonly dismissed = output<void>();
  readonly focusTeam = output<string>();
  /** Quadra escolhida; nulo = tirar a quadra. */
  readonly courtChange = output<string | null>();

  /** Nomes do elenco sob a equipe — só quando dizem algo além do próprio rótulo
   *  (equipe com nome próprio, ou trio/quarteto cujo rótulo corta os últimos). */
  protected rosterLine(side: AgendaSide): string {
    const names = side.faces.filter((face) => !!face.uid).map((face) => face.name);
    if (names.length === 0) return '';
    const label = side.label.toLowerCase();
    return names.every((name) => label.includes(name.toLowerCase())) ? '' : names.join(' · ');
  }
}
