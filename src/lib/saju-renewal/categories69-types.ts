// [도완녀 PDF 파이프라인 — build-report-json.ts 전용] `/saju/v3/categories69`
// 응답(saju_engine category69.py run_all69())을 TypeScript로 옮긴 타입 선언.
//
// [출처] saju_engine_deploy/saju_engine_v3.3_최종납품/saju_engine/category69.py를
// 직접 읽어 각 c_* 함수의 실제 반환 구조를 그대로 타입화했다(추정이 아님).
// run_all69()은 {코드: {name, data, basis}} 또는 오류 시 {name, error}를 반환하므로,
// 모든 항목은 data가 없을 수 있다는 전제로 optional 처리한다(엔진 쪽 런타임 오류가
// 있어도 build-report-json.ts가 안전하게 그 필드만 건너뛸 수 있도록).
//
// [이 파일이 다루는 범위] report.schema.json 필드 매핑에 실제로 쓰이는 코드만
// 타입화했다(69종 전체를 다 쓰지 않음 — 쓰지 않는 코드는 unknown으로 남겨도
// 무방하므로 CategoryItemGeneric으로 폴백).

export interface CategoryItemGeneric {
  name?: string;
  data?: Record<string, unknown>;
  basis?: string[];
  error?: string;
}

/** F07: 투자 성향 분석 — wealth.jeongjae_count/pyeonjae_count/invest_aggressiveness */
export interface CategoryF07Data {
  jeongjae: number;
  pyeonjae: number;
  aggressive_ratio: number; // 0~100
  verdict: string;
}

/** F06: 부동산 매매 타이밍 — wealth.realestate_years */
export interface CategoryF06Data {
  earth_score: number;
  wealth_years: number[];
  verdict: string;
}

/** F03: 맞는 사업 아이템 — career.base_industries / supplement_industries */
export interface CategoryF03Data {
  core_industries: string[];
  support_industries: string[];
  verdict: string;
}

/** F04: 창업 vs 직장 — career.path_type 판정 재료 */
export interface CategoryF04Data {
  officer_count: number;
  verdict: string; // "창업형 — ..." | "직장형 — ..." | "혼합형 — ..."
}

/** F05: 이직 타이밍 — career.move_years 후보 */
export interface CategoryF05Data {
  officer_years: number[];
  verdict: string;
}

/** F08: 결혼 적령기 — love.highlight_years */
export interface CategoryF08Data {
  spouse_god_years: number[];
  verdict: string;
}

/** A01: 평생 총운(get_life_total) — daymaster.keywords 재료(strengths 상위 3개) */
export interface CategoryLifeTotalData {
  category: string;
  headline: string;
  core_nature: string;
  personality: string;
  strengths: string[];
  weaknesses: string[];
  five_elements: Record<string, number>;
  life_theme: string;
  summary: string;
}

/** B03: 대운별 직업 포커스 — daeun[].theme의 실제 엔진 소스(예: "승진·명예기").
 * report.schema.json의 daeun.theme 설명("예: 승진 · 명예기")과 정확히 일치함을
 * c_B03 verdict 값 전수조사로 확인(2026-12). */
export interface DayunThemeRow {
  age: string; // "38~47세" 형식, 대운 진입 전이면 "{나이}세 이전"
  note?: string; // 대운 진입 전 행에만 존재
  gan_zhi_kr?: string;
  group?: string;
  verdict?: string; // 예: "승진·명예기", "자격·학문기", "실무·사업기" 등
}
export interface CategoryB03Data {
  per_dayun: DayunThemeRow[];
}

/** A03/F01: 평생 재물운(get_life_wealth) — wealth.structure */
export interface CategoryLifeWealthData {
  category: string;
  verdict: string;
  structure: string;
  message: string;
  asset_style: string;
  peak_period: string;
}

/** A04/F02: 평생 직업·명예운(get_life_career) — career.work_style */
export interface CategoryLifeCareerData {
  category: string;
  structure: string;
  message: string;
  recommended_jobs: string[];
  work_style: string; // 단일 문자열(쉼표 없이 한 구절) — work_style[] 배열에는 [이 값]으로 담는다
  growth_path: string;
}

/** A06: 평생 배우자·결혼운(get_life_love) — love.spouse 카드 재료 */
export interface CategoryLifeLoveData {
  category: string;
  spouse_god: string;
  style: string;
  message: string;
  marriage_timing: string;
  advice: string;
}

/** A05/G01: 평생 건강운(get_life_health) — health.foods/routines 재료 */
export interface CategoryLifeHealthData {
  category: string;
  core_organs: string[];
  lifetime_warnings: string[];
  advice_food: string[];
  lifestyle: string;
}

/** A07: 평생 자녀운 — family.children 카드 재료 */
export interface CategoryA07Data {
  child_god_count: number;
  verdict: string;
  fertile_years: number[];
}

/** A08: 평생 부모·형제운 — family.parents / family.siblings 카드 재료 */
export interface CategoryA08Data {
  parent_god_count: number;
  sibling_god_count: number;
  parent_verdict: string;
  sibling_verdict: string;
}

/** H01~H10: 개운 아이템(get_lucky_items 래핑) — health.foods 보완, ch9 처방전 재료 */
export interface CategoryLuckyItemsData {
  category: string;
  lack_element: string;
  colors: string[];
  directions: string[];
  numbers: string[];
  items: string[];
  food: string[];
  activities: string[];
  advice: string;
  aspect?: string;
}

/** B08/B09: 인생 최고/최악 대운 시기 — _dayun_scores() 기반 */
export interface DayunScoreEntry {
  start_age: number;
  start_year: number;
  gan_zhi_kr: string;
  score: number; // 대략 -4~+6 범위(정규화 전 원값)
}
export interface CategoryB08Data {
  best_dayun: DayunScoreEntry | null;
  reason: string;
}
export interface CategoryB09Data {
  worst_dayun: DayunScoreEntry | null;
  reason: string;
}

/** C01~C04: 올해 총운/재물/직업/애정 — seun_this_year 카드 재료 */
export interface CategoryC01Data {
  // get_year_fortune()의 실제 반환 — modules/year_fortune.py 참고 필요(가변 구조이므로
  // 넉넉하게 unknown 인덱스 시그니처로 받는다. build-report-json.ts는 존재하는 키만 사용).
  [key: string]: unknown;
}
export interface CategorySeunFocusData {
  year_pillar: string;
  gan_god: string;
  zhi_god: string;
  level: string; // "상" | "중" | "하" | "주의"
  reason: string;
  relations_with_natal: Record<string, string[]>;
}

/** G06: 체질(계절) — birth.season의 원천. 8단계(늦봄/늦여름/늦가을/늦겨울 포함)를
 * 반환하므로 schema의 4단계 enum(봄/여름/가을/겨울)으로 정규화 필요
 * (normalizeBirthSeason() 참고). */
export interface CategoryG06Data {
  birth_season: string; // "봄"|"여름"|"가을"|"겨울"|"늦봄"|"늦여름"|"늦가을"|"늦겨울"
  day_element: string;
  constitution: string;
}

export interface Categories69Result {
  A01?: { name: string; data?: CategoryLifeTotalData; basis?: string[]; error?: string };
  B03?: { name: string; data?: CategoryB03Data; basis?: string[]; error?: string };
  A03?: { name: string; data?: CategoryLifeWealthData; basis?: string[]; error?: string };
  A04?: { name: string; data?: CategoryLifeCareerData; basis?: string[]; error?: string };
  A05?: { name: string; data?: CategoryLifeHealthData; basis?: string[]; error?: string };
  A06?: { name: string; data?: CategoryLifeLoveData; basis?: string[]; error?: string };
  A07?: { name: string; data?: CategoryA07Data; basis?: string[]; error?: string };
  A08?: { name: string; data?: CategoryA08Data; basis?: string[]; error?: string };
  B08?: { name: string; data?: CategoryB08Data; basis?: string[]; error?: string };
  B09?: { name: string; data?: CategoryB09Data; basis?: string[]; error?: string };
  C02?: { name: string; data?: CategorySeunFocusData; basis?: string[]; error?: string };
  C03?: { name: string; data?: CategorySeunFocusData; basis?: string[]; error?: string };
  F01?: { name: string; data?: CategoryLifeWealthData; basis?: string[]; error?: string };
  F02?: { name: string; data?: CategoryLifeCareerData; basis?: string[]; error?: string };
  F03?: { name: string; data?: CategoryF03Data; basis?: string[]; error?: string };
  F04?: { name: string; data?: CategoryF04Data; basis?: string[]; error?: string };
  F05?: { name: string; data?: CategoryF05Data; basis?: string[]; error?: string };
  F06?: { name: string; data?: CategoryF06Data; basis?: string[]; error?: string };
  F07?: { name: string; data?: CategoryF07Data; basis?: string[]; error?: string };
  F08?: { name: string; data?: CategoryF08Data; basis?: string[]; error?: string };
  G01?: { name: string; data?: CategoryLifeHealthData; basis?: string[]; error?: string };
  G04?: { name: string; data?: CategoryLuckyItemsData; basis?: string[]; error?: string };
  G06?: { name: string; data?: CategoryG06Data; basis?: string[]; error?: string };
  H01?: { name: string; data?: CategoryLuckyItemsData; basis?: string[]; error?: string };
  H02?: { name: string; data?: CategoryLuckyItemsData; basis?: string[]; error?: string };
  H03?: { name: string; data?: CategoryLuckyItemsData; basis?: string[]; error?: string };
  H10?: { name: string; data?: CategoryLuckyItemsData; basis?: string[]; error?: string };
  // 나머지 코드는 이 파이프라인이 아직 쓰지 않으므로 제네릭으로 받는다.
  // [TS2411 회피] 위 명시 속성들의 data 타입(CategoryF07Data 등)이 전부
  // CategoryItemGeneric.data(Record<string,unknown>)의 부분집합이 아니라
  // "구조가 다른 별도 타입"이라 인덱스 시그니처와 충돌한다. 인덱스 시그니처를
  // unknown 기반으로 넓혀 모든 명시 속성과 구조적으로 호환되게 한다(값 자체의
  // 안전성은 명시 속성 쪽 타입이 이미 보장하므로 기능 저하 없음).
  [code: string]: { name?: string; data?: unknown; basis?: string[]; error?: string } | undefined;
}

/** POST /saju/v3/categories69 전체 응답(facts + categories69). */
export interface Categories69Response {
  input: Record<string, unknown>;
  pillars: Record<string, unknown>;
  facts: Record<string, unknown>; // SajuV3Facts와 동일 — 호출부가 필요시 그쪽 타입으로 캐스팅
  categories69: Categories69Result;
}
