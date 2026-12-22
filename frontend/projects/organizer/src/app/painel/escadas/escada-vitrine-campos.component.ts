import { ChangeDetectionStrategy, Component, computed, inject, input, output } from '@angular/core';
import { BrLocationsService } from '@nexago/br-locations';
import { OgFormFieldComponent } from '../ui/form-field.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import type { LadderShowcase } from './escada.model';

/** Campos da liga que o atleta vê na listagem (organização, cidade, descrição e se aparece).
 *  Usados na criação e na tela do ranking; quem usa decide quando gravar. */
@Component({
  selector: 'og-escada-vitrine-campos',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgFormFieldComponent, OgToggleRowComponent],
  template: `
    <og-toggle-row
      title="Mostrar para os atletas"
      [desc]="toggleDesc()"
      [on]="value().listed"
      (toggled)="changed.emit({ listed: $event })"
    />
    <div class="og-field-grid">
      <og-form-field label="UF" forId="og-escada-uf">
        <select id="og-escada-uf" class="og-select-el" (change)="changed.emit({ state: $any($event.target).value, city: '' })">
          <option value="">Selecione</option>
          @for (s of brLocations.states; track s.sigla) {
            <option [value]="s.sigla" [selected]="s.sigla === value().state">{{ s.name }} ({{ s.sigla }})</option>
          }
        </select>
      </og-form-field>
      <og-form-field label="Cidade" forId="og-escada-city">
        <select id="og-escada-city" class="og-select-el" [disabled]="!value().state" (change)="changed.emit({ city: $any($event.target).value })">
          <option value="">{{ value().state ? 'Selecione' : 'Selecione a UF primeiro' }}</option>
          @for (c of cities(); track c) {
            <option [value]="c" [selected]="c === value().city">{{ c }}</option>
          }
        </select>
      </og-form-field>
    </div>
    <og-form-field label="Organização (opcional)" forId="og-escada-org">
      <input
        id="og-escada-org"
        class="og-input-el"
        maxlength="80"
        [value]="value().organizationName"
        (input)="changed.emit({ organizationName: $any($event.target).value })"
        placeholder="Ex.: Clube do Padel"
      />
    </og-form-field>
    <og-form-field label="Descrição (opcional)" forId="og-escada-desc">
      <textarea
        id="og-escada-desc"
        class="og-textarea-el"
        rows="3"
        maxlength="1000"
        [value]="value().description"
        (input)="changed.emit({ description: $any($event.target).value })"
        placeholder="Onde os jogos acontecem, como participar e o que está em disputa."
      ></textarea>
    </og-form-field>
  `,
  styles: `
    :host {
      display: grid;
      gap: 16px;
    }
  `,
})
export class EscadaVitrineCamposComponent {
  protected readonly brLocations = inject(BrLocationsService);

  readonly value = input.required<LadderShowcase>();
  readonly changed = output<Partial<LadderShowcase>>();

  protected readonly toggleDesc = computed(() =>
    this.value().listed
      ? 'A liga aparece na lista de torneios e ligas do app, do portal e do site.'
      : 'Só quem tem o link ou já está na lista encontra a liga.',
  );
  /** A cidade gravada continua no select enquanto a lista de municípios não carrega. */
  protected readonly cities = computed(() => {
    const { state, city } = this.value();
    const list = this.brLocations.citiesFor(state);
    return city && !list.includes(city) ? [city, ...list] : list;
  });
}
