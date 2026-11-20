// 찾아온 수호자에게 "고마워요" — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/entrust.jsx Received3 "고마워요" 버튼 · flow.js API.thanks(id) 1:1 포팅.
// POST /me/visitors/{dispatchId}/thanks { word? } — 금전적 효과 없음(단순 플래그).
// [S3] 받은 마음 복주머니 적립(dispatchRecv)은 받는 쪽이 아니라 "찾아와 준 수호자를 보낸
// 사람" 쪽 보상이 아니라, flow.js 원본상 RULES.pouch.dispatchRecv는 방문을 "받은" 쪽
// 적립이다 — 이 엔드포인트에서 1회만 지급한다(thankedAt이 비어있을 때만, 중복 방지).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { dispatchRecvRewardAmount, kstDate, WishRoomError } from "@/lib/wishroom-engine";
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
      if (d.room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내 방에 찾아온 수호자만 답할 수 있어요");

      let rewarded = 0;
      if (d.thankedAt == null) {
        const lifetimeAgg = await tx.wishRoomEarnLog.aggregate({ where: { userId: auth.userId, source: "dispatchRecv" }, _sum: { amount: true } });
        const lifetimeEarned = lifetimeAgg._sum.amount ?? 0;
        rewarded = dispatchRecvRewardAmount(lifetimeEarned);
        if (rewarded > 0) {
          // [v5 S2 — 대표 판정 "하루는 반드시 KST 자정 기준"] 순수 UTC 날짜
          // (new Date().toISOString())를 쓰면 KST 00:00~08:59 사이에는 전날
          // 날짜로 기록되는 타임존 버그가 있었다 — kstDate()로 통일한다.
          const today = kstDate();
          await earnLuckPouch(tx, { userId: auth.userId, amount: rewarded, sourceType: "wishroom_dispatch_recv", sourceId: d.id, memo: "찾아온 수호자 · 고마워요" });
          await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "dispatchRecv", amount: rewarded, dateKey: today } });
        }
      }

      await tx.wishRoomDispatch.update({ where: { id: dbId }, data: { thankedAt: d.thankedAt ?? new Date() } });

      const me = await buildMeView(tx, auth.userId);
      return { me, rewarded };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
