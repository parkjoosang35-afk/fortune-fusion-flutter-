// [귀인지도 오늘의 운세 — 2026-12 "도완녀체" 전환] saju_engine 어댑터.
//
// [배경 — 2026-11 1차 전환] 기존 오늘/주간/월간 3종 운세는 daily_fortune_
// rules.json/monthly_fortune_rules.json의 "십신 10종 고정 템플릿"만
// 재배치하는 구조라 반복감이 심하다는 피드백을 받아, 주간/월간은 삭제하고
// 오늘의 운세는 `POST /fortune/today/mudang`(무당체, 반말·단정적 어투)을
// 호출하도록 전환했었다.
//
// [배경 — 2026-12 2차 전환] 사용자 피드백: 무당체는 어투가 강하고 한자가
// 섞여 나와 이해하기 어렵다. 계산 엔진/데이터는 절대 바꾸지 않고("아무것도
// 바꾸지말고"), "해석 기준"만 도완녀(dowanyeo_v2) 스타일로 교체한다. 이에
// 따라 호출 엔드포인트를 신규 병행 라우트 `POST /fortune/today/dowanyeo`
// (saju_engine_deploy 저장소, ai_layer/dowanyeo_today_service.py)로
// 전환한다. 기존 `/fortune/today/mudang`, `/fortune/today`는 엔진 쪽에
// 그대로 남아있으며 이 변경과 무관하다(신규 병행 라우트만 호출 전환).
// 응답 형태도 "한 문단 text" → "말풍선 여러 개(talks[])"로 바뀐다(한자
// 완전 제거, 느낌표/명령형 금지). LLM 미설정/오류/QA 미통과 시 엔진
// 자체에서 daily_fortune_rules.json 기반 규칙 폴백으로 안전하게 전환한다
// (이 어댑터는 그 폴백 로직을 신경 쓸 필요 없음 — 엔진이 항상 200으로
// 일관된 스키마를 반환).
//
// [절대 원칙]
//  - saju_engine 엔진 파일(daily_fortune.py 등)은 이 변경과 무관하게
//    단 한 글자도 수정되지 않는다 — 신규 병행 엔드포인트만 호출한다.
//  - 이 어댑터 자체는 외부 AI를 직접 호출하지 않는다(엔진이 호출을
//    대행하고 결과만 돌려준다) — 기존 "어댑터 레이어는 HTTP 클라이언트일
//    뿐" 원칙 유지.
//  - 기존에 DB(FortunePeriodResult.payload)에 저장된 무당체 결과(text
//    필드만 있고 talks가 없음)는 그대로 둔다 — 과거 보관 기록 재생성/
//    마이그레이션 없음. FortunePayload의 text/talks를 모두 optional로 두어
//    과거 데이터와 신규 데이터가 같은 타입으로 공존하도록 한다.
//
// [POST /fortune/today/dowanyeo 응답 구조]
//   { source: "llm" | "rule_fallback" | "cache", headline, headline_emphasis,
//     talks: [{ text, emphasis? }, ...], quote, evidence_used?, qa_passed,
//     fallback_reason?, lucky_color: string[], lucky_direction: string[],
//     lucky_number: number[], engine }
//   (day_gan_zhi 원본 한자 필드는 의도적으로 응답에 포함하지 않는다 — 이
//    기능의 목적 자체가 한자 노출 제거이므로, 필요한 한글 표기는 engine
//    내부에서 talks/headline 문구에 이미 녹아 있다.)
//   오류: 402 { detail: { code: "FREE_PASS_REQUIRED", ... } }
//        422 { detail: [{ type, loc, msg, input, ctx? }, ...] } (pydantic)

import {
  freePassToken,
  DEFAULT_BASE_URL,
  correctHourForEngineTrueSolarBias,
  type SajuBirthInput,
} from "@/lib/saju-renewal/saju-engine-client";
import { kstYmd } from "./period-key";

// ── 엔진 응답 타입 (실측 구조 그대로) ───────────────────────────

/** @deprecated 2026-12 도완녀체 전환으로 더 이상 호출하지 않는다(무당체
 * 엔드포인트 응답 타입 — 과거 코드/로그 대조용으로만 남겨둔다). */
export interface MudangTodayEngineResponse {
  source: "llm" | "rule_fallback" | "cache";
  headline: string;
  text: string;
  evidence_used?: string[];
  qa_passed: boolean | null;
  fallback_reason?: string;
  day_gan_zhi?: string;
  lucky_color?: string[];
  lucky_direction?: string[];
  lucky_number?: number[];
}

/** 말풍선 1개 — 도완녀 선생님의 짧은 이야기 한 토막. emphasis는 본문 중
 * 강조 표시할 부분 문자열 목록(선택, 없으면 강조 없이 평문 렌더링). */
export interface DowanyeoTalkBubble {
  text: string;
  emphasis?: string[];
}

/** `POST /fortune/today/dowanyeo` 실측 응답 구조. */
export interface DowanyeoTodayEngineResponse {
  source: "llm" | "rule_fallback" | "cache";
  headline: string;
  headline_emphasis?: string | null;
  talks: DowanyeoTalkBubble[];
  quote?: string | null;
  evidence_used?: string[];
  qa_passed: boolean | null;
  fallback_reason?: string;
  lucky_color?: string[];
  lucky_direction?: string[];
  lucky_number?: number[];
}

interface EnginePydanticErrorDetailItem {
  type: string;
  loc: (string | number)[];
  msg: string;
  input?: unknown;
  ctx?: Record<string, unknown>;
}

interface EngineFreePassErrorDetail {
  code: string;
  message_kr: string;
  message_en: string;
  hint: string;
}

export class FortuneEngineError extends Error {
  constructor(
    message: string,
    readonly statusCode?: number,
    /** 호출부가 "입력값 문제(4xx)"와 "엔진 자체 장애(5xx/네트워크)"를 구분해
     * 다른 사용자 안내를 보여줄 수 있도록 노출한다(README 상태화면 스펙 —
     * 에러 상태 "기운이 잠시 닿지 않았어요"는 엔진 장애 쪽에 해당). */
    readonly kind: "FREE_PASS" | "VALIDATION" | "TIMEOUT" | "UNKNOWN" = "UNKNOWN"
  ) {
    super(message);
    this.name = "FortuneEngineError";
  }
}

// [AI 호출 포함 — 넉넉한 타임아웃] 기존 결정론적 룰 조합(15s)과 달리 실제
// LLM 왕복이 포함되므로(엔진 쪽 llm_adapter.py 타임아웃 60s와 정합되도록)
// 어댑터 타임아웃을 65s로 넉넉히 둔다.
const DEFAULT_TIMEOUT_MS = 65_000;

async function postToEngine<T>(
  path: string,
  body: Record<string, unknown>,
  query?: Record<string, string | number>
): Promise<T> {
  const baseUrl = DEFAULT_BASE_URL;
  const qs = query
    ? "?" +
      Object.entries(query)
        .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(String(v))}`)
        .join("&")
    : "";
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), DEFAULT_TIMEOUT_MS);

  let res: Response;
  try {
    res = await fetch(`${baseUrl}${path}${qs}`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Free-Pass": freePassToken(),
      },
      body: JSON.stringify(body),
      signal: controller.signal,
    });
  } catch (e) {
    clearTimeout(timer);
    if (e instanceof Error && e.name === "AbortError") {
      throw new FortuneEngineError(
        `saju_engine 응답 타임아웃(${DEFAULT_TIMEOUT_MS}ms 초과): ${path}`,
        undefined,
        "TIMEOUT"
      );
    }
    throw new FortuneEngineError(
      `saju_engine 호출 중 네트워크 오류(${path}): ${e instanceof Error ? e.message : String(e)}`,
      undefined,
      "UNKNOWN"
    );
  } finally {
    clearTimeout(timer);
  }

  if (!res.ok) {
    const text = await res.text().catch(() => "");
    let parsed: unknown;
    try {
      parsed = JSON.parse(text);
    } catch {
      parsed = null;
    }
    if (res.status === 402) {
      const detail = (parsed as { detail?: EngineFreePassErrorDetail })?.detail;
      throw new FortuneEngineError(
        `saju_engine 프리패스 인증 실패(${path}): ${detail?.message_kr ?? text.slice(0, 200)}`,
        402,
        "FREE_PASS"
      );
    }
    if (res.status === 422) {
      const detail = (parsed as { detail?: EnginePydanticErrorDetailItem[] })?.detail;
      const firstMsg = Array.isArray(detail) && detail[0] ? detail[0].msg : text.slice(0, 200);
      throw new FortuneEngineError(
        `saju_engine 입력값 검증 실패(${path}): ${firstMsg}`,
        422,
        "VALIDATION"
      );
    }
    throw new FortuneEngineError(
      `saju_engine 호출 실패(${path}, status=${res.status}): ${text.slice(0, 200)}`,
      res.status,
      "UNKNOWN"
    );
  }

  return (await res.json()) as T;
}

/** UserProfile 저장 포맷(birthDate: "YYYY-MM-DD" 문자열, birthTime: "HH:mm" 또는
 * null, isLunar: boolean, gender: "male"|"female") → saju_engine BirthInput 로
 * 변환한다. year/month/day는 매번 "오늘(KST)"로 덮어써서 호출하므로 이 함수는
 * hour/minute/gender/is_lunar만 담당한다. */
export interface ProfileBirthInfo {
  birthDate: string; // "YYYY-MM-DD" — 연/월/일은 호출 시점에 오늘 날짜로 교체되므로 여기선 참고만
  birthTime: string | null; // "HH:mm"
  isLunar: boolean;
  /** 음력 윤달 여부(isLunar=true일 때만 의미 있음) — 음력 핵심 결함 수정 지시에 따라 추가. */
  isLeapMonth: boolean;
  gender: string | null;
}

// [귀인지도 AI 사주 해석 시진 적용 규칙 — 2026-11] "오늘의 운세"도
// saju-renewal(interpret/topics)과 동일한 saju_engine(/fortune/today/mudang 내부도
// calculate_saju()를 재사용)을 호출하므로, 같은 진태양시 경도 보정 버그(정각
// 경계가 체계적으로 한 칸 앞으로 밀리는 버그)의 영향을 동일하게 받는다. 두 곳이
// 서로 다른 시주를 사용자에게 보여주면 안 되므로, saju-engine-client.ts의
// correctHourForEngineTrueSolarBias()를 그대로 재사용해 일관되게 교정한다
// (교정 로직을 이 파일에 따로 복제하지 않음 — 단일 소스 유지).
function toEngineBaseInput(profile: ProfileBirthInfo): Pick<
  SajuBirthInput,
  "hour" | "minute" | "gender" | "isLunar" | "isLeapMonth"
> {
  let hour = 12;
  let minute = 0;
  if (profile.birthTime) {
    const m = /^(\d{1,2}):(\d{1,2})$/.exec(profile.birthTime);
    if (m) {
      hour = Number(m[1]);
      minute = Number(m[2]);
    }
  }
  hour = correctHourForEngineTrueSolarBias(hour, minute);
  const gender: "male" | "female" = profile.gender === "female" ? "female" : "male";
  return { hour, minute, gender, isLunar: profile.isLunar, isLeapMonth: profile.isLeapMonth };
}

function engineBodyFor(
  profile: ProfileBirthInfo,
  ymd: { year: number; month: number; day: number }
): Record<string, unknown> {
  const base = toEngineBaseInput(profile);
  return {
    year: ymd.year,
    month: ymd.month,
    day: ymd.day,
    hour: base.hour,
    minute: base.minute,
    gender: base.gender,
    is_lunar: base.isLunar,
    is_leap_month: base.isLeapMonth,
  };
}

/** 오늘의 운세 결과 형태(FortunePeriodResult.payload로 JSON 직렬화되어
 * 저장되고, Flutter가 그대로 소비한다). 기존 seal/title/summary/flow/
 * fields/caution 구조(섹션별 중복 노출 문제의 원인)를 전부 걷어내고,
 * "짧은 헤드라인 + 말풍선 여러 개"로 단순화했다.
 *
 * [하위호환] text/dayGanZhi는 2026-11 무당체 시절에 저장된 과거 DB 행을
 * 그대로 파싱하기 위해 optional로 남겨둔다(재생성/마이그레이션 없음).
 * 신규(2026-12 도완녀체) 결과는 text 대신 talks[]를, dayGanZhi 대신
 * headlineEmphasis/quote를 채운다. 화면 쪽에서는 "talks가 있으면 talks를,
 * 없으면 text 한 줄을 말풍선 1개로 취급"하는 방식으로 두 형태를 함께
 * 다룰 수 있다. */
export interface FortunePayload {
  headline: string; // 4~12자 강렬한 한 줄 제목
  headlineEmphasis?: string | null; // 헤드라인 중 강조할 부분 문자열(신규)
  /** @deprecated 무당체 시절 필드 — 과거 저장 데이터 호환용으로만 유지 */
  text?: string;
  talks?: DowanyeoTalkBubble[]; // 도완녀 선생님의 이야기(신규, 3~4개 말풍선)
  quote?: string | null; // 마무리 한 줄 글귀(신규)
  dayGanZhi: string | null; // @deprecated 한자 포함 원본 일진(과거 데이터 호환용). 신규 결과는 항상 null.
  luckyColor: string[];
  luckyDirection: string[];
  luckyNumber: number[];
  source: "llm" | "rule_fallback" | "cache";
}

export async function fetchTodayFortune(
  profile: ProfileBirthInfo,
  todayKst: { year: number; month: number; day: number }
): Promise<FortunePayload> {
  const body = engineBodyFor(profile, todayKst);
  const r = await postToEngine<DowanyeoTodayEngineResponse>("/fortune/today/dowanyeo", body);
  return {
    headline: r.headline || "오늘의 운세",
    headlineEmphasis: r.headline_emphasis ?? null,
    talks: Array.isArray(r.talks) ? r.talks : [],
    quote: r.quote ?? null,
    // [한자 노출 제거] 신규 엔드포인트는 day_gan_zhi 원본을 내려주지 않는다
    // (의도된 설계 — talks/headline 안에 이미 한글 표기가 녹아 있다).
    dayGanZhi: null,
    luckyColor: r.lucky_color ?? [],
    luckyDirection: r.lucky_direction ?? [],
    luckyNumber: r.lucky_number ?? [],
    source: r.source === "llm" || r.source === "cache" ? r.source : "rule_fallback",
  };
}

/** 기간 종류에 맞는 엔진 호출 + 매핑을 한 번에 수행하는 진입점.
 * [주간/월간 삭제] 더 이상 kind 분기가 필요 없다 — 오늘의 운세 전용. */
export async function fetchFortuneFromEngine(
  profile: ProfileBirthInfo,
  period: { startDate: Date }
): Promise<FortunePayload> {
  return fetchTodayFortune(profile, kstYmd(period.startDate));
}
