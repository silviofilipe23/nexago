import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { Router } from '@angular/router';
import { getTournament } from '../data/tournaments-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { findDrawSessionForCategory } from '../data/draw-sessions-repository';
import {
  drawFormatLabel,
  isBoxedDraw,
  type DrawFormat,
  type DrawSession,
  type DrawSessionEntrant,
} from '../data/draw-session.model';
import {
  combinationsOf,
  formatSummaryOf,
  readinessChecksOf,
  seedPositionsDrawn,
  seedPositionsDrawnPatch,
  type GroupsFormatSummary,
} from '../data/draw-summary';
import { extraQualifiersErrorMessage, extraQualifiersShortLabel } from '../data/groups-knockout-plan';
import { bracketSystemFromRaw } from '../data/tournament-create.model';
import {
  currentSeedOrder,
  headCountOf,
  movedSeedOrder,
  reorderedSeedOrder,
  sortedByStrength,
} from '../data/draw-seed-order';
import {
  createDrawSession,
  startDrawSession,
  updateDrawSessionConfig,
  updateDrawSessionSeeds,
} from '../data/organizer-ops.service';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgRadioRowComponent } from '../ui/radio-row.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import { drawTelaoUrl } from './draw-links';
import { SorteioDuplaRowComponent } from './sorteio-dupla-row.component';

/**
 * `eventos/:id/categorias/:catId/sorteio` — configurar a sessão de Sorteio ao Vivo.
 *
 * Três colunas, como no protótipo, e a divisão não é estética: à esquerda o que
 * é FATO (quando, formato detectado, pendências), no meio o que vai ser
 * sorteado (os potes), à direita o que o organizador DECIDE (ritmo, regras,
 * transmissão). Ler da esquerda para a direita é ler da realidade para a
 * escolha.
 */
@Component({
  selector: 'og-sorteio-config',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OgCardComponent,
    OgIconComponent,
    OgPageHeaderComponent,
    OgRadioRowComponent,
    OgToggleRowComponent,
    SorteioDuplaRowComponent,
  ],
  template: `
    <og-page-header title="Sorteio ao vivo" [subtitle]="headerSubtitle()">
      @if (session(); as s) {
        <button type="button" class="og-sc-copy" (click)="copyTelaoLink(s)">
          {{ copied() ? 'Link copiado ✓' : 'Copiar link do telão' }}
        </button>
        @if (s.status === 'live') {
          <button type="button" class="og-sc-cta" (click)="openConsole(s)">Voltar ao console</button>
        } @else if (editable(s)) {
          <button type="button" class="og-sc-cta" [disabled]="busy()" (click)="start(s)">
            {{ busy() ? 'Iniciando…' : 'Iniciar sorteio' }}
          </button>
        }
      }
    </og-page-header>

    <div class="og-sc">
      @if (feedback(); as f) {
        <div class="og-sc-feedback" [class.erro]="!f.ok" role="status">{{ f.message }}</div>
      }

      @if (loading()) {
        <og-card><p class="og-sc-texto">Carregando…</p></og-card>
      } @else if (!session()) {
        <og-card kicker="Ainda não existe sessão" title="Criar o sorteio desta categoria">
          <p class="og-sc-texto">
            Criar a sessão <strong>congela o elenco</strong>: nome, foto, cidade, nível e cartel de
            cada dupla entram no sorteio como estão agora. Se as inscrições confirmadas mudarem
            depois, o sorteio recusa começar e a sessão precisa ser criada de novo.
          </p>
          <div class="og-sc-quando og-sc-quando-novo">
            <label class="og-sc-box">
              <span class="og-sc-label">Data da transmissão</span>
              <input type="date" [value]="newDate()" (change)="newDate.set(inputValue($event))" />
            </label>
            <label class="og-sc-box">
              <span class="og-sc-label">Hora</span>
              <input type="time" [value]="newTime()" (change)="newTime.set(inputValue($event))" />
            </label>
          </div>
          <p class="og-sc-ajuda">
            Opcional aqui — dá pra agendar depois. Com data definida, o telão mostra a contagem
            regressiva a partir de 24 h antes.
          </p>

          <div class="og-sc-formatos">
            @if (kocLocked()) {
              <!-- Categoria já salva como King of the Court: não é escolha, porque
                   sortear como grupo geraria uma chave que o formato não tem. -->
              <og-radio-row
                title="King of the Court"
                desc="Cada dupla é sorteada para uma rodada da classificatória, pote a pote"
                [selected]="true"
              />
            } @else {
              <og-radio-row
                title="Fase de grupos"
                desc="Cada dupla é sorteada para um grupo, pote a pote"
                [selected]="format() === 'groups_knockout'"
                (click)="format.set('groups_knockout')"
              />
              <og-radio-row
                title="Dupla eliminatória"
                desc="As cabeças entram travadas; o sorteio distribui as posições"
                [selected]="format() === 'double_elimination'"
                (click)="format.set('double_elimination')"
              />
              <og-radio-row
                title="King of the Court"
                desc="Cada dupla é sorteada para uma rodada da classificatória, pote a pote"
                [selected]="format() === 'king_of_court'"
                (click)="format.set('king_of_court')"
              />
            }
          </div>
          @if (kocOverCategory()) {
            <p class="og-sc-ajuda">
              A categoria continua no formato salvo nela: o King of the Court vale para esta
              sessão e chega na chave quando o sorteio for publicado. O tamanho da rodada segue
              a configuração de King of the Court da categoria (4 duplas, por padrão), e o
              sorteio precisa de pelo menos 3 duplas confirmadas.
            </p>
          }
          @if (format() === 'double_elimination') {
            <div class="og-sc-campo">
              <span class="og-sc-label">Cabeças travadas</span>
              <div class="og-select-chips og-sc-locked">
                @for (label of lockedLabels; track label) {
                  <button
                    type="button"
                    class="og-select-chip"
                    [class.active]="lockedLabelOf(lockedSeedCount()) === label"
                    (click)="lockedSeedCount.set(lockedValueOf(label))"
                  >
                    {{ label }}
                  </button>
                }
              </div>
            </div>
          }
          <button type="button" class="og-btn-primary og-sc-create" [disabled]="busy()" (click)="create()">
            {{ busy() ? 'Criando…' : 'Criar sessão de sorteio' }}
          </button>
        </og-card>
      } @else if (session(); as s) {
        @if (lockNote(s); as nota) {
          <div class="og-sc-trava" role="status">
            <og-icon name="alert" [size]="14" />
            <span>{{ nota }}</span>
          </div>
        }
        <div class="og-sc-grid">
          <!-- ── Coluna 1 · o que é fato ─────────────────────────── -->
          <div class="og-sc-col">
            <og-card kicker="Quando" title="Data e hora da transmissão">
              <div class="og-sc-quando">
                <label class="og-sc-box">
                  <span class="og-sc-label">Data</span>
                  <input
                    type="date"
                    [value]="dateValue(s)"
                    [disabled]="!editable(s)"
                    (change)="setDate(s, $event)"
                  />
                </label>
                <label class="og-sc-box">
                  <span class="og-sc-label">Hora</span>
                  <input
                    type="time"
                    [value]="timeValue(s)"
                    [disabled]="!editable(s)"
                    (change)="setTime(s, $event)"
                  />
                </label>
              </div>
              @if (scheduleLabel(s); as label) {
                <p class="og-sc-nota">{{ label }}</p>
              }
            </og-card>

            <og-card kicker="Formato detectado" [title]="formatTitle()">
              <div class="og-sc-stats">
                @for (stat of formatStats(); track stat.label) {
                  <div>
                    <span class="og-sc-label">{{ stat.label }}</span>
                    <strong>{{ stat.value }}</strong>
                  </div>
                }
              </div>
              <p class="og-sc-nota">{{ exactNote() }}</p>
            </og-card>

            <og-card kicker="Trava de segurança" title="Pendências antes de começar">
              <ul class="og-sc-checks">
                @for (check of checks(); track check.id) {
                  <li [class.ok]="check.ok" [class.opcional]="check.optional">
                    <span class="og-sc-check-box">
                      @if (check.ok) {
                        <og-icon name="check" [size]="11" />
                      }
                    </span>
                    <span>{{ check.label }}</span>
                    @if (!check.ok && check.optional) {
                      <em>· opcional</em>
                    }
                  </li>
                }
              </ul>
            </og-card>
          </div>

          <!-- ── Coluna 2 · o que vai ser sorteado ────────────────── -->
          <div class="og-sc-col">
            <og-card [kicker]="potsKicker(s)" [title]="potsTitle(s)" flex="1">
              <div card-action class="og-sc-pote-acoes">
                @if (draftOrder(); as ordem) {
                  <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="cancelSeeds()">
                    Cancelar
                  </button>
                  <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="resetSeeds(s)">
                    Ordem por nível
                  </button>
                  <button
                    type="button"
                    class="og-mini-btn og-mini-btn-primary"
                    [disabled]="busy()"
                    (click)="saveSeeds(s)"
                  >
                    {{ busy() ? 'Salvando…' : 'Salvar ordem' }}
                  </button>
                } @else if (editable(s)) {
                  <button type="button" class="og-mini-btn" (click)="editSeeds(s)">
                    {{ isBoxed(s) ? 'Editar potes' : 'Editar cabeças' }}
                  </button>
                }
              </div>

              @if (draftOrder(); as ordem) {
                <p class="og-sc-ajuda">
                  A ordem define a força: as
                  {{ isBoxed(s) ? headCountOf(s) + ' primeiras viram o pote 1' : draftLocked() + ' primeiras viram as cabeças travadas' }}.
                  Arraste as linhas ou use as setas — sobe quem você sabe que é mais forte do que o nível declarado diz.
                </p>

                @if (s.format === 'double_elimination') {
                  <div class="og-sc-campo">
                    <span class="og-sc-label">Cabeças travadas</span>
                    <div class="og-select-chips og-sc-locked">
                      @for (label of lockedLabels; track label) {
                        <button
                          type="button"
                          class="og-select-chip"
                          [class.active]="lockedLabelOf(draftLocked()) === label"
                          (click)="draftLocked.set(lockedValueOf(label))"
                        >
                          {{ label }}
                        </button>
                      }
                    </div>
                  </div>
                }

                <ol class="og-sc-ordem">
                  @for (teamId of ordem; track teamId) {
                    <li
                      draggable="true"
                      [class.cabeca]="isHead(s, $index)"
                      [class.dragging]="dragFrom() === $index"
                      [class.drag-over]="dragOver() === $index && dragFrom() !== $index"
                      (dragstart)="onSeedDragStart($event, $index)"
                      (dragover)="onSeedDragOver($event, $index)"
                      (dragleave)="onSeedDragLeave($index)"
                      (drop)="onSeedDrop($event, $index)"
                      (dragend)="onSeedDragEnd()"
                    >
                      <span class="og-sc-grip" aria-hidden="true">⋮⋮</span>
                      <og-sorteio-dupla-row
                        [entrant]="entrantOf(s, teamId)"
                        [num]="$index + 1"
                        [seedStyle]="isHead(s, $index)"
                        [compact]="true"
                      >
                        <span class="og-sc-mover">
                          <button
                            type="button"
                            class="og-ghost-btn"
                            aria-label="Subir uma posição"
                            [disabled]="$first"
                            (click)="moveSeed($index, -1)"
                          >
                            ↑
                          </button>
                          <button
                            type="button"
                            class="og-ghost-btn"
                            aria-label="Descer uma posição"
                            [disabled]="$last"
                            (click)="moveSeed($index, 1)"
                          >
                            ↓
                          </button>
                        </span>
                      </og-sorteio-dupla-row>
                    </li>
                  }
                </ol>
              } @else {
                <div class="og-sc-potes">
                  @for (pot of s.pots; track pot.index) {
                    <section>
                      <div class="og-sc-pote-head">
                        <span class="og-sc-label" [class.destaque]="pot.index === 1">
                          Pote {{ pot.index }}{{ pot.index === 1 ? ' · cabeças' : '' }}
                        </span>
                        <span class="og-sc-rule"></span>
                        <span class="og-sc-label">{{ potRangeOf(s, pot.teamIds) }}</span>
                      </div>
                      <div class="og-sc-pote-lista">
                        @for (teamId of pot.teamIds; track teamId) {
                          <og-sorteio-dupla-row
                            [entrant]="entrantOf(s, teamId)"
                            [num]="seedNumOf(s, teamId)"
                            [seedStyle]="pot.index === 1"
                            [compact]="true"
                          />
                        }
                      </div>
                    </section>
                  }
                  @if (s.pots.length === 0) {
                    <p class="og-sc-texto">Nenhum pote montado.</p>
                  }
                </div>
              }
            </og-card>
          </div>

          <!-- ── Coluna 3 · o que o organizador decide ────────────── -->
          <div class="og-sc-col">
            <og-card kicker="Condução" title="Ritmo do sorteio">
              <div class="og-sc-formatos">
                <og-radio-row
                  title="Manual"
                  desc="Um clique por revelação — para narrar ao vivo"
                  [selected]="s.config.mode === 'manual'"
                  (click)="setMode(s, 'manual')"
                />
                <og-radio-row
                  title="Automático"
                  [desc]="'Revela sozinho a cada ' + seconds(s.config.intervalMs) + ' s, com play/pause'"
                  [selected]="s.config.mode === 'auto'"
                  (click)="setMode(s, 'auto')"
                />
                <og-radio-row
                  title="Híbrido · recomendado"
                  desc="Automático dentro do pote, pausa entre potes"
                  [selected]="s.config.mode === 'hybrid'"
                  (click)="setMode(s, 'hybrid')"
                />
              </div>
              <label class="og-sc-campo og-sc-slider-campo">
                <span class="og-sc-label">Intervalo entre revelações</span>
                <span class="og-sc-slider">
                  <input
                    type="range"
                    min="2000"
                    max="15000"
                    step="500"
                    [value]="s.config.intervalMs"
                    [disabled]="!editable(s)"
                    (change)="setInterval(s, $event)"
                  />
                  <b>{{ seconds(s.config.intervalMs) }}s</b>
                </span>
              </label>
            </og-card>

            <og-card kicker="Regras do sorteio" title="Restrições ativas">
              <og-toggle-row
                title="Sortear posição das cabeças"
                [desc]="seedPositionsDesc(s)"
                [on]="seedPositionsDrawn(s)"
                [disabled]="!editable(s)"
                (toggled)="setSeedPositionsDrawn(s, $event)"
              />
              @if (isBoxed(s)) {
                <og-toggle-row
                  [title]="s.format === 'king_of_court' ? 'Cabeças em rodadas diferentes' : 'Cabeças em grupos diferentes'"
                  [desc]="s.format === 'king_of_court' ? 'As do pote 1 nunca caem na mesma rodada' : 'As do pote 1 nunca se cruzam na fase de grupos'"
                  [on]="s.config.constraints.seedsApart"
                  (toggled)="setConstraint(s, 'seedsApart', $event)"
                />
                <og-toggle-row
                  title="Potes por ranking"
                  desc="Um slot de cada grupo por rodada de pote"
                  [on]="s.config.constraints.potsPerGroup"
                  (toggled)="setConstraint(s, 'potsPerGroup', $event)"
                />
                <og-toggle-row
                  title="Evitar mesma cidade no grupo"
                  desc="Relaxada automaticamente se travar a chave"
                  [on]="s.config.constraints.avoidSameCity"
                  (toggled)="setConstraint(s, 'avoidSameCity', $event)"
                />
              } @else {
                <p class="og-sc-texto">
                  Na dupla eliminatória as restrições vêm da planta: as cabeças entram travadas nos
                  primeiros seeds e os byes são consequência, não sorteio.
                </p>
              }
              <div class="og-sc-combo">
                <span class="og-sc-label">Combinações possíveis</span>
                <strong>{{ combinationsLabel() }}</strong>
                <p>Com as restrições ligadas. O sorteio roda no servidor a cada clique.</p>
              </div>
            </og-card>

            <og-card kicker="Transmissão" title="Telão e comprovante">
              <p class="og-sc-texto">
                Abra na TV da arena ou capture a janela no OBS.
                <strong>Não pede login</strong> — quem tiver o link assiste.
              </p>
              <code class="og-sc-link">{{ telaoUrl(s) }}</code>
              <div class="og-sc-acoes">
                <button type="button" class="og-mini-btn" (click)="copyTelaoLink(s)">
                  {{ copied() ? 'Copiado ✓' : 'Copiar link' }}
                </button>
                <a class="og-mini-btn" [href]="telaoUrl(s)" target="_blank" rel="noopener">
                  Abrir telão
                </a>
                <a class="og-mini-btn" [href]="telaoUrl(s) + '/comprovante'" target="_blank" rel="noopener">
                  Comprovante
                </a>
              </div>
              <og-toggle-row
                title="Frases no telão"
                desc="Provocação por contexto, sempre sobre a chave — nunca sobre a pessoa"
                [on]="s.config.phrasesEnabled"
                (toggled)="setPhrases(s, $event)"
              />
            </og-card>
          </div>
        </div>
      }
    </div>
  `,
  styles: `
    /* Ações do page-header — mesmo par outline + laranja do protótipo.
       Classe og-sc-copy (e nao og-sc-link): og-sc-link ja e o bloco do URL
       na coluna de transmissao, e as duas regras se atropelavam. */
    .og-sc-copy,
    .og-sc-cta {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      min-height: 44px;
      padding: 0 24px;
      border-radius: 15px;
      cursor: pointer;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 14px;
      letter-spacing: -0.01em;
      white-space: nowrap;
      transition:
        background 180ms var(--nx-ease-out),
        border-color 180ms var(--nx-ease-out),
        color 180ms var(--nx-ease-out),
        transform 140ms var(--nx-ease-out),
        opacity 140ms var(--nx-ease-out);
    }
    .og-sc-copy {
      border: 1px solid var(--nx-line-strong);
      background: var(--nx-surface-1);
      color: var(--nx-text);
    }
    .og-sc-copy:hover {
      border-color: rgba(255, 255, 255, 0.28);
      background: var(--nx-surface-2);
    }
    .og-sc-cta {
      border: none;
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }
    .og-sc-cta:hover:not(:disabled) {
      background: var(--nx-orange-400);
    }
    .og-sc-cta:active:not(:disabled),
    .og-sc-copy:active {
      transform: scale(0.99);
    }
    .og-sc-cta:disabled {
      opacity: 0.55;
      cursor: default;
    }
    .og-sc-copy:focus-visible,
    .og-sc-cta:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 3px;
    }

    .og-sc {
      padding: 20px 32px 32px;
      display: flex;
      flex-direction: column;
      gap: 14px;
    }
    /* Fato · sorteio · decisão. A coluna do meio é a mais larga porque é a
       lista mais longa; a da direita é fixa porque são controles. */
    .og-sc-grid {
      display: grid;
      grid-template-columns: minmax(0, 1fr) minmax(0, 1fr) 360px;
      gap: 14px;
      align-items: start;
    }
    .og-sc-col {
      display: flex;
      flex-direction: column;
      gap: 14px;
      min-width: 0;
    }
    .og-sc-texto,
    .og-sc-nota {
      margin: 0;
      font-size: 12.5px;
      line-height: 1.55;
      color: var(--nx-text-mute);
      text-wrap: pretty;
    }
    .og-sc-texto {
      font-size: 13.5px;
      margin-bottom: 14px;
    }
    .og-sc-texto strong {
      color: var(--nx-text);
    }
    .og-sc-nota {
      margin-top: 12px;
      padding: 10px 12px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
    }
    .og-sc-label {
      display: block;
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 500;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-sc-label.destaque {
      color: var(--nx-orange-500);
    }
    .og-sc-quando {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 10px;
    }
    .og-sc-quando-novo {
      margin-bottom: 8px;
    }
    .og-sc-ajuda {
      margin: 0 0 16px;
      font-size: 12px;
      line-height: 1.5;
      color: var(--nx-text-dim);
      text-wrap: pretty;
    }
    .og-sc-box {
      display: block;
      padding: 9px 12px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      cursor: pointer;
    }
    .og-sc-box input {
      display: block;
      width: 100%;
      margin-top: 3px;
      padding: 0;
      background: transparent;
      border: 0;
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 14px;
      /* Altura de toque confortável no tablet do organizador. */
      min-height: 28px;
      color-scheme: dark;
    }
    .og-sc-box input:disabled {
      opacity: 0.5;
      cursor: default;
    }
    .og-sc-box input[type='time'] {
      font-family: var(--nx-font-mono);
    }
    .og-sc-stats {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 8px;
    }
    /* Número ímpar de caixas (vagas extras): a última ocupa a linha inteira. */
    .og-sc-stats div:last-child:nth-child(odd) {
      grid-column: 1 / -1;
    }
    .og-sc-stats div {
      padding: 10px 12px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      min-width: 0;
    }
    .og-sc-stats strong {
      display: block;
      margin-top: 4px;
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 22px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
    }
    .og-sc-checks {
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 9px;
    }
    .og-sc-checks li {
      display: flex;
      align-items: center;
      gap: 9px;
      font-size: 12.5px;
      color: var(--nx-text-dim);
    }
    .og-sc-checks li.ok {
      color: var(--nx-text);
    }
    .og-sc-checks li em {
      font-style: normal;
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }
    .og-sc-check-box {
      flex: none;
      display: grid;
      place-items: center;
      width: 17px;
      height: 17px;
      border-radius: 5px;
      border: 1px solid var(--nx-line-strong);
      color: #07130d;
    }
    .og-sc-checks li.ok .og-sc-check-box {
      background: var(--nx-win);
      border-color: var(--nx-win);
    }
    .og-sc-potes {
      display: flex;
      flex-direction: column;
      gap: 14px;
    }
    .og-sc-pote-head {
      display: flex;
      align-items: center;
      gap: 8px;
      margin-bottom: 6px;
    }
    .og-sc-rule {
      flex: 1;
      height: 1px;
      background: var(--nx-line);
    }
    .og-sc-pote-lista {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
      gap: 5px;
    }
    .og-sc-campo {
      display: block;
      margin-top: 14px;
      margin-bottom: 16px;
    }
    .og-sc-locked {
      margin-top: 8px;
    }
    .og-sc-locked .og-select-chip {
      /* Botão herda o visual do chip de formulário do painel. */
      font: inherit;
      appearance: none;
      -webkit-appearance: none;
    }
    .og-sc-slider-campo {
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
    }
    .og-sc-formatos {
      display: flex;
      flex-direction: column;
      gap: 8px;
      margin-bottom: 16px;
    }
    .og-sc-create {
      margin-top: 8px;
    }
    .og-sc-slider {
      display: flex;
      align-items: center;
      gap: 12px;
      margin-top: 6px;
    }
    .og-sc-slider input {
      flex: 1;
      min-width: 0;
      accent-color: var(--nx-orange-500);
      min-height: 44px;
    }
    .og-sc-slider b {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 14px;
      color: var(--nx-orange-500);
      width: 38px;
      text-align: right;
      font-variant-numeric: tabular-nums;
    }
    .og-sc-combo {
      margin-top: 12px;
      padding: 11px 13px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
    }
    .og-sc-combo strong {
      display: block;
      margin-top: 4px;
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 17px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
    }
    .og-sc-combo p {
      margin: 4px 0 0;
      font-size: 11.5px;
      line-height: 1.45;
      color: var(--nx-text-dim);
    }
    .og-sc-link {
      display: block;
      padding: 10px 12px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-orange-500);
      overflow-wrap: anywhere;
    }
    .og-sc-acoes {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin: 10px 0 4px;
    }
    /* Trava explicada: desabilitar sem dizer por quê deixa o organizador
       achando que a tela quebrou. */
    .og-sc-trava {
      display: flex;
      align-items: center;
      gap: 10px;
      padding: 11px 14px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line-strong);
      color: var(--nx-text-mute);
      font-size: 13px;
    }
    .og-sc-pote-acoes {
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
    }
    .og-sc-ordem {
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
      gap: 5px;
    }
    .og-sc-ordem > li {
      display: flex;
      align-items: center;
      gap: 4px;
      cursor: grab;
      border-radius: 12px;
      transition:
        opacity 140ms var(--nx-ease-out),
        box-shadow 140ms var(--nx-ease-out),
        background 140ms var(--nx-ease-out);
    }
    .og-sc-ordem > li:active {
      cursor: grabbing;
    }
    .og-sc-ordem > li.dragging {
      opacity: 0.45;
    }
    .og-sc-ordem > li.drag-over {
      box-shadow: inset 0 2px 0 0 var(--nx-orange-500);
    }
    .og-sc-ordem > li og-sorteio-dupla-row {
      flex: 1;
      min-width: 0;
    }
    .og-sc-grip {
      flex: none;
      width: 18px;
      text-align: center;
      font-size: 14px;
      letter-spacing: -2px;
      color: var(--nx-text-dim);
      user-select: none;
      pointer-events: none;
    }
    /* Linha divisória depois da última cabeça: mostra onde a trava termina
       sem precisar contar posições. */
    .og-sc-ordem li.cabeca + li:not(.cabeca) {
      margin-top: 10px;
      padding-top: 10px;
      border-top: 1px dashed var(--nx-line-strong);
    }
    .og-sc-mover {
      display: flex;
      flex: none;
      gap: 2px;
    }
    .og-sc-mover .og-ghost-btn {
      /* Área de toque confortável — reordenar é gesto repetido. */
      min-width: 32px;
      min-height: 32px;
      padding: 0;
    }
    .og-sc-feedback {
      padding: 11px 14px;
      border-radius: var(--nx-r-2);
      background: rgb(43 209 126 / 12%);
      border: 1px solid rgb(43 209 126 / 40%);
      color: var(--nx-win);
      font-size: 13px;
    }
    .og-sc-feedback.erro {
      background: rgb(255 59 48 / 10%);
      border-color: rgb(255 59 48 / 40%);
      color: var(--nx-live);
    }

    /* Tablet: a coluna de decisão desce e as duas de cima dividem a linha. */
    @media (max-width: 1279px) {
      .og-sc-grid {
        grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
      }
      .og-sc-grid > :last-child {
        grid-column: 1 / -1;
        flex-direction: row;
        flex-wrap: wrap;
      }
      .og-sc-grid > :last-child > * {
        flex: 1 1 300px;
      }
    }

    @media (max-width: 899px) {
      .og-sc {
        padding: 16px 20px 24px;
      }
      .og-sc-grid {
        grid-template-columns: minmax(0, 1fr);
      }
      .og-sc-grid > :last-child {
        flex-direction: column;
      }
    }
  `,
})
export class SorteioConfigComponent {
  private readonly router = inject(Router);

  /** Preenchidos pelo router (`withComponentInputBinding`) — que só alimenta
   *  `input()`. Como `signal()` comum, ficavam vazios pra sempre e a tela
   *  travava em "Carregando…". */
  readonly id = input<string>('');
  readonly catId = input<string>('');

  protected readonly lockedLabels = ['Nenhuma', '2', '4', '8'];

  protected lockedLabelOf(n: number): string {
    return n === 0 ? 'Nenhuma' : String(n);
  }

  protected lockedValueOf(label: string): number {
    return label === 'Nenhuma' ? 0 : Number(label) || 0;
  }

  protected readonly loading = signal(true);
  protected readonly busy = signal(false);
  protected readonly copied = signal(false);
  protected readonly session = signal<DrawSession | null>(null);
  protected readonly tournament = signal<OrganizerTournament | null>(null);
  protected readonly format = signal<DrawFormat>('groups_knockout');
  protected readonly lockedSeedCount = signal(4);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  /** Data e hora escolhidas ANTES de a sessão existir. */
  protected readonly newDate = signal('');
  protected readonly newTime = signal('');
  /** Ordem em edição; `null` quando não está reordenando. */
  protected readonly draftOrder = signal<string[] | null>(null);
  protected readonly draftLocked = signal(4);
  /** Índice da linha sendo arrastada / destino do drop. */
  protected readonly dragFrom = signal<number | null>(null);
  protected readonly dragOver = signal<number | null>(null);

  protected readonly category = computed(
    () => this.tournament()?.categories.find((c) => c.id === this.catId()) ?? null,
  );

  /** Categoria já salva como King of the Court: o formato não é escolha do
   *  organizador. Lê pela normalização do painel — `king_of_court`,
   *  `kingOfCourt` e `kotc` são a mesma categoria, e comparar a string crua
   *  deixava a trava passar batido conforme quem gravou o doc. */
  protected readonly kocLocked = computed(
    () => bracketSystemFromRaw(this.category()?.bracketFormat ?? '') === 'kingOfCourt',
  );

  /** Formato com que a sessão nasce: a categoria KOTC manda; nas demais, vale a
   *  escolha do organizador. */
  protected readonly chosenFormat = computed<DrawFormat>(() =>
    this.kocLocked() ? 'king_of_court' : this.format(),
  );

  /** KOTC escolhido para uma categoria de outro formato — o aviso de que a
   *  categoria não muda só faz sentido aqui. */
  protected readonly kocOverCategory = computed(
    () => !this.kocLocked() && this.format() === 'king_of_court',
  );

  protected readonly headerSubtitle = computed(() => {
    const s = this.session();
    const category = this.category();
    const base = 'a chave só vira oficial quando a sessão for publicada';
    if (!category) return base;
    const teams = s ? `${s.entrants.length} duplas · ` : '';
    return `${category.name} · ${teams}${base}`;
  });

  private readonly summary = computed(() => {
    const s = this.session();
    return s ? formatSummaryOf(s) : null;
  });

  protected readonly formatTitle = computed(() => {
    const s = this.session();
    if (!s) return '';
    return drawFormatLabel(s.format);
  });

  protected readonly formatStats = computed(() => {
    const summary = this.summary();
    if (!summary) return [];
    if (summary.kind === 'groups') {
      // Na KOTC a caixa é uma RODADA da classificatória. "Classificam" fica de
      // fora de propósito: quem passa de fase vem da config do formato, não do
      // `qualifiersPerGroup` da categoria.
      if (this.session()?.format === 'king_of_court') {
        return [
          { label: 'duplas', value: summary.teams },
          { label: 'rodadas', value: summary.groups },
          { label: 'por rodada', value: summary.perGroup },
        ];
      }
      return [
        { label: 'duplas', value: summary.teams },
        { label: 'grupos', value: summary.groups },
        { label: 'por grupo', value: summary.perGroup },
        // Modo "melhores campanhas": o número por grupo da sessão é só
        // compatibilidade — quem avança são as K melhores da classificação geral.
        ...this.qualifierStats(summary),
      ];
    }
    return [
      { label: 'duplas', value: summary.teams },
      { label: 'cabeças', value: summary.locked },
      { label: 'sorteadas', value: summary.drawn },
      { label: 'byes', value: summary.byes },
    ];
  });

  protected readonly exactNote = computed(() => {
    const summary = this.summary();
    if (!summary) return '';
    if (summary.kind === 'groups') {
      if (this.session()?.format === 'king_of_court') {
        return summary.exact ?
          'As rodadas fecham exatamente. Nenhuma rodada desigual.' :
          'A divisão não fecha: algumas rodadas ficam com uma dupla a menos.';
      }
      return summary.exact ?
        'A chave fecha exatamente. Nenhum grupo desigual.' :
        'A divisão não fecha: alguns grupos ficam com uma dupla a menos.';
    }
    return summary.exact ?
      'A planta fecha exatamente. Nenhum bye necessário.' :
      `A planta dá bye para ${summary.byes} cabeça(s) na primeira rodada.`;
  });

  protected readonly checks = computed(() => {
    const s = this.session();
    return s ? readinessChecksOf(s) : [];
  });

  protected readonly combinationsLabel = computed(() => {
    const s = this.session();
    if (!s) return '—';
    const total = combinationsOf(s);
    return total == null ? 'praticamente infinitas' : total.toLocaleString('pt-BR');
  });

  constructor() {
    effect(() => {
      const tid = this.id();
      const cid = this.catId();
      if (!tid || !cid) {
        // Sem torneio/categoria não há o que carregar. Sair daqui deixando
        // `loading` ligado prendia a tela em "Carregando…" pra sempre — o
        // sintoma não dizia nada sobre a causa.
        this.loading.set(false);
        this.feedback.set({
          ok: false,
          message: 'Abra o sorteio pelo menu da categoria — falta o torneio ou a categoria na URL.',
        });
        return;
      }
      void this.load(tid, cid);
    });
  }

  private async load(tournamentId: string, categoryId: string): Promise<void> {
    this.loading.set(true);
    try {
      const [tournament, session] = await Promise.all([
        getTournament(tournamentId),
        findDrawSessionForCategory(tournamentId, categoryId),
      ]);
      this.tournament.set(tournament);
      this.session.set(session);
      const saved = tournament?.categories.find((c) => c.id === categoryId)?.bracketFormat;
      if (saved === 'double_elimination') this.format.set('double_elimination');
    } catch (e) {
      // Mostra o motivo real junto. Engolir a mensagem do servidor num "não foi
      // possível" genérico é o que transforma uma falha diagnosticável (índice
      // faltando, permissão, rede) em "a tela não faz nada".
      const detail = (e as { message?: string })?.message?.trim();
      this.feedback.set({
        ok: false,
        message: detail ?
          `Não foi possível carregar a categoria: ${detail}` :
          'Não foi possível carregar a categoria.',
      });
    } finally {
      this.loading.set(false);
    }
  }

  /** Instante escolhido no card de criação, ou `null` se ficou em branco. */
  private newScheduledAt(): number | null {
    const date = this.newDate();
    if (!date) return null;
    const [y, m, d] = date.split('-').map(Number);
    const [h, min] = (this.newTime() || '20:00').split(':').map(Number);
    return new Date(y!, (m ?? 1) - 1, d ?? 1, h ?? 0, min ?? 0).getTime();
  }

  protected editable(session: DrawSession): boolean {
    return session.status === 'draft' || session.status === 'scheduled';
  }

  protected entrantOf(session: DrawSession, teamId: string): DrawSessionEntrant | null {
    return session.entrants.find((e) => e.teamId === teamId) ?? null;
  }

  /** Cabeça mostra o seed; as demais mostram a posição no ranking do pote. */
  protected seedNumOf(session: DrawSession, teamId: string): number {
    const entrant = this.entrantOf(session, teamId);
    if (entrant?.lockedSeed != null) return entrant.lockedSeed;
    return session.pots.flatMap((p) => p.teamIds).indexOf(teamId) + 1;
  }

  /** Faixa de pontuação do pote — é o que justifica a divisão para quem olha. */
  protected potRangeOf(session: DrawSession, teamIds: readonly string[]): string {
    const points = teamIds
      .map((id) => this.entrantOf(session, id)?.points)
      .filter((p): p is number => p != null);
    if (points.length === 0) return 'sem nível';
    const min = Math.min(...points);
    const max = Math.max(...points);
    return min === max ? `${min} pts` : `${min}–${max} pts`;
  }

  protected isBoxed(session: DrawSession): boolean {
    return isBoxedDraw(session.format);
  }

  protected potsKicker(session: DrawSession): string {
    return isBoxedDraw(session.format) ? 'Potes' : 'Pote único';
  }

  protected potsTitle(session: DrawSession): string {
    return isBoxedDraw(session.format) ?
      `${session.pots.length} potes por ranking` :
      'Não-cabeças a sortear';
  }

  protected telaoUrl(session: DrawSession): string {
    return drawTelaoUrl(location.origin, session.id);
  }

  protected seconds(ms: number): string {
    return (ms / 1000).toFixed(ms % 1000 === 0 ? 0 : 1);
  }

  /** `YYYY-MM-DD` na parede local — nunca `toISOString`, que desloca o dia. */
  protected dateValue(session: DrawSession): string {
    const at = session.scheduledAt;
    if (at == null) return '';
    const d = new Date(at);
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  }

  protected timeValue(session: DrawSession): string {
    const at = session.scheduledAt;
    if (at == null) return '';
    const d = new Date(at);
    return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }

  protected scheduleLabel(session: DrawSession): string {
    if (session.scheduledAt == null) {
      return 'Sem horário definido: a contagem regressiva do telão só aparece depois de agendar.';
    }
    return `A contagem regressiva aparece no telão a partir de 24 h antes.`;
  }

  protected setDate(session: DrawSession, event: Event): void {
    const value = (event.target as HTMLInputElement).value;
    if (!value) return;
    const [y, m, d] = value.split('-').map(Number);
    const current = session.scheduledAt != null ? new Date(session.scheduledAt) : new Date();
    const next = new Date(y!, (m ?? 1) - 1, d ?? 1, current.getHours(), current.getMinutes());
    void this.schedule(session, next.getTime());
  }

  protected setTime(session: DrawSession, event: Event): void {
    const value = (event.target as HTMLInputElement).value;
    if (!value) return;
    const [h, min] = value.split(':').map(Number);
    const base = session.scheduledAt != null ? new Date(session.scheduledAt) : new Date();
    const next = new Date(base.getFullYear(), base.getMonth(), base.getDate(), h ?? 0, min ?? 0);
    void this.schedule(session, next.getTime());
  }

  private async schedule(session: DrawSession, scheduledAt: number): Promise<void> {
    this.session.set({ ...session, scheduledAt, status: 'scheduled' });
    try {
      await updateDrawSessionConfig(session.id, {}, scheduledAt);
    } catch (e) {
      this.session.set(session);
      this.feedback.set({ ok: false, message: this.messageOf(e) });
    }
  }

  protected async copyTelaoLink(session: DrawSession): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.telaoUrl(session));
      this.copied.set(true);
      setTimeout(() => this.copied.set(false), 2000);
    } catch {
      this.feedback.set({
        ok: false,
        message: 'Não foi possível copiar. Selecione o link e copie à mão.',
      });
    }
  }

  protected async create(): Promise<void> {
    if (this.busy()) return;
    this.busy.set(true);
    this.feedback.set(null);
    try {
      await createDrawSession({
        tournamentId: this.id(),
        categoryId: this.catId(),
        format: this.chosenFormat(),
        ...(this.chosenFormat() === 'double_elimination' ?
          { lockedSeedCount: this.lockedSeedCount() } :
          {}),
        ...(this.newScheduledAt() != null ? { scheduledAt: this.newScheduledAt()! } : {}),
      });
      await this.load(this.id(), this.catId());
      this.feedback.set({
        ok: true,
        message: 'Sessão criada. Ajuste o ritmo e as regras antes de iniciar.',
      });
    } catch (e) {
      this.feedback.set({ ok: false, message: this.messageOf(e) });
    } finally {
      this.busy.set(false);
    }
  }

  protected async start(session: DrawSession): Promise<void> {
    if (this.busy()) return;
    this.busy.set(true);
    this.feedback.set(null);
    try {
      await startDrawSession(session.id);
      this.openConsole(session);
    } catch (e) {
      this.feedback.set({ ok: false, message: this.messageOf(e) });
    } finally {
      this.busy.set(false);
    }
  }

  protected openConsole(session: DrawSession): void {
    void this.router.navigate(
      ['/painel/eventos', this.id(), 'categorias', this.catId(), 'sorteio', 'console'],
      { queryParams: { s: session.id } },
    );
  }

  protected setMode(session: DrawSession, mode: DrawSession['config']['mode']): void {
    void this.patchConfig(session, { mode });
  }

  protected setInterval(session: DrawSession, event: Event): void {
    void this.patchConfig(session, {
      intervalMs: Number((event.target as HTMLInputElement).value),
    });
  }

  protected setPhrases(session: DrawSession, phrasesEnabled: boolean): void {
    void this.patchConfig(session, { phrasesEnabled });
  }

  protected setConstraint(
    session: DrawSession,
    key: keyof DrawSession['config']['constraints'],
    value: boolean,
  ): void {
    void this.patchConfig(session, {
      constraints: { ...session.config.constraints, [key]: value },
    });
  }

  protected seedPositionsDrawn(session: DrawSession): boolean {
    return seedPositionsDrawn(session);
  }

  protected seedPositionsDesc(session: DrawSession): string {
    if (session.format === 'double_elimination') {
      const locked = Math.min(session.config.lockedSeedCount, session.entrants.length);
      if (locked < 2) return 'Com menos de 2 cabeças travadas não há posição para sortear';
      return `As cabeças sorteiam entre si os seeds 1 a ${locked}. Desligado, cada uma fica no seed do ranking`;
    }
    return session.format === 'king_of_court' ?
      'A rodada de cada cabeça sai do sorteio. Desligado, a 1ª abre a rodada 1, a 2ª a rodada 2…' :
      'O grupo de cada cabeça sai do sorteio. Desligado, a 1ª abre o grupo A, a 2ª o B…';
  }

  protected setSeedPositionsDrawn(session: DrawSession, drawn: boolean): void {
    void this.patchConfig(session, {
      constraints: { ...session.config.constraints, ...seedPositionsDrawnPatch(session, drawn) },
    });
  }

  private async patchConfig(
    session: DrawSession,
    patch: Partial<DrawSession['config']>,
  ): Promise<void> {
    // Otimista: a tela responde na hora e o servidor confirma. Se recusar, o
    // estado anterior volta em vez de a tela ficar mentindo.
    this.session.set({ ...session, config: { ...session.config, ...patch } });
    try {
      await updateDrawSessionConfig(session.id, patch);
    } catch (e) {
      this.session.set(session);
      this.feedback.set({ ok: false, message: this.messageOf(e) });
    }
  }

  protected inputValue(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }

  /** Por que a configuração está travada — a tela precisa DIZER, não só
   *  desabilitar. Campo cinza sem motivo lê como tela quebrada. */
  protected lockNote(session: DrawSession): string | null {
    switch (session.status) {
      case 'live':
        return 'A sessão está no ar: data, ritmo, regras e cabeças ficam travados. Anule a sessão no console para refazer.';
      case 'published':
        return 'A chave já foi publicada a partir desta sessão. Ela fica aqui como registro.';
      case 'voided':
        return `Sessão anulada${session.voidReason ? `: ${session.voidReason}` : ''}. Crie uma nova para sortear de novo.`;
      default:
        return null;
    }
  }

  protected headCountOf(session: DrawSession): number {
    return headCountOf(session, this.draftLocked());
  }

  protected isHead(session: DrawSession, index: number): boolean {
    return index < this.headCountOf(session);
  }

  protected editSeeds(session: DrawSession): void {
    this.draftLocked.set(session.config.lockedSeedCount);
    this.draftOrder.set(currentSeedOrder(session));
  }

  protected cancelSeeds(): void {
    this.onSeedDragEnd();
    this.draftOrder.set(null);
  }

  /** Volta à sugestão automática: ordenar pela pontuação de nível, maior
   *  primeiro. Empate mantém a ordem atual, então clicar duas vezes não mexe. */
  protected resetSeeds(session: DrawSession): void {
    this.draftOrder.update((order) =>
      order ? sortedByStrength(order, (id) => this.entrantOf(session, id)?.points ?? null) : order,
    );
  }

  protected moveSeed(index: number, delta: number): void {
    this.draftOrder.update((order) => (order ? movedSeedOrder(order, index, delta) : order));
  }

  protected onSeedDragStart(event: DragEvent, index: number): void {
    const target = event.target as HTMLElement | null;
    // Setas continuam clicáveis — não iniciar arraste a partir delas.
    if (target?.closest('button')) {
      event.preventDefault();
      return;
    }
    this.dragFrom.set(index);
    this.dragOver.set(index);
    event.dataTransfer?.setData('text/plain', String(index));
    if (event.dataTransfer) event.dataTransfer.effectAllowed = 'move';
  }

  protected onSeedDragOver(event: DragEvent, index: number): void {
    event.preventDefault();
    if (event.dataTransfer) event.dataTransfer.dropEffect = 'move';
    if (this.dragFrom() === null) return;
    this.dragOver.set(index);
  }

  protected onSeedDragLeave(index: number): void {
    if (this.dragOver() === index) this.dragOver.set(null);
  }

  protected onSeedDrop(event: DragEvent, toIndex: number): void {
    event.preventDefault();
    const fromIndex = this.dragFrom();
    this.onSeedDragEnd();
    if (fromIndex == null) return;
    this.draftOrder.update((order) =>
      order ? reorderedSeedOrder(order, fromIndex, toIndex) : order,
    );
  }

  protected onSeedDragEnd(): void {
    this.dragFrom.set(null);
    this.dragOver.set(null);
  }

  protected async saveSeeds(session: DrawSession): Promise<void> {
    const order = this.draftOrder();
    if (!order || this.busy()) return;
    this.busy.set(true);
    this.feedback.set(null);
    try {
      await updateDrawSessionSeeds(session.id, order, {
        ...(session.format === 'double_elimination' ? { lockedSeedCount: this.draftLocked() } : {}),
      });
      this.draftOrder.set(null);
      await this.load(this.id(), this.catId());
      this.feedback.set({ ok: true, message: 'Ordem salva. Os potes foram remontados.' });
    } catch (e) {
      this.feedback.set({ ok: false, message: this.messageOf(e) });
    } finally {
      this.busy.set(false);
    }
  }

  /** Quem avança ao mata-mata. Modo "melhores campanhas": o número por grupo
   *  da sessão é só compatibilidade — avançam as K melhores da classificação
   *  geral. Modo de vagas extras: `qualifiers` é Q, então passam Q−1 por grupo
   *  mais as X melhores Q-ésimas ("2 classificam + 4 melhores 3ºs"). */
  private qualifierStats(summary: GroupsFormatSummary): Array<{ label: string; value: number }> {
    if (summary.overallQualifiers) return [{ label: 'melhores campanhas', value: summary.overallQualifiers }];
    if (summary.extraQualifiers) {
      return [
        { label: 'classificam', value: summary.qualifiers - 1 },
        { label: extraQualifiersShortLabel(summary.qualifiers, summary.extraQualifiers), value: summary.extraQualifiers },
      ];
    }
    return [{ label: 'classificam', value: summary.qualifiers }];
  }

  private messageOf(error: unknown): string {
    const extra = extraQualifiersErrorMessage(error);
    if (extra) return extra;
    const err = error as { message?: string };
    return err?.message || 'Não foi possível concluir a ação.';
  }
}

function pad(value: number): string {
  return String(value).padStart(2, '0');
}
