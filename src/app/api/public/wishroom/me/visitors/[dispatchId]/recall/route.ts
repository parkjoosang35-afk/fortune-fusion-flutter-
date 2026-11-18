// 찾아온 수호자 돌려보내기 — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/entrust.jsx Received3 "돌려보내기" 버튼 · flow.js API.sendBack(id) 1:1 포팅.
// POST /me/visitors/{dispatchId}/recall — status를 'done'으로 바꾸고 목록에서 제외
// (sentBackAt 기록). 현재 price=0이라 환급은 항상 0이지만 추후 유상 파견 확장을 대비해
// computeDispatchRecallRefund를 그대로 호출한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { computeDispatchRecallRefund, WishRoomError } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDispatchId, buildMeView } from "../../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, { params }: { params: Promise<{ dispatchId: string }> }) {
  const { dispatchId } = await params;
  const dbId = parseWishRoomDispatchId(dispatchId);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  try {
    const data = await prisma.$transaction(async (tx) => {
      const d = await tx.wishRoomDispatch.findUnique({ where: { id: dbId }, include: { room: { select: { userId: true } } } });
      if (!d) throw new WishRoomError(404, "NOT_FOUND", "방문 기록을 찾을 수 없어요");
      if (d.room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내 방에 찾아온 수호자만 돌려보낼 수 있어요");
      if (d.status !== "praying" && d.status !== "asked") throw new WishRoomError(409, "ALREADY_DONE", "이미 끝난 방문이에요");

      const nowMs = Date.now();
      const { refund } = computeDispatchRecallRefund({ price: d.price, days: d.days, createdAtMs: d.createdAt.getTime() }, nowMs);
      if (refund > 0) {
        await earnLuckPouch(tx, { userId: d.senderUserId, amount: refund, sourceType: "wishroom_dispatch_recall_refund", sourceId: d.id, memo: "대신 기도 환급" });
      }

      await tx.wishRoomDispatch.update({
        where: { id: dbId },
        data: { status: "done", sentBackAt: new Date(nowMs), refund: refund || null },
      });

      const me = await buildMeView(tx, auth.userId);
      return { me };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
