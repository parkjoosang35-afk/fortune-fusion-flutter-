// [귀인지도 회원가입 및 통합 사주 프로필 시스템 최종 개발 기획서 — PART 3
// "사주 수정 가능, 단 남용 방지"] 사주 계산에 실제로 영향을 주는 입력
// (생년월일/시/음양력/윤달/시간모름/성별)이 "최초 입력 이후" 바뀔 때마다
// 소비되는 최근 30일 롤링 윈도우 쿼터를 관리한다.
//
// [기존 미구현 상태 확인] saju-birth-date-validator.ts 주석이 참조하던
// "saju-abuse-risk-score.ts"는 실제로는 존재하지 않았다(파일시스템 확인
// 완료) — 이 파일이 그 역할을 실제로 구현한다. 이름을 risk-score에서
// abuse-guard로 바꾼 이유: 이번 구현은 익명/이상치 탐지("risk score")가
// 아니라 단순 횟수 제한("guard")이기 때문 — 과도한 범위 확장을 피한다
// (최종지시서 "범위를 임의로 확장하지 않는다" 원칙과 동일 기조).
//
// [설계]
//  · "최초 입력"(이 프로필에 birthDate가 아직 없던 상태에서 처음 채우는
//    경우)은 수정이 아니므로 쿼터를 소비하지 않는다 — 회원가입/프로필
//    미완성 회원의 최초 완성 흐름을 막지 않는다.
//  · 윈도우는 고정 달력월이 아니라 "최근 30일 롤링" — 마지막으로 윈도우가
//    열린 시각(birthEditWindowStart)으로부터 30일이 지나면 카운트를 0으로
//    리셋하고 새 윈도우를 연다.
//  · 한도는 SystemSetting(saju_birth_edit_limit_30d)으로 운영 중 조정
//    가능 — getMinBirthYear()와 동일 패턴(설정 없으면 기본값 폴백, 설정
//    자체의 부재/파싱 실패로 서버가 죽거나 전부 차단하지 않는다).
import { prisma } from "@/lib/db";

export class SajuEditLimitExceededError extends Error {
  resetAt: Date;
  limit: number;
  constructor(resetAt: Date, limit: number) {
    super(
      `최근 30일 동안 사주정보를 ${limit}회 수정했습니다. ${resetAt.toISOString()} 이후 다시 시도해주세요.`
    );
    this.name = "SajuEditLimitExceededError";
    this.resetAt = resetAt;
    this.limit = limit;
  }
}

const DEFAULT_BIRTH_EDIT_LIMIT_30D = 3;
const BIRTH_EDIT_LIMIT_SETTING_KEY = "saju_birth_edit_limit_30d";
const EDIT_WINDOW_MS = 30 * 24 * 60 * 60 * 1000;

/** [getMinBirthYear()와 동일 패턴] system_settings에서 30일 수정 한도를 읽는다. */
export async function getBirthEditLimit30d(): Promise<number> {
  try {
    const row = await prisma.systemSetting.findUnique({
      where: { key: BIRTH_EDIT_LIMIT_SETTING_KEY },
    });
    if (!row || row.status !== "active") return DEFAULT_BIRTH_EDIT_LIMIT_30D;
    const parsed = JSON.parse(row.value);
    return typeof parsed === "number" && Number.isInteger(parsed) && parsed > 0
      ? parsed
      : DEFAULT_BIRTH_EDIT_LIMIT_30D;
  } catch {
    return DEFAULT_BIRTH_EDIT_LIMIT_30D;
  }
}

/**
 * 사주 계산에 영향을 주는 필드 중 하나라도 "기존 값과 다르게" 바뀌는지
 * 판정한다. 최초 입력(기존 birthDate가 비어 있는 상태)은 호출측에서
 * 별도로 걸러 이 함수를 아예 호출하지 않는다(§ 위 설계 참고).
 */
export function sajuAffectingFieldsChanged(
  existing: {
    gender: string | null;
    profile: {
      birthDate: string | null;
      birthTime: string | null;
      isLunar: boolean;
      isLeapMonth: boolean;
      birthTimeUnknown: boolean;
    } | null;
  },
  body: {
    birth_date?: string | null;
    birth_time?: string | null;
    is_lunar?: boolean;
    is_leap_month?: boolean;
    birth_time_unknown?: boolean;
    gender?: string | null;
  }
): boolean {
  const p = existing.profile;
  if (!p) return false;
  const newBirthDate = body.birth_date !== undefined ? body.birth_date : p.birthDate;
  const newBirthTime = body.birth_time !== undefined ? body.birth_time : p.birthTime;
  const newIsLunar = body.is_lunar !== undefined ? body.is_lunar : p.isLunar;
  const newIsLeapMonth = body.is_leap_month !== undefined ? body.is_leap_month : p.isLeapMonth;
  const newBirthTimeUnknown =
    body.birth_time_unknown !== undefined ? body.birth_time_unknown : p.birthTimeUnknown;
  const newGender = body.gender !== undefined ? body.gender : existing.gender;
  return (
    newBirthDate !== p.birthDate ||
    newBirthTime !== p.birthTime ||
    newIsLunar !== p.isLunar ||
    newIsLeapMonth !== p.isLeapMonth ||
    newBirthTimeUnknown !== p.birthTimeUnknown ||
    newGender !== existing.gender
  );
}

export interface BirthEditGuardState {
  lastBirthEditAt: Date;
  birthEditCount30d: number;
  birthEditWindowStart: Date;
}

/**
 * 30일 롤링 윈도우 쿼터를 판정한다. 한도 초과 시
 * [SajuEditLimitExceededError]를 던진다(호출측에서 429로 변환). 허용되면
 * DB에 반영할 다음 상태([BirthEditGuardState])를 반환한다 — 이 값을
 * 그대로 user_profiles.update data에 병합한다.
 */
export async function checkAndAdvanceBirthEditGuard(
  current: {
    lastBirthEditAt: Date | null;
    birthEditCount30d: number;
    birthEditWindowStart: Date | null;
  },
  now: Date = new Date()
): Promise<BirthEditGuardState> {
  const limit = await getBirthEditLimit30d();
  const windowStart = current.birthEditWindowStart;
  const windowExpired =
    !windowStart || now.getTime() - windowStart.getTime() > EDIT_WINDOW_MS;
  const countInCurrentWindow = windowExpired ? 0 : current.birthEditCount30d;

  if (countInCurrentWindow >= limit) {
    const effectiveWindowStart = windowStart ?? now;
    throw new SajuEditLimitExceededError(
      new Date(effectiveWindowStart.getTime() + EDIT_WINDOW_MS),
      limit
    );
  }

  return {
    lastBirthEditAt: now,
    birthEditCount30d: countInCurrentWindow + 1,
    birthEditWindowStart: windowExpired ? now : windowStart!,
  };
}
