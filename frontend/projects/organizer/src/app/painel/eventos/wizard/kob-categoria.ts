import { kobSpots } from '../../data/kob-plan-summary';
import {
  KOB_MAX_GROUP_SIZE,
  KOB_MIN_GROUP_SIZE,
  QUALIFY_ELIGIBLE_SYSTEMS,
  kobConfigError,
  kobTitle,
  normalizeCategoryComposition,
  withBracketSystem,
  type CategoryGender,
  type KobDraftConfig,
  type TournamentBracketSystem,
  type TournamentCategoryDraft,
} from '../../data/tournament-create.model';

/** Regras do construtor de categoria para o Rei/Rainha da Praia: troca de formato, seletores e
 *  o que fica travado depois que a categoria foi salva. Só funções puras. */

export interface KobRange {
  min: number;
  max: number;
}

/** Faixas dos seletores. */
export const KOB_CONFIG_RANGE: Readonly<Record<'groupCount' | 'groupSize' | 'pointsPerWin', KobRange>> = {
  groupCount: { min: 1, max: 16 },
  groupSize: { min: KOB_MIN_GROUP_SIZE, max: KOB_MAX_GROUP_SIZE },
  pointsPerWin: { min: 1, max: 5 },
};

/** Mesmo teto do seletor de vagas dos outros formatos. */
const MAX_SPOTS_OTHER_FORMATS = 64;

export interface KobQualifierChoice {
  value: number;
  label: string;
  disabled: boolean;
}

export type KobConfigField = keyof KobDraftConfig;

function clamp(value: number, { min, max }: KobRange): number {
  return Math.min(Math.max(value, min), max);
}

/** Nome sugerido que voltou gravado do banco volta a ser sugestão; o digitado fica. */
function withoutSuggestedKobName(category: TournamentCategoryDraft): string {
  const name = category.name.trim();
  return name === kobTitle('male') || name === kobTitle('female') ? '' : category.name;
}

function enterKob(category: TournamentCategoryDraft): TournamentCategoryDraft {
  return {
    ...withBracketSystem(category, 'kingOfBeach'),
    gender: category.gender === 'mixed' ? 'female' : category.gender,
    spots: kobSpots(category.kob),
    qualify: null,
    // O servidor usa o mesmo placar em todos os jogos do formato, da classificatória à final.
    knockoutBestOf3: false,
    finalBestOf5: false,
  };
}

function leaveKob(category: TournamentCategoryDraft, system: TournamentBracketSystem): TournamentCategoryDraft {
  const evenSpots = category.spots + (category.spots % 2);
  return {
    ...withBracketSystem(category, system),
    dispute: 'dupla',
    name: withoutSuggestedKobName(category),
    spots: Math.min(evenSpots, MAX_SPOTS_OTHER_FORMATS),
  };
}

/** Escolha do formato no construtor, com tudo que muda junto. */
export function selectBracketSystem(category: TournamentCategoryDraft, system: TournamentBracketSystem): TournamentCategoryDraft {
  if (category.bracketSystem === system) return category;
  if (system === 'kingOfBeach') return enterKob(category);
  const next = category.bracketSystem === 'kingOfBeach' ? leaveKob(category, system) : withBracketSystem(category, system);
  return QUALIFY_ELIGIBLE_SYSTEMS.includes(system) ? next : { ...next, qualify: null };
}

/** Troca de gênero; no Rei/Rainha o nome sugerido acompanha. */
export function withCategoryGender(category: TournamentCategoryDraft, gender: CategoryGender): TournamentCategoryDraft {
  const name = category.bracketSystem === 'kingOfBeach' ? withoutSuggestedKobName(category) : category.name;
  return normalizeCategoryComposition({ ...category, name, gender, genderFree: false });
}

/** Classificados que cabem no total: abaixo dele, de 4 a 8, ou nenhum com um grupo só. */
function fitQualifiers(config: KobDraftConfig): number {
  const total = kobSpots(config);
  const wanted = config.groupCount > 1 && config.qualifiers === 0 ? KOB_MIN_GROUP_SIZE : config.qualifiers;
  const fitted = wanted >= total ? Math.min(KOB_MAX_GROUP_SIZE, total - 1) : wanted;
  return fitted < KOB_MIN_GROUP_SIZE ? 0 : fitted;
}

function clampPatch(patch: Partial<KobDraftConfig>): Partial<KobDraftConfig> {
  return {
    ...patch,
    ...(patch.groupCount != null ? { groupCount: clamp(patch.groupCount, KOB_CONFIG_RANGE.groupCount) } : {}),
    ...(patch.groupSize != null ? { groupSize: clamp(patch.groupSize, KOB_CONFIG_RANGE.groupSize) } : {}),
    ...(patch.pointsPerWin != null ? { pointsPerWin: clamp(patch.pointsPerWin, KOB_CONFIG_RANGE.pointsPerWin) } : {}),
  };
}

/** Edição da config. As vagas só são refeitas quando a conta delas muda: a categoria pode ter
 *  ganhado vaga extra depois de lotada, e mexer nos pontos não pode apagá-la. */
export function withKobConfig(category: TournamentCategoryDraft, patch: Partial<KobDraftConfig>): TournamentCategoryDraft {
  const merged = { ...category.kob, ...clampPatch(patch) };
  const kob = { ...merged, qualifiers: fitQualifiers(merged) };
  const sameSpots = kobSpots(kob) === kobSpots(category.kob);
  return { ...category, kob, spots: sameSpots ? category.spots : kobSpots(kob) };
}

export function kobQualifierChoices(config: KobDraftConfig): KobQualifierChoice[] {
  const total = kobSpots(config);
  const sizes = Array.from({ length: KOB_MAX_GROUP_SIZE - KOB_MIN_GROUP_SIZE + 1 }, (_, i) => KOB_MIN_GROUP_SIZE + i);
  const choices = sizes.map((value) => ({ value, label: String(value), disabled: value >= total }));
  return config.groupCount === 1 ? [{ value: 0, label: 'Sem segunda fase', disabled: false }, ...choices] : choices;
}

export function kobQualifierHint(config: KobDraftConfig): string {
  if (kobSpots(config) <= KOB_MIN_GROUP_SIZE) return 'Um grupo de 4 não tem segunda fase: precisa sobrar alguém fora do corte.';
  if (config.groupCount === 1) return 'Com um grupo só, a segunda fase é opcional.';
  return 'Formam um grupo novo e jogam o rodízio de novo.';
}

/** Campo a que a mensagem de `kobConfigError` se refere, na mesma ordem de checagem dela. */
export function kobConfigErrorField(config: KobDraftConfig): KobConfigField | null {
  if (!kobConfigError(config)) return null;
  const isInteger = (field: KobConfigField): boolean => Number.isInteger(config[field]);
  if (!isInteger('groupCount') || config.groupCount < 1) return 'groupCount';
  if (!isInteger('groupSize') || config.groupSize < KOB_MIN_GROUP_SIZE || config.groupSize > KOB_MAX_GROUP_SIZE) return 'groupSize';
  if (!isInteger('pointsPerWin') || config.pointsPerWin < 1) return 'pointsPerWin';
  return 'qualifiers';
}

/** Categoria já gravada no torneio não entra nem sai do Rei/Rainha. `savedSystem` é o formato no
 *  banco; `undefined` = categoria ainda não gravada. */
export function isBracketSwitchLocked(savedSystem: TournamentBracketSystem | undefined, target: TournamentBracketSystem): boolean {
  if (savedSystem === undefined || savedSystem === target) return false;
  return savedSystem === 'kingOfBeach' || target === 'kingOfBeach';
}

/** "12 (3 × 4)"; com vaga extra criada depois de lotar, "13 (3 × 4 + 1 extra)". */
export function kobSpotsLabel(category: TournamentCategoryDraft): string {
  const { groupCount, groupSize } = category.kob;
  const extra = category.spots - kobSpots(category.kob);
  if (extra < 0) return String(category.spots);
  const extraLabel = extra > 0 ? ` + ${extra} extra${extra > 1 ? 's' : ''}` : '';
  return `${category.spots} (${groupCount} × ${groupSize}${extraLabel})`;
}
