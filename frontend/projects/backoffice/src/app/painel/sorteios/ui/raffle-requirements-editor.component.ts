import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { SPORT_CATALOG } from '@nexago/sports';
import { CityStateFieldComponent } from '../../ui/city-state-field.component';
import { IconComponent } from '../../ui/icon.component';
import { PillComponent } from '../../ui/pill.component';
import { ToggleComponent } from '../../ui/toggle.component';
import {
  AUTO_REQUIREMENT_KINDS,
  DECLARED_REQUIREMENT_KINDS,
  RAFFLE_LIMITS,
  type AutoRequirementKind,
  type DeclaredRequirementKind,
  type RaffleGender,
} from '../data/raffle';
import {
  endOfDayMs,
  newRequirement,
  normalizeHandle,
  sortRequirements,
  toggleAutoRequirement,
  type RequirementForm,
} from '../data/raffle-form';
import {
  REQUIREMENT_KIND_HINTS,
  REQUIREMENT_KIND_TITLES,
  isAutoKind,
  requirementLabel,
} from '../data/raffle-requirements';

/**
 * Requisitos do sorteio. Automáticos (o nexaGO confere na entrada e no sorteio): um de cada tipo,
 * ligados por chave. Declarados (o atleta confirma; a equipe confere na entrega): quantos quiser.
 * Travados (`locked`) depois do primeiro participante: aí só mostra o texto que o atleta vê.
 * Sem declarados (`declaredAllowed` falso, sorteio `everyone`): a seção some e os que existirem
 * ficam guardados no form, sem ir para o servidor.
 */
@Component({
  selector: 'bo-raffle-requirements-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [CityStateFieldComponent, IconComponent, PillComponent, ToggleComponent],
  template: `
    @if (readonly()) {
      @if (visible().length === 0) {
        <p class="none">{{ declaredAllowed() ? 'Sem requisitos: qualquer atleta com conta pode entrar.' : 'Sem requisitos extras.' }}</p>
      } @else {
        <ul class="labels">
          @for (r of visible(); track r.key) {
            <li>
              <bo-pill [tone]="auto(r) ? 'green' : 'yellow'">{{ auto(r) ? 'Conferido' : 'Declarado' }}</bo-pill>
              <span>{{ label(r) }}</span>
            </li>
          }
        </ul>
      }
    } @else {
      <div class="section-head">
        <span class="kicker">Conferidos pelo nexaGO</span>
      </div>
      @for (kind of autoKinds; track kind) {
        <div class="req" [class.on]="find(kind)">
          <bo-toggle
            [checked]="!!find(kind)"
            [disabled]="!find(kind) && full()"
            [ariaLabel]="titles[kind]"
            (checkedChange)="toggle(kind, $event)"
          />
          <div class="req-main">
            <div class="req-title">{{ titles[kind] }}</div>
            <div class="req-hint">{{ hints[kind] }}</div>
            @if (find(kind); as r) {
              <div class="params">
                @switch (kind) {
                  @case ('sport') {
                    <div class="chips" role="group" aria-label="Esportes aceitos">
                      @for (s of sports; track s.code) {
                        <button
                          type="button"
                          class="bo-chip"
                          [class.active]="r.sports.includes(s.code)"
                          [attr.aria-pressed]="r.sports.includes(s.code)"
                          (click)="toggleSport(r, s.code)"
                        >
                          {{ s.label }}
                        </button>
                      }
                    </div>
                  }
                  @case ('location') {
                    <div class="location">
                      <bo-city-state-field
                        stateLabel="UF"
                        cityLabel="Cidade (opcional)"
                        hint="Sem cidade, vale o estado todo."
                        [state]="r.state"
                        [city]="r.city"
                        (stateChange)="patch(r.key, { state: $event, city: '' })"
                        (cityChange)="patch(r.key, { city: $event })"
                      />
                    </div>
                  }
                  @case ('min_tournaments') {
                    <label class="inline">
                      Pelo menos
                      <input class="bo-input small" type="number" min="1" [max]="limits.minCountMax" [value]="r.min" (input)="patch(r.key, { min: number($event) })" />
                      torneio(s)
                    </label>
                  }
                  @case ('min_bookings') {
                    <label class="inline">
                      Pelo menos
                      <input class="bo-input small" type="number" min="1" [max]="limits.minCountMax" [value]="r.min" (input)="patch(r.key, { min: number($event) })" />
                      reserva(s)
                    </label>
                  }
                  @case ('gender') {
                    <div class="chips" role="radiogroup" aria-label="Gênero aceito">
                      @for (g of genders; track g.value) {
                        <button
                          type="button"
                          role="radio"
                          class="bo-chip"
                          [class.active]="r.gender === g.value"
                          [attr.aria-checked]="r.gender === g.value"
                          (click)="patch(r.key, { gender: g.value })"
                        >
                          {{ g.label }}
                        </button>
                      }
                    </div>
                  }
                  @case ('account_before') {
                    <label class="inline">
                      Criada até
                      <input class="bo-input date" type="date" [value]="r.before" (input)="patch(r.key, { before: text($event) })" />
                    </label>
                  }
                }
                <div class="preview">Atleta vê: “{{ label(r) }}”</div>
              </div>
            }
          </div>
        </div>
      }

      <div class="section-head declared">
        <span class="kicker">O atleta declara</span>
      </div>
      @if (!declaredAllowed()) {
        <p class="foot">
          Não valem no modo Todo mundo: sem inscrição, ninguém passa por uma tela para declarar que segue,
          postou ou comentou.
        </p>
      } @else {
        @for (r of declared(); track r.key) {
          <div class="req on">
            <bo-pill tone="yellow">{{ titles[r.kind] }}</bo-pill>
            <div class="req-main">
              @switch (r.kind) {
                @case ('comment') {
                  <input class="bo-input" type="url" placeholder="https://www.instagram.com/p/…" aria-label="Link do post" [value]="r.url" (input)="patch(r.key, { url: text($event) })" />
                }
                @case ('custom') {
                  <input class="bo-input" type="text" placeholder="O que o atleta precisa fazer" aria-label="Texto do requisito" [maxLength]="limits.requirementTextMax" [value]="r.text" (input)="patch(r.key, { text: text($event) })" />
                }
                @default {
                  <input class="bo-input" type="text" placeholder="@perfil" aria-label="Perfil do Instagram" [value]="r.handle" (input)="patch(r.key, { handle: text($event) })" (blur)="patch(r.key, { handle: handle(r.handle) })" />
                }
              }
              @if (r.kind !== 'custom') {
                <input class="bo-input note" type="text" placeholder="Observação (opcional, ex.: nos stories)" aria-label="Observação" [maxLength]="limits.requirementTextMax" [value]="r.text" (input)="patch(r.key, { text: text($event) })" />
              }
              <div class="req-hint">{{ hints[r.kind] }}</div>
            </div>
            <button type="button" class="remove" [attr.aria-label]="'Remover ' + titles[r.kind]" (click)="remove(r.key)">
              <bo-icon name="trash" [size]="14" />
            </button>
          </div>
        }
        <div class="add-row">
          @for (kind of declaredKinds; track kind) {
            <button type="button" class="bo-mini-btn" [disabled]="full()" (click)="addDeclared(kind)">
              <bo-icon name="plus" [size]="12" /> {{ titles[kind] }}
            </button>
          }
        </div>
        <p class="foot">
          {{ requirements().length }}/{{ limits.requirementsMax }} requisitos. Seguir, postar e comentar pedem o
          Instagram do atleta na entrada.
        </p>
      }
    }
  `,
  styles: `
    :host { display: flex; flex-direction: column; gap: 10px; }
    .section-head { display: flex; align-items: center; }
    .section-head.declared { margin-top: 10px; }
    .kicker { font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    .req { display: flex; align-items: flex-start; gap: 12px; padding: 12px; border-radius: var(--nx-r-3); border: 1px solid var(--nx-line); }
    .req.on { background: var(--nx-surface-1); }
    .req-main { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 6px; }
    .req-title { font-family: var(--nx-font-display); font-weight: 700; font-size: 13.5px; color: var(--nx-text); }
    .req-hint { font-size: 11.5px; color: var(--nx-text-dim); }
    .params { display: flex; flex-direction: column; gap: 10px; margin-top: 6px; }
    .chips { display: flex; flex-wrap: wrap; gap: 6px; }
    .chips .bo-chip { height: 28px; padding: 0 11px; font-size: 12px; }
    .location { display: grid; }
    .inline { display: inline-flex; align-items: center; gap: 8px; font-size: 13px; color: var(--nx-text-mute); }
    .bo-input { background: var(--nx-surface-0); }
    .bo-input.small { width: 76px; height: 36px; font-family: var(--nx-font-mono); }
    .bo-input.date { width: 170px; height: 36px; }
    .bo-input.note { height: 36px; font-size: 12.5px; }
    .preview { font-size: 12px; color: var(--nx-win); }
    .remove { flex: none; width: 32px; height: 32px; display: inline-flex; align-items: center; justify-content: center; border-radius: var(--nx-r-2); border: 1px solid var(--nx-line); background: transparent; color: var(--nx-text-dim); cursor: pointer; }
    .remove:hover { color: var(--nx-live); border-color: rgba(255, 59, 48, 0.35); }
    .add-row { display: flex; flex-wrap: wrap; gap: 8px; }
    .foot, .none { margin: 0; font-size: 11.5px; line-height: 1.5; color: var(--nx-text-dim); }
    .labels { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 8px; }
    .labels li { display: flex; align-items: center; gap: 10px; font-size: 13px; color: var(--nx-text); }
  `,
})
export class RaffleRequirementsEditorComponent {
  readonly requirements = input.required<RequirementForm[]>();
  /** Travado (participante já entrou) ou sorteio fora de edição: só o texto. */
  readonly readonly = input(false);
  /** `false` no sorteio `everyone`: só os conferidos pelo nexaGO. */
  readonly declaredAllowed = input(true);
  readonly requirementsChange = output<RequirementForm[]>();

  protected readonly autoKinds: readonly AutoRequirementKind[] = AUTO_REQUIREMENT_KINDS;
  protected readonly declaredKinds: readonly DeclaredRequirementKind[] = DECLARED_REQUIREMENT_KINDS;
  protected readonly titles = REQUIREMENT_KIND_TITLES;
  protected readonly hints = REQUIREMENT_KIND_HINTS;
  protected readonly limits = RAFFLE_LIMITS;
  protected readonly sports = SPORT_CATALOG;
  protected readonly genders: readonly { value: RaffleGender; label: string }[] = [
    { value: 'M', label: 'Masculino' },
    { value: 'F', label: 'Feminino' },
  ];

  protected readonly declared = computed(() => this.requirements().filter((r) => !isAutoKind(r.kind)));
  /** O que vale na modalidade: sem declarados, só os automáticos. */
  protected readonly visible = computed(() =>
    this.declaredAllowed() ? this.requirements() : this.requirements().filter((r) => isAutoKind(r.kind)),
  );
  protected readonly full = computed(() => this.visible().length >= RAFFLE_LIMITS.requirementsMax);

  protected find(kind: AutoRequirementKind): RequirementForm | undefined {
    return this.requirements().find((r) => r.kind === kind);
  }

  protected auto(r: RequirementForm): boolean {
    return isAutoKind(r.kind);
  }

  protected label(r: RequirementForm): string {
    return requirementLabel({
      kind: r.kind,
      sports: r.sports,
      state: r.state.toUpperCase() || null,
      city: r.city || null,
      min: r.min,
      beforeMs: endOfDayMs(r.before),
      handle: normalizeHandle(r.handle) || null,
      url: r.url || null,
      text: r.text || null,
      gender: r.gender || null,
    });
  }

  protected toggle(kind: AutoRequirementKind, on: boolean): void {
    this.requirementsChange.emit(toggleAutoRequirement(this.requirements(), kind, on, crypto.randomUUID()));
  }

  protected toggleSport(r: RequirementForm, code: string): void {
    const sports = r.sports.includes(code) ? r.sports.filter((c) => c !== code) : [...r.sports, code];
    this.patch(r.key, { sports });
  }

  protected addDeclared(kind: DeclaredRequirementKind): void {
    this.requirementsChange.emit(sortRequirements([...this.requirements(), newRequirement(kind, crypto.randomUUID())]));
  }

  protected remove(key: string): void {
    this.requirementsChange.emit(this.requirements().filter((r) => r.key !== key));
  }

  protected patch(key: string, change: Partial<RequirementForm>): void {
    this.requirementsChange.emit(this.requirements().map((r) => (r.key === key ? { ...r, ...change } : r)));
  }

  protected handle(raw: string): string {
    return normalizeHandle(raw);
  }

  protected text(event: Event): string {
    return (event.target as HTMLInputElement).value;
  }

  protected number(event: Event): number {
    const n = Number((event.target as HTMLInputElement).value);
    return Number.isFinite(n) ? n : 0;
  }
}
