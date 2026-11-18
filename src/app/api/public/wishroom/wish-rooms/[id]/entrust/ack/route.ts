// 맡기기 일지 확인(마음에 담기) — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/entrust.jsx EntrustBack "마음에 담기" 버튼 · flow.js ackEntrust(id) 1:1 포팅.
// 기간이 끝난(dayN >= endDay) entrust를 status='acked'로 바꿔 홈 화면 배너를 닫는다.
// 금전적 효과 없음(환급은 DELETE에서만 발생) — 단순 "확인했다" 플래그.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, computeUnlockView, computeEntrustView, getActiveEntrusts, WishRoomError } from "@/lib/wishroom-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, buildMeView } from "../../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    const data = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내 소원방만 확인할 수 있어요");

      const nowMs = Date.now();
      const v = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: room.unlockedJson,
        lastUnlockAckDay: room.lastUnlockAckDay,
        nowMs,
      });
      const entrusts = await getActiveEntrusts(tx, room.id);
      const { entrustDone } = computeEntrustView(entrusts, v.dayN);
      if (!entrustDone) throw new WishRoomError(404, "NO_DONE_ENTRUST", "확인할 맡기기 일지가 없어요");

      await tx.wishRoomEntrust.update({ where: { id: entrustDone.id }, data: { status: "acked", ackedAt: new Date(nowMs) } });

      const roomView = await buildRoomView(tx, room, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, me };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
