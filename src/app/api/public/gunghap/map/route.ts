// 궁합지도(Gunghap Map) 「인연지도」 메인 홈 데이터 API.
// [디자인 핸드오프 — design_handoff_gunghap_map.zip §5 "데이터/API"]
//
// [기존 패턴 재사용] my-results/route.ts와 완전히 동일한 원칙을 따른다:
// DIRECT + INVITE 결과를 각각 단순 쿼리로 가져온 뒤 메모리에서
// 병합·그룹화한다(복합 쿼리/인덱스 설계 비용 회피). 이 파일은 그 응답을
// "사람별로 묶어" 인연지도가 바로 그릴 수 있는 형태로 가공하는 **읽기
// 전용 변환 레이어**일 뿐, 새로운 계산 엔진이나 DB 쓰기를 추가하지 않는다.
//
// [동일 인물 판정 — MAP_HOME_SPEC.md §8-1]
// "person_id 기준(초대 수락=상대 계정, 직접 입력=이름+생년월일 해시)".
// 스키마 마이그레이션 없이 기존 컬럼(joinedUserId/guestName/guestBirthDate)
// 만으로 요청 시점에 계산한다 — 저장하지 않고 항상 같은 입력이면 같은
// personKey가 나오는 순수 함수(`personKeyOf`)이므로 안전하다.
//
// [점수 불변 원칙 — MAP_HOME_SPEC.md §2/§8]
// "지도 점수 = 그 사람과 본 가장 최근 궁합의 엔진 점수. 저장 후 불변."
// `fact.base.chemistryScore`는 생성 시점에 `presentGuinjiResult()`로 이미
// 60~98 표시 구간으로 보정되어 `factTrace`(JSON)에 그대로 저장된 값이다
// (대표 승인 2026-11-14, gunghap-relation-fact.ts 참고) — 이 API는 그
// 저장된 값을 읽기만 할 뿐 재계산하지 않는다.
//
// [등록 순서 — 황금각 배치, §8]
// "angle_deg = (등록순서 × 137.508° + 18°) mod 360". 등록순서는 각
// 인물(personKey)이 **최초로** 궁합을 본 시각(해당 그룹 내 가장 이른
// createdAt) 기준 오름차순으로 정렬해 산출한다 — 한 번 정해진 순서는
// 이후 그 사람과 새 분석을 추가해도 바뀌지 않는다(가장 이른 기록은
// 그대로 보존되므로).
import { NextRequest, NextResponse } from "next/server";
import { createHash } from "crypto";
import { prisma } from "@/lib/db";
import type { GunghapFactResult } from "@/lib/gunghap/gunghap-relation-fact";
import { STEM_HANJA, ELEMENT_HANJA } from "@/lib/guinji-v2/constants";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  requireUser,
  toGunghapResultPublicId,
  unauthorizedResponse,
} from "../_shared";

export const dynamic = "force-dynamic";

/**
 * 동일 인물 판정 키. 초대 수락(joinedUserId 존재)이면 계정 id 기준,
 * 직접 입력(DIRECT 또는 미수락 INVITE)이면 "이름+생년월일" 해시 기준.
 * [개인정보] 생년월일 원문은 응답에 포함하지 않는다 — 해시 계산에만 사용.
 */
function personKeyOf(
  joinedUserId: number | null,
  guestName: string,
  guestBirthDate: string,
): string {
  if (joinedUserId != null) return `u_${joinedUserId}`;
  const normalized = `${guestName.trim().toLowerCase()}|${guestBirthDate}`;
  const hash = createHash("sha1").update(normalized, "utf-8").digest("hex").slice(0, 16);
  return `h_${hash}`;
}

export async function GET(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    // (a)+(b) — my-results/route.ts와 동일한 2-쿼리 병합 패턴.
    const directResults = await prisma.gunghapPairResult.findMany({
      where: { ownerUserId: auth.userId, deletedAt: null, resultType: "DIRECT" },
    });
    const inviteResults = await prisma.gunghapPairResult.findMany({
      where: {
        deletedAt: null,
        resultType: "INVITE",
        invite: { ownerId: auth.userId, deletedAt: null },
      },
    });
    const merged = [...directResults, ...inviteResults];

    if (merged.length === 0) {
      return NextResponse.json(
        { success: true, data: { me: null, people: [] } },
        { headers: CORS_HEADERS },
      );
    }

    // [해금 여부 — 단일 쿼리] 히스토리 각 행의 `paid`(REPORT 배지) 판정용.
    const unlockRows = await prisma.gunghapUnlockRecord.findMany({
      where: { userId: auth.userId, resultId: { in: merged.map((r) => r.id) } },
      select: { resultId: true },
    });
    const unlockedIds = new Set(unlockRows.map((u) => u.resultId));

    type Row = (typeof merged)[number];
    const groups = new Map<string, Row[]>();
    for (const r of merged) {
      const key = personKeyOf(r.joinedUserId, r.guestName, r.guestBirthDate);
      const arr = groups.get(key) ?? [];
      arr.push(r);
      groups.set(key, arr);
    }

    const groupEntries = Array.from(groups.entries()).map(([key, rows]) => {
      // 그룹 내부는 최신순(내림차순) — rows[0]이 "가장 최근 분석"(지도 반영 대상).
      rows.sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
      const earliest = rows.reduce(
        (min, r) => (r.createdAt < min ? r.createdAt : min),
        rows[0].createdAt,
      );
      return { key, rows, earliest };
    });
    // 등록순서 = 최초 분석 시각 오름차순 — 황금각 배치의 기준.
    groupEntries.sort((a, b) => a.earliest.getTime() - b.earliest.getTime());

    let meStemKr: string | null = null;
    let meElementKr: string | null = null;

    const people = groupEntries.map((g, idx) => {
      const latest = g.rows[0];
      const latestFact = JSON.parse(latest.factTrace) as GunghapFactResult;

      // [나의 일간/오행] 어느 결과든 owner는 동일 로그인 사용자이므로
      // 최초 발견된 값을 그대로 쓴다(재계산 없음, 기존 FACT 재사용).
      if (meStemKr == null) {
        meStemKr = latestFact.owner.dayMaster;
        meElementKr = latestFact.owner.dayMasterElement;
      }

      const angleDeg = (idx * 137.508 + 18) % 360;

      const history = g.rows.map((r) => {
        const f = JSON.parse(r.factTrace) as GunghapFactResult;
        return {
          resultId: toGunghapResultPublicId(r.id),
          sub: r.subName ?? f.base.relationTypeLabel,
          date: r.createdAt.toISOString(),
          paid: unlockedIds.has(r.id),
          score: Math.round(f.base.chemistryScore),
        };
      });

      return {
        personKey: g.key,
        name: latest.guestName,
        element: ELEMENT_HANJA[latestFact.member.dayMasterElement] ?? latestFact.member.dayMasterElement,
        stem: STEM_HANJA[latestFact.member.dayMaster] ?? latestFact.member.dayMaster,
        score: Math.round(latestFact.base.chemistryScore),
        angleDeg,
        majorId: latest.majorId ?? null,
        resultId: toGunghapResultPublicId(latest.id),
        history,
      };
    });

    return NextResponse.json(
      {
        success: true,
        data: {
          me: {
            stem: meStemKr ? (STEM_HANJA[meStemKr] ?? meStemKr) : null,
            element: meElementKr ? (ELEMENT_HANJA[meElementKr] ?? meElementKr) : null,
          },
          people,
        },
      },
      { headers: CORS_HEADERS },
    );
  } catch (e) {
    console.error("[GET /api/public/gunghap/map] 실패:", e);
    return NextResponse.json(
      { success: false, error: "인연지도를 불러오지 못했습니다." },
      { status: 500, headers: CORS_HEADERS },
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
