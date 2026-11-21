// 수동 획득처(복주머니 적립) — Flutter WrRepository.earn() 대응. [SERVER] 일일 한도.
// [v5 S1 변경] ⚠️ CHECKLIST.md v5 S1 "적립값: 기도 +5 · 7일 연속 +20 · 함께 빌기 +1×5 ·
// 광고 +2×5 · 시작 선물 50(출석·devo10·미션 폐기)" — 구 EARN 소스(attend/devo10/
// m_visit/m_cheer/m_msg)는 전부 폐기되고 pray/streak7/cheer/ad/welcome/dispatchRecv로
// 교체되었다(wishroom_data.json). pray/streak7/welcome은 devotions route가, cheer는
// S4(함께 빌기) 전용 엔드포인트가, dispatchRecv는 대리기도 수신 로직이 각자 내부에서
// 직접 지급한다(모두 auto:true로 표시되어 이 라우트에서 직접 호출 시 400 AUTO로 거부됨).
// 구버전에 있던 m_visit/m_cheer/m_msg 실제 행동 검증 로직은 해당 미션 자체가
// 폐기되어 함께 제거했다.
//
// [대표님 지시 — 소원방 "광고 보고 복주머니" 기능 삭제] 'ad'는 클라이언트 UI(지갑
// 시트·결제창)에서 호출 경로가 전부 제거됐지만, wishroom_data.json EARN[]에는
// (별도 사유로 그 파일 자체가 수정 금지 대상이라) 'ad' 항목이 그대로 남아있다.
// 데이터만 믿고 클라이언트 제거로 끝내면 구버전 앱이나 직접 API 호출로 여전히
// 복주머니를 받아갈 수 있으므로, 서버에서 명시적으로 404(미지원 획득처)로
// 거부해 실제 지급 경로를 완전히 차단한다 — 데이터 파일 수정 없이 라우트
// 레벨에서 기능을 끈다.
const DISABLED_EARN_SOURCES = new Set(["ad"]);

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
        if (body.source && DISABLED_EARN_SOURCES.has(body.source)) {
          throw new WishRoomError(404, "NOT_FOUND", "더 이상 지원하지 않는 획득처예요");
        }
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
