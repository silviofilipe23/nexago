import { Timestamp, addDoc, collection, deleteField, doc, getDoc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import { getDownloadURL, ref, uploadBytes } from 'firebase/storage';
import { organizerFirestore } from './firestore';
import { organizerStorage } from './storage';
import { generateKeywords } from './search-keywords';
import { KOC_LEGACY_MAX_TEAMS_PER_ROUND, parseKocPhases } from './koc-phase-plan';
import { QUALIFY_BRACKET_FORMAT, qualifyLinksFromRaw, type QualifyLink } from './qualify-link';
import {
  BRACKET_FORMAT_FIRESTORE,
  DEFAULT_KOB_CONFIG,
  DISPUTE_TEAM_SIZE,
  KOC_DEFAULT_QUALIFIERS_PER_ROUND,
  KOC_DEFAULT_ROUND_DURATION_SEC,
  KOC_DEFAULT_TEAMS_PER_COURT,
  SKILL_LEVEL_LABEL,
  type AgeBand,
  type AgeReference,
  type CategoryQualifyDraft,
  type CategoryGender,
  type CategoryDispute,
  type CategoryPrizeDraft,
  type KobDraftConfig,
  type SkillLevel,
  type TournamentBestOf,
  type TournamentBracketSystem,
  type TournamentCategoryDraft,
  type TournamentCreateDraft,
  type TournamentPaymentMode,
  type TournamentVisibility,
  bracketSystemFromRaw,
  categoryGenderComposition,
  defaultCourtsFromCount,
  isTeamDispute,
  suggestCategoryName,
  totalSpots,
  parseTournamentSport,
  sportFirestoreValue,
  profileBestOf,
  autoTechnicalTimeoutAvailable,
  onlinePaymentMethodsOf,
  qualifyRemovalError,
} from './tournament-create.model';

/** Porta fiel de `tournament_create_mapper.dart` (Flutter): monta o doc `tournaments/{id}`
 *  campo a campo IGUAL ao app — qualquer divergência aqui quebra a leitura pelo app/athlete
 *  (que espera exatamente esse schema). `publishTournamentDraft` cobre criar + editar. */

const SHORT_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit' });

function formatDateRange(start: Date, end: Date): string {
  const sameDay = start.getFullYear() === end.getFullYear() && start.getMonth() === end.getMonth() && start.getDate() === end.getDate();
  if (sameDay) return SHORT_DATE.format(start);
  return `${SHORT_DATE.format(start)} – ${SHORT_DATE.format(end)}`;
}

function ageRestrictionToMap(category: TournamentCategoryDraft): Record<string, unknown> {
  const reference = category.ageReference;
  if (category.ageCustomEnabled) {
    const min = category.ageMinYears;
    const max = category.ageMaxYears;
    const mode = min != null && max != null ? 'range' : min != null ? 'min' : max != null ? 'max' : 'none';
    return {
      mode,
      ...(min != null ? { minAge: min } : {}),
      ...(max != null ? { maxAge: max } : {}),
      reference,
      custom: true,
    };
  }
  const band = category.ageBand;
  if (band.startsWith('sub')) return { mode: 'max', maxAge: Number(band.slice(3)), reference };
  if (band.startsWith('plus')) return { mode: 'min', minAge: Number(band.slice(4)), reference };
  return { mode: 'none', reference };
}

export function categoryToMap(category: TournamentCategoryDraft, draft: TournamentCreateDraft): Record<string, unknown> {
  const isTeam = isTeamDispute(category.dispute);
  const composition = categoryGenderComposition(category);
  return {
    id: category.id,
    categoryName: category.name.trim() || suggestCategoryName(category),
    // Equipe "livre" grava mixed para leitores legados exibirem algo coerente;
    // a semântica real (sem restrição) fica em genderMode.
    genderType: isTeam && category.genderFree ? 'mixed' : category.gender,
    disputeType: category.dispute,
    teamSize: DISPUTE_TEAM_SIZE[category.dispute] ?? 2,
    ...(isTeam
      ? {
          genderMode: category.genderFree ? 'free' : 'composition',
          genderComposition: composition,
        }
      : {}),
    ageBand: category.ageBand,
    ageRestriction: ageRestrictionToMap(category),
    level: SKILL_LEVEL_LABEL[category.skillLevel],
    minLevel: category.minSkillLevel ? SKILL_LEVEL_LABEL[category.minSkillLevel] : null,
    maxTeams: category.spots,
    spotsTotal: category.spots,
    spotsLeft: category.spots,
    entryFee: category.priceCents / 100,
    entryFeeCents: category.priceCents,
    useDefaultPrice: category.useDefaultPrice,
    bracketFormat: BRACKET_FORMAT_FIRESTORE[category.bracketSystem],
    teamsPerGroup: category.teamsPerGroup,
    qualifiersPerGroup: category.qualifiersPerGroup,
    // Modo "melhores campanhas": 0 = por grupo. Gravado sempre, para voltar a
    // "por grupo" de fato zerar o que estava no doc.
    overallQualifiers: category.overallQualifiers,
    // Vagas extras: 0 = desligado, gravado sempre pelo mesmo motivo. Com
    // "melhores campanhas" ligado vai 0 — o servidor também deixa aquele vencer.
    extraQualifiers: category.overallQualifiers > 0 ? 0 : category.extraQualifiers,
    // Config do King of the Court — mesmos nomes que `resolveKocConfig` lê no
    // backend. Gravada sempre, para o roundtrip de edição não perder a escolha.
    teamsPerCourt: category.kocTeamsPerCourt,
    roundsPerBracket: category.kocRoundsPerBracket,
    qualifiersPerRound: category.kocQualifiersPerRound,
    roundDurationSec: category.kocRoundDurationSec,
    maxTeamsPerRound: category.kocMaxTeamsPerRound,
    // Repassado sem ser editado aqui: o wizard reescreve o array `categories`
    // inteiro, então não gravar é apagar. O plano é do Sorteio ao Vivo, que o
    // lê antes de a chave existir.
    kocPhases: category.kocPhases,
    ...(category.bracketSystem === 'kingOfBeach' ? { kobConfig: { ...category.kob } } : {}),
    bestOf: category.bestOf,
    finalBestOf5: category.finalBestOf5,
    knockoutBestOf3: category.knockoutBestOf3,
    // Perfil de placar: repassado cru (o wizard ainda não edita); não gravar seria apagar.
    // O `bestOf` do perfil acompanha o da categoria (o organizador pode trocar depois).
    ...(category.scoringProfile ? { scoringProfile: { ...category.scoringProfile, bestOf: profileBestOf(category.bestOf) } } : {}),
    maxRegistrationsPerAthlete: category.maxRegistrationsPerAthlete,
    startsAt: category.startsAt ? Timestamp.fromDate(category.startsAt) : null,
    registrationClosed: false,
    isCompleted: false,
    prizes: category.prizes.map((p) => ({
      position: p.position,
      value: (p.valueCents / 100).toFixed(0),
      valueCents: p.valueCents,
      ...(p.label ? { label: p.label } : {}),
    })),
    uniformType: draft.uniformRequired ? 'top_only' : 'none',
    uniformNameOnShirt: draft.uniformRequired && draft.uniformNameOnShirt,
    uniformNumberOnShirt: draft.uniformRequired && draft.uniformNumberOnShirt,
  };
}

/** Entrada de `categories[]` da categoria de qualify: derivada da principal (mesmo gênero,
 *  disputa, nível, placar…), com limite, taxa e início próprios e sem prêmios. */
function qualifyCategoryToMap(
  main: TournamentCategoryDraft,
  qualify: CategoryQualifyDraft,
  draft: TournamentCreateDraft,
): Record<string, unknown> {
  const mainName = main.name.trim() || suggestCategoryName(main);
  const map = categoryToMap(
    {
      ...main,
      id: qualify.categoryId,
      name: `${mainName} · Qualify`,
      spots: qualify.capacity,
      priceCents: qualify.priceCents,
      useDefaultPrice: false,
      startsAt: qualify.startsAt,
      prizes: [],
      qualify: null,
    },
    draft,
  );
  return { ...map, bracketFormat: QUALIFY_BRACKET_FORMAT };
}

/** `categories[]` do doc: cada categoria com qualify vira duas entradas. A principal grava
 *  `maxTeams` = vagas diretas + promovidas (o servidor sobe o teto a cada promoção). */
function categoriesToMaps(draft: TournamentCreateDraft): Record<string, unknown>[] {
  return draft.categories.flatMap((c) => {
    if (!c.qualify) return [categoryToMap(c, draft)];
    const main = categoryToMap({ ...c, spots: c.spots + c.qualify.promotedCount }, draft);
    return [main, qualifyCategoryToMap(c, c.qualify, draft)];
  });
}

/** Mapa `qualify` do doc, ou `null` para não escrever a chave (torneio sem qualify fica
 *  intocado). Só `mainCategoryId`/`spots`/`directSpots`: `promotedCount`, `withdrawn` e
 *  `promoteAll` são do servidor, e o `setDoc` com `merge` os preserva. Na edição, qualify que
 *  o doc tinha e o rascunho não tem mais é apagado; na criação (`addDoc`) nunca há
 *  `deleteField()`. */
function qualifyLinksToMap(draft: TournamentCreateDraft, isUpdate: boolean): Record<string, unknown> | null {
  const links: Record<string, unknown> = {};
  for (const c of draft.categories) {
    if (!c.qualify) continue;
    links[c.qualify.categoryId] = { mainCategoryId: c.id, spots: c.qualify.spots, directSpots: c.spots };
  }
  if (isUpdate) {
    for (const id of draft.loadedQualifyCategoryIds) {
      if (!(id in links)) links[id] = deleteField();
    }
  }
  return Object.keys(links).length > 0 ? links : null;
}

function resolveListingStatus(publish: boolean, isUpdate: boolean, existingListingStatus: string | null): string {
  if (publish) return 'open';
  const existing = existingListingStatus?.trim().toLowerCase();
  if (isUpdate && existing && existing !== 'draft' && existing !== 'rascunho') return existingListingStatus!.trim();
  return 'draft';
}

export function tournamentDraftToFirestore(params: {
  draft: TournamentCreateDraft;
  managerId: string;
  publish: boolean;
  isUpdate?: boolean;
  existingListingStatus?: string | null;
}): Record<string, unknown> {
  const { draft, managerId, publish, isUpdate = false, existingListingStatus = null } = params;
  const categories = categoriesToMaps(draft);
  const qualifyLinks = qualifyLinksToMap(draft, isUpdate);
  const capacity = totalSpots(draft);
  const startAt = draft.startAt!;
  const endAt = draft.endAt!;
  const listingStatus = resolveListingStatus(publish, isUpdate, existingListingStatus);
  const name = draft.name.trim();

  return {
    name,
    sport: sportFirestoreValue(draft),
    description: draft.description.trim() || null,
    city: draft.city.trim(),
    state: draft.state.trim() || null,
    locationName: draft.locationName.trim(),
    location: draft.locationName.trim(),
    locationAddress: draft.locationAddress.trim() || null,
    arenaId: draft.arenaId,
    startAt: Timestamp.fromDate(startAt),
    endAt: Timestamp.fromDate(endAt),
    firstMatchAt: draft.firstMatchAt ? Timestamp.fromDate(draft.firstMatchAt) : null,
    dateLabel: formatDateRange(startAt, endAt),
    courtsCount: draft.courtsCount,
    courts: defaultCourtsFromCount(draft.courtsCount),
    format: draft.categories.some((c) => c.dispute === 'individual') ? 'individual' : 'dupla',
    capacity,
    ...(isUpdate ? {} : { enrolledCount: 0, collectedCents: 0 }),
    listingStatus,
    status: listingStatus,
    visibility: draft.visibility,
    enrolledTeamsVisible: draft.enrolledTeamsVisible,
    featured: false,
    liveMatchesNow: 0,
    // `managerId` só na CRIAÇÃO. O wizard mandava o uid de quem salvou também na
    // edição, então um gestor/administrador da equipe editando o evento passava
    // a ser o DONO dele — e dono lê o caixa e saca (`tournamentWallets`). As
    // rules passaram a congelar o campo para a equipe (16/09/2026), o que sem
    // esta linha faria toda edição de staff voltar permission-denied. Dono não
    // muda por edição de evento: quem transfere evento é outro fluxo.
    ...(isUpdate ? {} : { managerId }),
    categories,
    ...(qualifyLinks ? { qualify: qualifyLinks } : {}),
    defaultEntryFeeCents: draft.defaultPriceCents,
    registrationOpensAt: draft.registrationOpensAt ? Timestamp.fromDate(draft.registrationOpensAt) : null,
    registrationClosesAt: draft.registrationClosesAt ? Timestamp.fromDate(draft.registrationClosesAt) : null,
    paymentMode: draft.paymentMode,
    // Lista explícita sempre (só vale com `appPixCard`): guardada mesmo no direto, para a escolha
    // voltar se o organizador trocar de novo para o app.
    onlinePaymentMethods: onlinePaymentMethodsOf(draft.onlinePaymentMethods),
    organizerPix:
      draft.paymentMode === 'directWithOrganizer'
        ? {
            key: draft.organizerPixKey.trim(),
            keyType: draft.organizerPixKeyType.trim(),
            recipientName: draft.organizerPixRecipientName.trim(),
            city: draft.organizerPixCity.trim(),
          }
        : null,
    waitlistEnabled: draft.waitlistEnabled,
    registrationHoldEnabled: draft.registrationHoldEnabled,
    registrationHoldMinutes: draft.registrationHoldMinutes,
    inviteConfirmEnabled: draft.inviteConfirmEnabled,
    requireFormedPair: draft.requireFormedPair,
    cashPrizesEnabled: draft.cashPrizesEnabled,
    regulationsText: draft.regulationNotes.trim() || null,
    uniformRequired: draft.uniformRequired,
    uniformNumberOnShirt: draft.uniformRequired && draft.uniformNumberOnShirt,
    uniformNameOnShirt: draft.uniformRequired && draft.uniformNameOnShirt,
    rankingEnabled: draft.rankingEnabled,
    rankingTableId: draft.rankingEnabled ? draft.rankingTableId : null,
    autoTechnicalTimeout: autoTechnicalTimeoutAvailable(draft) && draft.autoTechnicalTimeout,
    keywords: generateKeywords([name, draft.locationName, draft.city, draft.description, ...draft.categories.map((c) => c.name)]),
    updatedAt: serverTimestamp(),
    ...(isUpdate ? {} : { createdAt: serverTimestamp() }),
  };
}

// ── fromFirestore (edição) — espelha os parses tolerantes do app ─────────────

function str(v: unknown): string {
  return typeof v === 'string' ? v : '';
}

function num(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

/** Inteiro > 0, senão 0. */
function positiveIntOrZero(v: unknown): number {
  return typeof v === 'number' && Number.isInteger(v) && v > 0 ? v : 0;
}

function ts(v: unknown): Date | null {
  const t = v as { toDate?: () => Date } | undefined;
  return typeof t?.toDate === 'function' ? t.toDate() : null;
}

function parseGender(raw: unknown): CategoryGender {
  const v = str(raw).toLowerCase();
  if (v === 'female' || v === 'fem' || v === 'feminino') return 'female';
  if (v === 'mixed' || v === 'misto') return 'mixed';
  return 'male';
}

function parseDispute(raw: unknown, teamSize: number | null): CategoryDispute {
  if (raw === 'individual' || raw === 'team' || raw === 'trio' || raw === 'quarteto' || raw === 'quinteto') return raw;
  // Doc com teamSize mas sem disputeType conhecido (escrito por outra superfície).
  // `teamSize: 1` explícito é individual no servidor — carregar como dupla regravaria 2.
  if (teamSize === 1) return 'individual';
  if (teamSize === 3) return 'trio';
  if (teamSize === 4) return 'quarteto';
  if (teamSize === 5) return 'quinteto';
  return 'dupla';
}

function parseAgeBand(raw: unknown): AgeBand {
  const bands: AgeBand[] = ['open', 'sub13', 'sub15', 'sub17', 'sub19', 'sub21', 'sub23', 'plus30', 'plus35', 'plus40', 'plus45', 'plus50', 'plus55', 'plus60'];
  return bands.includes(raw as AgeBand) ? (raw as AgeBand) : 'open';
}

function parseSkillLevel(raw: unknown): SkillLevel {
  const v = str(raw);
  const exact: SkillLevel[] = [
    'beginner',
    'intermediate',
    'open',
    'iniciante1',
    'iniciante2',
    'intermediario1',
    'intermediario2',
    'avancado1',
    'avancado2',
  ];
  if (exact.includes(v as SkillLevel)) return v as SkillLevel;
  const map: Record<string, SkillLevel> = {
    'iniciante': 'beginner',
    'intermediário': 'intermediate',
    'intermediario': 'intermediate',
    'iniciante 1': 'iniciante1',
    'iniciante 2': 'iniciante2',
    'intermediário 1': 'intermediario1',
    'intermediario 1': 'intermediario1',
    'intermediário 2': 'intermediario2',
    'intermediario 2': 'intermediario2',
    'avançado 1': 'avancado1',
    'avancado 1': 'avancado1',
    'avançado 2': 'avancado2',
    'avancado 2': 'avancado2',
  };
  return map[v.toLowerCase()] ?? 'open';
}

/** `minLevel` ausente/vazio (categoria antiga, sem piso) → `null`; caindo em `parseSkillLevel`
 *  pra aceitar código ou label, igual ao `level`. */
function parseMinSkillLevel(raw: unknown): SkillLevel | null {
  const v = str(raw);
  if (!v) return null;
  return parseSkillLevel(raw);
}

function parseBestOf(raw: unknown): TournamentBestOf {
  return raw === 'singleSet' || raw === 'bestOf5' ? raw : 'bestOf3';
}

function parsePrizes(raw: unknown): CategoryPrizeDraft[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((x): x is Record<string, unknown> => x != null && typeof x === 'object')
    .map((map) => {
      const rawValue = map['value'];
      const valueReais = typeof rawValue === 'number' ? rawValue : Number(rawValue ?? 0) || 0;
      const valueCents = num(map['valueCents']) ?? Math.round(valueReais * 100);
      return { position: str(map['position']), valueCents, ...(map['label'] ? { label: str(map['label']) } : {}) };
    });
}

function ageRestrictionInt(raw: unknown, key: string): number | null {
  if (!raw || typeof raw !== 'object') return null;
  return num((raw as Record<string, unknown>)[key]);
}

function parseAgeReference(raw: unknown): AgeReference {
  const ref = raw && typeof raw === 'object' ? (raw as Record<string, unknown>)['reference'] : null;
  return ref === 'yearEnd' || ref === 'registration' ? ref : 'tournamentStart';
}

/** Campo ausente ou inválido cai no padrão; `qualifiers: 0` é escolha válida (sem segunda fase). */
function parseKobConfig(raw: unknown): KobDraftConfig {
  const map = raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {};
  return {
    groupCount: num(map['groupCount']) ?? DEFAULT_KOB_CONFIG.groupCount,
    groupSize: num(map['groupSize']) ?? DEFAULT_KOB_CONFIG.groupSize,
    qualifiers: num(map['qualifiers']) ?? DEFAULT_KOB_CONFIG.qualifiers,
    pointsPerWin: num(map['pointsPerWin']) ?? DEFAULT_KOB_CONFIG.pointsPerWin,
  };
}

export function categoryFromMap(map: Record<string, unknown>): TournamentCategoryDraft | null {
  const id = str(map['id']);
  if (!id) return null;
  const entryFeeCents = num(map['entryFeeCents']) ?? Math.round((num(map['entryFee']) ?? 0) * 100);
  const bracketRaw = str(map['bracketFormat']);
  const dispute = parseDispute(map['disputeType'] ?? map['dispute'], num(map['teamSize']));
  const teamSize = DISPUTE_TEAM_SIZE[dispute] ?? 2;
  const gender = parseGender(map['genderType'] ?? map['gender']);
  const genderFree = isTeamDispute(dispute) && str(map['genderMode']) === 'free';
  const compRaw = map['genderComposition'];
  const comp = compRaw && typeof compRaw === 'object' ? (compRaw as Record<string, unknown>) : null;
  // Composição gravada vence; sem ela, deriva do gênero (misto rebalanceia 50/50).
  const fallbackMen = gender === 'male' ? teamSize : gender === 'female' ? 0 : Math.max(1, Math.floor(teamSize / 2));
  const menCount = num(comp?.['men']) ?? fallbackMen;
  const womenCount = num(comp?.['women']) ?? teamSize - menCount;
  return {
    id,
    name: str(map['categoryName']) || str(map['name']),
    gender,
    dispute,
    genderFree,
    menCount,
    womenCount,
    ageBand: parseAgeBand(map['ageBand']),
    skillLevel: parseSkillLevel(map['level']),
    minSkillLevel: parseMinSkillLevel(map['minLevel']),
    ageReference: parseAgeReference(map['ageRestriction']),
    ageCustomEnabled: !!(map['ageRestriction'] && typeof map['ageRestriction'] === 'object' && (map['ageRestriction'] as Record<string, unknown>)['custom'] === true),
    ageMinYears: ageRestrictionInt(map['ageRestriction'], 'minAge'),
    ageMaxYears: ageRestrictionInt(map['ageRestriction'], 'maxAge'),
    spots: num(map['maxTeams']) ?? num(map['spotsTotal']) ?? 16,
    useDefaultPrice: map['useDefaultPrice'] !== false,
    priceCents: entryFeeCents,
    bracketSystem: (bracketRaw ? bracketSystemFromRaw(bracketRaw) : null) ?? 'groupsThenKnockout',
    teamsPerGroup: num(map['teamsPerGroup']) ?? 4,
    qualifiersPerGroup: num(map['qualifiersPerGroup']) ?? 2,
    overallQualifiers: Math.max(0, Math.floor(num(map['overallQualifiers']) ?? 0)),
    // Mesma tolerância do servidor: só inteiro positivo liga o modo.
    extraQualifiers: positiveIntOrZero(map['extraQualifiers']),
    kocTeamsPerCourt: num(map['teamsPerCourt']) ?? KOC_DEFAULT_TEAMS_PER_COURT,
    kocRoundsPerBracket: num(map['roundsPerBracket']) ?? 1,
    kocQualifiersPerRound: num(map['qualifiersPerRound']) ?? KOC_DEFAULT_QUALIFIERS_PER_ROUND,
    kocRoundDurationSec: num(map['roundDurationSec']) ?? KOC_DEFAULT_ROUND_DURATION_SEC,
    // As duas grafias, como o repositório do painel e os dois leitores do
    // backend: o wizard grava `maxTeamsPerRound` e `saveKocPhasePlan` (tela de
    // gerar chave) grava `kocMaxTeamsPerRound`. Lendo só a sem prefixo, um teto
    // subido na tela de gerar chave voltava como 5 aqui — e a próxima edição de
    // qualquer outro campo da categoria regravava 5 por cima da escolha.
    kocMaxTeamsPerRound:
      num(map['kocMaxTeamsPerRound']) ?? num(map['maxTeamsPerRound']) ?? KOC_LEGACY_MAX_TEAMS_PER_ROUND,
    kocPhases: parseKocPhases(map['kocPhases']),
    kob: parseKobConfig(map['kobConfig']),
    bestOf: parseBestOf(map['bestOf']),
    finalBestOf5: map['finalBestOf5'] === true,
    knockoutBestOf3: map['knockoutBestOf3'] === true,
    maxRegistrationsPerAthlete: num(map['maxRegistrationsPerAthlete']) ?? 2,
    prizes: parsePrizes(map['prizes']),
    startsAt: ts(map['startsAt']),
    scoringProfile: scoringProfileRawOf(map['scoringProfile']),
    qualify: null,
  };
}

/** Chave publicada (ou encerrada): no qualify trava vagas e limite; em qualquer categoria, a
 *  remoção pelo wizard (os jogos e as inscrições ficariam sem categoria). */
function bracketPublished(categoryOps: unknown, categoryId: string): boolean {
  if (!categoryOps || typeof categoryOps !== 'object') return false;
  const entry = (categoryOps as Record<string, unknown>)[categoryId];
  if (!entry || typeof entry !== 'object') return false;
  const status = (entry as Record<string, unknown>)['bracketStatus'];
  return status === 'published' || status === 'completed';
}

/** Lê `categories[]` dobrando cada categoria de qualify (vínculo válido em `data.qualify`) na
 *  sua principal. Vagas da principal no rascunho = `maxTeams` − promovidas. Uma entrada com
 *  `qualify_knockout` sem vínculo válido segue como categoria comum, como antes. */
function categoriesFromDoc(data: Record<string, unknown>): { categories: TournamentCategoryDraft[]; qualifyIds: string[]; protectedQualifyIds: string[] } {
  const raw = data['categories'];
  const all = Array.isArray(raw)
    ? raw
        .filter((x): x is Record<string, unknown> => x != null && typeof x === 'object')
        .map(categoryFromMap)
        .filter((c): c is TournamentCategoryDraft => c != null)
    : [];

  // `qualifyLinksFromRaw` já deixa um vínculo por principal (o mesmo que o servidor escolhe).
  const linkByMain = new Map<string, QualifyLink>(
    qualifyLinksFromRaw(data['qualify'], all.map((c) => c.id)).map((link) => [link.mainCategoryId, link]),
  );
  const qualifyIds = [...linkByMain.values()].map((l) => l.qualifyCategoryId);
  const byId = new Map(all.map((c) => [c.id, c]));

  const categories = all
    .filter((c) => !qualifyIds.includes(c.id))
    .map((c) => {
      const link = linkByMain.get(c.id);
      const qualifyCategory = link ? byId.get(link.qualifyCategoryId) : undefined;
      if (!link || !qualifyCategory) return c;
      return {
        ...c,
        spots: Math.max(0, c.spots - link.promotedCount),
        qualify: {
          categoryId: link.qualifyCategoryId,
          spots: link.spots,
          capacity: qualifyCategory.spots,
          priceCents: qualifyCategory.priceCents,
          startsAt: qualifyCategory.startsAt,
          promotedCount: link.promotedCount,
          locked: bracketPublished(data['categoryOps'], link.qualifyCategoryId),
        },
      };
    });
  const protectedQualifyIds = categories
    .map((c) => c.qualify)
    .filter((q): q is CategoryQualifyDraft => q != null && (q.locked || q.promotedCount > 0))
    .map((q) => q.categoryId);
  return { categories, qualifyIds, protectedQualifyIds };
}

/** Perfil de placar cru da categoria (objeto) ou `null`. */
function scoringProfileRawOf(raw: unknown): Record<string, unknown> | null {
  return raw && typeof raw === 'object' && !Array.isArray(raw) ? { ...(raw as Record<string, unknown>) } : null;
}

export interface TournamentDraftLoad {
  draft: TournamentCreateDraft;
  existingListingStatus: string | null;
  /** Categorias com chave publicada ou encerrada: não saem do torneio pelo wizard. */
  bracketCategoryIds: string[];
}

export function tournamentDraftFromFirestore(data: Record<string, unknown>, id: string): TournamentDraftLoad {
  const { categories, qualifyIds, protectedQualifyIds } = categoriesFromDoc(data);

  const pix = (data['organizerPix'] ?? {}) as Record<string, unknown>;

  const draft: TournamentCreateDraft = {
    tournamentId: id,
    ...parseTournamentSport(data['sport']),
    name: str(data['name']),
    coverImageUrl: str(data['coverUrl']) || str(data['imageUrl']) || null,
    description: str(data['description']),
    arenaId: str(data['arenaId']) || null,
    locationName: str(data['locationName']) || str(data['location']),
    locationAddress: str(data['locationAddress']),
    city: str(data['city']),
    state: str(data['state']),
    startAt: ts(data['startAt']),
    endAt: ts(data['endAt']),
    firstMatchAt: ts(data['firstMatchAt']),
    courtsCount: num(data['courtsCount']) ?? 4,
    categories,
    defaultPriceCents: num(data['defaultEntryFeeCents']) ?? 18000,
    registrationOpensAt: ts(data['registrationOpensAt']),
    registrationClosesAt: ts(data['registrationClosesAt']),
    paymentMode: (data['paymentMode'] === 'directWithOrganizer' ? 'directWithOrganizer' : 'appPixCard') as TournamentPaymentMode,
    // Torneio do acervo (sem o campo) aceita as duas — mesma leitura das callables de cobrança.
    onlinePaymentMethods: onlinePaymentMethodsOf(data['onlinePaymentMethods']),
    organizerPixKey: str(pix['key']),
    organizerPixKeyType: str(pix['keyType']),
    organizerPixRecipientName: str(pix['recipientName']),
    organizerPixCity: str(pix['city']),
    waitlistEnabled: data['waitlistEnabled'] !== false,
    // Torneio sem os campos vale o padrão ligado de 30 min — mesma leitura da
    // Cloud Function, para o wizard não mostrar um prazo que o servidor ignora.
    registrationHoldEnabled: data['registrationHoldEnabled'] !== false,
    registrationHoldMinutes: num(data['registrationHoldMinutes']) ?? 30,
    inviteConfirmEnabled: data['inviteConfirmEnabled'] === true,
    requireFormedPair: data['requireFormedPair'] === true,
    cashPrizesEnabled: data['cashPrizesEnabled'] !== false,
    regulationNotes: str(data['regulationsText']),
    uniformRequired: data['uniformRequired'] !== false,
    uniformNumberOnShirt: data['uniformNumberOnShirt'] !== false,
    uniformNameOnShirt: data['uniformNameOnShirt'] !== false,
    rankingEnabled: data['rankingEnabled'] !== false,
    rankingTableId: str(data['rankingTableId']) || 'nexago_standalone',
    autoTechnicalTimeout: data['autoTechnicalTimeout'] === true,
    visibility: (data['visibility'] === 'linkOnly' ? 'linkOnly' : 'publicListing') as TournamentVisibility,
    // Ausente = VISÍVEL: a lista já existia antes da flag, e torneio antigo não pode perdê-la.
    enrolledTeamsVisible: data['enrolledTeamsVisible'] !== false,
    loadedQualifyCategoryIds: qualifyIds,
    protectedQualifyCategoryIds: protectedQualifyIds,
  };

  const listingStatus = str(data['listingStatus']) || str(data['status']) || null;
  const bracketCategoryIds = categories.filter((c) => bracketPublished(data['categoryOps'], c.id)).map((c) => c.id);
  return { draft, existingListingStatus: listingStatus, bracketCategoryIds };
}

// ── Persistência ──────────────────────────────────────────────────────────────

export async function loadTournamentDraft(tournamentId: string): Promise<TournamentDraftLoad | null> {
  const db = organizerFirestore();
  const snap = await getDoc(doc(db, 'tournaments', tournamentId));
  if (!snap.exists()) return null;
  return tournamentDraftFromFirestore(snap.data() as Record<string, unknown>, snap.id);
}

/** Capa do torneio — mesmo caminho/fluxo do app (`uploadCover` em
 *  `organizer_tournaments_repository.dart`): Storage `tournaments/{id}/cover.jpg`. As regras
 *  do Storage validam `managerId` no doc do Firestore, então o doc PRECISA existir antes do
 *  upload — por isso o upload roda depois da gravação, e o doc é atualizado com
 *  `coverUrl`/`imageUrl` (os dois campos, como o app grava). */
export async function uploadTournamentCover(tournamentId: string, file: Blob): Promise<string> {
  const storage = organizerStorage();
  const coverRef = ref(storage, `tournaments/${tournamentId}/cover.jpg`);
  await uploadBytes(coverRef, file, { contentType: file.type || 'image/jpeg' });
  return getDownloadURL(coverRef);
}

/** Cria (addDoc) ou atualiza (setDoc merge) o torneio; com `coverFile`, sobe a capa depois da
 *  gravação e atualiza `coverUrl`/`imageUrl` (fluxo idêntico ao `saveTournamentDraft` do app).
 *  Retorna o id. */
export async function publishTournamentDraft(params: {
  draft: TournamentCreateDraft;
  managerId: string;
  publish: boolean;
  existingListingStatus?: string | null;
  coverFile?: Blob | null;
}): Promise<string> {
  // Também no "salvar rascunho", que não passa pela validação de publicar.
  const removalError = qualifyRemovalError(params.draft);
  if (removalError) throw new Error(removalError);
  const db = organizerFirestore();
  const isUpdate = !!params.draft.tournamentId;
  const data = tournamentDraftToFirestore({
    draft: params.draft,
    managerId: params.managerId,
    publish: params.publish,
    isUpdate,
    existingListingStatus: params.existingListingStatus ?? null,
  });

  let tournamentId: string;
  if (isUpdate) {
    tournamentId = params.draft.tournamentId!;
    await setDoc(doc(db, 'tournaments', tournamentId), data, { merge: true });
  } else {
    const created = await addDoc(collection(db, 'tournaments'), data);
    tournamentId = created.id;
  }

  if (params.coverFile) {
    const coverUrl = await uploadTournamentCover(tournamentId, params.coverFile);
    await updateDoc(doc(db, 'tournaments', tournamentId), {
      coverUrl,
      imageUrl: coverUrl,
      updatedAt: serverTimestamp(),
    });
  }

  return tournamentId;
}
