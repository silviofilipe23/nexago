import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RevealDirective } from '../../../shared/reveal.directive';
import { ButtonDirective } from '../../../shared/ui/button.directive';
import { SpotlightCard } from '../../../shared/ui/spotlight-card';

export interface PricingFee {
  /** Percentual já formatado ("8%"). */
  rate: string;
  title: string;
  description: string;
}

// Mantém alinhado com docs/product/planos-de-pagamento.md: sem mensalidade desde 24/11/2026
// (PR #1342). Taxas padrão: arena 8% (clubinho 5%) com piso de R$ 1,50 (functions/src/arena-fees.ts);
// CT e professor 5% sobre as mensalidades dos alunos.
export const PRICING_FEES: readonly PricingFee[] = [
  {
    rate: '8%',
    title: 'Reservas da arena',
    description: 'Reservas, horários fixos, aulas e cobranças pagas pelo app.',
  },
  {
    rate: '5%',
    title: 'Clubinho',
    description: 'O jogo aberto da casa, com a lista paga por PIX antecipado.',
  },
  {
    rate: '5%',
    title: 'CT e professor',
    description: 'Mensalidades dos alunos cobradas pelo app, todo mês, sem esforço.',
  },
];

export const PRICING_INCLUDED: readonly string[] = [
  'Sem taxa de ativação',
  'Sem fidelidade',
  'Todas as funções liberadas',
  'Quadras e equipe sem limite',
];

/**
 * "Quanto custa" da página `/arenas`, no modelo marketplace: usar é grátis e a nexaGO só fica
 * com uma taxa sobre o que a arena, o CT ou o professor recebe online pelo app. Substitui a
 * antiga tabela de planos (Starter/Pro/Elite), que não é mais oferecida.
 */
@Component({
  selector: 'app-arena-pricing-section',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RevealDirective, ButtonDirective, SpotlightCard],
  template: `
    <section [id]="id()" class="relative mx-auto max-w-6xl scroll-mt-24 px-5 py-16 sm:px-6 sm:py-32">
      <div nxReveal class="mx-auto max-w-2xl text-center">
        <p class="mb-3 font-mono text-sm font-600 uppercase tracking-[0.2em] text-brand">Quanto custa</p>
        <h2 class="font-display text-[clamp(1.9rem,5vw,3.25rem)] font-700 leading-tight tracking-tight text-fg">
          Grátis para usar. Você só paga quando recebe.
        </h2>
        <p class="mx-auto mt-4 max-w-xl text-balance text-base text-text-mute sm:text-lg">
          Sem mensalidade e sem plano. A nexaGO fica com uma taxa só sobre o que você recebe pelo app — não recebeu
          pelo app, não paga nada.
        </p>
      </div>

      <div class="mt-14 grid gap-5 lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)] lg:items-stretch">
        <div nxReveal class="h-full">
          <app-spotlight-card className="flex h-full flex-col border-brand/50 p-5 shadow-glow-orange min-[360px]:p-7 sm:p-9">
            <p class="text-sm font-600 text-text-mute">Mensalidade</p>
            <div class="mt-2 flex items-baseline gap-1.5">
              <span class="font-display text-6xl font-800 tracking-tight text-fg [font-variant-numeric:tabular-nums]">R$ 0</span>
              <span class="text-base text-text-mute">/mês</span>
            </div>
            <p class="mt-2 text-sm leading-relaxed text-text-mute">Para sempre, para arenas, CTs e professores.</p>

            <ul class="mt-7 space-y-3 border-t border-line pt-6">
              @for (item of included; track item) {
                <li class="flex items-start gap-2.5 text-sm text-fg">
                  <span class="mt-0.5 inline-flex size-5 shrink-0 items-center justify-center rounded-full bg-brand-tint text-brand" aria-hidden="true">
                    <svg class="size-3.5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                      <path d="M20 6 9 17l-5-5" />
                    </svg>
                  </span>
                  {{ item }}
                </li>
              }
            </ul>

            <div class="mt-auto pt-8">
              <a nxButton="primary" href="#contato" class="w-full">
                Quero cadastrar grátis
                <svg class="size-4" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                  <path d="M5 12h14" />
                  <path d="m12 5 7 7-7 7" />
                </svg>
              </a>
            </div>
          </app-spotlight-card>
        </div>

        <div class="flex flex-col gap-5">
          @for (fee of fees; track fee.title; let i = $index) {
            <div nxReveal [nxRevealDelay]="(i + 1) * 80">
              <app-spotlight-card className="flex items-center gap-4 p-5 min-[360px]:gap-5 min-[360px]:p-6 sm:p-7">
                <span class="w-16 shrink-0 font-display text-4xl min-[360px]:w-20 font-800 tracking-tight text-brand [font-variant-numeric:tabular-nums] sm:w-24 sm:text-5xl">
                  {{ fee.rate }}
                </span>
                <div class="min-w-0">
                  <h3 class="font-display text-lg font-700 tracking-tight text-fg">{{ fee.title }}</h3>
                  <p class="mt-1 text-sm leading-relaxed text-text-mute">{{ fee.description }}</p>
                </div>
              </app-spotlight-card>
            </div>
          }
        </div>
      </div>

      <div nxReveal [nxRevealDelay]="100">
        <p class="mx-auto mt-10 max-w-2xl text-balance text-center text-xs text-text-dim">
          Taxa só sobre o que você recebe pelo app, com piso de R$ 1,50 por pagamento, descontada do valor recebido — o
          atleta paga o preço que você anunciou. Dinheiro, PIX direto ou maquininha não pagam nada para a nexaGO.
        </p>
      </div>
    </section>
  `,
})
export class ArenaPricingSection {
  readonly id = input('quanto-custa');

  protected readonly fees = PRICING_FEES;
  protected readonly included = PRICING_INCLUDED;
}
