// 귀인지도 소유자(본인) 정보 수정 API — Flutter GuinjiRepository.updateOwner()
// 대응. `PATCH /api/public/guinji/maps/{mapId}/owner`.
//
// [배경 — 사용자 지적] "나도 잘못 넣었는데"(본인 성별/생년월일시를 잘못
// 입력했는데 고칠 방법이 없다). 멤버(GuinjiMapMember)는 이미
// members/[memberId]/route.ts의 PATCH로 수정 가능했지만, 지도 소유자
// 본인은 그런 원본 필드 자체가 저장되어 있지 않아 수정 기능을 만들 수
// 없었다 — schema.prisma GuinjiMap에 owner_gender/owner_solar_lunar/
// owner_birth_date/owner_birth_time/owner_birth_time_missing/
// owner_is_leap_month 6개 컬럼을 신설(마이그레이션
// 20261218010000_add_guinji_map_owner_birth_info)하고, 이 라우트가 그
// 컬럼들을 PATCH 대상으로 삼는다.
//
// [members/[memberId]/route.ts PATCH와의 핵심 차이 — 전원 재계산] 멤버
// PATCH는 "그 멤버 1명"의 관계(GuinjiRelationship, memberId당 1건)만
// 재판정하면 되지만, 소유자는 지도 안의 "모든" 관계에서 고정된
// 기준점(judgeGuinjiRelationV2의 첫 인자 `mine`)이다. 따라서 소유자
// 정보가 바뀌면 활성 멤버 전원에 대해 judgeGuinjiRelationV2(newOwnerSaju,
// memberSaju, ...)를 다시 호출해 관계를 전부 갱신해야 한다 — 그렇지
// 않으면 "새 소유자 사주"와 "낡은 관계 판정 결과"가 모순되는 상태로
// 남는다. 멤버 수만큼 LLM 캐시도 전부 무효화한다(members PATCH와 동일한
// 원칙 — 낡은 FACT로 생성된 10장 풀이가 새 관계와 모순되는 문장을 포함할
// 수 있으므로).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  parseGuinjiMapDbId,
  requireUser,
  toGuinjiMapPublicId,
  unauthorizedResponse,
} from "../../../_shared";
import { judgeGuinjiRelationV2 } from "@/lib/guinji-v2/judge";
import { calculateSajuViaPython } from "@/lib/saju-manseryeok-engine";

export const dynamic = "force-dynamic";

interface PatchRequestBody {
  gender?: string; // 'male' | 'female'
  solarLunar?: string; // 'solar' | 'lunar'
  birthDate?: string; // 'YYYY-MM-DD'
  birthTime?: string | null; // 'HH:mm' | null(= 시간 모름으로 변경)
  isLeapMonth?: boolean;
  // [2026-12 버그수정 — 레거시 지도 owner_face_path 백필 전용 필드]
  // "초대장 호스트 얼굴이 지도 중앙 '나' 얼굉과 다른 사람으로 보인다"
  // 리포트 이후, 이 수정 이전에 생성된 지도는 owner_face_path가 null로
  // 남아 있다(생성 당시 서버가 받은 적이 없었으므로). 클라이언트가 자신의
  // 로컬 SharedPreferences 캐시(지도 생성 시 GuinjiCharacter.of()가
  // 고른 실제 구체 얼굉)를 들고 있으면, 앱 시작 시 1회 이 필드만 보내
  // 서버 값을 채운다 — 사주 재계산이 필요 없는 단순 저장이므로
  // needsRecalc 판단에서 완전히 분리해 처리한다.
  ownerFacePath?: string;
}

export async function PATCH(
  request: NextRequest,
  { params }: { params: Promise<{ mapId: string }> }
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { mapId: mapIdParam } = await params;
  const mapDbId = parseGuinjiMapDbId(mapIdParam);
  if (mapDbId === null) {
    return NextResponse.json(
      { success: false, error: "mapId가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  let body: PatchRequestBody;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  // [검증 규칙 — members/[memberId]/route.ts와 동일] 부분 수정이므로
  // 보낸 필드만 검증한다.
  let gender: "male" | "female" | undefined;
  if (body.gender !== undefined) {
    if (body.gender !== "male" && body.gender !== "female") {
      return NextResponse.json(
        { success: false, error: "성별을 선택해 주세요." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
    gender = body.gender;
  }

  let solarLunar: "solar" | "lunar" | undefined;
  if (body.solarLunar !== undefined) {
    solarLunar = body.solarLunar === "lunar" ? "lunar" : "solar";
  }
  const isLunar = solarLunar === "lunar";
  const isLeapMonth = isLunar && body.isLeapMonth === true;

  let birthDate: string | undefined;
  let y = 0,
    m = 0,
    d = 0;
  if (body.birthDate !== undefined) {
    birthDate = body.birthDate.trim();
    if (!birthDate || !/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) {
      return NextResponse.json(
        { success: false, error: "생년월일을 YYYY-MM-DD 형식으로 입력해 주세요." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
    [y, m, d] = birthDate.split("-").map((s) => Number(s));
    if (!isLunar) {
      const parsed = new Date(y, m - 1, d);
      const isRealDate =
        !Number.isNaN(parsed.getTime()) &&
        parsed.getFullYear() === y &&
        parsed.getMonth() === m - 1 &&
        parsed.getDate() === d;
      if (!isRealDate) {
        return NextResponse.json(
          { success: false, error: "생년월일을 다시 확인해 주세요." },
          { status: 400, headers: CORS_HEADERS }
        );
      }
    } else if (m < 1 || m > 12 || d < 1 || d > 30) {
      return NextResponse.json(
        { success: false, error: "생년월일을 다시 확인해 주세요." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
    // [미래 날짜 방어] 지인 멤버는 이 검증이 없었지만(direct/route.ts와
    // 동일하게), 본인 생년월일은 당연히 과거여야 한다 — 실수 입력 방지.
    const now = new Date();
    if (!isLunar && new Date(y, m - 1, d).getTime() > now.getTime()) {
      return NextResponse.json(
        { success: false, error: "생년월일이 미래일 수 없어요." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
  }

  let timeUnknown: boolean | undefined;
  let hour = 12;
  let minute = 0;
  let birthTimeToSave: string | null | undefined;
  if (body.birthTime !== undefined) {
    const birthTime = body.birthTime?.trim();
    if (birthTime && /^\d{2}:\d{2}$/.test(birthTime)) {
      const [hh, mm] = birthTime.split(":").map((s) => Number(s));
      if (hh >= 0 && hh <= 23 && mm >= 0 && mm <= 59) {
        hour = hh;
        minute = mm;
        timeUnknown = false;
        birthTimeToSave = birthTime;
      } else {
        timeUnknown = true;
        birthTimeToSave = null;
      }
    } else {
      timeUnknown = true;
      birthTimeToSave = null;
    }
  }

  const needsRecalc =
    body.birthDate !== undefined ||
    body.gender !== undefined ||
    body.solarLunar !== undefined ||
    body.birthTime !== undefined;

  // [owner_face_path 백필 전용 필드 검증] 형식이 다르면 저장을 생략할
  // 뿐 요청 자체를 막지 않는다(POST /guinji/maps의 동일 정규식 검증과
  // 같은 방어적 원칙).
  const ownerFacePath =
    typeof body.ownerFacePath === "string" &&
    /^assets\/images\/guinji\/chars\/[a-z0-9]+_face\.jpg$/.test(body.ownerFacePath.trim())
      ? body.ownerFacePath.trim()
      : undefined;

  if (!needsRecalc && body.isLeapMonth === undefined && ownerFacePath === undefined) {
    return NextResponse.json(
      { success: false, error: "수정할 내용이 없어요." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  try {
    const map = await prisma.guinjiMap.findUnique({
      where: { id: mapDbId },
      include: { members: { where: { status: "active" } } },
    });
    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: false, error: "지도를 찾을 수 없어요." },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    if (map.ownerId !== auth.userId) {
      return NextResponse.json(
        { success: false, error: "본인 지도만 수정할 수 있어요." },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // [재계산 시 기존 값으로 빈 필드 보완] 보낸 필드만 갱신하고 나머지는
    // 기존 저장값(owner_* 컬럼)을 그대로 쓴다. 레거시 지도(마이그레이션
    // 이전 생성분)라 owner_birth_date 등이 null이면, 생년월일을 포함하지
    // 않은 부분 수정(예: 성별만) 요청은 재계산에 필요한 값이 없으므로
    // 거부한다 — 클라이언트가 최초 1회는 반드시 전체 필드를 채워 보내야
    // 한다(UI 설계: UserModel 폴백값으로 폼을 미리 채워 전송).
    const effectiveGender = (gender ?? (map.ownerGender as "male" | "female" | null)) ?? undefined;
    const effectiveSolarLunar = solarLunar ?? ((map.ownerSolarLunar as "solar" | "lunar" | null) ?? undefined);
    const effectiveIsLunar = effectiveSolarLunar === "lunar";
    const effectiveIsLeapMonth =
      body.solarLunar !== undefined || body.birthDate !== undefined || body.isLeapMonth !== undefined
        ? isLeapMonth
        : map.ownerIsLeapMonth;
    const effectiveBirthDate = birthDate ?? map.ownerBirthDate ?? undefined;

    if (needsRecalc && (!effectiveGender || !effectiveSolarLunar || !effectiveBirthDate)) {
      return NextResponse.json(
        {
          success: false,
          error:
            "성별/양력음력/생년월일 정보가 모두 필요해요. 처음 수정하실 때는 전체 정보를 입력해 주세요.",
        },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    let ey = y,
      em = m,
      ed = d;
    if (!(needsRecalc && birthDate !== undefined) && effectiveBirthDate) {
      [ey, em, ed] = effectiveBirthDate.split("-").map((s) => Number(s));
    }

    let effectiveTimeUnknown: boolean;
    let effectiveHour = hour;
    let effectiveMinute = minute;
    let effectiveBirthTime: string | null;
    if (body.birthTime !== undefined) {
      effectiveTimeUnknown = timeUnknown!;
      effectiveBirthTime = birthTimeToSave!;
    } else {
      effectiveTimeUnknown = map.ownerBirthTimeMissing;
      effectiveBirthTime = map.ownerBirthTime;
      if (!effectiveTimeUnknown && effectiveBirthTime && /^\d{2}:\d{2}$/.test(effectiveBirthTime)) {
        const [hh, mm] = effectiveBirthTime.split(":").map((s) => Number(s));
        effectiveHour = hh;
        effectiveMinute = mm;
      }
    }

    let newOwnerSajuJson: string | null = null;
    // [전원 재계산 대상] 활성 멤버별로 (member, 판정결과)를 모아뒀다가
    // 트랜잭션 안에서 한 번에 반영한다.
    const recalculated: Array<{
      memberId: number;
      judged: Awaited<ReturnType<typeof judgeGuinjiRelationV2>>;
    }> = [];

    if (needsRecalc) {
      let ownerSajuResult;
      try {
        ownerSajuResult = await calculateSajuViaPython({
          year: ey,
          month: em,
          day: ed,
          hour: effectiveHour,
          minute: effectiveMinute,
          gender: effectiveGender!,
          isLunar: effectiveIsLunar,
          timeUnknown: effectiveTimeUnknown,
          isLeapMonth: effectiveIsLeapMonth,
          userId: auth.userId,
        });
      } catch {
        return NextResponse.json(
          { success: false, error: "생년월일을 다시 확인해 주세요(달력상 존재하지 않는 날짜일 수 있어요)." },
          { status: 400, headers: CORS_HEADERS }
        );
      }
      const newOwnerSaju = ownerSajuResult.guinjiSajuInput;
      newOwnerSajuJson = JSON.stringify(newOwnerSaju);

      // [활성 멤버 전원 재판정] 소유자가 모든 관계의 고정 기준점이므로,
      // 멤버가 많을수록 이 루프 비용이 커진다 — 하지만 사용자 지시
      // ("돈은 얼마든지 들어도 되니 완전 무결하게")에 따라 근사치 없이
      // 전원을 정확히 재계산한다(멤버 수는 통상 수십 명 이내).
      for (const member of map.members) {
        if (!member.sajuParsed) continue;
        let memberSaju;
        try {
          memberSaju = JSON.parse(member.sajuParsed);
        } catch {
          continue;
        }
        const judged = await judgeGuinjiRelationV2(newOwnerSaju, memberSaju, {
          other: member.name,
        });
        recalculated.push({ memberId: member.id, judged });
      }
    }

    const outcome = await prisma.$transaction(async (tx) => {
      const updatedMap = await tx.guinjiMap.update({
        where: { id: mapDbId },
        data: {
          ...(gender !== undefined ? { ownerGender: gender } : {}),
          ...(solarLunar !== undefined ? { ownerSolarLunar: solarLunar } : {}),
          ...(birthDate !== undefined ? { ownerBirthDate: birthDate } : {}),
          ...(body.birthTime !== undefined
            ? { ownerBirthTime: birthTimeToSave, ownerBirthTimeMissing: timeUnknown }
            : {}),
          ...(body.solarLunar !== undefined || body.birthDate !== undefined || body.isLeapMonth !== undefined
            ? { ownerIsLeapMonth: effectiveIsLeapMonth }
            : {}),
          ...(newOwnerSajuJson !== null ? { ownerSajuParsed: newOwnerSajuJson } : {}),
          ...(ownerFacePath !== undefined ? { ownerFacePath } : {}),
        },
      });

      for (const { memberId, judged } of recalculated) {
        await tx.guinjiRelationship.update({
          where: { memberId },
          data: {
            relationType: judged.relationType,
            chemistryScore: judged.chemistryScore,
            ohaengEvidence: JSON.stringify(judged.ohaengEvidence),
            calculatedAt: new Date(),
            // [LLM 캐시 전원 무효화] members/[memberId]/route.ts와 동일한
            // 원칙 — 소유자 사주가 바뀌면 모든 관계의 기존 10장 풀이가
            // 새 FACT와 모순될 수 있으므로 전부 지운다.
            llmDetailJson: null,
            llmSource: null,
            llmModel: null,
            llmGeneratedAt: null,
          },
        });
      }

      return updatedMap;
    });

    return NextResponse.json(
      {
        success: true,
        data: {
          mapId: toGuinjiMapPublicId(outcome.id),
          ownerGender: outcome.ownerGender,
          ownerFacePath: outcome.ownerFacePath,
          ownerSolarLunar: outcome.ownerSolarLunar,
          ownerBirthDate: outcome.ownerBirthDate,
          ownerBirthTime: outcome.ownerBirthTime,
          ownerBirthTimeMissing: outcome.ownerBirthTimeMissing,
          ownerIsLeapMonth: outcome.ownerIsLeapMonth,
          recalculated: needsRecalc,
          recalculatedMemberCount: recalculated.length,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[PATCH /api/public/guinji/maps/[mapId]/owner] 실패:", e);
    return NextResponse.json(
      { success: false, error: "수정 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
