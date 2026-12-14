// 귀인지도 "1회용 공유 티켓(GuinjiInvite)" 발급 API — Plan B.
// [귀인지도 1회용 초대 토큰 + 복주머니 리퍼럴 보상 설계, 2026-12]
//
// [배경] 기존 GuinjiMap.token은 영구/재사용 가능 링크라 같은 링크를 여러
// 명에게 반복 전달할 수 있었다(궁합지도 GunghapInvite와 다른 설계였음).
// 이 엔드포인트는 소유자가 "공유하기"를 누를 때마다 새로운 1회용 토큰을
// 발급한다(궁합지도 `POST /gunghap/invites`와 동일한 패턴). GuinjiMap
// 자체(영구 지도/멤버 누적 컨테이너)는 전혀 건드리지 않는다 — 이 토큰은
// "그 지도로 들어가는 문(door)"일 뿐이다.
//
// [전제 조건] 호출자는 이미 자신의 GuinjiMap을 갖고 있어야 한다(먼저
// `POST /guinji/maps`로 지도를 생성한 뒤에만 초대 티켓을 발급할 수 있음).
// 지도의 inviteStatus가 'revoked'(소유자가 명시적으로 공유를 중단)면
// 새 티켓 발급도 차단한다 — "중단"이라는 소유자 의도를 존중한다.
//
// [만료] 궁합지도(GunghapInvite)와 동일하게 발급 후 INVITE_EXPIRY_DAYS(7일)
// 이내 미사용 시 자동 만료. 사용(참여 완료)된 티켓은 만료 판정을 받지
// 않는다(join 라우트에서 "invite.status==='used'"를 항상 먼저 확인).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  generateGuinjiToken,
  requireUser,
  unauthorizedResponse,
} from "../_shared";

export const dynamic = "force-dynamic";

const INVITE_EXPIRY_DAYS = 7;

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    const map = await prisma.guinjiMap.findUnique({ where: { ownerId: auth.userId } });
    if (!map || map.deletedAt != null || map.status !== "active") {
      return NextResponse.json(
        { success: false, error: "지도를 찾을 수 없어요. 먼저 지도를 생성해 주세요.", code: "MAP_NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    if (map.inviteStatus === "revoked") {
      return NextResponse.json(
        { success: false, error: "초대 공유가 중단된 상태예요. 먼저 공유를 재개해 주세요.", code: "INVITE_REVOKED" },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // 토큰 충돌(사실상 발생하지 않지만 unique 제약 방어적 재시도) — 귀인지도
    // maps/route.ts / 궁합지도 invites/route.ts와 동일 패턴.
    let created: { id: number; token: string; expiresAt: Date | null } | null = null;
    const now = new Date();
    const expiresAt = new Date(now.getTime() + INVITE_EXPIRY_DAYS * 24 * 60 * 60 * 1000);
    for (let attempt = 0; attempt < 3 && !created; attempt++) {
      const token = generateGuinjiToken();
      try {
        created = await prisma.guinjiInvite.create({
          data: {
            mapId: map.id,
            token,
            tokenIssuedAt: now,
            expiresAt,
          },
          select: { id: true, token: true, expiresAt: true },
        });
      } catch (e) {
        const code = (e as { code?: string }).code;
        if (code !== "P2002") throw e;
        // token 충돌 — 다음 루프에서 재시도.
      }
    }
    if (!created) {
      throw new Error("TOKEN_GENERATION_FAILED");
    }

    return NextResponse.json(
      {
        success: true,
        data: {
          inviteId: created.id,
          token: created.token,
          // 클라이언트가 바로 공유 링크를 조립할 수 있도록 경로 접두사를
          // 함께 내려준다(baseUrl은 클라이언트/운영 설정에 따라 다르므로
          // 여기서는 상대 경로만 제공) — 궁합지도 invites/route.ts와 동일.
          sharePath: `/g/${created.token}`,
          expiresAt: created.expiresAt ? created.expiresAt.toISOString() : null,
        },
      },
      { status: 201, headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[POST /api/public/guinji/invites] 실패:", e);
    return NextResponse.json(
      { success: false, error: "초대 발급 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}
