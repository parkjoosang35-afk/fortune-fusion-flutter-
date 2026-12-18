// 날짜별 열림 카드 확인(ack) — Flutter WrRepository.unlockAck() 대응. [SERVER]
// [v5 S2 신규] 매핑표 00-C UNLOCK SPEC · app3/flow.js `ack(k)` 1:1 포팅.
// POST /wish-rooms/{id}/unlock-ack { key: "guardian"|"decor"|"together"|"wardrobe"|"theme"|"shop" }
// - 아직 열리지 않은 key를 ack하면 409 LOCKED.
// - 이미 ack된 key는 멱등하게 통과(에러 없음) — 재시도/중복 호출 안전.
// - key === 'decor'를 "처음" ack할 때만 평생 1회 🧧 WELCOME(복주머니) 보너스 지급.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, computeUnlockView, applyUnlockAckOrThrow, getUserUnlockState, parseUnlockedAcked, kstDate, WishRoomError, WR } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, buildMeView, wrNotificationDeepLink } from "../../../_shared";

// [QA 14건 — #12 신규] 알림 문구는 Flutter unlock_card.dart의 kUnlockCardData 제목과
// 1:1 동일(발명 금지 — 이미 사용자가 보는 열림 카드 제목을 그대로 재사용). ack-time에
// 알림을 보내는 이유: 열림(computeUnlockView) 자체는 매 요청 시 계산되는 순수 파생값이라
// "방금 새로 열렸다"는 이벤트를 저장하는 곳이 따로 없고, 사용자가 열림 카드를 실제로
// 확인(ack)하는 이 시점이 유일하게 "1회성 이벤트"로 기록 가능한 지점이다.
const UNLOCK_NOTI_TITLE: Record<string, string> = {
  guardian: "수호자가 찾아왔어요",
  decor: "방을 꾸밀 수 있어요",
  together: "함께 빌어줄 수 있어요",
  wardrobe: "옷장이 열렸어요",
  theme: "원하면 방을 바꿀 수 있어요",
  shop: "소원 상점이 열렸어요",
};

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

      // [4-B 후속 — 대표님 판정 "잠금은 사용자 단위, 새 소원에서도 유지"] ack 기록은
      // 이제 방(room) 단위가 아니라 사용자(WishRoomUserState) 단위로 읽고 쓴다 —
      // 매핑표 00-C "새 소원을 시작해도 이미 열린 기능은 다시 잠그지 않습니다"에 따라
      // 00-A 핵심 우선 원칙으로 수정(과거 WishRoom.unlockedJson/lastUnlockAckDay 컬럼은
      // 더 이상 이 흐름에서 쓰지 않는다 — 레거시 값 그대로 방치, 조회 폴백용으로만 남음).
      const userUnlock = await getUserUnlockState(tx, auth.userId);

      // [app3/flow.js ack() 1:1] 열림 여부는 ack 전/후로 바뀌지 않으므로(순수 함수) 현재
      // dayN/prayedN 그대로 판정 기준으로 쓴다.
      const v = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: userUnlock.unlockedJson,
        lastUnlockAckDay: userUnlock.lastUnlockAckDay,
        nowMs,
      });
      // [QA 14건 — #12 신규] ack 적용 "전" acked 목록에 이미 이 key가 있었는지로 최초 ack
      // 여부를 판정한다(grantWelcome과 동일한 멱등 판정 패턴) — 재시도/중복 호출 시 알림이
      // 중복 발송되지 않는다.
      const wasAlreadyAcked = parseUnlockedAcked(userUnlock.unlockedJson).includes(key!);

      const { unlockedJson, grantWelcome } = applyUnlockAckOrThrow({
        key: key!,
        dayN: v.dayN,
        prayedN: v.prayedN,
        unlockedJson: userUnlock.unlockedJson,
      });

      // [평생 1회 보장] grantWelcome은 applyUnlockAckOrThrow가 "사용자 단위" acked 목록
      // 기준으로 판정하므로, 새 소원에서 decor가 이미 acked돼 있으면 두 번째 지급은
      // 일어나지 않는다(기존 "평생 1회" 의미가 방 단위에서 사용자 단위로 더 정확해짐).
      await tx.wishRoomUserState.upsert({
        where: { userId: auth.userId },
        create: { userId: auth.userId, unlockedJson, lastUnlockAckDay: today },
        update: { unlockedJson, lastUnlockAckDay: today },
      });

      // [매핑표 00-C] "꾸미기 열림 보상: ack('decor') 때 🧧50 지급 · 평생 1번"
      if (grantWelcome) {
        await earnLuckPouch(tx, { userId: auth.userId, amount: WR.POUCH.welcome, sourceType: "wishroom_unlock_welcome", sourceId: room.id, memo: "꾸미기 열림 선물" });
        await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "welcome", amount: WR.POUCH.welcome, dateKey: today } });
      }

      // [QA 14건 — #12 신규] 최초 ack일 때만 UNLOCK 알림 — 알림함 "열림" 칩 대응.
      if (!wasAlreadyAcked) {
        await createNotification(tx, {
          userId: auth.userId,
          category: "community",
          title: UNLOCK_NOTI_TITLE[key!] ?? "새로운 기능이 열렸어요",
          body: "소원방에서 새로운 기능을 확인해보세요.",
          deepLink: wrNotificationDeepLink(room.id, "UNLOCK"),
        });
      }

      // [4-B 후속] 열림 ack는 이제 사용자 단위에만 저장하므로 room 로우 자체는 바뀌지
      // 않는다 — buildRoomView()가 내부에서 getUserUnlockState()로 방금 upsert한 최신
      // 값을 다시 조회해 unlocked[]/pendingUnlock을 계산한다.
      const roomView = await buildRoomView(tx, room, auth.userId, nowMs);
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
