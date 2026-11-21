// 아이템 구매 — Flutter WrRepository.buyItem() 대응. [SERVER] 가격/보유 검증.
// [원본] app/api.js 14 · POST /items/{id}/purchase { idempotencyKey?: string }.
// price===null인 아이템은 응원 보상(SUPPORT_REWARDS) 전용 — 직접 구매 불가(403 REWARD_ONLY).
//
// [S5 경제 — 동일 결제 중복 처리 방지] 이미 @@unique([userId,itemId])가 있어 두 번째
// 구매 시도는 OWNED 409로 막히므로 이중 지급 위험은 원래 없다. 다만 entrust와 동일한
// 패턴 일관성 + "재전송은 에러가 아니라 최초 성공 결과를 그대로" 원칙을 위해 멱등키도
// 함께 확인한다(wish-rooms/[id]/entrust/route.ts 주석 참고).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { getOwnedItemIds, isAlwaysOwnedItem, WishRoomError, WR } from "@/lib/wishroom-engine";
import { spendLuckPouch } from "@/lib/luck-pouch-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, buildMeView } from "../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { idempotencyKey?: string } = {};
  try {
    body = await request.json();
  } catch {
    // body 없이 호출하는 기존 클라이언트 호환(멱등키 생략 시 그냥 진행).
  }
  const idempotencyKey = body.idempotencyKey || null;

  try {
    if (idempotencyKey) {
      const replay = await prisma.wishRoomItemOwned.findUnique({ where: { idempotencyKey } });
      if (replay) {
        const item = WR.ITEMS.find((i) => i.id === replay.itemId);
        const me = await buildMeView(prisma, auth.userId);
        return NextResponse.json({ success: true, idempotent: true, data: { item: item ? { ...item, owned: true } : null, me } }, { status: 201, headers: CORS_HEADERS });
      }
    }

    const data = await prisma.$transaction(async (tx) => {
      const item = WR.ITEMS.find((i) => i.id === id);
      if (!item) throw new WishRoomError(404, "NOT_FOUND", "아이템을 찾을 수 없어요");

      if (isAlwaysOwnedItem(item)) throw new WishRoomError(409, "OWNED", "이미 담겨있어요");
      const owned = await getOwnedItemIds(tx, auth.userId);
      if (owned.has(item.id)) throw new WishRoomError(409, "OWNED", "이미 담겨있어요");
      if (item.price == null) throw new WishRoomError(403, "REWARD_ONLY", `응원 ${item.reward}회 보상으로만 받을 수 있어요`);

      const spendResult = await spendLuckPouch(tx, {
        userId: auth.userId,
        amount: item.price,
        sourceType: "wishroom_item_purchase",
        memo: `${item.name} · 꾸미기 · ${item.slot}`,
      });
      if (!spendResult.ok) throw new WishRoomError(402, "INSUFFICIENT", "복주머니가 부족해요", { need: item.price, have: spendResult.balanceAfter ?? 0 });

      await tx.wishRoomItemOwned.create({ data: { userId: auth.userId, itemId: item.id, purchasePrice: item.price, idempotencyKey } });

      const me = await buildMeView(tx, auth.userId);
      return { item: { ...item, owned: true }, me };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    if ((e as { code?: string }).code === "P2002") {
      return NextResponse.json({ success: false, error: "이미 처리된 요청이에요. 잠시 후 화면을 새로고침해 주세요", code: "ALREADY_PROCESSED" }, { status: 409, headers: CORS_HEADERS });
    }
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
