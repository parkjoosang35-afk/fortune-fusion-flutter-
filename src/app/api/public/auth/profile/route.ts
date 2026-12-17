// 프로필 수정 API — AuthRepository.updateProfile() 대응.
// ProfileCheckScreen(최초 1회) 및 마이페이지 수정에서 사용. user_profiles는 userId 1:1이므로
// upsert로 처리한다. gender는 users 테이블 컬럼이라 별도로 업데이트한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest, toUserDto } from "@/lib/user-auth";
import {
  validateBirthDate,
  parseBirthTimeString,
  BirthDateValidationError,
  BIRTH_DATE_ERROR_STATUS,
} from "@/lib/saju-birth-date-validator";
import {
  sajuAffectingFieldsChanged,
  checkAndAdvanceBirthEditGuard,
  SajuEditLimitExceededError,
} from "@/lib/saju-abuse-guard";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function PATCH(request: NextRequest) {
  const payload = await authenticateRequest(request);
  if (!payload) {
    return NextResponse.json(
      { success: false, error: "인증이 필요합니다.", code: "UNAUTHORIZED" },
      { status: 401, headers: CORS_HEADERS }
    );
  }

  let body: {
    nickname?: string;
    // [신당 U12 — 실명 필드] 신당 부적에 새길 실명(닉네임과 별개).
    real_name?: string | null;
    birth_date?: string | null;
    birth_time?: string | null;
    is_lunar?: boolean;
    gender?: string | null;
    // [귀인지도 2단계 - 회원/운세 프로필 통합]
    // is_leap_month: 음력 선택 시에만 의미 있음(양력이면 false로 취급, 계산엔진 미변경).
    // birth_time_unknown: 계산에는 영향 없음(관례값 12:00 그대로 사용), 결과 화면 안내 문구 노출용으로만 저장.
    is_leap_month?: boolean;
    birth_time_unknown?: boolean;
    // [태어난 곳(birth_place) 필드 삭제 — 2026-12] Python saju_engine이
    // 진태양시 보정을 longitude=126.98(서울 고정값) 하드코딩으로만 적용하고
    // API 스키마에 birth_place가 없어 실제 계산에 전혀 반영되지 않았다
    // (확인 완료) — 사용자 요청으로 완전히 제거한다.
    // [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] reality_save가
    // 이번 요청에 명시적으로 들어있을 때만 아래 5개 필드를 건드린다
    // (다른 필드들과 동일한 "undefined면 기존 값 유지" 관례).
    // true  -> 아래 5개 값을 그대로 저장하고 reality_updated_at을 갱신.
    // false -> 저장된 값을 전부 비우고(= "저장 안 함") reality_updated_at도 null로.
    reality_save?: boolean;
    reality_marriage?: string | null;
    reality_kids?: string | null;
    reality_job?: string | null;
    reality_love?: string | null;
    reality_interest?: string[] | null;
  };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  try {
    const existing = await prisma.user.findUnique({
      where: { id: payload.userId },
      include: { profile: true },
    });
    if (!existing || existing.status !== "active") {
      return NextResponse.json(
        { success: false, error: "유효하지 않은 계정입니다." },
        { status: 401, headers: CORS_HEADERS }
      );
    }

    // ── [귀인지도 정통사주 생년월일검증·일일재조회·어뷰징방지 최종지시서 §4·§8·§10]
    // 출생정보 "저장" 시점에도 서버 기준(KST) 검증을 수행한다 — 69종 레거시
    // (fortune/saju)와 신규 29종(saju-renewal) 모두 이 UserProfile.birthDate를
    // 그대로 읽어 쓰므로, 여기서 한 번만 막으면 두 레이어 모두 보호된다.
    // birth_date가 이번 요청에서 명시적으로 설정될 때만 검증한다(기존 값을
    // 건드리지 않는 부분 수정 요청에서는 재검증하지 않음 — §1 "범위를 임의로
    // 확장하지 않는다"에 따라 과거 저장된 값을 소급 검증/수정하지 않는다).
    if (body.birth_date) {
      const isLunar = body.is_lunar !== undefined ? body.is_lunar : (existing.profile?.isLunar ?? false);
      const isLeapMonth =
        body.is_leap_month !== undefined ? body.is_leap_month : (existing.profile?.isLeapMonth ?? false);
      const birthTimeUnknown =
        body.birth_time_unknown !== undefined
          ? body.birth_time_unknown
          : (existing.profile?.birthTimeUnknown ?? false);
      const birthTime = body.birth_time !== undefined ? body.birth_time : existing.profile?.birthTime;
      try {
        await validateBirthDate({
          birthDate: body.birth_date,
          isLunar,
          isLeapMonth,
          birthTimeUnknown,
          ...parseBirthTimeString(birthTime),
        });
      } catch (e) {
        if (e instanceof BirthDateValidationError) {
          return NextResponse.json(
            { success: false, error: e.message, reason: e.code },
            { status: BIRTH_DATE_ERROR_STATUS[e.code], headers: CORS_HEADERS }
          );
        }
        throw e;
      }
    }

    if (body.nickname && body.nickname.trim() && body.nickname.trim() !== existing.nickname) {
      const dup = await prisma.user.findUnique({ where: { nickname: body.nickname.trim() } });
      if (dup && dup.id !== payload.userId) {
        return NextResponse.json(
          { success: false, error: "이미 사용 중인 닉네임입니다.", code: "DUPLICATE" },
          { status: 409, headers: CORS_HEADERS }
        );
      }
    }

    // ── [귀인지도 회원가입 및 통합 사주 프로필 시스템 — PART 3 "사주 수정
    // 가능하되 남용은 막는다"] "최초 입력"(기존 birthDate가 비어 있던
    // 상태)은 수정이 아니므로 쿼터를 소비하지 않는다. 이미 완성된 프로필의
    // 사주 영향 필드(생년월일/시/음양력/윤달/시간모름/성별) 중 하나라도
    // 실제로 바뀌는 요청에 한해 최근 30일 롤링 윈도우 한도를 적용한다.
    const isFirstTimeFill = !existing.profile?.birthDate;
    const isSajuEdit =
      !isFirstTimeFill && sajuAffectingFieldsChanged(existing, body);
    let birthEditGuardUpdate: {
      lastBirthEditAt: Date;
      birthEditCount30d: number;
      birthEditWindowStart: Date;
    } | null = null;
    if (isSajuEdit) {
      try {
        birthEditGuardUpdate = await checkAndAdvanceBirthEditGuard({
          lastBirthEditAt: existing.profile?.lastBirthEditAt ?? null,
          birthEditCount30d: existing.profile?.birthEditCount30d ?? 0,
          birthEditWindowStart: existing.profile?.birthEditWindowStart ?? null,
        });
      } catch (e) {
        if (e instanceof SajuEditLimitExceededError) {
          return NextResponse.json(
            {
              success: false,
              error: e.message,
              reason: "SAJU_EDIT_LIMIT_EXCEEDED",
              resetAt: e.resetAt.toISOString(),
            },
            { status: 429, headers: CORS_HEADERS }
          );
        }
        throw e;
      }
    }

    // ── [정통종합사주 04 현실정보 "저장" 토글 — Stage 2] reality_save가
    // 이번 요청에 없으면(undefined) 저장된 현실정보를 전혀 건드리지
    // 않는다(다른 화면의 평범한 프로필 수정 PATCH에 영향이 없도록). ──
    const realityCreate =
      body.reality_save === true
        ? {
            realityMarriage: body.reality_marriage ?? null,
            realityKids: body.reality_kids ?? null,
            realityJob: body.reality_job ?? null,
            realityLove: body.reality_love ?? null,
            realityInterest: body.reality_interest
              ? JSON.stringify(body.reality_interest)
              : null,
            realityUpdatedAt: new Date(),
          }
        : {};
    const realityUpdate =
      body.reality_save === undefined
        ? {}
        : body.reality_save
          ? {
              realityMarriage: body.reality_marriage ?? null,
              realityKids: body.reality_kids ?? null,
              realityJob: body.reality_job ?? null,
              realityLove: body.reality_love ?? null,
              realityInterest: body.reality_interest
                ? JSON.stringify(body.reality_interest)
                : null,
              realityUpdatedAt: new Date(),
            }
          : {
              // reality_save: false — "저장 안 함"으로 전환, 보관값을 비운다.
              realityMarriage: null,
              realityKids: null,
              realityJob: null,
              realityLove: null,
              realityInterest: null,
              realityUpdatedAt: null,
            };

    const updated = await prisma.user.update({
      where: { id: payload.userId },
      data: {
        ...(body.nickname && body.nickname.trim() ? { nickname: body.nickname.trim() } : {}),
        ...(body.gender !== undefined ? { gender: body.gender } : {}),
        profile: {
          upsert: {
            create: {
              realName: body.real_name?.trim() || null,
              birthDate: body.birth_date ?? null,
              birthTime: body.birth_time ?? null,
              isLunar: body.is_lunar ?? false,
              isLeapMonth: body.is_leap_month ?? false,
              birthTimeUnknown: body.birth_time_unknown ?? false,
              ...realityCreate,
            },
            update: {
              ...(body.real_name !== undefined ? { realName: body.real_name?.trim() || null } : {}),
              ...(body.birth_date !== undefined ? { birthDate: body.birth_date } : {}),
              ...(body.birth_time !== undefined ? { birthTime: body.birth_time } : {}),
              ...(body.is_lunar !== undefined ? { isLunar: body.is_lunar } : {}),
              ...(body.is_leap_month !== undefined ? { isLeapMonth: body.is_leap_month } : {}),
              ...(body.birth_time_unknown !== undefined
                ? { birthTimeUnknown: body.birth_time_unknown }
                : {}),
              ...realityUpdate,
              // [sajuRev 자동 증가 — 기존 버그 수정] 스키마 주석은 "사주정보
              // 수정 저장 시 이 값을 올려 FortunePeriodResult 캐시를
              // 무효화한다"고 명시했지만, 실제로 증가시키는 코드가 어디에도
              // 없었다(사주를 바꿔도 지난 운세가 무효화되지 않는 버그).
              // isSajuEdit일 때만 올린다(최초 입력은 캐시가 애초에 없으므로
              // 불필요한 리비전 증가를 피한다).
              ...(isSajuEdit
                ? {
                    sajuRev: { increment: 1 },
                    profileVersion: { increment: 1 },
                    lastBirthEditAt: birthEditGuardUpdate!.lastBirthEditAt,
                    birthEditCount30d: birthEditGuardUpdate!.birthEditCount30d,
                    birthEditWindowStart: birthEditGuardUpdate!.birthEditWindowStart,
                  }
                : {}),
            },
          },
        },
      },
      include: { grade: true, profile: true },
    });

    return NextResponse.json(
      { success: true, data: { user: toUserDto(updated) } },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[PATCH /api/public/auth/profile] 실패:", e);
    return NextResponse.json(
      { success: false, error: "프로필 수정 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "PATCH, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}
