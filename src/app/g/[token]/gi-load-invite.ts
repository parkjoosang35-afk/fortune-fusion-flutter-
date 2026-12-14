// [2026-12, 서버 데이터 취득 아키텍처 해결]
//
// [문제] gi-api.ts의 getInvite()는 핸드오프 원본처럼 fetch()로
// `/profile`+`/relation-summary`를 호출한다. 브라우저에서는 상대경로가
// 현재 origin으로 자동 해석되지만, 이 Next.js 서버 컴포넌트(page.tsx)
// 안에서 절대 URL(PUBLIC_BASE_URL)로 자기 자신을 fetch하면 샌드박스
// 환경에서 실제로 타임아웃/실패한다(이 저장소의 다른 모든 server-side
// 페이지가 겪는 동일한 제약 — page.tsx의 기존 loadInvite()가 애초에
// Prisma 직접조회를 썼던 이유와 같다). 그래서 **서버 컴포넌트에서 호출될
// 때만** 이 함수가 Prisma로 직접 조회해 `GiInvite`와 동일한 모양을
// 만들어 반환한다 — `/profile`·`/relation-summary` 라우트 핸들러의 로직을
// 그대로 복제한 것으로, 두 라우트 자체는 변경하지 않는다(클라이언트에서
// 같은 라우트를 fetch하는 다른 용도가 생기면 그대로 유지).
import { prisma } from "@/lib/db";
import { GUINJI_V2_RELATION_TYPE_ORDER } from "@/lib/guinji-v2/relation";
import type { GiInvite } from "./gi-api";

export async function loadInviteFromDb(token: string): Promise<GiInvite> {
  try {
    const map = await prisma.guinjiMap.findUnique({
      where: { token },
      select: {
        deletedAt: true,
        status: true,
        owner: { select: { nickname: true } },
        relationships: {
          where: { member: { status: "active" } },
          select: { relationType: true },
        },
      },
    });

    if (!map || map.deletedAt != null || map.status !== "active") {
      return { status: "expired", host: { name: "" }, counts: {}, total: 0 };
    }

    const counts: Record<string, number> = {};
    for (const t of GUINJI_V2_RELATION_TYPE_ORDER) counts[t] = 0;
    for (const r of map.relationships) {
      if (counts[r.relationType] != null) counts[r.relationType] += 1;
    }

    // [비식별 원칙 — gi-api.ts getInvite()와 동일] host.gender/birthYear는
    // /profile 라우트도 절대 내려주지 않으므로 항상 null로 고정한다.
    return {
      status: "ok",
      host: { name: map.owner.nickname, gender: null, birthYear: null },
      counts,
      total: map.relationships.length,
    };
  } catch (e) {
    console.error("[gi-load-invite] 조회 실패:", e);
    return { status: "expired", host: { name: "" }, counts: {}, total: 0 };
  }
}
