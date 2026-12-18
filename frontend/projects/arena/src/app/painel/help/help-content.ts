import type { HelpSection as SharedHelpSection } from '@nexago/help-docs';
import type { ArenaArea } from '../data/arena-roles.model';
import type { PanelIconName } from '../ui/icon.component';
import { ARENA_NAV_GROUP_LABEL, type ArenaNavGroup } from '../ui/panel-nav.model';
import { CONTA_SECTIONS } from './sections/conta.sections';
import { DINHEIRO_SECTIONS } from './sections/dinheiro.sections';
import { INICIO_SECTIONS } from './sections/inicio.sections';
import { OPERACAO_SECTIONS } from './sections/operacao.sections';
import { PUBLICO_SECTIONS } from './sections/publico.sections';
import { VENDAS_SECTIONS } from './sections/vendas.sections';

/** Grupos da documentação: os do menu mais "Primeiros passos". */
export type HelpGroup = 'inicio' | ArenaNavGroup;

export type { HelpTopic } from '@nexago/help-docs';

/** Seção da documentação da arena. `area`: `null` = todos, `'owner'` = só o dono. */
export type HelpSection = SharedHelpSection<HelpGroup, ArenaArea | 'owner' | null, PanelIconName>;

export const HELP_GROUPS: { value: HelpGroup; label: string }[] = [
  { value: 'inicio', label: 'Primeiros passos' },
  { value: 'operacao', label: ARENA_NAV_GROUP_LABEL.operacao },
  { value: 'vendas', label: ARENA_NAV_GROUP_LABEL.vendas },
  { value: 'dinheiro', label: ARENA_NAV_GROUP_LABEL.dinheiro },
  { value: 'publico', label: ARENA_NAV_GROUP_LABEL.publico },
  { value: 'conta', label: ARENA_NAV_GROUP_LABEL.conta },
];

/** Atalhos de busca mostrados com o campo vazio. */
export const HELP_SUGGESTIONS: readonly string[] = ['reserva', 'horário fixo', 'chuva', 'comanda', 'cupom', 'Pix', 'convidar'];

/** Toda a documentação, na ordem do menu. */
export const HELP_SECTIONS: readonly HelpSection[] = [
  ...INICIO_SECTIONS,
  ...OPERACAO_SECTIONS,
  ...VENDAS_SECTIONS,
  ...DINHEIRO_SECTIONS,
  ...PUBLICO_SECTIONS,
  ...CONTA_SECTIONS,
];
