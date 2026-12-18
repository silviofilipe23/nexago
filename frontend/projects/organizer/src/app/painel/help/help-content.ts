import type { HelpSection as SharedHelpSection } from '@nexago/help-docs';
import type { OrganizerArea } from '../shell/panel-nav.model';
import type { OgIconName } from '../ui/icon.component';
import { CATEGORIA_SECTIONS } from './sections/categoria.sections';
import { GERAL_SECTIONS } from './sections/geral.sections';
import { INICIO_SECTIONS } from './sections/inicio.sections';
import { LIGA_SECTIONS } from './sections/liga.sections';
import { TORNEIO_SECTIONS } from './sections/torneio.sections';

/** Grupos da documentação: os níveis do menu em cascata mais "Primeiros passos". */
export type HelpGroup = 'inicio' | 'geral' | 'liga' | 'torneio' | 'categoria';

export type { HelpTopic } from '@nexago/help-docs';

/**
 * Seção da documentação do organizador. `area`: quem alcança a tela (ver `OrganizerArea`).
 * `path` é o destino do botão "Abrir tela"; telas de dentro de um evento não têm endereço
 * fixo, então apontam para Meus eventos e dizem em `where` onde ficam. `menuRoutes` são os
 * itens do menu (com os parâmetros da rota, ex. `/painel/eventos/:id/inscricoes`) que a
 * seção documenta.
 */
export type HelpSection = SharedHelpSection<HelpGroup, OrganizerArea | null, OgIconName> & {
  menuRoutes?: readonly string[];
  where?: string;
};

export { CATEGORY_BASE, LEAGUE_BASE, TOURNAMENT_BASE } from './help-routes';

export const HELP_GROUPS: { value: HelpGroup; label: string }[] = [
  { value: 'inicio', label: 'Primeiros passos' },
  { value: 'geral', label: 'Geral' },
  { value: 'liga', label: 'Liga' },
  { value: 'torneio', label: 'Torneio' },
  { value: 'categoria', label: 'Categoria' },
];

/** Atalhos de busca mostrados com o campo vazio. */
export const HELP_SUGGESTIONS: readonly string[] = ['inscrição', 'chaveamento', 'placar', 'sorteio', 'saque', 'telão', 'convidar'];

/** Toda a documentação, na ordem do menu. */
export const HELP_SECTIONS: readonly HelpSection[] = [
  ...INICIO_SECTIONS,
  ...GERAL_SECTIONS,
  ...LIGA_SECTIONS,
  ...TORNEIO_SECTIONS,
  ...CATEGORIA_SECTIONS,
];
