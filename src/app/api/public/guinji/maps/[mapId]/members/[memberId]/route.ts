// 귀인지도 멤버 삭제(소프트 삭제)/수정 API — Flutter/웹 공용.
// [2026-11 신규 — DELETE] 사용자가 격노하며 지적한 문제: "상대방이
// 생년월일을 잘못 넣거나 이름을 잘못 넣어서 귀인지도가 잘못 나올 때
// 삭제하는 게 없다" → 지도 소유자가 잘못 입력된 멤버를 삭제할 수 있어야
// 한다. 사용자는 명시적으로 "웹에서도 소유자가 삭제 가능"해야 한다고
// 요구했다(앱뿐만 아니라). 이 API는 Flutter 앱(Bearer JWT,
// SharedPreferences 저장 토큰)과 웹 관리 페이지(/my/guinji, localStorage
// 저장 토큰) 양쪽이 동일하게 `requireUser()` Bearer 인증으로 호출하는
// 단일 엔드포인트다.
//
// [완전 삭제가 아니라 소프트 삭제] GuinjiMapMember.status를 "removed"로
// 바꾸고 deletedAt을 채운다 — 스키마에 이미 "M5 탈퇴·철회" 주석과 함께
// 설계되어 있던 필드를 그대로 사용한다(하드 삭제는 하지 않는다 — 실수로
// 지운 경우 복구 가능성을 남기고, 관련 GuinjiRelationship(1:1, unique
// memberId)의 참조 무결성도 그대로 유지된다).
//
// [소유자만 삭제 가능] map.ownerId !== auth.userId면 403. 멤버 본인이나
// 타인이 자기/남의 지도 멤버를 지울 수 없다 — "지도 소유자"만의 권한이다.
//
// [집계 반영] join/route.ts와 g/[token]/page.tsx의 관계 카운트 쿼리는
// `relationships: { where: { member: { status: "active" } } }`로 필터링
// 하도록 이미 수정되어 있으므로, 이 API가 status를 "removed"로 바꾸는
// 즉시 초대 랜딩페이지·관계지도 그래프에서도 자동으로 제외된다(별도
// 캐시 무효화 불필요 — 매 요청 시 DB에서 재조회).
//
// [2026-12 신규 — PATCH, 멤버 정보 수정] "삭제"는 이미 있지만 "잘못 입력한
// 이름/생년월일/성별을 그 자리에서 고치는" 기능이 없었다 — 삭제 후
// 재등록하면 (1) 멤버당 1회만 생성되는 unlockRecord/관계 이력이 끊기고
// (2) 이미 해금해 지불까지 한 스페셜 해설(LLM 10장 풀이)이 통째로
// 사라진다는 문제가 있다. PATCH는 기존 멤버 레코드를 그대로 유지한 채
// name/gender/birthDate/birthTime/solarLunar 중 보낸 필드만 갱신하고,
// 생년월일/성별처럼 "사주 계산 결과에 영향을 주는" 필드가 하나라도
// 바뀌면 (a) saju를 Python 엔진으로 재계산 (b) 관계(GuinjiRelationship)를
// judgeGuinjiRelationV2()로 재판정해 relationType/chemistryScore/
// ohaengEvidence를 갱신 (c) 이미 캐시돼 있던 llmDetailJson/llmSource/
// llmModel/llmGeneratedAt을 모두 null로 리셋한다(스키마 주석에 이미
// 설계돼 있던 "멤버 정보 수정 시 무효화" 원칙 — 낡은 FACT로 생성된 10장
// 풀이를 그대로 보여주면 새 생년월일과 모순되는 문장이 섞여 나가므로,
// 다음 조회 시 resolveGuinjiDetail()이 새 FACT로 다시 생성하게 유도한다.
// 이미 지불한 해금 기록(GuinjiUnlockRecord)은 건드리지 않으므로 재해금
// 비용은 들지 않는다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  parseGuinjiMapDbId,
  parseGuinjiMemberDbId,
  requireUser,
  toGuinjiMemberPublicId,
  unauthorizedResponse,
} from "../../../../_shared";
import { GuinjiSajuInput } from "@/lib/guinji-relation-judger";
import { judgeGuinjiRelationV2 } from "@/lib/guinji-v2/judge";
import { calculateSajuViaPython } from "@/lib/saju-manseryeok-engine";

export const dynamic = "force-dynamic";

export async function DELETE(
  request: NextRequest,
  { params }: { params: Promise<{ mapId: string; memberId: string }> }
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { mapId: mapIdParam, memberId: memberIdParam } = await params;
  const mapDbId = parseGuinjiMapDbId(mapIdParam);
  const memberDbId = parseGuinjiMemberDbId(memberIdParam);
  if (mapDbId === null || memberDbId === null) {
    return NextResponse.json(
      { success: false, error: "mapId/memberId가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  try {
    const map = await prisma.guinjiMap.findUnique({ where: { id: mapDbId } });
    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: false, error: "지도를 찾을 수 없어요." },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    // [소유자만] 본인 지도가 아니면 403 — 다른 사람의 지도 멤버를
    // 지도 자체를 알아도 지울 수 없어야 한다.
    if (map.ownerId !== auth.userId) {
      return NextResponse.json(
        { success: false, error: "본인 지도의 멤버만 삭제할 수 있어요." },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    const member = await prisma.guinjiMapMember.findUnique({ where: { id: memberDbId } });
    if (!member || member.mapId !== map.id) {
      return NextResponse.json(
        { success: false, error: "해당 멤버를 찾을 수 없어요." },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    if (member.status === "removed") {
      // 이미 삭제된 멤버 — 멱등하게 성공으로 응답(에러 아님, 재시도/중복
      // 클릭에 안전).
      return NextResponse.json({ success: true, data: { alreadyRemoved: true } }, { headers: CORS_HEADERS });
    }

    await prisma.guinjiMapMember.update({
      where: { id: memberDbId },
      data: { status: "removed", deletedAt: new Date() },
    });

    return NextResponse.json({ success: true, data: { alreadyRemoved: false } }, { headers: CORS_HEADERS });
  } catch (e) {
    console.error("[DELETE /api/public/guinji/maps/[mapId]/members/[memberId]] 실패:", e);
    return NextResponse.json(
      { success: false, error: "삭제 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

interface PatchRequestBody {
  name?: string;
  gender?: string; // 'male' | 'female'
  solarLunar?: string; // 'solar' | 'lunar'
  birthDate?: string; // 'YYYY-MM-DD'
  birthTime?: string | null; // 'HH:mm' | null(= 시간 모름으로 변경)
  isLeapMonth?: boolean;
}

export async function PATCH(
  request: NextRequest,
  { params }: { params: Promise<{ mapId: string; memberId: string }> }
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { mapId: mapIdParam, memberId: memberIdParam } = await params;
  const mapDbId = parseGuinjiMapDbId(mapIdParam);
  const memberDbId = parseGuinjiMemberDbId(memberIdParam);
  if (mapDbId === null || memberDbId === null) {
    return NextResponse.json(
      { success: false, error: "mapId/memberId가 올바르지 않습니다." },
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

  // [부분 수정 — 보낸 필드만 검증/반영] direct/route.ts와 달리 모든 필드가
  // 필수는 아니다(예: 이름만 고치는 경우 생년월일 재검증 불필요). 다만
  // 값을 "보냈다면" direct/route.ts와 동일한 검증 규칙을 그대로 적용한다.
  let name: string | undefined;
  if (body.name !== undefined) {
    name = body.name.trim();
    if (!name || name.length > 20) {
      return NextResponse.json(
        { success: false, error: "이름(별명)을 입력해 주세요(1~20자)." },
        { status: 400, headers: CORS_HEADERS }
      );
    }
  }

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
  }

  // birthTime은 명시적으로 `null`을 보내면 "시간 모름"으로 바꾸는 요청으로
  // 간주한다(undefined=필드 자체를 안 보냄=변경 없음, null=의도적으로
  // 시간 정보를 지움 — direct/route.ts의 "HH:mm 형식 아니면 시간모름"
  // 규칙과 동일하게 처리).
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

  // [사주 재계산 트리거] 사주 계산 결과에 영향을 주는 필드(생년월일/성별/
  // 양력음력/태어난시간/윤달) 중 하나라도 이번 요청에 포함됐으면 사주를
  // 다시 계산하고 관계를 재판정한다. 이름만 바뀐 경우에는 재계산하지
  // 않는다(불필요한 Python 엔진 호출/LLM 캐시 무효화 방지).
  const needsRecalc =
    body.birthDate !== undefined ||
    body.gender !== undefined ||
    body.solarLunar !== undefined ||
    body.birthTime !== undefined;

  try {
    const map = await prisma.guinjiMap.findUnique({ where: { id: mapDbId } });
    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: false, error: "지도를 찾을 수 없어요." },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    if (map.ownerId !== auth.userId) {
      return NextResponse.json(
        { success: false, error: "본인 지도의 멤버만 수정할 수 있어요." },
        { status: 403, headers: CORS_HEADERS }
      );
    }
    if (!map.ownerSajuParsed) {
      return NextResponse.json(
        { success: false, error: "지도 소유자 사주 정보가 없어요." },
        { status: 500, headers: CORS_HEADERS }
      );
    }

    const member = await prisma.guinjiMapMember.findUnique({ where: { id: memberDbId } });
    if (!member || member.mapId !== map.id || member.status !== "active") {
      return NextResponse.json(
        { success: false, error: "해당 멤버를 찾을 수 없어요." },
        { status: 404, headers: CORS_HEADERS }
      );
    }

    // [재계산 시 기존 값으로 빈 필드 보완] 이번 요청에 안 담긴 필드는
    // 기존 멤버 레코드 값을 그대로 쓴다(예: 생년월일만 고치고 성별은
    // 그대로 유지하는 요청).
    const effectiveGender = (gender ?? (member.gender as "male" | "female" | null)) ?? "male";
    const effectiveSolarLunar = solarLunar ?? (member.solarLunar as "solar" | "lunar");
    const effectiveIsLunar = effectiveSolarLunar === "lunar";
    const effectiveIsLeapMonth = body.solarLunar !== undefined || body.birthDate !== undefined
      ? isLeapMonth
      : false; // 레거시 멤버 레코드에는 윤달 여부를 별도 저장하지 않으므로, 이번 요청에서 다시 명시하지 않으면 평달로 간주.
    const effectiveBirthDate = birthDate ?? member.birthDate;
    const [ey, em, ed] = needsRecalc && birthDate !== undefined ? [y, m, d] : effectiveBirthDate.split("-").map((s) => Number(s));

    let effectiveTimeUnknown: boolean;
    let effectiveHour = hour;
    let effectiveMinute = minute;
    let effectiveBirthTime: string | null;
    if (body.birthTime !== undefined) {
      effectiveTimeUnknown = timeUnknown!;
      effectiveBirthTime = birthTimeToSave!;
    } else {
      effectiveTimeUnknown = member.birthTimeMissing;
      effectiveBirthTime = member.birthTime;
      if (!effectiveTimeUnknown && effectiveBirthTime && /^\d{2}:\d{2}$/.test(effectiveBirthTime)) {
        const [hh, mm] = effectiveBirthTime.split(":").map((s) => Number(s));
        effectiveHour = hh;
        effectiveMinute = mm;
      }
    }

    let memberSaju: GuinjiSajuInput | null = null;
    let judged: Awaited<ReturnType<typeof judgeGuinjiRelationV2>> | null = null;
    if (needsRecalc) {
      let memberSajuResult;
      try {
        memberSajuResult = await calculateSajuViaPython({
          year: ey,
          month: em,
          day: ed,
          hour: effectiveHour,
          minute: effectiveMinute,
          gender: effectiveGender,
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
      memberSaju = memberSajuResult.guinjiSajuInput;
      const ownerSaju = JSON.parse(map.ownerSajuParsed) as GuinjiSajuInput;
      judged = await judgeGuinjiRelationV2(ownerSaju, memberSaju, {
        other: name ?? member.name,
      });
    }

    const outcome = await prisma.$transaction(async (tx) => {
      const updatedMember = await tx.guinjiMapMember.update({
        where: { id: memberDbId },
        data: {
          ...(name !== undefined ? { name } : {}),
          ...(gender !== undefined ? { gender } : {}),
          ...(solarLunar !== undefined ? { solarLunar } : {}),
          ...(birthDate !== undefined ? { birthDate } : {}),
          ...(body.birthTime !== undefined
            ? { birthTime: birthTimeToSave, birthTimeMissing: timeUnknown }
            : {}),
          ...(needsRecalc && memberSaju
            ? { sajuParsed: JSON.stringify(memberSaju) }
            : {}),
        },
      });

      let updatedRelationship = await tx.guinjiRelationship.findUnique({
        where: { memberId: memberDbId },
      });

      if (needsRecalc && judged) {
        updatedRelationship = await tx.guinjiRelationship.update({
          where: { memberId: memberDbId },
          data: {
            relationType: judged.relationType,
            chemistryScore: judged.chemistryScore,
            ohaengEvidence: JSON.stringify(judged.ohaengEvidence),
            calculatedAt: new Date(),
            // [LLM 캐시 무효화 — 스키마 주석에 설계된 원칙] 생년월일/성별이
            // 바뀌면 낡은 FACT로 생성된 10장 풀이가 새 관계와 모순될 수
            // 있으므로 캐시를 지운다. 이미 지불한 해금 기록(UnlockRecord)은
            // 건드리지 않으므로 재해금 비용은 발생하지 않는다 — 다음
            // 조회 시 resolveGuinjiDetail()이 새 FACT로 재생성한다.
            llmDetailJson: null,
            llmSource: null,
            llmModel: null,
            llmGeneratedAt: null,
          },
        });
      }

      return { member: updatedMember, relationship: updatedRelationship };
    });

    return NextResponse.json(
      {
        success: true,
        data: {
          memberId: toGuinjiMemberPublicId(outcome.member.id),
          name: outcome.member.name,
          gender: outcome.member.gender,
          solarLunar: outcome.member.solarLunar,
          birthDate: outcome.member.birthDate,
          birthTime: outcome.member.birthTime,
          birthTimeMissing: outcome.member.birthTimeMissing,
          relationship: outcome.relationship
            ? {
                relationType: outcome.relationship.relationType,
                chemistryScore: outcome.relationship.chemistryScore,
                ohaengEvidence: JSON.parse(outcome.relationship.ohaengEvidence),
              }
            : null,
          recalculated: needsRecalc,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[PATCH /api/public/guinji/maps/[mapId]/members/[memberId]] 실패:", e);
    return NextResponse.json(
      { success: false, error: "수정 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
