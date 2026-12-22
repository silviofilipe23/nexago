export {
  DOUBLES_ROTATION_SIZES,
  doublesRotation,
  gamesPerAthlete,
  kobGroupSizes,
  kobSerpentineGroups,
} from './rotation';
export type { DoublesGame, KobGroup } from './rotation';

export {
  compareAcrossGroups,
  kobDivergence,
  kobQualifiers,
  kobTiedClusters,
  rankKobGroup,
  tallyKobGroup,
} from './standings';
export type { KobDivergence, KobGame, KobGroupTable, KobRow } from './standings';

export { kobSideText, kobSlotText, kobWords } from './words';
export type { KobWordGender, KobWords } from './words';

export {
  isKingOfBeachMatchType,
  kobGroupLabel,
  kobPhaseLabel,
  kobPosterLabel,
  kobPhaseOrder,
  kobRoundLabel,
  kobSideIds,
  kobSideOfAthlete,
  kobSlotLabel,
  kobStateFrom,
} from './match-state';
export type { KobMatchState } from './match-state';

export {
  DEFAULT_KOB_CONFIG,
  KING_OF_BEACH_FORMAT,
  isKingOfBeachFormat,
  kobCategoryOpsFrom,
  kobConfigFromRaw,
} from './category';
export type { KobBuiltStage, KobCategoryOps, KobFinalSnapshot, KobGroupRoster } from './category';

export {
  KOB_FINALIST_COUNT,
  KOB_MAX_LATER_STAGES,
  kobDecisiveStage,
  kobLaterStages,
  kobStageName,
  kobStageQualifiers,
  kobStageTitle,
  kobStagesIssue,
} from './plan';
export type { KobConfig, KobScoring, KobStagePlan } from './plan';

export { buildKobPhasesView, kobGameOf, kobGroupsFromMatches } from './phases';
export type {
  KobFinalView,
  KobGroupView,
  KobPhaseMatch,
  KobPhasesInput,
  KobPhasesView,
  KobPodium,
  KobRoundView,
  KobStageView,
  KobStandingRow,
} from './phases';
