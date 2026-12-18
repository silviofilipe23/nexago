import type { HelpSection as SharedHelpSection } from '@nexago/help-docs';
import type { CenterArea } from '../../domain/roles';
import type { IconName } from '../../ui/icon.component';
import { CENTER_SECTIONS } from './sections/center.sections';
import { COMMERCIAL_SECTIONS } from './sections/commercial.sections';
import { OPERATION_SECTIONS } from './sections/operation.sections';
import { START_SECTIONS } from './sections/start.sections';

export type HelpGroup = 'start' | 'operation' | 'commercial' | 'center';

export type { HelpTopic } from '@nexago/help-docs';

/** Seção da documentação do CT: grupo do menu, área de permissão (`null` = todos) e ícone. */
export type HelpSection = SharedHelpSection<HelpGroup, CenterArea | null, IconName>;

export const HELP_GROUPS: { value: HelpGroup; label: string }[] = [
  { value: 'start', label: 'Primeiros passos' },
  { value: 'operation', label: 'Operação' },
  { value: 'commercial', label: 'Comercial' },
  { value: 'center', label: 'Centro' },
];

/** Atalhos de busca mostrados com o campo vazio. */
export const HELP_SUGGESTIONS: readonly string[] = ['lista de espera', 'chamada', 'Pix', 'trancar', 'contrato', 'repasse', 'convidar'];

/** Toda a documentação, na ordem do menu. */
export const HELP_SECTIONS: readonly HelpSection[] = [...START_SECTIONS, ...OPERATION_SECTIONS, ...COMMERCIAL_SECTIONS, ...CENTER_SECTIONS];
