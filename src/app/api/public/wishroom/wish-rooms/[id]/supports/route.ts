// 응원 — Flutter WrRepository.support() 대응. [SERVER] 1인 1방 1일 1회, 자기 방 불가.
// [원본] app/api.js 라우트 5 · POST /wish-rooms/{id}/supports.
//
// [버그수정 — "복주머니 보상 v5 수치 전수 재확인" 중 발견, 대표님 "고쳐" 지시]
// wishroom_data.json EARN[]의 'cheer'(함께 빌기, +1 · 1일 5회 · POUCH.cheerMax=5)는
// me/earn/route.ts 주석에 "S4(함께 빌기) 전용 엔드포인트가 직접 지급한다"고 적혀
// 있었지만, 이 라우트는 실제로는 supportCount 증가 + 마일스톤 아이템 보상
// (SUPPORT_REWARDS: 10/30/50/100/300/500회)만 체크할 뿐 매 응원마다 지급해야 할
// cheer 복주머니 자체를 지급한 적이 없었다(curl 실측: 응원 1회 후 지갑 잔액 불변,
// wish_room_earn_logs에 cheer 기록 0건 확인). devotions/route.ts(기도 pray/streak7)와
// 동일한 패턴 — earnLuckPouch() + wishRoomEarnLog.create() + 일일 상한(cheerMax)
// 체크 — 를 이식해 실제 지급 경로를 만든다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, calcPoints, kstDate, levelOf, WishRoomError, WR } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, enforceRateLimitAndLog, buildMeView, wrNotificationDeepLink } from "../../../_shared";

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
      await enforceRateLimitAndLog(tx, auth.userId, "support");

      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId === auth.userId) throw new WishRoomError(403, "SELF", "내 소원방에는 응원할 수 없어요");

      const nowMs = Date.now();
      const today = kstDate(nowMs);

      const existing = await tx.wishRoomSupport.findUnique({
        where: { roomId_userId_dateKey: { roomId: dbId, userId: auth.userId, dateKey: today } },
      });
      if (existing) throw new WishRoomError(409, "ALREADY", "오늘은 이미 응원했어요");

      await tx.wishRoomSupport.create({ data: { roomId: dbId, userId: auth.userId, dateKey: today } });

      const newSupportCount = room.supportCount + 1;
      const newPoints = calcPoints({ devotionCount: room.devotionCount, supportCount: newSupportCount, pouchReceived: room.pouchReceived, bonusPts: room.bonusPts });
      const newLevel = levelOf(newPoints);

      const updated = await tx.wishRoom.update({
        where: { id: dbId },
        data: { supportCount: newSupportCount, points: newPoints, level: newLevel },
        include: { user: { select: { nickname: true } } },
      });

      const reward = WR.SUPPORT_REWARDS.find((s) => s.at === newSupportCount) ?? null;

      // [버그수정 — cheer 복주머니 지급] 오늘 이미 cheerMax(5)회만큼 지급받았으면
      // 더 이상 지급하지 않는다(응원 자체는 cheerPerRoom 등 별도 제한으로 계속
      // 가능할 수 있지만, 복주머니 지급은 하루 cheerMax회로 상한). wish_room_earn_logs
      // 카운트는 me/earn 라우트(pray/streak7/welcome/dispatchRecv)와 동일하게
      // source='cheer' + dateKey로 집계한다.
      let cheerEarned = 0;
      const cheerLimit = WR.POUCH.cheerMax ?? 0;
      if (cheerLimit > 0) {
        const cheerCountToday = await tx.wishRoomEarnLog.count({ where: { userId: auth.userId, source: "cheer", dateKey: today } });
        if (cheerCountToday < cheerLimit) {
          cheerEarned = WR.POUCH.cheer ?? 0;
          if (cheerEarned > 0) {
            await earnLuckPouch(tx, { userId: auth.userId, amount: cheerEarned, sourceType: "wishroom_cheer", sourceId: room.id, memo: "함께 빌기" });
            await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "cheer", amount: cheerEarned, dateKey: today } });
          }
        }
      }

      // [QA 14건 — #12 신규] 방 주인에게 SUPPORT 알림 — 지금까지 이 라우트는 supportCount만
      // 올릴 뿐 방 주인에게 "누가 응원했다"는 알림을 실제로 보낸 적이 없었다(전수 grep
      // 확인) — 알림함 "함께빌기" 칩이 영원히 비어있는 원인. 발신자 본인 알림이 아니라
      // 방 주인(room.userId) 알림이므로 room.userId를 대상으로 한다.
      await createNotification(tx, {
        userId: room.userId,
        category: "community",
        title: "함께 빌어준 분이 있어요",
        body: "누군가 당신의 소원방에 함께 빌었어요. 촛불이 조금 더 밝아졌어요.",
        deepLink: wrNotificationDeepLink(room.id, "SUPPORT"),
      });

      const roomView = await buildRoomView(tx, updated, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, reward, cheerEarned, me };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
