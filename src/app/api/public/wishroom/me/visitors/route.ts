// 찾아온 수호자(받은 마음) 목록 — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/entrust.jsx Received3 · flow.js API.visitsIn() 1:1 포팅.
// GET /me/visitors — 내 소원방에 찾아온(praying/asked) 수호자 중 최근 7일 이내 것만,
// 돌려보내지 않은(sentBackAt == null) 것만 반환. 익명(anon)이면 보낸 사람 정보를 가린다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
// (toErrorResponse는 _shared.ts에서 가져온다)
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse } from "../../_shared";

export const dynamic = "force-dynamic";

const DAY_MS = 86400000;

export async function GET(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    const data = await prisma.$transaction(async (tx) => {
      const myRooms = await tx.wishRoom.findMany({ where: { userId: auth.userId, deletedAt: null }, select: { id: true, region: true } });
      const myRoomIds = myRooms.map((r) => r.id);
      if (myRoomIds.length === 0) return [];

      const nowMs = Date.now();
      const rows = await tx.wishRoomDispatch.findMany({
        where: {
          roomId: { in: myRoomIds },
          status: { in: ["praying", "asked"] },
          sentBackAt: null,
          createdAt: { gte: new Date(nowMs - 7 * DAY_MS) },
        },
        orderBy: { createdAt: "desc" },
        include: { sender: { select: { nickname: true } } },
      });

      const roomRegionById = new Map(myRooms.map((r) => [r.id, r.region] as const));

      return rows.map((d) => ({
        id: `wrd_${d.id}`,
        room: `wr_${d.roomId}`,
        who: d.anon ? "익명" : (roomRegionById.get(d.roomId) || d.sender.nickname || "익명"),
        guardian: d.guardian,
        word: d.word,
        anon: d.anon,
        status: d.status,
        thanked: d.thankedAt != null,
        createdAt: d.createdAt.getTime(),
      }));
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
