// 날짜별 열림 카드 확인(ack) — Flutter WrRepository.unlockAck() 대응. [SERVER]
// [v5 S2 신규] 매핑표 00-C UNLOCK SPEC · app3/flow.js `ack(k)` 1:1 포팅.
// POST /wish-rooms/{id}/unlock-ack { key: "guardian"|"decor"|"together"|"wardrobe"|"theme"|"shop" }
// - 아직 열리지 않은 key를 ack하면 409 LOCKED.
// - 이미 ack된 key는 멱등하게 통과(에러 없음) — 재시도/중복 호출 안전.
// - key === 'decor'를 "처음" ack할 때만 평생 1회 🧧 WELCOME(복주머니) 보너스 지급.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, computeUnlockView, applyUnlockAckOrThrow, kstDate, WishRoomError, WR } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, buildMeView } from "../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let key: string | null = null;
  try {
    const body = await request.json();
    if (typeof body?.key === "string") key = body.key;
  } catch {
    // body 없음 — 아래에서 INVALID_KEY로 처리됨
  }
  if (!key) {
    return NextResponse.json({ success: false, error: "key가 필요합니다.", code: "INVALID_KEY" }, { status: 400, headers: CORS_HEADERS });
  }

  try {
    const data = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "방 주인만 열림을 확인할 수 있어요");

      const nowMs = Date.now();
      const today = kstDate(nowMs);

      // [app3/flow.js ack() 1:1] 열림 여부는 ack 전/후로 바뀌지 않으므로(순수 함수) 현재
      // dayN/prayedN 그대로 판정 기준으로 쓴다.
      const v = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: room.unlockedJson,
        lastUnlockAckDay: room.lastUnlockAckDay,
        nowMs,
      });
      const { unlockedJson, grantWelcome } = applyUnlockAckOrThrow({
        key: key!,
        dayN: v.dayN,
        prayedN: v.prayedN,
        unlockedJson: room.unlockedJson,
      });

      const updated = await tx.wishRoom.update({
        where: { id: room.id },
        data: { unlockedJson, lastUnlockAckDay: today },
        include: { user: { select: { nickname: true } } },
      });

      // [매핑표 00-C] "꾸미기 열림 보상: ack('decor') 때 🧧50 지급 · 평생 1번"
      if (grantWelcome) {
        await earnLuckPouch(tx, { userId: auth.userId, amount: WR.POUCH.welcome, sourceType: "wishroom_unlock_welcome", sourceId: room.id, memo: "꾸미기 열림 선물" });
        await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "welcome", amount: WR.POUCH.welcome, dateKey: today } });
      }

      const roomView = await buildRoomView(tx, updated, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, me, grantWelcome };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
