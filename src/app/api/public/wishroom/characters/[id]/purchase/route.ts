// 캐릭터 구매 — Flutter WrRepository.buyCharacter() 대응. [SERVER] 가격/등급 검증.
// [원본] app/api.js 16 · POST /characters/{id}/purchase { idempotencyKey?: string }.
// grade==='event'인 캐릭터는 이벤트 미션 전용 — 직접 구매 불가(403 EVENT_ONLY).
//
// [S5 경제 — 동일 결제 중복 처리 방지] items/[id]/purchase/route.ts 주석과 동일 이유
// (이미 @@unique([userId,charCode])로 이중 지급은 막혀 있으나, 재전송 시 에러 대신
// 최초 성공 결과를 그대로 반환하기 위해 멱등키도 확인한다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { getOwnedCharacterIds, isAlwaysOwnedCharacter, WishRoomError, WR } from "@/lib/wishroom-engine";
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
      const replay = await prisma.wishRoomCharacterOwned.findUnique({ where: { idempotencyKey } });
      if (replay) {
        const char = WR.CHARACTERS.find((c) => c.id === replay.charCode);
        const me = await buildMeView(prisma, auth.userId);
        return NextResponse.json({ success: true, idempotent: true, data: { character: char ? { ...char, owned: true } : null, me } }, { status: 201, headers: CORS_HEADERS });
      }
    }

    const data = await prisma.$transaction(async (tx) => {
      const char = WR.CHARACTERS.find((c) => c.id === id);
      if (!char) throw new WishRoomError(404, "NOT_FOUND", "캐릭터를 찾을 수 없어요");

      if (isAlwaysOwnedCharacter(char)) throw new WishRoomError(409, "OWNED", "이미 함께하고 있어요");
      const owned = await getOwnedCharacterIds(tx, auth.userId);
      if (owned.has(char.id)) throw new WishRoomError(409, "OWNED", "이미 함께하고 있어요");
      if (char.grade === "event") throw new WishRoomError(403, "EVENT_ONLY", "이벤트 미션으로만 만날 수 있어요");

      const spendResult = await spendLuckPouch(tx, {
        userId: auth.userId,
        amount: char.price,
        sourceType: "wishroom_character_purchase",
        memo: `${char.name} · ${char.title}`,
      });
      if (!spendResult.ok) throw new WishRoomError(402, "INSUFFICIENT", "복주머니가 부족해요", { need: char.price, have: spendResult.balanceAfter ?? 0 });

      await tx.wishRoomCharacterOwned.create({ data: { userId: auth.userId, charCode: char.id, purchasePrice: char.price, idempotencyKey } });

      const me = await buildMeView(tx, auth.userId);
      return { character: { ...char, owned: true }, me };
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
