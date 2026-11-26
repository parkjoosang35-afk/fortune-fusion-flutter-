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
      const myRoomIds = (await tx.wishRoom.findMany({ where: { userId: auth.userId, deletedAt: null }, select: { id: true } })).map((r) => r.id);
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

      // [버그수정 — "who" 필드가 받는 방(나 자신)의 region을 잘못 표시하던 문제]
      // who는 "누가 찾아왔는지" 보여주는 필드이므로 보낸 사람(senderUserId)의 방 region을
      // 써야 한다. 한 사용자가 방을 여러 개 가질 수 있으므로(과거분 ARCHIVED 포함) 가장
      // 최근 방 하나의 region만 사용한다(createdAt desc 정렬 후 Map에 먼저 들어온 값 유지).
      const senderUserIds = Array.from(new Set(rows.map((d) => d.senderUserId)));
      const senderRooms =
        senderUserIds.length > 0
          ? await tx.wishRoom.findMany({
              where: { userId: { in: senderUserIds }, deletedAt: null },
              select: { userId: true, region: true },
              orderBy: { createdAt: "desc" },
            })
          : [];
      const senderRegionByUserId = new Map<number, string>();
      for (const r of senderRooms) {
        if (!senderRegionByUserId.has(r.userId)) senderRegionByUserId.set(r.userId, r.region);
      }

      return rows.map((d) => ({
        id: `wrd_${d.id}`,
        room: `wr_${d.roomId}`,
        who: d.anon ? "익명" : (senderRegionByUserId.get(d.senderUserId) || d.sender.nickname || "익명"),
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
