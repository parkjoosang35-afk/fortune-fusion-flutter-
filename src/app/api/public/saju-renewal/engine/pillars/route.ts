// [귀인지도 사주엔진 통일 — 3단계] POST /api/public/saju-renewal/engine/pillars
//
// [목적] "하나의 사주엔진"으로 통일한다는 지시(2026-12)에 따라, 귀인지도
// 브랜드 전역에서 사주를 계산하는 모든 곳(현재 메뉴 + 향후 신설되는 메뉴
// 전부)이 이 API 하나를 거쳐 Python saju_engine(`/saju/v3/facts`, 유일한
// 계산처, 수정 금지)의 4주 간지 + 대운을 공급받도록 한다.
//
// [설계 원칙 — "엔진 재구현 금지" 그대로 계승]
// 1) 이 라우트는 계산을 하지 않는다. getSajuFacts()(saju-engine-client.ts,
//    캐시 포함, 기존 재사용)를 호출해 Python 엔진의 결과를 그대로 반환할
//    뿐이다.
// 2) 응답은 "4주 간지(년/월/일/시 — 진태양시 보정 반영)"와 "대운 9개(절기
//    보정 반영)"만 담는다 — 이 두 가지만 "출생시각 정밀 계산"이 실제로
//    필요한 영역이기 때문이다(세운/월운은 조사 결과 출생시각과 무관한
//    순수 60갑자 공식이라 Flutter가 기존 엔진으로 직접 재계산할 수 있고,
//    오행/지장간/십신/십이운성/합충형파해/신살/신강신약/용신은 전부
//    "4주 간지만" 입력받는 Flutter 순수 함수들이 이미 있으므로 이 API가
//    대신 계산해 내려줄 필요가 없다 — 중복 계산/중복 유지보수 방지).
//
// [두 가지 입력 모드 지원]
// - 모드 A(로그인 프로필 기반): body에 birth 정보가 없으면 로그인한
//   사용자의 UserProfile에서 조회한다(topics/select/route.ts와 동일 패턴).
//   예) 홈 화면 교차검증, 궁합지도/귀인지도에서 "나"의 사주.
// - 모드 B(화면 직접 입력 기반): body에 birth 정보가 있으면 그 값을
//   그대로 사용한다(로그인 여부와 무관). 예) 귀인지도 참여 폼(초대받은
//   사람이 직접 입력), 정통사주 리뉴얼 입력 화면의 실시간 미리보기.
//   이 모드는 로그인을 요구하지 않는다 — 기존 guinji_provider.dart의
//   createMapWithInput()/joinMap() 호출부가 비로그인 참여자도 지원해야
//   하기 때문(기존 g/[token]/join 라우트와 동일한 "로그인 불필요" 원칙).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest } from "@/lib/user-auth";
import {
  getSajuFacts,
  SajuEngineClientError,
  type SajuBirthInput,
} from "@/lib/saju-renewal/saju-engine-client";

export const dynamic = "force-dynamic";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

class EnginePillarsError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

const ERROR_STATUS: Record<string, number> = {
  INVALID_REQUEST_BODY: 400,
  BIRTH_INFO_REQUIRED: 400,
  INVALID_BIRTH_DATE: 400,
  GENDER_REQUIRED: 400,
  LOGIN_REQUIRED: 401,
  FACT_ENGINE_UNAVAILABLE: 503,
};

const ERROR_MESSAGE: Record<string, string> = {
  INVALID_REQUEST_BODY: "요청 본문이 올바르지 않습니다.",
  BIRTH_INFO_REQUIRED: "출생정보가 등록되어 있지 않습니다. 프로필을 먼저 입력해주세요.",
  INVALID_BIRTH_DATE: "생년월일 형식이 올바르지 않습니다(YYYY-MM-DD).",
  GENDER_REQUIRED: "성별을 입력해 주세요. 성별 정보가 있어야 정확한 대운 방향을 계산할 수 있습니다.",
  LOGIN_REQUIRED: "로그인이 필요합니다.",
  FACT_ENGINE_UNAVAILABLE: "사주 계산 결과를 가져오는 중 오류가 발생했습니다. 잠시 후 다시 시도해주세요.",
};

interface RequestBody {
  // 모드 B(직접 입력) — 전부 지정되면 로그인 프로필 조회를 건너뛴다.
  birth_date?: unknown; // 'YYYY-MM-DD'
  birth_time?: unknown; // 'HH:mm' | null(시간모름)
  is_lunar?: unknown;
  is_leap_month?: unknown;
  gender?: unknown; // 'male' | 'female'
  // 대운 개수(기본 9 — 기존 saju_engine.dart/DaewoonEngine과 동일 범위).
  daewoon_count?: unknown;
}

/** "YYYY-MM-DD" → {year,month,day}. topics/select/route.ts의 parseBirthDate와 동일 패턴. */
function parseBirthDate(birthDate: string): { year: number; month: number; day: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate);
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) return null;
  return { year, month, day };
}

function parseBirthTime(
  birthTime: string | null | undefined,
  birthTimeUnknown: boolean
): { hour?: number; minute?: number } {
  if (birthTimeUnknown || !birthTime) return {};
  const match = /^(\d{1,2}):(\d{1,2})$/.exec(birthTime);
  if (!match) return {};
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return {};
  return { hour, minute };
}

function toEngineGender(gender: string | null | undefined): "male" | "female" | undefined {
  if (gender === "male" || gender === "female") return gender;
  return undefined;
}

export async function POST(request: NextRequest) {
  try {
    let rawBody: RequestBody;
    try {
      rawBody = await request.json();
    } catch {
      throw new EnginePillarsError("INVALID_REQUEST_BODY", ERROR_MESSAGE.INVALID_REQUEST_BODY);
    }

    let birthInput: SajuBirthInput;

    const hasDirectBirthDate =
      typeof rawBody.birth_date === "string" && rawBody.birth_date.length > 0;

    if (hasDirectBirthDate) {
      // ── 모드 B: 화면 직접 입력 기반(로그인 불필요) ──
      const parsedDate = parseBirthDate(rawBody.birth_date as string);
      if (!parsedDate) {
        throw new EnginePillarsError("INVALID_BIRTH_DATE", ERROR_MESSAGE.INVALID_BIRTH_DATE);
      }
      const birthTimeUnknown = rawBody.birth_time === null || rawBody.birth_time === undefined;
      const { hour, minute } = parseBirthTime(
        typeof rawBody.birth_time === "string" ? rawBody.birth_time : null,
        birthTimeUnknown
      );
      const engineGender = toEngineGender(
        typeof rawBody.gender === "string" ? rawBody.gender : null
      );
      if (!engineGender) {
        throw new EnginePillarsError("GENDER_REQUIRED", ERROR_MESSAGE.GENDER_REQUIRED);
      }
      birthInput = {
        year: parsedDate.year,
        month: parsedDate.month,
        day: parsedDate.day,
        hour,
        minute,
        gender: engineGender,
        isLunar: rawBody.is_lunar === true,
        isLeapMonth: rawBody.is_leap_month === true,
      };
    } else {
      // ── 모드 A: 로그인 프로필 기반 ──
      const auth = await authenticateRequest(request);
      if (!auth) {
        throw new EnginePillarsError("LOGIN_REQUIRED", ERROR_MESSAGE.LOGIN_REQUIRED);
      }
      const userId = auth.userId;

      const user = await prisma.user.findUnique({
        where: { id: userId },
        include: { profile: true },
      });
      if (!user || !user.profile?.birthDate) {
        throw new EnginePillarsError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
      }

      const parsedDate = parseBirthDate(user.profile.birthDate);
      if (!parsedDate) {
        throw new EnginePillarsError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
      }
      const { hour, minute } = parseBirthTime(
        user.profile.birthTime,
        user.profile.birthTimeUnknown
      );
      const engineGender = toEngineGender(user.gender);
      if (!engineGender) {
        throw new EnginePillarsError("GENDER_REQUIRED", ERROR_MESSAGE.GENDER_REQUIRED);
      }

      birthInput = {
        year: parsedDate.year,
        month: parsedDate.month,
        day: parsedDate.day,
        hour,
        minute,
        gender: engineGender,
        isLunar: user.profile.isLunar,
        isLeapMonth: user.profile.isLeapMonth,
      };
    }

    let userIdForCache: number | null = null;
    try {
      const auth = await authenticateRequest(request);
      if (auth) userIdForCache = auth.userId;
    } catch {
      // 비로그인 직접입력 모드는 인증 실패를 무시(캐시 귀속 userId만 비움).
    }

    let facts;
    try {
      const result = await getSajuFacts(birthInput, { userId: userIdForCache });
      facts = result.facts;
      if (result.hourPillarConflict) {
        console.warn(
          `[POST /api/public/saju-renewal/engine/pillars] 시진 충돌 — ` +
            `선택=${result.hourPillarConflict.selectedHour}시 기대=${result.hourPillarConflict.expectedZhiHanja} ` +
            `실제=${result.hourPillarConflict.actualZhiHanja} birthKey=${result.birthKey}`
        );
      }
    } catch (e) {
      if (e instanceof SajuEngineClientError) {
        console.error("[POST /api/public/saju-renewal/engine/pillars] FACT 조회 실패:", e.message);
        throw new EnginePillarsError("FACT_ENGINE_UNAVAILABLE", ERROR_MESSAGE.FACT_ENGINE_UNAVAILABLE);
      }
      throw e;
    }

    // [응답 — 4주 간지 + 대운만] Flutter가 나머지(오행/십신/신살/신강신약/
    // 용신/세운/월운)는 기존 순수 함수 엔진으로 직접 계산한다.
    return NextResponse.json(
      {
        success: true,
        data: {
          pillars: facts.pillars ?? null,
          day_master: facts.day_master ?? null,
          luck_pillars: facts.luck_pillars ?? [],
          gender: birthInput.gender,
          policy: facts.policy ?? null,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    if (e instanceof EnginePillarsError) {
      return NextResponse.json(
        { success: false, error: e.message, code: e.code },
        { status: ERROR_STATUS[e.code] ?? 400, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/saju-renewal/engine/pillars] 알 수 없는 오류:", e);
    return NextResponse.json(
      { success: false, error: "서버 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
