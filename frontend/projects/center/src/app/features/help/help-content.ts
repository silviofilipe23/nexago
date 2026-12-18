import type { CenterArea } from '../../domain/roles';
import type { IconName } from '../../ui/icon.component';
import { CENTER_SECTIONS } from './sections/center.sections';
import { COMMERCIAL_SECTIONS } from './sections/commercial.sections';
import { OPERATION_SECTIONS } from './sections/operation.sections';
import { START_SECTIONS } from './sections/start.sections';

export type HelpGroup = 'start' | 'operation' | 'commercial' | 'center';

export interface HelpTopic {
  id: string;
  title: string;
  body: string;
  steps?: readonly string[];
}

export interface HelpSection {
  id: string;
  group: HelpGroup;
  title: string;
  icon: IconName;
  /** Área do painel que a seção descreve; `null` = vale para todos (primeiros passos etc.). */
  area: CenterArea | null;
  /** Caminho depois de `/centro/:centerId/` para o botão "Abrir tela". */
  path?: string;
  /** Quem acessa, em texto para o leitor. */
  roles: string;
  summary: string;
  /** Sinônimos que o usuário pode digitar e não aparecem no texto. */
  keywords?: readonly string[];
  topics: readonly HelpTopic[];
}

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
