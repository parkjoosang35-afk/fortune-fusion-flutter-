// 귀인지도 생성 API — Flutter GuinjiRepository.createMap() 대응.
// [귀인지도_최종_개발계획서_v2.0.md §6-1] `POST /guinji/maps`.
//
// [요청] { name?: string, saju: GuinjiSajuInput } — name 생략 시
// "{닉네임}의 지도"로 자동 생성한다(S2 온보딩 화면 확정 문구 참고).
// saju는 owner 본인의 사주 계산 결과(B안 — 클라이언트 ManseryeokCoreEngine
// 산출값)이며, 이후 멤버 추가 시마다 RelationJudger가 재사용할 수 있도록
// GuinjiMap.ownerSajuParsed에 캐시 저장한다(M9 재계산 시 이 값도 갱신).
//
// [소유자당 1개 제약] schema.prisma `@@unique([ownerId])`. 이미 지도가
// 있으면 새로 만들지 않고 기존 지도를 그대로 반환한다(200) — 온보딩 화면
// 재진입 시 에러 없이 항상 "내 지도"로 안내하기 위함(개발계획서 §1 "온보딩
// →지도" 1:1 흐름과 일치).
//
// [2026-12 신규 — 소유자(본인) 원본 생년월일 저장] 기존에는 saju(이미
// 계산된 결과)만 ownerSajuParsed에 캐시하고 원본 입력값은 저장하지
// 않아, 이후 "본인 정보 수정"(PATCH .../owner) 시 재계산할 원본이 없는
// 문제가 있었다. gender/solarLunar/birthDate/birthTime/isLeapMonth는
// 전부 선택 필드 — 보내지 않아도(구버전 클라이언트) 기존처럼 동작한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  generateGuinjiToken,
  requireUser,
  toGuinjiMapPublicId,
  unauthorizedResponse,
} from "../_shared";
import { isValidGuinjiSajuInput } from "@/lib/guinji-relation-judger";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: {
    name?: string;
    saju?: unknown;
    gender?: string; // 'male' | 'female'
    solarLunar?: string; // 'solar' | 'lunar'
    birthDate?: string; // 'YYYY-MM-DD'
    birthTime?: string | null; // 'HH:mm' | null(= 시간 모름)
    isLeapMonth?: boolean;
    // [2026-12 버그수정 — "초대장 호스트 얼굴이 지도 중앙 '나' 얼굴과
    // 다른 사람으로 보인다"] Flutter GuinjiCharacter.of()가 해시로 구체적
    // 으로 고른 캐릭터 얼굴 자산 경로(예:
    // "assets/images/guinji/chars/m40b_face.jpg"). 서버는 값을 검증하지
    // 않고 그대로 저장만 한다(클라이언트 전용 자산 경로 문자열이라 서버가
    // 그 존재를 알 길이 없음 — 형식만 방어적으로 체크).
    ownerFacePath?: string;
  };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  if (!isValidGuinjiSajuInput(body.saju)) {
    return NextResponse.json(
      { success: false, error: "saju(사주 계산 결과)가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  // [소유자 원본 생년월일 — 전부 선택 필드] 보냈다면 members/direct와
  // 동일한 형식 검증을 적용한다(틀린 형식을 그대로 저장해 이후 PATCH
  // .../owner 재계산이 깨지는 것을 방지). 하나라도 형식이 틀리면 saju
  // 계산 자체는 클라이언트가 이미 끝냈으므로, 저장은 생략하고(원본 필드만
  // null 유지) 지도 생성 자체는 막지 않는다 — 구버전/이상 입력 방어적 처리.
  const ownerGender =
    body.gender === "male" || body.gender === "female" ? body.gender : undefined;
  const ownerSolarLunar =
    body.solarLunar === "lunar" ? "lunar" : body.solarLunar === "solar" ? "solar" : undefined;
  const ownerBirthDate =
    typeof body.birthDate === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.birthDate.trim())
      ? body.birthDate.trim()
      : undefined;
  let ownerBirthTime: string | null | undefined;
  let ownerBirthTimeMissing: boolean | undefined;
  if (body.birthTime !== undefined) {
    const t = body.birthTime?.trim();
    if (t && /^\d{2}:\d{2}$/.test(t)) {
      ownerBirthTime = t;
      ownerBirthTimeMissing = false;
    } else {
      ownerBirthTime = null;
      ownerBirthTimeMissing = true;
    }
  }
  const ownerIsLeapMonth = ownerSolarLunar === "lunar" && body.isLeapMonth === true;
  // [형식 검증] Flutter 자산 경로 관례(`assets/images/guinji/chars/
  // {id}_face.jpg`)와 다른 임의 문자열이 섞여 들어오는 것을 방지한다 —
  // 틀린 형식이면 저장을 생략할 뿐 지도 생성 자체는 막지 않는다(다른
  // 선택 필드들과 동일한 방어적 처리 원칙).
  const ownerFacePath =
    typeof body.ownerFacePath === "string" &&
    /^assets\/images\/guinji\/chars\/[a-z0-9]+_face\.jpg$/.test(body.ownerFacePath.trim())
      ? body.ownerFacePath.trim()
      : undefined;

  try {
    // 이미 지도가 있으면 그대로 반환(멱등) — @@unique([ownerId]) 보장.
    const existing = await prisma.guinjiMap.findUnique({
      where: { ownerId: auth.userId },
    });
    if (existing && existing.deletedAt == null) {
      return NextResponse.json(
        {
          success: true,
          data: { mapId: toGuinjiMapPublicId(existing.id), token: existing.token, isNew: false },
        },
        { headers: CORS_HEADERS }
      );
    }

    const name = body.name?.trim() || `${auth.nickname}의 지도`;

    // 토큰 충돌(사실상 발생하지 않지만 unique 제약이 있으므로 방어적 재시도).
    let created: { id: number; token: string } | null = null;
    for (let attempt = 0; attempt < 3 && !created; attempt++) {
      const token = generateGuinjiToken();
      try {
        created = await prisma.guinjiMap.create({
          data: {
            ownerId: auth.userId,
            name,
            token,
            ownerSajuParsed: JSON.stringify(body.saju),
            ...(ownerGender !== undefined ? { ownerGender } : {}),
            ...(ownerFacePath !== undefined ? { ownerFacePath } : {}),
            ...(ownerSolarLunar !== undefined ? { ownerSolarLunar } : {}),
            ...(ownerBirthDate !== undefined ? { ownerBirthDate } : {}),
            ...(ownerBirthTime !== undefined ? { ownerBirthTime } : {}),
            ...(ownerBirthTimeMissing !== undefined ? { ownerBirthTimeMissing } : {}),
            ...(ownerSolarLunar !== undefined ? { ownerIsLeapMonth } : {}),
          },
          select: { id: true, token: true },
        });
      } catch (e) {
        const code = (e as { code?: string }).code;
        if (code !== "P2002") throw e;
        // token 또는 ownerId 충돌 — ownerId 충돌이면 재조회 후 반환.
        const raced = await prisma.guinjiMap.findUnique({ where: { ownerId: auth.userId } });
        if (raced) {
          return NextResponse.json(
            {
              success: true,
              data: { mapId: toGuinjiMapPublicId(raced.id), token: raced.token, isNew: false },
            },
            { headers: CORS_HEADERS }
          );
        }
        // token 충돌이면 루프 재시도.
      }
    }
    if (!created) {
      throw new Error("TOKEN_GENERATION_FAILED");
    }

    return NextResponse.json(
      { success: true, data: { mapId: toGuinjiMapPublicId(created.id), token: created.token, isNew: true } },
      { status: 201, headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[POST /api/public/guinji/maps] 실패:", e);
    return NextResponse.json(
      { success: false, error: "지도 생성 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
