// 보낸 수호자 결과 확인 — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] flow.js API.ackDispatch(id) 1:1 포팅. 내가 보낸 파견이 끝났을 때(praying 상태로
// 생성 후 days일이 지남) "확인했다"로 표시해 홈 화면 배너를 닫는다. 금전적 효과 없음.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { WishRoomError } from "@/lib/wishroom-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDispatchId } from "../../../../_shared";

export const dynamic = "force-dynamic";

const DAY_MS = 86400000;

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
      const d = await tx.wishRoomDispatch.findUnique({ where: { id: dbId } });
      if (!d) throw new WishRoomError(404, "NOT_FOUND", "방문 기록을 찾을 수 없어요");
      if (d.senderUserId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내가 보낸 수호자만 확인할 수 있어요");

      const nowMs = Date.now();
      const endMs = d.createdAt.getTime() + d.days * DAY_MS;
      const finished = d.status === "done" || d.status === "recalled" || (d.status === "praying" && nowMs >= endMs);
      if (!finished) throw new WishRoomError(409, "NOT_DONE", "아직 기도하는 중이에요");

      const nextStatus = d.status === "praying" ? "done" : d.status;
      await tx.wishRoomDispatch.update({ where: { id: dbId }, data: { status: nextStatus, ackedAt: new Date(nowMs) } });
      return { ok: true };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
