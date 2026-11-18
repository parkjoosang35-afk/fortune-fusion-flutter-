// 수호자에게 맡기기(代願, Entrust) — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/entrust.jsx Entrust3 · flow.js API.pay(kind:'entrust')/cancelEntrust() 1:1 포팅.
// POST /wish-rooms/{id}/entrust { days: 1|3|7, startsToday: boolean }
//   → 복주머니 결제 후 WishRoomEntrust 생성(status='active').
// DELETE /wish-rooms/{id}/entrust
//   → 진행중/예약중인 맡기기를 중도 해지하고 남은 날만큼 환급(내일부터 적용).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  buildRoomView,
  computeUnlockView,
  computeEntrustView,
  validateEntrustOrThrow,
  computeEntrustCancelRefund,
  getActiveEntrusts,
  getLastEntrustEndDay,
  getGuardianAwayDispatch,
  kstDate,
  WishRoomError,
} from "@/lib/wishroom-engine";
import { spendLuckPouch, earnLuckPouch } from "@/lib/luck-pouch-engine";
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

  let body: { days?: number; startsToday?: boolean };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }

  try {
    const data = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내 소원방만 맡길 수 있어요");

      const nowMs = Date.now();
      const today = kstDate(nowMs);
      const v = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: room.unlockedJson,
        lastUnlockAckDay: room.lastUnlockAckDay,
        nowMs,
      });

      const [entrusts, lastEntrustEndDay, guardianAway] = await Promise.all([
        getActiveEntrusts(tx, room.id),
        getLastEntrustEndDay(tx, room.id),
        getGuardianAwayDispatch(tx, auth.userId, room.charCode, nowMs),
      ]);
      const existing = computeEntrustView(entrusts, v.dayN);
      const devotedToday = room.devotionsResetDate === today && room.devotionsToday > 0;

      const { price, startDay, endDay } = validateEntrustOrThrow({
        days: Math.floor(body.days ?? 0),
        startsToday: body.startsToday !== false,
        dayN: v.dayN,
        devotedToday,
        existing,
        lastEntrustEndDay,
        guardianAway: !!guardianAway,
      });

      const spendResult = await spendLuckPouch(tx, {
        userId: auth.userId,
        amount: price,
        sourceType: "wishroom_entrust",
        sourceId: room.id,
        memo: `수호자에게 맡기기 · ${endDay - startDay}일`,
      });
      if (!spendResult.ok) throw new WishRoomError(402, "INSUFFICIENT", "복주머니가 부족해요", { need: price, have: spendResult.balanceAfter ?? 0 });

      await tx.wishRoomEntrust.create({
        data: {
          roomId: room.id,
          userId: auth.userId,
          guardian: room.charCode,
          days: endDay - startDay,
          price,
          startDay,
          endDay,
          status: "active",
        },
      });

      const roomView = await buildRoomView(tx, room, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, me };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

/** 그만두기 — flow.js cancelEntrust() 1:1. 내일부터 남은 날만큼 환급. */
export async function DELETE(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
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
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "내 소원방만 그만둘 수 있어요");

      const nowMs = Date.now();
      const v = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: room.unlockedJson,
        lastUnlockAckDay: room.lastUnlockAckDay,
        nowMs,
      });

      const entrusts = await getActiveEntrusts(tx, room.id);
      const { entrustNow, entrustNext } = computeEntrustView(entrusts, v.dayN);
      const target = entrustNow ?? entrustNext;
      if (!target) throw new WishRoomError(404, "NO_ACTIVE_ENTRUST", "그만둘 맡기기가 없어요");

      const { cancelDay, refund } = computeEntrustCancelRefund(target, v.dayN);
      if (refund > 0) {
        await earnLuckPouch(tx, { userId: auth.userId, amount: refund, sourceType: "wishroom_entrust_refund", sourceId: room.id, memo: "맡기기 환급" });
      }
      await tx.wishRoomEntrust.update({
        where: { id: target.id },
        data: { status: "cancelled", cancelDay, refund },
      });

      const roomView = await buildRoomView(tx, room, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, me, refund };
    });

    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
