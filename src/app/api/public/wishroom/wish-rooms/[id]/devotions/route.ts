// 기도(구 "정성 들이기") — Flutter WrRepository.devote() 대응. [SERVER]
// [v5 S1 전면 재작성] CHECKLIST.md v5 S1 · app3/flow.js pray(heldMs) 1:1 포팅.
// ⚠️ 구 규칙(하루 10회·30초 쿨타임·10회째 +20 보너스) 폐기 →
//    신규 규칙: 하루 1회 · 3초 hold(holdMs>=holdMinMs 미만이면 HOLD_SHORT) ·
//    이미 오늘 기도했으면 ALREADY_TODAY · 레벨=기도한 날 수(devotionCount) ·
//    7일 연속 기도 시 +20(+fx.pouch) 복주머니 보너스(구 devo10 보너스 대체).
// [필드명 유지 원칙] 응답 필드 dailyLimit/devotionsRemaining/cooldownUntil은 이름을
// 그대로 쓰되 의미가 바뀌었다 — roomView()(wishroom-engine.ts) 참고.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, calcPoints, effectsOf, kstDate, levelOf, parseEquip, WishRoomError, WR, computeUnlockView } from "@/lib/wishroom-engine";
import { earnLuckPouch } from "@/lib/luck-pouch-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, wrNotificationDeepLink, buildMeView } from "../../../_shared";

export const dynamic = "force-dynamic";

const DAY_MS = 86400000;

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  // [v5 S1 신규] body에서 heldMs(버튼을 누르고 있던 ms)를 읽는다 — 구버전엔 이 파싱
  // 자체가 없었다(HOLD_SHORT 검증 불가 버그). body가 없거나 파싱 실패하면 null로
  // 둔다(= 검증 생략, 레거시 클라이언트 호환 — app3/flow.js도 heldMs!=null일 때만 체크).
  let heldMs: number | null = null;
  try {
    const body = await request.json();
    if (typeof body?.heldMs === "number") heldMs = body.heldMs;
  } catch {
    // body 없음 — 무시
  }

  try {
    const data = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "방 주인만 기도를 올릴 수 있어요");
      if (!["ACTIVE", "GROWING"].includes(room.status)) throw new WishRoomError(409, "INVALID_STATE", "지금은 기도를 올릴 수 없어요");

      const nowMs = Date.now();
      const today = kstDate(nowMs);
      const yesterday = kstDate(nowMs - DAY_MS);
      const alreadyToday = room.devotionsResetDate === today && room.devotionsToday >= 1;

      // [app3/flow.js pray() 1:1] ① ALREADY_TODAY ② HOLD_SHORT(holdMinMs=2900) 순서로 검증.
      if (alreadyToday) {
        throw new WishRoomError(429, "ALREADY_TODAY", "오늘의 기도는 이미 올렸어요");
      }
      if (heldMs != null && heldMs < WR.DEVOTION_RULE.holdMinMs) {
        throw new WishRoomError(400, "HOLD_SHORT", "조금만 더 머물러 주세요");
      }

      // [app3/flow.js] v0 = view() (기도 올리기 "전" 시점의 dayN) — pouchOn 판정은 증가 전
      // dayN 기준이어야 한다(오늘 기도로 인한 devotionCount 증가가 dayN 계산엔 영향 없지만,
      // 원본과 동일한 시점 기준을 지키기 위해 명시적으로 "이전" 값으로 계산한다).
      const v0 = computeUnlockView({
        createdAtMs: room.createdAt.getTime(),
        devotionCount: room.devotionCount,
        unlockedJson: room.unlockedJson,
        lastUnlockAckDay: room.lastUnlockAckDay,
        nowMs,
      });
      const pouchOn = v0.dayN >= WR.UNLOCK.decor; // [매핑표 00-A ⑤] "꾸미기 열리기 전엔 복주머니도 없음"과 동일 조건

      const prevLevel = room.level;
      const equip = parseEquip(room.equipJson);
      const fx = effectsOf(equip, room.wishColor);

      // [v5 S1] 하루 1회 플래그 — devotionsToday는 이제 "오늘 기도했는지(0/1)" 의미로만 쓰인다.
      const newDevoToday = 1;
      // [v5 S1] 레벨 = 기도한 날 수(devotionCount, 하루 최대 +1). bonusPts/supportCount/
      // pouchReceived는 calcPoints()에서 더 이상 쓰이지 않지만 시그니처 호환을 위해 그대로 넘긴다.
      const newDevotionCount = room.devotionCount + 1;
      const newPoints = calcPoints({ devotionCount: newDevotionCount, supportCount: room.supportCount, pouchReceived: room.pouchReceived, bonusPts: room.bonusPts });
      const newLevel = levelOf(newPoints);
      const newStatus = room.status === "ACTIVE" ? "GROWING" : room.status;

      // [v5 S1 신규 — app3/flow.js guardedDays() 간이 포팅] 연속 기도일수(prayerStreak).
      // 대리기도(entrust)는 S4(함께) 단계에서 다루므로, 지금은 "어제도 기도했으면 +1,
      // 아니면 1로 리셋"만 반영한다(대리기도 보정은 추후 S4에서 guardedDays 합류 예정).
      const prayedYesterday = room.lastDevotionAt != null && kstDate(room.lastDevotionAt.getTime()) === yesterday;
      const newStreak = prayedYesterday ? room.prayerStreak + 1 : 1;

      const updated = await tx.wishRoom.update({
        where: { id: room.id },
        data: {
          devotionsToday: newDevoToday,
          devotionsResetDate: today,
          devotionCount: newDevotionCount,
          lastDevotionAt: new Date(nowMs),
          lastActiveAt: new Date(nowMs),
          points: newPoints,
          level: newLevel,
          status: newStatus,
          prayerStreak: newStreak,
        },
        include: { user: { select: { nickname: true } } },
      });

      // [v5 S1] 복주머니 적립 — app3/flow.js pray() 233-234줄 1:1:
      //   ① 오늘의 기도(+pouch.pray=5, pouchOn일 때만 — 꾸미기 열리기 전엔 적립 없음)
      //   ② 7일 연속이면 +pouch.streak7(=20, +fx.pouch 아이템 보정) 추가 지급.
      // earnLog(소스별 dateKey unique 아님 — 같은 날 중복 방지는 "하루 1회 기도"
      // 제한 자체가 보장하므로 devo10처럼 별도 already-check가 필요 없다.
      // [v5 S2 — 대표 판정 "보상 숫자 확인"] 통합 카드가 그날 기도로 실제 적립된
      // 복주머니 "합계"를 보여줘야 하므로, 기본 지급(pray=5)과 7일 보너스(streak7=20)를
      // 더한 pouchEarned를 별도로 응답에 싣는다. bonus는 "스트릭 보너스만" 값으로
      // 기존 호환을 위해 그대로 둔다(7일째가 아니면 0).
      let bonus = 0;
      let pouchEarned = 0;
      if (pouchOn) {
        const prayReward = WR.POUCH.pray;
        pouchEarned += prayReward;
        await earnLuckPouch(tx, { userId: auth.userId, amount: prayReward, sourceType: "wishroom_pray", sourceId: room.id, memo: "오늘의 기도" });
        await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "pray", amount: prayReward, dateKey: today } });

        if (newStreak >= WR.DEVOTION_RULE.streakAt) {
          bonus = WR.DEVOTION_RULE.streakBonus + fx.pouch;
          pouchEarned += bonus;
          await earnLuckPouch(tx, {
            userId: auth.userId,
            amount: bonus,
            sourceType: "wishroom_devotion_bonus",
            sourceId: room.id,
            memo: `7일 연속 기도 보너스${fx.pouch ? ` (+${fx.pouch} 기운)` : ""}`,
          });
          await tx.wishRoomEarnLog.create({ data: { userId: auth.userId, source: "streak7", amount: bonus, dateKey: today } });
        }
      }

      const leveledUp = newLevel > prevLevel;
      if (leveledUp) {
        await createNotification(tx, {
          userId: auth.userId,
          category: "community",
          title: "소원방 성장",
          body: `소원방이 Lv.${newLevel} 로 성장했어요.`,
          deepLink: wrNotificationDeepLink(room.id, "GROWTH"),
        });
      }

      const roomView = await buildRoomView(tx, updated, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);

      return {
        room: roomView,
        prevLevel,
        leveledUp,
        bonus,
        // [v5 S2] 이번 기도로 실제 적립된 복주머니 합계(기본 pray=5 + 7일째면 streak7=20).
        // pouchOn(꾸미기 아직 안 열림)이면 0. 카드 표시는 이 값을 써야 "+5" 또는 "+25"가
        // 정확히 보인다(예전 bonus만 쓰면 평소엔 0, 7일째는 20만 보여 기본 지급이 누락됨).
        pouchEarned,
        // [v5 S1] gain.bonus(아이템 기운 devo% 보너스)는 레벨 계산에서 빠졌지만, 연출(0.7s
        // 아이템 기운 pill)용으로는 여전히 fx.devo를 그대로 내려준다 — 화면 연출 그대로 유지.
        gain: { base: 1, bonus: Number((fx.devo / 100).toFixed(2)), fx: fx.src },
        me,
      };
    });

    return NextResponse.json({ success: true, data }, { status: 202, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
