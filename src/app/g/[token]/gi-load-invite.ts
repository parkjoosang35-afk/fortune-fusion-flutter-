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
//
// [Plan B — 1회용 초대 토큰, 2026-12] 공유 링크는 이제 매번 새로 발급되는
// 1회용 `GuinjiInvite.token`이다. 이 함수도 `/profile`·`/route.ts(GET)`와
// 동일하게 invite→map 순서로 해석하고, "이미 사용됨/만료됨"이면
// status="used"를 반환해 서버 컴포넌트(page.tsx)가 초기 렌더부터 "이미
// 답변한 링크" 안내로 분기할 수 있게 한다(클라이언트 /join 호출을 거치지
// 않고도 첫 페인트에서 바로 보여줄 수 있음 — SEO/공유 미리보기에도 유리).
import { prisma } from "@/lib/db";
import { GUINJI_V2_RELATION_TYPE_ORDER } from "@/lib/guinji-v2/relation";
import type { GiInvite } from "./gi-api";

export async function loadInviteFromDb(token: string): Promise<GiInvite> {
  try {
    const invite = await prisma.guinjiInvite.findUnique({
      where: { token },
      select: {
        status: true,
        expiresAt: true,
        map: {
          select: {
            deletedAt: true,
            status: true,
            ownerGender: true,
            owner: { select: { nickname: true } },
            relationships: {
              where: { member: { status: "active" } },
              select: { relationType: true },
            },
          },
        },
      },
    });

    if (!invite) {
      return { status: "expired", host: { name: "" }, counts: {}, total: 0 };
    }
    const map = invite.map;
    if (!map || map.deletedAt != null || map.status !== "active") {
      return { status: "expired", host: { name: "" }, counts: {}, total: 0 };
    }

    const counts: Record<string, number> = {};
    for (const t of GUINJI_V2_RELATION_TYPE_ORDER) counts[t] = 0;
    for (const r of map.relationships) {
      if (counts[r.relationType] != null) counts[r.relationType] += 1;
    }

    // [Plan B] 이미 사용됐거나 만료된 티켓은 "used" 상태로 내려준다 —
    // InviteFlow가 이 값을 보고 "이미 답변한 링크" 안내로 분기한다(최종
    // 차단은 여전히 /join이 담당하지만, 서버 렌더 시점에 미리 알 수 있으면
    // 불필요한 폼 입력을 막을 수 있다).
    const isExpired = invite.expiresAt != null && new Date() > invite.expiresAt;
    const status: GiInvite["status"] =
      invite.status === "used" ? "used" : invite.status === "revoked" || isExpired ? "expired" : "ok";

    // [2026-12 버그수정 — 중앙 얼굴 항상 여성 고정] 이전에는 host.gender를
    // 항상 null로 고정해서, 이 함수(서버 컴포넌트 최초 렌더 경로)가 반환한
    // invite가 InviteFlow 전체 생명주기 동안(초대장→폼→결과 3단계 모두)
    // 쓰는 단일 `host` 값이 되어, 호스트가 실제로는 남성이어도 중앙/결과
    // 화면 얼굴이 항상 기본값(f20_face.jpg, 여성)으로만 보였다. `/profile`
    // API(profile/route.ts)는 이미 "화이트리스트 원칙 4번"으로 ownerGender
    // 단일 필드만 비식별 예외 공개를 허용하므로, 여기서도 동일한 필드를
    // 그대로 반영한다(생년월일은 여전히 null로 비공개 유지).
    // [타입 변환] GiInvite.host.gender는 gi-api.ts/gi-invite-flow.tsx와
    // 동일하게 "M"|"F"|null 표기를 쓴다(DB 컬럼 owner_gender는 "male"/
    // "female" 표기이므로 여기서 변환).
    const hostGender: "M" | "F" | null =
      map.ownerGender === "male" ? "M" : map.ownerGender === "female" ? "F" : null;

    return {
      status,
      host: { name: map.owner.nickname, gender: hostGender, birthYear: null },
      counts,
      total: map.relationships.length,
    };
  } catch (e) {
    console.error("[gi-load-invite] 조회 실패:", e);
    return { status: "expired", host: { name: "" }, counts: {}, total: 0 };
  }
}
