import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterLink } from '@angular/router';
import { OgIconComponent, type OgIconName } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';

interface EventFormat {
  icon: OgIconName;
  title: string;
  /** Selo neutro no canto: tamanho do fluxo, sem eleger um formato "melhor". */
  badge: string;
  description: string;
  highlights: readonly string[];
  example: string;
  link: string;
}

/** Descrições de torneio e liga iguais às do app (`organizer_create_chooser_page.dart`) — as
 *  duas superfícies explicam o mesmo formato com as mesmas palavras. A liga em escada
 *  (Ranking Escada) só se cria pelo portal; o atleta a encontra no app como qualquer liga. Os selos e os
 *  destaques seguem o protótipo do painel: todos têm o mesmo peso visual, então nenhum
 *  formato é empurrado. */
const FORMATS: readonly EventFormat[] = [
  {
    icon: 'trophy',
    title: 'Torneio avulso',
    badge: '6 passos · Rápido',
    description: 'Um evento único, normalmente um fim de semana. Categorias, chave e premiação próprias.',
    highlights: ['Inscrições, pagamento e lista de espera', 'Chaves independentes por categoria'],
    example: 'Ex: Open Goiânia · 28–30 mar',
    link: '/painel/novo-torneio',
  },
  {
    icon: 'flag',
    title: 'Liga / Circuito',
    badge: 'Temporada completa',
    description: 'Várias etapas ao longo do ano, com ranking geral somado e uma Grande Final.',
    highlights: ['Pontuação automática e descarte de etapas', 'Classificação automática para a Grande Final'],
    example: 'Ex: Copa Goiás · 6 etapas',
    link: '/painel/nova-liga',
  },
  {
    icon: 'grid',
    title: 'Liga em escada',
    badge: 'Cada rodada é uma etapa',
    description: 'Uma liga com Ranking Escada: lista única por posição. A cada rodada, grupos de 4 jogam com parceiro girando e sobem ou descem.',
    highlights: ['Aparece para o atleta junto das outras ligas', 'Agendamento pelo grupo, W.O. e sobe e desce automáticos'],
    example: 'Ex: Liga Padel 2027 · 15 rodadas',
    link: '/painel/nova-escada',
  },
];

/** Escolha do formato antes de entrar num wizard — o portal tinha os dois wizards prontos
 *  (`/painel/novo-torneio` e `/painel/nova-liga`) mas nenhum lugar que apresentasse a liga
 *  como opção, então quem não sabia que ela existia nunca chegava lá.
 *
 *  Tela estática de propósito: nada aqui lê o Firestore. "Adicionar etapa" aparece mesmo
 *  para quem não tem liga nenhuma — o `/painel/nova-etapa` já carrega as ligas publicadas e
 *  tem seletor próprio, e esconder o link custaria uma leitura só para decidir se mostra. */
@Component({
  selector: 'og-novo-evento',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgIconComponent],
  template: `
    <og-page-header title="Novo evento" subtitle="O que você quer criar? Dá pra ajustar tudo depois, antes de publicar." />

    <div class="og-content">
      <div class="og-novo-evento">
        <section class="og-format-grid" aria-label="Tipos de evento">
          @for (f of formats; track f.link) {
            <a class="og-format-card" [routerLink]="f.link">
              <span class="og-format-top">
                <span class="og-format-head">
                  <span class="og-format-icon"><og-icon [name]="f.icon" [size]="24" [strokeWidth]="1.9" /></span>
                  <span class="og-format-badge">{{ f.badge }}</span>
                </span>
                <span class="og-format-body">
                  <span class="og-format-title">{{ f.title }}</span>
                  <span class="og-format-desc">{{ f.description }}</span>
                </span>
                <ul class="og-format-highlights">
                  @for (h of f.highlights; track h) {
                    <li><og-icon name="check" [size]="15" [strokeWidth]="2.2" />{{ h }}</li>
                  }
                </ul>
              </span>
              <span class="og-format-foot">
                <span class="og-format-example">{{ f.example }}</span>
                <og-icon name="chevron" [size]="18" [strokeWidth]="1.9" />
              </span>
            </a>
          }
        </section>

        <div class="og-format-sep"><span>Já tem uma liga</span></div>

        <a class="og-format-secondary" routerLink="/painel/nova-etapa">
          <span class="og-format-secondary-icon"><og-icon name="calendar" [size]="18" [strokeWidth]="1.9" /></span>
          <span class="og-format-secondary-text">
            <span class="og-format-secondary-label">Adicionar etapa a uma liga existente</span>
            <span class="og-format-secondary-desc">Vincule um novo torneio ao calendário e ao ranking de um circuito já publicado.</span>
          </span>
          <og-icon class="og-format-secondary-chevron" name="chevron" [size]="18" [strokeWidth]="1.9" />
        </a>
      </div>
    </div>
  `,
  styles: `
    /* Centrada na vertical com margem automática (não com justify-content): se a janela for
       baixa, o conteúdo rola em vez de ser cortado em cima. */
    .og-novo-evento {
      width: 100%;
      max-width: 1024px;
      margin: auto;
      padding: 8px 0;
      display: flex;
      flex-direction: column;
      gap: 24px;
    }

    .og-format-grid {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 24px;
      align-items: stretch;
    }

    .og-format-card {
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: 24px;
      height: 100%;
      padding: 24px;
      border-radius: 20px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      text-decoration: none;
      transition: border-color 120ms var(--nx-ease-out);
    }

    /* A borda laranja é a afordância de navegação: o card inteiro é o link. */
    .og-format-card:hover,
    .og-format-card:focus-visible {
      border-color: var(--nx-orange-500);
    }

    .og-format-card:focus-visible,
    .og-format-secondary:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .og-format-top {
      display: flex;
      flex-direction: column;
      gap: 16px;
    }

    .og-format-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .og-format-icon {
      width: 48px;
      height: 48px;
      flex: none;
      display: grid;
      place-items: center;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-orange-500);
    }

    .og-format-badge {
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.04em;
      color: var(--nx-text-mute);
      white-space: nowrap;
    }

    .og-format-body {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }

    .og-format-title {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 22px;
      line-height: 1.27;
      letter-spacing: -0.01em;
      color: var(--nx-text);
      transition: color 120ms var(--nx-ease-out);
    }

    .og-format-desc {
      font-family: var(--nx-font-ui);
      font-size: 14px;
      line-height: 1.43;
      color: var(--nx-text-mute);
      text-wrap: pretty;
    }

    .og-format-highlights {
      margin: 0;
      padding: 8px 0 0;
      list-style: none;
      display: flex;
      flex-direction: column;
      gap: 4px;
      border-top: 1px solid var(--nx-line);
    }

    .og-format-highlights li {
      display: flex;
      align-items: center;
      gap: 8px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.4;
      color: var(--nx-text-mute);
    }

    .og-format-highlights og-icon {
      flex: none;
      display: inline-flex;
      color: var(--nx-orange-500);
    }

    .og-format-foot {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
      color: var(--nx-text-mute);
      transition: color 120ms var(--nx-ease-out);
    }

    .og-format-card:hover .og-format-title,
    .og-format-card:hover .og-format-foot,
    .og-format-card:focus-visible .og-format-title,
    .og-format-card:focus-visible .og-format-foot {
      color: var(--nx-orange-500);
    }

    .og-format-example {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 500;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: var(--nx-text-mute);
    }

    .og-format-sep {
      display: flex;
      align-items: center;
      gap: 16px;
    }

    .og-format-sep::before,
    .og-format-sep::after {
      content: '';
      flex: 1;
      height: 1px;
      background: var(--nx-line);
    }

    .og-format-sep span {
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-mute);
    }

    .og-format-secondary {
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 16px 24px;
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      color: var(--nx-text-mute);
      text-decoration: none;
      transition: border-color 120ms var(--nx-ease-out);
    }

    .og-format-secondary:hover,
    .og-format-secondary:focus-visible {
      border-color: var(--nx-orange-500);
    }

    .og-format-secondary-icon {
      width: 44px;
      height: 44px;
      flex: none;
      display: grid;
      place-items: center;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      transition: color 120ms var(--nx-ease-out);
    }

    .og-format-secondary-text {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 2px;
    }

    .og-format-secondary-label {
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 16px;
      line-height: 1.375;
      color: var(--nx-text);
    }

    .og-format-secondary-desc {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.4;
      color: var(--nx-text-mute);
    }

    .og-format-secondary-chevron {
      flex: none;
      display: inline-flex;
      transition: color 120ms var(--nx-ease-out);
    }

    .og-format-secondary:hover .og-format-secondary-icon,
    .og-format-secondary:hover .og-format-secondary-chevron,
    .og-format-secondary:focus-visible .og-format-secondary-icon,
    .og-format-secondary:focus-visible .og-format-secondary-chevron {
      color: var(--nx-orange-500);
    }

    /* Abaixo do ponto em que os três cards deixam de caber lado a lado sem espremer o texto. */
    @media (max-width: 1100px) {
      .og-format-grid {
        grid-template-columns: minmax(0, 1fr);
      }
    }

    @media (max-width: 560px) {
      .og-format-card {
        padding: 16px;
      }

      .og-format-secondary {
        padding: 16px;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      .og-format-card,
      .og-format-title,
      .og-format-foot,
      .og-format-secondary,
      .og-format-secondary-icon,
      .og-format-secondary-chevron {
        transition: none;
      }
    }
  `,
})
export class NovoEventoComponent {
  protected readonly formats = FORMATS;
}
