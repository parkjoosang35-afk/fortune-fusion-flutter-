// [도완녀 PDF 파이프라인 — TodoWrite #6] build-report-json.ts
// ====================================================================
// [이 파일의 역할] saju_engine이 실제로 계산/생성한 3개 소스
//   1) /saju/v3/facts        (SajuV3Facts)           — 원국 FACT
//   2) /saju/v3/categories69 (Categories69Response)  — 69종 구조화 해석
//   3) /saju/v3/dowanyeo-report (DowanyeoReportResult + front)
//      — 9섹션 LLM 서술 + front_intro/front_story LLM 서사
// 를 report.schema.json 모양으로 "필드 단위 1:1 변환"한다. 이 파일은
// 사주를 새로 계산하거나 LLM을 호출하지 않는다 — 이미 계산/생성된
// 값을 스키마 모양으로 옮겨 담는 순수 변환(adapter)일 뿐이다(§4 원칙과
// 동일: 엔진을 다시 계산하지 않는다).
//
// [발명 금지] report.schema.json의 어떤 필드도 "엔진이 실제로 계산한
// 값이 없으면" 임의의 문자열/숫자를 만들어 채우지 않는다. 소스가 없는
// 필드는 undefined로 비워 둔다(render.js/infographics.js는 "엔진이
// 계산하지 않은 값은 넣지 않는다" 원칙에 따라 해당 인포그래픽을 그냥
// 건너뛰도록 이미 설계되어 있음 — template/dowanyeo/render.js 주석 참고).
//
// [출처 — 전부 실제 소스 코드 전수 읽기로 확인, 추정 없음]
//   - category69.py(645줄) 전체 읽기로 모든 c_* 함수의 정확한 반환 모양 확인
//   - render.js(359줄)/infographics.js(463줄) 전체 읽기로 각 필드의 소비처 확인
//   - saju_calculator.py 직접 실행(calculate_saju)으로 five_elements_count/
//     weighted/day_master_strength("身强(신강)" 한자+한글 혼합 문자열 확인)
//   - dowanyeo_persona.py/dowanyeo_front_sections.py 전체 읽기로 front_fixed/
//     front_custom 구성 원칙 확정(아래 buildFrontFixed/buildFrontCustom 참고)
//
// [한자 금지 처리] report.schema.json은 pillars 등 여러 필드에 "한자 금지"를
// 명시한다. 이 파일이 다루는 engine 필드 중 유일하게 한자가 섞여 나오는
// 것은 day_master_strength(예: "身强(신강)")이므로, extractKoreanStrengthLabel()
// 로 괄호 안 한글만 추출한다. 다른 필드(pillars.*.element="금-토",
// day_master.image="큰 쇠·도끼" 등)는 이미 순수 한글이라 추가 처리가
// 필요 없음을 saju_calculator.py 실행 결과로 직접 확인했다.

import type { SajuV3Facts, SajuV3PillarDetail } from "../saju-renewal/saju-facts-types";
import type {
  Categories69Result,
  DayunScoreEntry,
  DayunThemeRow,
} from "../saju-renewal/categories69-types";
import type { DowanyeoReportResult, DowanyeoFrontResult } from "../saju-renewal/saju-engine-client";
import {
  buildDaeunTimeline,
  type DaeunTimeline,
} from "../saju-renewal/daeun-timeline";
import * as persona from "./dowanyeo-persona-kr";

// ════════════════════════════════════════════════════════════════
// 0. report.schema.json과 1:1 대응하는 출력 타입
//    ($defs.card/$defs.pillar/$defs.five/$defs.el을 그대로 타입화)
// ════════════════════════════════════════════════════════════════

export interface ReportCard {
  title?: string; // maxLength 20
  desc?: string; // maxLength 40
}

export type ReportElement = "목" | "화" | "토" | "금" | "수";

export interface ReportPillar {
  ganji_ko: string;
  elements?: string; // 예: "금 · 토"
}

export interface ReportFive {
  wood: number;
  fire: number;
  earth: number;
  metal: number;
  water: number;
}

export interface ReportDaeunEntry {
  start_age: number;
  start_year: number;
  ganji_ko: string;
  theme?: string;
  favor?: number | null; // 0~100
}

export type ReportBlockType = "p" | "quote" | "heading" | "note" | "sign" | "chips";

export interface ReportBlock {
  id?: string;
  type: ReportBlockType;
  text?: string;
  items?: string[];
  insert_infographic?: string;
}

export interface ReportChapter {
  no: number;
  title: string;
  blocks: ReportBlock[];
  /** [2026-12 사용자 실측 신고 — rule_fallback 원문 유출] dowanyeo_service.py가
   * 섹션별로 매긴 "llm" | "rule_fallback" 표시를 그대로 옮긴다(가공 없음).
   * LLM 생성이 끝내 실패해 _fallback_section_text()의 원시 계산값 나열
   * (예: "luck: {'start_age': 34, ...}")이 text에 들어간 섹션은 이
   * 필드로 구분 가능 — qa-check.ts가 이 값을 보고 PDF 발급을 막는다
   * (buildChapters()는 이 값을 판단/가공하지 않고 그대로 통과시키기만
   * 한다 — 판정은 qa-check.ts 책임, 발명 금지 원칙상 이 어댑터가
   * "rule_fallback이니까 숨기자" 같은 임의 처리를 하지 않는다).
   */
  source?: string;
}

export interface ReportJson {
  meta?: { report_id?: string; order_tail?: string; template_ver?: string; issued_at?: string };
  profile: { name: string; birth_text: string; sex: "남자" | "여자"; time_known?: boolean };
  pillars: {
    year?: ReportPillar;
    month?: ReportPillar;
    day?: ReportPillar;
    hour?: ReportPillar | null;
  };
  daymaster?: { stem_ko?: string; element?: ReportElement; image?: string; keywords?: string[] };
  strength?: { label?: string; score?: number };
  yongsin?: { element?: ReportElement };
  heesin?: { element?: ReportElement };
  ohang: { count: ReportFive; weighted: ReportFive };
  birth?: { season?: "봄" | "여름" | "가을" | "겨울" };
  daeun: ReportDaeunEntry[];
  daeun_current: { ganji_ko?: string; start_year?: number; end_year?: number };
  seun_this_year?: {
    year?: number;
    ganji_ko?: string;
    mind?: ReportCard;
    work?: ReportCard;
    money?: ReportCard;
  };
  wealth?: {
    jeongjae_count?: number;
    pyeonjae_count?: number;
    invest_aggressiveness?: number | null;
    invest_type?: string;
    realestate_years?: number[];
    cautions?: string[];
    tips?: string[];
    structure?: string;
    grade?: string;
    combo?: string;
    saving_type?: string;
  };
  career?: {
    path_type?: "mixed" | "org" | "indep";
    work_style?: string[];
    base_industries?: string[];
    supplement_industries?: string[];
    move_years?: number[];
  };
  love?: { highlight_years?: number[]; spouse?: ReportCard };
  family?: { children?: ReportCard; siblings?: ReportCard; parents?: ReportCard };
  health?: { foods?: ReportCard[]; routines?: ReportCard[] };
  llm?: {
    ch2?: { strength?: ReportCard; caution?: ReportCard };
    ch9?: { extra?: ReportCard };
  };
  front_fixed: string[];
  front_custom: string[];
  chapters: ReportChapter[];
}

// ════════════════════════════════════════════════════════════════
// 1. 입력 묶음 — 세 엔진 호출 결과를 그대로 전달받는다(이 파일은 호출을
//    수행하지 않는다 — 호출부가 getSajuFacts()/callCategories69()/
//    callDowanyeoReport()+generate_dowanyeo_front 결과를 모아 넘긴다)
// ════════════════════════════════════════════════════════════════

export interface BuildReportJsonInput {
  facts: SajuV3Facts;
  categories69: Categories69Result;
  dowanyeoReport: DowanyeoReportResult;
  /** generate_dowanyeo_front()의 반환값 — {front_intro:{text,...}, front_story:{text,...}}
   * 이거나, front 생성 자체가 실패한 경우 {error: string} 모양일 수 있다
   * (saju_api.py의 try/except — 9섹션 결과에는 영향 없음). 아래 buildFrontCustom()은
   * "error" in front 체크로 두 모양을 안전하게 구분한다. */
  front: DowanyeoFrontResult | null;
  profile: {
    name: string;
    /** "YYYY년 M월 D일(양력/음력) 오전/오후 H시 M분" 형태로 호출부가 조립해 전달한다
     * (이 값의 조립은 사용자 입력 that is already known to 호출부의 책임 —
     * 이 파일은 사주 재계산을 하지 않으므로 birth_text 문자열 자체는 받는다). */
    birthText: string;
    sex: "남자" | "여자";
    timeKnown: boolean;
  };
}

// ════════════════════════════════════════════════════════════════
// 2. 공통 유틸 — 한자 제거, 오행 영문 키 변환, 안전 카드 자르기
// ════════════════════════════════════════════════════════════════

/** CJK(한자) 문자를 제거한다 — render.js의 stripHanja()와 동일 목적의
 * "최후 방어선"이 아니라, build-report-json.ts 자체가 애초에 한자를
 * 넣지 않기 위한 "생성 시점 가드"다(설계 원칙: 안전망에 의존하지 않는다). */
const CJK_RE = /[\u4E00-\u9FFF]/g;
function stripHanja(s: string | undefined | null): string | undefined {
  if (s == null) return undefined;
  const out = s.replace(CJK_RE, "").replace(/[()（）]/g, "").replace(/\s+/g, " ").trim();
  return out.length > 0 ? out : undefined;
}

/** day_master_strength가 "身强(신강)"/"身弱(신약)" 형태(한자+괄호+한글)로 오는
 * 것을 saju_calculator.py 직접 실행으로 확인했다(2026-12). 괄호 안 한글만
 * 추출한다 — 못 찾으면 전체 문자열에서 한자만 제거한 값으로 폴백. */
function extractKoreanStrengthLabel(raw: string | undefined): string | undefined {
  if (!raw) return undefined;
  const m = /[(（]([^)）]+)[)）]/.exec(raw);
  if (m) return m[1].trim();
  return stripHanja(raw);
}

const FIVE_KEY_MAP: Record<string, keyof ReportFive> = {
  목: "wood",
  화: "fire",
  토: "earth",
  금: "metal",
  수: "water",
};

/** facts.five_elements_count/weighted(한글 키 Record)를 schema의
 * {wood,fire,earth,metal,water} 영문 키 형태로 변환한다. */
function toReportFive(src: Record<string, number> | undefined): ReportFive {
  const out: ReportFive = { wood: 0, fire: 0, earth: 0, metal: 0, water: 0 };
  if (!src) return out;
  for (const [krKey, enKey] of Object.entries(FIVE_KEY_MAP)) {
    const v = src[krKey];
    if (typeof v === "number") out[enKey] = v;
  }
  return out;
}

/** card.title maxLength 20 / card.desc maxLength 40 — schema 제약을 어기지
 * 않도록 안전하게 자른다(말줄임표 없이 자르기만 함 — 새 문장을 지어내지
 * 않기 위해 "..." 등 꾸밈을 추가하지 않는다). */
function toCard(title: string | undefined, desc: string | undefined): ReportCard | undefined {
  const t = title ? title.slice(0, 20) : undefined;
  const d = desc ? desc.slice(0, 40) : undefined;
  if (!t && !d) return undefined;
  return { title: t, desc: d };
}

function pillarOf(p: SajuV3PillarDetail | null | undefined): ReportPillar | null | undefined {
  if (p === null) return null;
  if (!p?.kr) return undefined;
  // pillars.*.element는 saju_calculator.py가 "금-토" 형태(순수 한글, 하이픈
  // 구분)로 내려준다 — schema 설명("예: 금 · 토")에 맞춰 구분자만 변환한다
  // (값 자체는 엔진 계산값 그대로, 새로 만들지 않음).
  const elements = p.element ? p.element.replace(/-/g, " · ") : undefined;
  return { ganji_ko: p.kr, elements };
}

/** G06의 8단계 계절(봄/늦봄/여름/늦여름/가을/늦가을/겨울/늦겨울)을 schema의
 * 4단계 enum으로 축소한다. "늦~" 접두 제거만 수행 — 새 분류 체계를
 * 발명하지 않고 엔진이 이미 계산한 "늦봄=봄의 끝자락" 같은 세분류를
 * 상위 범주로 묶을 뿐이다. */
function normalizeBirthSeason(raw: string | undefined): "봄" | "여름" | "가을" | "겨울" | undefined {
  if (!raw) return undefined;
  const base = raw.replace(/^늦/, "");
  if (base === "봄" || base === "여름" || base === "가을" || base === "겨울") return base;
  return undefined;
}

// ════════════════════════════════════════════════════════════════
// 3. daeun[]/daeun_current — daeun-timeline.ts(buildDaeunTimeline) 재사용
//    + B03(theme) + B08/B09(favor 정규화) 결합
// ════════════════════════════════════════════════════════════════

/** _dayun_scores()의 원점수(대략 -4~+6, 대운당 2개 원소 기준 -2*2~3+2)를
 * schema의 0~100 범위로 선형 정규화한다. 이론적 최솟값/최댓값은
 * category69.py의 점수식(용신=+3, 희신=+2, 구신=+1, 기신=-2, 그 외=0을
 * 대운당 간지 2개(천간+지지)에 대해 합산)에서 직접 유도한 상수다 —
 * 최댓값 6(두 원소 모두 용신), 최솟값 -4(두 원소 모두 기신). 이 자체는
 * "새 공식 발명"이 아니라 이미 엔진이 계산한 점수 체계의 선형 변환일
 * 뿐이다(순서/상대적 우열은 변하지 않음 — PDF는 상대적 비교 그래프
 * 용도로만 favor를 쓴다, infographics.js buildCh8 v2 커브 참고). */
const DAYUN_SCORE_MIN = -4;
const DAYUN_SCORE_MAX = 6;
function normalizeDayunFavor(score: number): number {
  const clamped = Math.max(DAYUN_SCORE_MIN, Math.min(DAYUN_SCORE_MAX, score));
  const ratio = (clamped - DAYUN_SCORE_MIN) / (DAYUN_SCORE_MAX - DAYUN_SCORE_MIN);
  return Math.round(ratio * 100);
}

/** B03(per_dayun)의 "{나이}~{나이+9}세" 형태 age 문자열에서 start_age를
 * 역추출해, daeun-timeline.ts가 만든 start_age 기준 엔트리와 매칭한다.
 * 양쪽 다 _dayun_rows(saju)/facts.luck_pillars 기준으로 같은 원천
 * 데이터(saju["luck_pillars"])에서 나온 값이므로 start_age로 안전하게
 * 매칭된다(값 재계산이 아니라 두 엔진 응답을 키로 조인하는 것뿐). */
function buildThemeByStartAge(perDayun: DayunThemeRow[] | undefined): Map<number, string> {
  const map = new Map<number, string>();
  if (!perDayun) return map;
  for (const row of perDayun) {
    if (!row.verdict) continue;
    const m = /^(\d+)(?:~\d+세|세 이전)/.exec(row.age);
    if (!m) continue;
    map.set(Number(m[1]), row.verdict);
  }
  return map;
}

function buildDaeunArray(
  timeline: DaeunTimeline,
  themeByStartAge: Map<number, string>,
  bestDayun: DayunScoreEntry | null | undefined,
  worstDayun: DayunScoreEntry | null | undefined,
  allScores: DayunScoreEntry[]
): ReportDaeunEntry[] {
  const scoreByStartAge = new Map<number, number>();
  for (const s of allScores) scoreByStartAge.set(s.start_age, s.score);
  // best/worst 자체도 scoreByStartAge에 포함되지만(allScores가 이미 전체이므로)
  // 혹시 호출부가 allScores를 생략한 경우를 대비해 best/worst만이라도 보강한다.
  if (bestDayun) scoreByStartAge.set(bestDayun.start_age, bestDayun.score);
  if (worstDayun) scoreByStartAge.set(worstDayun.start_age, worstDayun.score);

  return timeline.entries.map((e) => {
    const score = scoreByStartAge.get(e.startAge);
    return {
      start_age: e.startAge,
      start_year: e.startYear,
      ganji_ko: e.ganZhiKr,
      theme: themeByStartAge.get(e.startAge),
      favor: typeof score === "number" ? normalizeDayunFavor(score) : null,
    };
  });
}

// ════════════════════════════════════════════════════════════════
// 4. front_fixed[] / front_custom[] — 2026-12 확정 설계
//    (이전 턴에서 "미확정"으로 남겨둔 항목을 이번 턴에 확정)
// ════════════════════════════════════════════════════════════════
//
// [확정 근거 — dowanyeo_front_sections.py 전체 재확인]
//   파일 docstring이 명시: "front_intro/front_story 두 섹션만 매번 LLM이
//   새로 쓴다" / "표/카드형 콘텐츠(정체성·철학6결·연대기)는 그대로 고정".
//   즉 Python 엔진 설계 자체가 이미 "고정 vs 변동"을 두 그룹으로
//   명확히 나눠 놓았다 — 이 파일은 그 설계를 그대로 TypeScript로
//   옮기면 된다(새 분류 기준 발명 없음):
//
//   front_fixed[]  = PERSONA_FACTS(9개 카드) + PERSONA_PHILOSOPHY(6결)
//                    + PERSONA_ORIGIN_STORY(연대기 6단계)
//                    → dowanyeo-persona-kr.ts로 "토씨 그대로" 포팅
//                      (자체 한국어 상수이므로 한자 없음, 추가 변환 불요)
//   front_custom[] = front_intro.text(LLM) + front_story.text(LLM)
//                    + "도완녀 선생님, {name} 님 사주를 펼쳐 보다"
//                    + "리포트를 시작하며"
//                    (뒤 두 줄은 schema description "사주를 펼쳐 보다 ·
//                    리포트를 시작하며"에 명시된 고정 문구 — 고객 이름만
//                    치환되는 '사주를 펼쳐 보다' 줄은 profile.name을
//                    그대로 꽂아 넣을 뿐 새 문장을 짓지 않는다)
//
//   front_intro/front_story가 null(엔진 미호출/실패)이면 해당 자리는
//   생략한다 — _fallback_front_text()가 이미 Python 쪽에서 안전한
//   폴백(front_intro는 PERSONA_INTRO_KO, front_story는 사실 나열)을
//   text 필드에 채워 돌려주므로, 이 파일은 그 text를 그대로 신뢰하고
//   옮기기만 한다(이중 폴백 금지 — 폴백은 엔진 쪽 책임 한 곳에서만).

// [2026-12 사용자 피드백 반영 — "도완녀 소개가 2장을 차지하고 너무
// 길다, 간단히 소개하고 본문으로 넘어가야" 한다는 명시적 지시에 따라
// 분량을 축소한다. 발명 금지 원칙상 새 문장을 짓지 않고, 기존
// dowanyeo-persona-kr.ts 상수(Python dowanyeo_persona.py "토씨까지
// 그대로" 포팅본) 중 "핵심 정체성을 압축해 보여주는" 일부만 선별해
// 그대로 가져다 쓴다 — 요약문을 새로 쓰지 않고 기존 카드 중 가장
// 핵심적인 것만 추려 분량을 줄이는 방식(원문 변형 없음).
//   - PERSONA_INTRO_KO(1문단, 전체 소개 요약) — 유지
//   - PERSONA_FACTS_LIST 9개 전부 → identity/business/doctorate 3개만
//     (정체성·사업가·문학박사 — 가장 핵심적인 3개 축으로 선별)
//   - PERSONA_PHILOSOPHY 6개 전부 → 삭제(본문 9섹션에서 도완녀의 철학은
//     이미 충분히 드러나므로 소개 페이지에서는 생략, 분량 절감)
//   - PERSONA_ORIGIN_STORY_LIST 6개 전부 → 삭제(상세 연대기는 소개가
//     아니라 리포트 본문 흐름을 방해하므로 제외 — "간단한 소개 후
//     본문으로 바로 넘어가야" 한다는 지시와 직접 대응)
// 22개 블록 → 4개 블록으로 축소(약 2페이지 → 1페이지 이내로 수렴).
function buildFrontFixed(): string[] {
  const out: string[] = [];
  out.push(persona.PERSONA_INTRO_KO);
  const keyCards = ["identity", "business", "doctorate"];
  for (const key of keyCards) {
    const card = persona.PERSONA_FACTS_LIST.find((c) => c.key === key);
    if (card) out.push(`${card.title}\n${card.body}`);
  }
  return out;
}

function buildFrontCustom(
  name: string,
  front: BuildReportJsonInput["front"]
): string[] {
  const out: string[] = [];
  const introText = front?.front_intro?.text?.trim();
  const storyText = front?.front_story?.text?.trim();
  if (introText) out.push(introText);
  if (storyText) out.push(storyText);
  out.push(`도완녀 선생님, ${name} 님 사주를 펼쳐 보다`);
  out.push("리포트를 시작하며");
  return out;
}

// ════════════════════════════════════════════════════════════════
// 5. 9섹션 LLM 프로즈 → chapters[9].blocks[] 변환
// ════════════════════════════════════════════════════════════════
//
// [설계 원칙 — dowanyeo_sections.py 전수 확인] 각 섹션은 "템플릿 냄새"를
// 의도적으로 제거해 고정 마커가 없는 자유 산문이다(2026-12 재설계,
// section_brief 명시). 따라서 정규식으로 구조를 "파싱"하는 것은
// 불가능/부정확하며 시도하지 않는다 — 대신 문단 단위(빈 줄 기준)로만
// 나눠 각 문단을 하나의 "p" 블록으로 담는다(텍스트 내용 자체는 전혀
// 가공/요약하지 않고 LLM 산문 그대로를 블록에 옮길 뿐).
//
// [insert_infographic 배치] infographics.js의 buildKwInfographics()가
// 지원하는 6개 kw_* id 중, 섹션 코드로 뚜렷이 대응되는 경우에만 "그
// 섹션의 첫 블록 뒤"에 부착한다(임의 키워드 매칭이 아니라 섹션→id의
// 1:1 고정 테이블 — dowanyeo_sections.py의 category_codes와
// infographics.js의 kw_* 의존 필드를 대조해 확정했다):
//   s2_who_you_are(A01/A02/A10)      -> kw_daymaster_intro (daymaster 필요)
//   s4_money(A03/F01/F06/F07)        -> kw_wealth_structure, kw_saving_type
//   s5_work(A04/F02/F03/F04/F05)     -> kw_work_style
//   s6_love_people(A06/A07/A08)      -> kw_family_parents_siblings,
//                                        kw_family_children_love
// 매칭되는 id가 없는 섹션(s1/s3/s7/s8/s9)은 insert_infographic을
// 아예 넣지 않는다(해당 섹션 본문 안에 보완 인포그래픽이 없다는 뜻 —
// render.js expandInfographicInserts()는 insert_infographic이 없는
// 블록은 그냥 지나친다).

const SECTION_KW_IDS: Record<string, string[]> = {
  s2_who_you_are: ["kw_daymaster_intro"],
  s4_money: ["kw_wealth_structure", "kw_saving_type"],
  s5_work: ["kw_work_style"],
  s6_love_people: ["kw_family_parents_siblings", "kw_family_children_love"],
};

const SECTION_TITLE_FALLBACK: Record<string, string> = {
  s1_opening: "사주를 펼쳐 보다",
  s2_who_you_are: "당신은 어떤 사람인가",
  s3_five_elements: "오행으로 본 나",
  s4_money: "재물의 지도",
  s5_work: "일의 길",
  s6_love_people: "인연의 자리",
  s7_health: "몸 이야기",
  s8_seasons_of_life: "인생의 계절",
  s9_closing: "맺음말",
};

function splitIntoParagraphs(text: string): string[] {
  return text
    .split(/\n\s*\n+/)
    .map((p) => p.replace(/\n+/g, " ").trim())
    .filter((p) => p.length > 0);
}

function buildChapters(dowanyeoReport: DowanyeoReportResult): ReportChapter[] {
  const sections = (dowanyeoReport.sections ?? []) as Array<{
    section_key?: string;
    pdf_title?: string;
    part_no?: number;
    text?: string;
    source?: string;
  }>;
  const sorted = [...sections].sort((a, b) => (a.part_no ?? 0) - (b.part_no ?? 0));

  return sorted.map((sec, idx) => {
    const key = sec.section_key ?? `s${idx + 1}`;
    const title = sec.pdf_title || SECTION_TITLE_FALLBACK[key] || `${idx + 1}장`;
    const paragraphs = splitIntoParagraphs(sec.text ?? "");
    const kwIds = SECTION_KW_IDS[key] ?? [];

    const blocks: ReportBlock[] = paragraphs.map((p, pIdx) => {
      const block: ReportBlock = { type: "p", text: p };
      // 섹션당 지정된 kw_* id들을 앞쪽 문단들 뒤에 순서대로 하나씩 부착한다
      // (문단이 kw_* id 개수보다 적으면 남는 id는 붙이지 않는다 — 억지로
      // 끼워 넣지 않음).
      if (pIdx < kwIds.length) {
        block.insert_infographic = kwIds[pIdx];
      }
      return block;
    });

    return { no: idx + 1, title, blocks, source: sec.source };
  });
}

// ════════════════════════════════════════════════════════════════
// 6. 메인 변환 함수
// ════════════════════════════════════════════════════════════════

export function buildReportJson(input: BuildReportJsonInput): ReportJson {
  const { facts, categories69, dowanyeoReport, front, profile } = input;

  const daymasterElement = facts.day_master?.element as ReportElement | undefined;
  const yongsinElement = facts.yongshin?.yong as ReportElement | undefined;
  const heesinElement = facts.yongshin?.hee as ReportElement | undefined;

  const timeline = buildDaeunTimeline(facts);
  const themeByStartAge = buildThemeByStartAge(categories69.B03?.data?.per_dayun);
  const bestDayun = categories69.B08?.data?.best_dayun ?? null;
  const worstDayun = categories69.B09?.data?.worst_dayun ?? null;
  // B08/B09는 각각 best 1개/worst 1개만 주므로, daeun[] 전체 favor 매칭에는
  // 두 값만 반영된다(나머지 구간은 엔진이 "최고/최악"으로 특정하지 않았으므로
  // favor=null — 발명 금지 원칙상 임의 보간하지 않는다).
  const daeun = buildDaeunArray(timeline, themeByStartAge, bestDayun, worstDayun, [
    ...(bestDayun ? [bestDayun] : []),
    ...(worstDayun ? [worstDayun] : []),
  ]);

  const a01 = categories69.A01?.data;
  const strengthLabel = extractKoreanStrengthLabel(facts.day_master_strength);

  const report: ReportJson = {
    profile: {
      name: profile.name,
      birth_text: profile.birthText,
      sex: profile.sex,
      time_known: profile.timeKnown,
    },
    pillars: {
      year: pillarOf(facts.pillars?.year) ?? undefined,
      month: pillarOf(facts.pillars?.month) ?? undefined,
      day: pillarOf(facts.pillars?.day) ?? undefined,
      hour: facts.pillars?.hour === null ? null : pillarOf(facts.pillars?.hour),
    },
    daymaster: facts.day_master
      ? {
          stem_ko: facts.day_master.kr,
          element: daymasterElement,
          image: facts.day_master.image,
          keywords: a01?.strengths?.slice(0, 3),
        }
      : undefined,
    strength:
      strengthLabel || typeof facts.day_master_strength_score === "number"
        ? { label: strengthLabel, score: facts.day_master_strength_score }
        : undefined,
    yongsin: yongsinElement ? { element: yongsinElement } : undefined,
    heesin: heesinElement ? { element: heesinElement } : undefined,
    ohang: {
      count: toReportFive(facts.five_elements_count),
      weighted: toReportFive(facts.five_elements_weighted),
    },
    birth: (() => {
      const season = normalizeBirthSeason(categories69.G06?.data?.birth_season);
      return season ? { season } : undefined;
    })(),
    daeun,
    daeun_current: {
      ganji_ko: timeline.currentEntry?.ganZhiKr,
      start_year: timeline.currentEntry?.startYear,
      end_year: timeline.currentEntry?.endYear,
    },
    wealth: buildWealth(categories69),
    career: buildCareer(categories69),
    love: buildLove(categories69),
    family: buildFamily(categories69),
    health: buildHealth(categories69),
    front_fixed: buildFrontFixed(),
    front_custom: buildFrontCustom(profile.name, front),
    chapters: buildChapters(dowanyeoReport),
  };

  return report;
}

// ════════════════════════════════════════════════════════════════
// 7. wealth/career/love/family/health — category69 1:1 매핑
// ════════════════════════════════════════════════════════════════

function buildWealth(c: Categories69Result): ReportJson["wealth"] {
  const f07 = c.F07?.data;
  const f06 = c.F06?.data;
  const lifeWealth = c.A03?.data ?? c.F01?.data;
  if (!f07 && !f06 && !lifeWealth) return undefined;
  return {
    jeongjae_count: f07?.jeongjae,
    pyeonjae_count: f07?.pyeonjae,
    invest_aggressiveness: f07 ? f07.aggressive_ratio : null,
    invest_type: f07?.verdict,
    realestate_years: f06?.wealth_years?.slice(0, 4),
    // structure는 life_wealth.py가 한자 혼용 문자열(財官雙美 등)을 반환하므로
    // stripHanja로 한자 토큰만 제거 — 한글 설명은 그대로 보존한다.
    structure: stripHanja(lifeWealth?.structure),
    grade: undefined, // 엔진 직접 소스 미발견 — 발명 금지, 비워 둠
    combo: undefined, // 상동
    saving_type: undefined, // 상동
    cautions: undefined,
    tips: undefined,
  };
}

function buildCareer(c: Categories69Result): ReportJson["career"] {
  const lifeCareer = c.A04?.data ?? c.F02?.data;
  const f03 = c.F03?.data;
  const f04 = c.F04?.data;
  const f05 = c.F05?.data;
  if (!lifeCareer && !f03 && !f04 && !f05) return undefined;

  // work_style은 단일 문자열(예: "리더·독립·창업형. 조직 내에서도...")이다.
  // 선행 "·" 구분 구절(첫 "." 이전)만 분리해 schema의 work_style[](maxItems 3)에
  // 담는다 — 새 단어를 만들지 않고 엔진 문자열을 "·" 기준으로 쪼갤 뿐이다.
  const workStyleArr: string[] | undefined = lifeCareer?.work_style
    ? lifeCareer.work_style.split(".")[0].split("·").map((s) => s.trim()).filter(Boolean).slice(0, 3)
    : undefined;

  const pathType = classifyPathType(f04?.verdict);

  return {
    path_type: pathType,
    work_style: workStyleArr,
    base_industries: f03?.core_industries?.slice(0, 4),
    supplement_industries: f03?.support_industries?.slice(0, 4),
    move_years: f05?.officer_years,
  };
}

/** c_F04 verdict 문자열("창업형 — ..."/"직장형 — ..."/"혼합형 — ...")을
 * schema enum(indep/org/mixed)으로 매핑한다 — modules/life_career.py 계열이
 * 쓰는 접두 3종(category69.py c_F04 실제 반환값)을 그대로 식별할 뿐, 새
 * 분류를 만들지 않는다. */
function classifyPathType(verdict: string | undefined): "mixed" | "org" | "indep" | undefined {
  if (!verdict) return undefined;
  if (verdict.startsWith("창업형")) return "indep";
  if (verdict.startsWith("직장형")) return "org";
  if (verdict.startsWith("혼합형")) return "mixed";
  return undefined;
}

function buildLove(c: Categories69Result): ReportJson["love"] {
  const lifeLove = c.A06?.data;
  const f08 = c.F08?.data;
  if (!lifeLove && !f08) return undefined;
  return {
    highlight_years: f08?.spouse_god_years,
    spouse: lifeLove ? toCard(lifeLove.spouse_god, stripHanja(lifeLove.style)) : undefined,
  };
}

function buildFamily(c: Categories69Result): ReportJson["family"] {
  const a07 = c.A07?.data;
  const a08 = c.A08?.data;
  if (!a07 && !a08) return undefined;
  return {
    children: a07 ? toCard("자녀 인연", a07.verdict) : undefined,
    siblings: a08 ? toCard("형제·동료", a08.sibling_verdict) : undefined,
    parents: a08 ? toCard("부모·학문", a08.parent_verdict) : undefined,
  };
}

function buildHealth(c: Categories69Result): ReportJson["health"] {
  const lifeHealth = c.A05?.data ?? c.G01?.data;
  if (!lifeHealth) return undefined;
  const foods = (lifeHealth.advice_food ?? []).slice(0, 4).map((f) => toCard("추천 음식", f)).filter(
    (x): x is ReportCard => !!x
  );
  const routines = (lifeHealth.lifetime_warnings ?? [])
    .slice(0, 3)
    .map((w) => toCard("생활 습관", w))
    .filter((x): x is ReportCard => !!x);
  return {
    foods: foods.length > 0 ? foods : undefined,
    routines: routines.length > 0 ? routines : undefined,
  };
}
