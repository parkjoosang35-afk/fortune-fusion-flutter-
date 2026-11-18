// 수동 획득처(광고 시청) 복주머니 적립 — Flutter WrRepository.earn() 대응. [SERVER] 일일 한도.
// [v5 S1 변경] ⚠️ CHECKLIST.md v5 S1 "적립값: 기도 +5 · 7일 연속 +20 · 함께 빌기 +1×5 ·
// 광고 +2×5 · 시작 선물 50(출석·devo10·미션 폐기)" — 구 EARN 소스(attend/devo10/
// m_visit/m_cheer/m_msg)는 전부 폐기되고 pray/streak7/cheer/ad/welcome/dispatchRecv로
// 교체되었다(wishroom_data.json). 이 중 'ad'만 사용자가 직접 호출하는 수동 획득처로
// 남는다 — pray/streak7/welcome은 devotions route가, cheer는 S4(함께 빌기) 전용
// 엔드포인트가, dispatchRecv는 대리기도 수신 로직이 각자 내부에서 직접 지급한다
// (모두 auto:true로 표시되어 이 라우트에서 직접 호출 시 400 AUTO로 거부됨).
// 구버전에 있던 m_visit/m_cheer/m_msg 실제 행동 검증 로직은 해당 미션 자체가
// 폐기되어 함께 제거했다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { kstDate, WishRoomError, WR } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, buildMeView } from "../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { source?: string };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }

    try {
      const data = await prisma.$transaction(async (tx) => {
        const src = WR.EARN.find((e) => e.id === body.source);
        if (!src) throw new WishRoomError(404, "NOT_FOUND", "알 수 없는 획득처");
        if (src.auto) throw new WishRoomError(400, "AUTO", "자동 지급 항목이에요");

        const today = kstDate();
        const count = await tx.wishRoomEarnLog.count({ where: { userId: auth.userId, source: src.id, dateKey: today } });
        if (count >= src.limit) throw new WishRoomError(429, "EARN_LIMIT", "오늘은 모두 받았어요");

        await earnLuckPouch(tx, {
        userId: auth.userId,
        amount: src.amount,
        sourceType: `wishroom_earn_${src.id}`,
        memo: `${src.label} · ${src.sub}`,
      });
      await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: src.id, amount: src.amount, dateKey: today } });

      const me = await buildMeView(tx, auth.userId);
      return { amount: src.amount, me };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
