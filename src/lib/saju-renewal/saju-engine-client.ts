// [정통사주 리뉴얼 v1.0] Engine Client + Cache — 2025 진행 승인 지시 §4·§6·§7 구현.
//
// [§4 원칙 — 기존 사주 엔진은 수정하지 않음] 이 파일은 saju_engine(`/saju/v3/facts`,
// 기존 재사용)을 HTTP로 호출하는 소비자 코드일 뿐이다. saju_calculator.py/saju_facts.py
// 등 엔진 내부는 절대 수정하지 않는다:
//   기존 엔진 → 기존 FACT → (이 파일: Adapter/Cache) → 신규 Topic 구조
//
// [§6 핵심 — 캐시] 같은 출생정보라면 사용자가 다른 사주 이야기를 볼 때마다 사주 전체를
// 재계산하면 안 된다. 최초 계산 후 저장된 FACT를 계속 재사용한다.
//
// [§7 핵심 — 캐시 판정 기준 반드시 검증] 단순히 DB에 FACT가 존재한다는 이유만으로
// 재사용하지 않고, "현재 사용자의 사주 입력값"과 "캐시의 계산 기준"이 saju_engine이
// 실제로 계산에 쓰는 입력값 전체 기준으로 동일한지 확인한다. saju_engine
// (api/saju_api.py BirthInputV3, saju_calculator.py calculate_saju 시그니처)을 직접
// 확인한 결과, 클라이언트가 바꿀 수 있고 계산 결과에 영향을 주는 입력값은:
//   year, month, day, hour, minute, gender, is_lunar, zihour_policy
// 8개뿐이다(true_solar/longitude/dayun_method/current_year는 엔진 쪽 고정 기본값만
// 쓰고 이 클라이언트가 바꾸지 않으므로 캐시 키에 넣을 필요가 없다 — 바뀔 수 없는
// 값은 비교 대상에서 제외). birthKey는 이 8개 값 전체의 해시로 산출한다.

import crypto from "crypto";
import { prisma } from "@/lib/db";
import type { SajuV3Facts } from "./saju-facts-types";
import type { Categories69Response } from "./categories69-types";

/** saju_engine `api/saju_api.py BirthInputV3`와 1:1 대응하는 요청 입력.
 * [새 명칭 임의 생성 금지] 필드명은 엔진 Pydantic 모델(year/month/day/hour/minute/
 * gender/is_lunar/zihour_policy)과 동일한 의미를 유지하되, 이 레이어는 TypeScript
 * camelCase 관례를 따른다(실제 HTTP 전송 시점에만 snake_case로 변환). */
export interface SajuBirthInput {
  year: number;
  month: number;
  day: number;
  hour?: number; // 기본 12(엔진 기본값과 동일) — 시간 모름(timeUnknown) 케이스
  minute?: number; // 기본 0
  gender?: "male" | "female";
  isLunar?: boolean;
  /** 음력 윤달 여부(isLunar=true일 때만 의미 있음). 기본 false — 기존 호출부는
   * 변경 없이 그대로 평달로 계산되어 하위호환이 깨지지 않는다. */
  isLeapMonth?: boolean;
  /** 야자시 정책 — 엔진 기본값 "traditional"(23시 익일파). "legacy"는 기존 방식. */
  zihourPolicy?: "traditional" | "legacy";
}

export interface SajuEngineClientOptions {
  /** saju_engine base URL. 기본값은 사내 고정 포트(로컬 uvicorn, 외부 미노출). */
  baseUrl?: string;
  /** 환경변수가 없을 때도 호출이 막히지 않도록 하는 기본 타임아웃(ms). */
  timeoutMs?: number;
  /** 동일 userId로 캐시를 귀속시킬지 여부(비로그인 세션은 null로 호출). */
  userId?: number | null;
}

export const DEFAULT_BASE_URL = process.env.SAJU_ENGINE_BASE_URL ?? "http://127.0.0.1:8000";
const DEFAULT_TIMEOUT_MS = 15_000; // docs/11_API_계약서.md §5 "facts | 03 전체 15s"
/** access_control/free_pass.py verify_free_pass_token() 데모 검증 규칙 — "STB-" 접두사
 * + 32자 이상만 통과. 실서비스 회원 인증과 무관한 "서버-서버 내부 호출용 고정 토큰"이며,
 * 엔진 코드를 수정하지 않고 기존 데모 규칙을 그대로 만족시키는 값일 뿐이다.
 * [운영 전환 시 필수 조치] 이 토큰은 .env의 SAJU_ENGINE_FREE_PASS_TOKEN으로 반드시
 * 교체해야 한다 — 코드에 고정값을 두는 것은 로컬 개발 전용이며, 실서비스 반영 전
 * 인프라팀 확인이 필요한 별도 사항이다(이 파일이 임의로 운영 보안을 결정하지 않음).
 */
// [보안 수정 2026-10-19 — 전수검수 feat/saju-audit 085c297+3a89f2e 반영 ⑦] 상수
// 초기화는 모듈 로드 시점에 평가되므로, 이전 패턴(`?? "STB-..."`)처럼 "함수로
// 감싸지 않은" 상수 그대로 두면 production에서 토큰 미설정 시 `next build`의
// page-data 수집(모듈 로드) 단계에서조차 예외가 발생해 빌드 자체가 깨진다(원본
// 커밋 저자가 실제 재현 확인). 상수를 없애고, 진짜 요청 시점(아래 함수 호출 시)에만
// 환경변수를 읽고 운영에서 미설정이면 그 때 명확히 실패시킨다(고정 데모 토큰으로
// 무음 실행되는 사고를 원천 차단하되, 빌드 타임에는 절대 평가되지 않는다).
// [귀인지도 오늘·주간·월간 운세 — 2026-11 디자인 지시서] export로 전환 —
// 같은 saju_engine을 호출하는 다른 소비자 모듈(src/lib/fortune-period/*)이
// 이 운영 안전장치(운영에서 토큰 미설정 시 명확한 오류)를 중복 구현하지
// 않고 그대로 재사용하기 위함. 함수 내부 로직은 한 글자도 바꾸지 않았다.
export function freePassToken(): string {
  const fromEnv = process.env.SAJU_ENGINE_FREE_PASS_TOKEN;
  if (fromEnv) return fromEnv;
  if (process.env.NODE_ENV === "production") {
    // 운영에서 토큰 미설정 → 첫 엔진 호출이 명확한 오류로 실패한다.
    // (고정 데모 토큰으로 무음 무단 사용되는 것을 원천 차단)
    throw new SajuEngineClientError(
      "[SAJU_ENGINE] SAJU_ENGINE_FREE_PASS_TOKEN 환경변수가 설정되지 않았습니다 — 운영 배포 전 필수 설정입니다."
    );
  }
  return "STB-internal-server-call-00000000000000";
}

export class SajuEngineClientError extends Error {
  constructor(
    message: string,
    readonly statusCode?: number
  ) {
    super(message);
    this.name = "SajuEngineClientError";
  }
}

// ════════════════════════════════════════════════════════════════
// [귀인지도 AI 사주 해석 시진 적용 규칙 — 2026-11 "진행" 지시 대응]
//
// [버그] saju_calculator.py의 calculate_saju()는 기본값 true_solar=True,
// longitude=126.98(서울 고정)로 모든 입력에 "진태양시 보정"을 항상 적용한다.
// apply_true_solar()(saju_facts.py)가 `(longitude-135)*4분` ≈ -32.08분을 입력
// 시각에서 항상 빼는데, 이 보정이 12지신의 "정각 경계"(rangeStart:00)를 전부
// 체계적으로 넘어가 버려, 사용자가 선택한 시진보다 한 칸 이른 시진으로 엔진이
// 계산해버린다(2026-11 실측: lunar_python 재현 + calculate_saju() 실제 함수
// 재현 + 운영 saju_facts_cache 실측 데이터 3중 검증 — 12지신 정각 전부(12/12,
// 100%) 불일치 확인됨. 사용자가 "자시를 선택했는데 AI가 축시라고 해석한 적이
// 있다"고 보고한 실제 경험의 근본 원인).
//
// [엔진 비수정 원칙 재확인] saju_calculator.py/saju_facts.py의 apply_true_solar()
// 로직은 단 한 글자도 수정하지 않는다. longitude는 api/saju_api.py의
// BirthInput(V3) Pydantic 스키마에 아예 노출되어 있지 않아, 클라이언트가 경도를
// 바꿔 보낼 방법이 원천적으로 없다(확인 완료) — 즉 "엔진에 보내는 hour 자체를
// 교정"하는 것이 유일하게 가능한 해결 경로다.
//
// [해결책 — 시진 중앙시각 교정, 12/12 검증 완료] 정각(rangeStart:00) 대신 그
// 시진 구간의 "중앙 시각"(rangeStart+1시, 분=0)을 엔진에 보내면, 최대 -32분
// 보정을 받아도 여전히 올바른 시진 구간 안에 머무른다. 자시(23시 선택→익일
// 00:00 전송)의 월/연 경계 케이스도 일주(day pillar)가 흔들리지 않음을
// 재검증했다(계산 기준일이 그대로 유지되고 시주만 올바르게 보정됨).
//
// [적용 범위 — 왜 "정각 + 분=0"만 교정 대상인가] UserProfile.birthTime을 쓰는
// 모든 실사용자 입력 경로(birth_input_screen.dart, birth_info_minimal_screen.dart,
// guinji_onboarding_screen.dart, saju_input_screen.dart — 전수 확인 완료)는
// BirthdayPickerModal(12지신 정각 선택 UI)만 사용하며 저장값은 항상
// "{rangeStart 2자리}:00"다. 즉 "정각 + 분=0"은 사실상 "사용자가 12지신 중
// 하나를 직접 선택했다"와 동치다. DB의 레거시/테스트 시드 데이터(분단위 정밀값,
// prisma/seed_users.ts 등)는 이 집합에 속하지 않으므로 교정 대상에서 자동으로
// 제외되어 하위호환이 깨지지 않는다.
//
// [지시서 §1~§4 — "사용자가 선택한 시진을 그대로 전달, AI가 임의 재판정 금지"]
// 이 교정은 "AI가 시진을 재판정"하는 것이 아니다 — 사용자가 고른 시진을
// 엔진에 정확히 전달되도록 "엔진 자체의 경도 보정 버그를 상쇄"하는 입력값
// 보정일 뿐이며, 교정 후 엔진이 돌려주는 시주가 사용자가 고른 시진과 일치하는지
// checkHourPillarConflict()로 반드시 재확인한다(§6 "충돌 시 임의 해석 금지,
// 충돌 확인" 요건).
// ════════════════════════════════════════════════════════════════

/** rangeStart(시진 정각 hour) → 엔진이 반환하는 시지(時支) 한자(getTimeZhi()).
 * birthday_picker_types.dart의 kBirthdayZhiTimes와 1:1 대응(자시만 23시 고정,
 * 나머지는 rangeStart 그대로). */
const ZHI_RANGE_START_TO_HANJA: Record<number, string> = {
  23: "子", // 자시
  1: "丑", // 축시
  3: "寅", // 인시
  5: "卯", // 묘시
  7: "辰", // 진시
  9: "巳", // 사시
  11: "午", // 오시
  13: "未", // 미시
  15: "申", // 신시
  17: "酉", // 유시
  19: "戌", // 술시
  21: "亥", // 해시
};

/**
 * [시진 중앙시각 교정] 사용자가 12지신 정각(분=0)을 선택한 경우에 한해, 엔진에
 * 보낼 hour를 "그 시진 구간의 중앙 시각"(rangeStart+1)으로 바꾼다. 그 외(시간
 * 모름 기본값 12, 레거시 분단위 데이터 등)는 입력을 그대로 반환한다 — 이 교정은
 * 오직 "12지신 정각 선택" 케이스에만 적용되는 좁은 범위의 안전장치다.
 */
export function correctHourForEngineTrueSolarBias(hour: number, minute: number): number {
  if (minute !== 0) return hour;
  if (!(hour in ZHI_RANGE_START_TO_HANJA)) return hour;
  return (hour + 1) % 24;
}

export interface HourPillarConflict {
  /** 사용자가 실제로 선택한 시진의 rangeStart(교정 전 원래 hour). */
  selectedHour: number;
  /** 그 시진에서 기대되는 시지 한자. */
  expectedZhiHanja: string;
  /** 엔진이 실제로 반환한 시지 한자(교정 적용 후에도 다르면 진짜 충돌). */
  actualZhiHanja: string | undefined;
}

/**
 * [지시서 §6 "충돌 확인"] 중앙시각 교정을 적용한 뒤에도(알려지지 않은 엣지케이스로)
 * 엔진이 반환한 시주 지지가 사용자가 선택한 시진과 다르면, 그 값을 조용히 그대로
 * 믿고 해석을 진행하지 않는다 — 운영 로그에 명확히 남겨 확인 가능하게 한다.
 * [서비스 중단 안 함] 엔진 응답이 정상 스키마인 이상 해석 자체는 계속 진행한다
 * (운영 중단보다 로그 가시성 확보가 우선 — 기존 폴백 설계 원칙과 동일). 검증 대상이
 * 아니면(시간 모름, 레거시 분단위 데이터 등) null을 반환한다.
 */
export function checkHourPillarConflict(
  originalHour: number,
  originalMinute: number,
  facts: SajuV3Facts
): HourPillarConflict | null {
  if (originalMinute !== 0) return null;
  const expected = ZHI_RANGE_START_TO_HANJA[originalHour];
  if (!expected) return null;
  const actual = facts.pillars?.hour?.zhi;
  if (actual && actual !== expected) {
    return { selectedHour: originalHour, expectedZhiHanja: expected, actualZhiHanja: actual };
  }
  return null;
}

function normalizeInput(input: SajuBirthInput): Required<SajuBirthInput> {
  return {
    year: input.year,
    month: input.month,
    day: input.day,
    hour: input.hour ?? 12,
    minute: input.minute ?? 0,
    gender: input.gender ?? "male",
    isLunar: input.isLunar ?? false,
    isLeapMonth: input.isLeapMonth ?? false,
    zihourPolicy: input.zihourPolicy ?? "traditional",
  };
}

/**
 * [§7 캐시 판정 기준] saju_engine 계산에 실제 영향을 주는 입력값 8개 전체를 직렬화해
 * sha256 해시로 만든다. 하나라도 다르면 다른 birthKey가 나와야 하므로, 값들을 구분자로
 * 고정 순서 결합한다(정렬이 아니라 고정 스키마 순서 — 필드 추가 시 반드시 이 순서 끝에
 * 덧붙이고 기존 순서를 바꾸지 않아야 과거 캐시와의 하위호환이 깨지지 않는다).
 */
export function computeBirthKey(input: SajuBirthInput): string {
  const n = normalizeInput(input);
  const raw = [
    n.year,
    n.month,
    n.day,
    n.hour,
    n.minute,
    n.gender,
    n.isLunar,
    n.zihourPolicy,
    n.isLeapMonth,
  ].join("|");
  return crypto.createHash("sha256").update(raw).digest("hex");
}

async function callSajuEngineFacts(
  input: Required<SajuBirthInput>,
  options: SajuEngineClientOptions
): Promise<SajuV3Facts> {
  const baseUrl = options.baseUrl ?? DEFAULT_BASE_URL;
  const timeoutMs = options.timeoutMs ?? DEFAULT_TIMEOUT_MS;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const res = await fetch(`${baseUrl}/saju/v3/facts`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Free-Pass": freePassToken(),
      },
      body: JSON.stringify({
        year: input.year,
        month: input.month,
        day: input.day,
        hour: input.hour,
        minute: input.minute,
        gender: input.gender,
        is_lunar: input.isLunar,
        is_leap_month: input.isLeapMonth,
        zihour_policy: input.zihourPolicy,
      }),
      signal: controller.signal,
    });

    if (!res.ok) {
      const body = await res.text().catch(() => "");
      throw new SajuEngineClientError(
        `saju_engine /saju/v3/facts 호출 실패(status=${res.status}): ${body.slice(0, 200)}`,
        res.status
      );
    }
    return (await res.json()) as SajuV3Facts;
  } catch (e) {
    if (e instanceof SajuEngineClientError) throw e;
    if (e instanceof Error && e.name === "AbortError") {
      throw new SajuEngineClientError(`saju_engine 응답 타임아웃(${timeoutMs}ms 초과)`);
    }
    throw new SajuEngineClientError(
      `saju_engine 호출 중 알 수 없는 오류: ${e instanceof Error ? e.message : String(e)}`
    );
  } finally {
    clearTimeout(timer);
  }
}

export interface GetSajuFactsResult {
  facts: SajuV3Facts;
  birthKey: string;
  /** true면 SajuFactsCache 재사용(엔진 재호출 없음), false면 이번 호출에서 새로 계산. */
  fromCache: boolean;
  /** [시진 적용 규칙 §6] 중앙시각 교정 후에도 엔진이 반환한 시주가 사용자가 선택한
   * 시진과 다르면 여기 채워진다(정상 케이스에서는 항상 null). 호출부는 이 값을
   * 임의로 해석하지 말고 로그/운영 확인 대상으로만 다뤄야 한다. */
  hourPillarConflict: HourPillarConflict | null;
}

/**
 * [메인 진입점] §6 "최초 계산 후 저장된 FACT를 계속 사용" + §7 "캐시 판정 기준 검증"을
 * 함께 구현한다:
 *   1) computeBirthKey()로 입력값 8개 전체 기준 birthKey 산출
 *   2) SajuFactsCache.birthKey로 조회 — 있으면(=입력값이 전부 동일했을 때만 같은 키가
 *      나옴) 엔진을 재호출하지 않고 저장된 facts_json을 그대로 반환
 *   3) 없으면 엔진을 1회 호출하고, 결과를 birthKey와 함께 저장(이후 재사용)
 * [재계산 금지 재확인] docs/05_데이터_API_상태.md "09 순환에서는 재계산 금지"와
 * 정확히 대응 — 09(더보기/추가 이야기) 화면이 topics/select를 다시 호출해도, 이
 * 함수가 같은 birthKey로 캐시 히트하므로 엔진 재계산이 일어나지 않는다.
 *
 * [귀인지도 AI 사주 해석 시진 적용 규칙 — 진태양시 경도 보정 버그 교정]
 * 사용자가 선택한 hour/minute(= 12지신 정각)을 "원본"으로 보존하되, 엔진에
 * 실제로 전송하는 hour는 correctHourForEngineTrueSolarBias()로 중앙시각 교정한
 * 값을 쓴다. birthKey도 "엔진에 실제로 전달되는 값" 기준으로 산출되므로, 이
 * 수정 배포 이후에는 과거(버그 상태에서 계산된) 캐시 레코드와 자동으로 다른
 * birthKey가 나와 절대 재사용되지 않는다(별도 캐시 무효화 작업 불필요).
 */
export async function getSajuFacts(
  input: SajuBirthInput,
  options: SajuEngineClientOptions = {}
): Promise<GetSajuFactsResult> {
  const normalized = normalizeInput(input);
  const originalHour = normalized.hour;
  const originalMinute = normalized.minute;
  const correctedHour = correctHourForEngineTrueSolarBias(originalHour, originalMinute);
  const engineInput: Required<SajuBirthInput> = { ...normalized, hour: correctedHour };
  const birthKey = computeBirthKey(engineInput);

  const cached = await prisma.sajuFactsCache.findUnique({ where: { birthKey } });
  if (cached && cached.status === "active" && !cached.deletedAt) {
    const facts = JSON.parse(cached.factsJson) as SajuV3Facts;
    const hourPillarConflict = checkHourPillarConflict(originalHour, originalMinute, facts);
    if (hourPillarConflict) {
      console.warn(
        `[saju-engine-client] 시진 충돌 감지(캐시) — 선택=${hourPillarConflict.selectedHour}시 ` +
          `기대=${hourPillarConflict.expectedZhiHanja} 실제=${hourPillarConflict.actualZhiHanja} birthKey=${birthKey}`
      );
    }
    return { facts, birthKey, fromCache: true, hourPillarConflict };
  }

  const facts = await callSajuEngineFacts(engineInput, options);
  const hourPillarConflict = checkHourPillarConflict(originalHour, originalMinute, facts);
  if (hourPillarConflict) {
    console.warn(
      `[saju-engine-client] 시진 충돌 감지(신규 계산) — 선택=${hourPillarConflict.selectedHour}시 ` +
        `기대=${hourPillarConflict.expectedZhiHanja} 실제=${hourPillarConflict.actualZhiHanja} birthKey=${birthKey}`
    );
  }

  // [멱등 upsert] 동시 요청(레이스)으로 같은 birthKey가 두 번 계산되더라도 unique
  // 제약(birthKey)에 의해 저장은 1건으로 귀결된다 — upsert로 레이스 컨디션 자체를
  // 에러 없이 흡수한다(마지막 쓰기가 반영되지만 같은 입력이면 결과도 결정론적으로 동일).
  await prisma.sajuFactsCache.upsert({
    where: { birthKey },
    create: {
      userId: options.userId ?? null,
      birthKey,
      birthDate: `${normalized.year}-${String(normalized.month).padStart(2, "0")}-${String(normalized.day).padStart(2, "0")}`,
      // [시진 적용 규칙] 레코드에는 "사용자가 실제로 선택한 원본 시각"을 남긴다
      // (운영 조회/디버깅 시 사용자 입력을 그대로 보여주기 위함 — birthKey 자체는
      // 위에서 이미 엔진 전송값(engineInput) 기준으로 산출되어 캐시 유일성을
      // 올바르게 보장하므로, 이 표시용 필드가 원본이어도 캐시 판정에는 영향 없음).
      birthTime: `${String(normalized.hour).padStart(2, "0")}:${String(normalized.minute).padStart(2, "0")}`,
      isLunar: normalized.isLunar,
      isLeapMonth: normalized.isLeapMonth,
      gender: normalized.gender,
      zihourPolicy: normalized.zihourPolicy,
      factsJson: JSON.stringify(facts),
    },
    update: {
      factsJson: JSON.stringify(facts),
      status: "active",
      deletedAt: null,
    },
  });

  return { facts, birthKey, fromCache: false, hourPillarConflict };
}

// ════════════════════════════════════════════════════════════════
// [dowanyeo_v2(9섹션) 결제+생성 연동 — 2026-12] POST /saju/v3/dowanyeo-report
// 호출 전용 함수. 위 getSajuFacts()/callSajuEngineFacts()와는 별도 엔드포인트
// (계산 결과가 아니라 LLM 9섹션 해석 리포트를 반환)이고, 캐시 대상도 아니다
// (리포트는 결제 1건=생성 1회가 원칙이라 birthKey 캐시를 적용하면 안 됨 —
// dowanyeo-report route.ts 자체의 DowanyeoReportJob이 "이미 생성했는지"를
// 대신 보장한다). 실측 생성 시간이 321초(5분 이상)까지 걸릴 수 있어
// 타임아웃을 넉넉히 잡는다(nginx proxy_read_timeout도 이 값 이상으로 맞춰야
// 함 — bokju-coupon-ai-background-client.ts의 120초 사례와 동일한 교훈).
export const DOWANYEO_REPORT_TIMEOUT_MS = 10 * 60 * 1000; // 10분

/**
 * dowanyeo_front_service.generate_dowanyeo_front_section()의 반환 모양과
 * 1:1 대응 (ai_layer/dowanyeo_v2/dowanyeo_front_service.py 실제 return문들에서
 * 확인, 발명 없음). source="llm"일 때만 qa_warnings/cross_customer_sim/
 * repaired가 존재할 수 있고, source="rule_fallback"일 때만 fallback_reason이
 * 존재한다 — 둘 다 optional로 둔다.
 */
export interface DowanyeoFrontSection {
  section_key: string; // "front_intro" | "front_story"
  pdf_title: string;
  source: string; // "llm" | "rule_fallback"
  text: string;
  evidence_used: string[];
  qa_passed: boolean | null;
  qa_warnings?: string[];
  cross_customer_sim?: number;
  repaired?: boolean;
  fallback_reason?: string;
}

/**
 * saju_api.py의 /saju/v3/dowanyeo-report 라우트가 generate_dowanyeo_report_
 * parallel() 성공 후 같은 응답 객체에 resp["front"] = generate_dowanyeo_front(...)
 * 를 덧붙인 결과 모양(api/saju_api.py 약 1060~1115행에서 확인). front 생성
 * 자체가 예외를 던지면(9섹션 결과에는 영향 없이) {"error": "..."} 모양으로
 * 대체된다 — 소비자는 반드시 "error" 키 유무로 두 모양을 구분해야 한다.
 */
export interface DowanyeoFrontResult {
  front_intro?: DowanyeoFrontSection;
  front_story?: DowanyeoFrontSection;
  error?: string;
}

export interface DowanyeoReportResult {
  source: string; // "llm" | "rule_fallback" | 섹션별 혼합(문서 레벨에서는 참고용)
  sections: Array<Record<string, unknown>> | null;
  document_qa_passed: boolean | null;
  document_qa_fails?: string[];
  payment_id?: string;
  /**
   * front_intro/front_story(도완녀 선생님 소개 + 인생이야기) — 9섹션과 같은
   * HTTP 응답에 이미 포함되어 있다(별도 엔진 호출 불필요, api/saju_api.py
   * 1060~1115행에서 확인). front 생성이 통째로 실패한 경우 {error: string}
   * 모양일 수 있으므로 사용 전 "error" in front 체크 필요.
   */
  front?: DowanyeoFrontResult;
  [key: string]: unknown;
}

/**
 * Python saju_engine의 POST /saju/v3/dowanyeo-report를 호출한다. 엔진이
 * "이미 소비된 payment_id"(409)를 돌려주면 SajuEngineClientError(409)로
 * 변환해 던진다 — 호출부(dowanyeo-report/start route.ts)가 이를 "엔진
 * 보조가드가 막음" 신호로 구분해 처리할 수 있게 한다(§ 엔진은 보조
 * 안전장치 — 메인 판단은 admin_web DowanyeoReportJob/Wallet 쪽).
 */
/** README §5 "04 현실정보" 5개 구조화 필드 — PremiumSajuRealityInfo(Flutter)와
 * 1:1 대응. saju_engine DowanyeoReportRequestV3(2026-12 추가)과 동일한
 * snake_case 필드명으로 전송한다. 전부 선택값 — 생략 시 엔진이 전부 None/빈
 * 값으로 처리해 기존 동작과 100% 동일하다(하위 호환). */
export interface DowanyeoRealityInput {
  marriage?: string | null;
  kids?: string | null;
  job?: string | null;
  love?: string | null;
  interest?: string[] | null;
}

export async function callDowanyeoReport(
  input: SajuBirthInput,
  paymentId: string,
  question: string | undefined,
  options: SajuEngineClientOptions = {},
  reality: DowanyeoRealityInput = {}
): Promise<DowanyeoReportResult> {
  const normalized = normalizeInput(input);
  const baseUrl = options.baseUrl ?? DEFAULT_BASE_URL;
  const timeoutMs = options.timeoutMs ?? DOWANYEO_REPORT_TIMEOUT_MS;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(`${baseUrl}/saju/v3/dowanyeo-report`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Free-Pass": freePassToken(),
      },
      body: JSON.stringify({
        year: normalized.year,
        month: normalized.month,
        day: normalized.day,
        hour: normalized.hour,
        minute: normalized.minute,
        gender: normalized.gender,
        is_lunar: normalized.isLunar,
        is_leap_month: normalized.isLeapMonth,
        zihour_policy: normalized.zihourPolicy,
        payment_id: paymentId,
        question: question ?? "",
        // [2026-12 현실정보(INPUT) 5필드 연결] 전부 선택값 — 호출부가 넘기지
        // 않으면 undefined로 직렬화에서 자동 생략되어(JSON.stringify는
        // undefined 값의 키를 생략) 엔진 쪽 Optional 기본값(None)과 동일하게
        // 처리된다. saju_engine DowanyeoReportRequestV3 필드명과 동일.
        marriage: reality.marriage ?? undefined,
        kids: reality.kids ?? undefined,
        job: reality.job ?? undefined,
        love: reality.love ?? undefined,
        interest: reality.interest ?? undefined,
      }),
      signal: controller.signal,
    });

    if (!res.ok) {
      const body = await res.text().catch(() => "");
      throw new SajuEngineClientError(
        `saju_engine /saju/v3/dowanyeo-report 호출 실패(status=${res.status}): ${body.slice(0, 300)}`,
        res.status
      );
    }
    return (await res.json()) as DowanyeoReportResult;
  } catch (e) {
    if (e instanceof SajuEngineClientError) throw e;
    if (e instanceof Error && e.name === "AbortError") {
      throw new SajuEngineClientError(
        `saju_engine 도완녀 리포트 생성이 ${timeoutMs}ms 내에 완료되지 않았습니다(타임아웃).`
      );
    }
    throw new SajuEngineClientError(
      `saju_engine 도완녀 리포트 호출 중 알 수 없는 오류: ${e instanceof Error ? e.message : String(e)}`
    );
  } finally {
    clearTimeout(timer);
  }
}

/**
 * [TodoWrite #6 선행 작업] saju_engine POST /saju/v3/categories69를 호출한다.
 * build-report-json.ts가 report.schema.json의 wealth/career/love/family/health/
 * daeun 등 "엔진이 실제로 계산한 구조화 데이터"를 가져오는 유일한 통로다.
 * callSajuEngineFacts()와 동일한 패턴(X-Free-Pass 헤더, AbortController 타임아웃,
 * SajuEngineClientError 변환)을 따른다. 엔진 내부(category69.py)는 수정하지 않고
 * 순수 소비자 코드로만 동작한다(§4 원칙).
 */
export async function callCategories69(
  input: SajuBirthInput,
  options: SajuEngineClientOptions = {}
): Promise<Categories69Response> {
  const normalized = normalizeInput(input);
  const baseUrl = options.baseUrl ?? DEFAULT_BASE_URL;
  const timeoutMs = options.timeoutMs ?? DEFAULT_TIMEOUT_MS;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const res = await fetch(`${baseUrl}/saju/v3/categories69`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Free-Pass": freePassToken(),
      },
      body: JSON.stringify({
        year: normalized.year,
        month: normalized.month,
        day: normalized.day,
        hour: normalized.hour,
        minute: normalized.minute,
        gender: normalized.gender,
        is_lunar: normalized.isLunar,
        is_leap_month: normalized.isLeapMonth,
        zihour_policy: normalized.zihourPolicy,
      }),
      signal: controller.signal,
    });

    if (!res.ok) {
      const body = await res.text().catch(() => "");
      throw new SajuEngineClientError(
        `saju_engine /saju/v3/categories69 호출 실패(status=${res.status}): ${body.slice(0, 300)}`,
        res.status
      );
    }
    return (await res.json()) as Categories69Response;
  } catch (e) {
    if (e instanceof SajuEngineClientError) throw e;
    if (e instanceof Error && e.name === "AbortError") {
      throw new SajuEngineClientError(`saju_engine /saju/v3/categories69 응답 타임아웃(${timeoutMs}ms 초과)`);
    }
    throw new SajuEngineClientError(
      `saju_engine /saju/v3/categories69 호출 중 알 수 없는 오류: ${e instanceof Error ? e.message : String(e)}`
    );
  } finally {
    clearTimeout(timer);
  }
}
