// 수호자 보내기(다른 소원방에 대신 기도 보내기) — Flutter WrRepository 신규 대응. [SERVER]
// [S3 신규] app3/visit.jsx Visit3 · flow.js API.visit()/autoVisit() 1:1 포팅.
// POST /wish-rooms/{targetId}/dispatch { guardian, anon?, word?, isReply? }
// 무료(price=0) · 하루 1곳 · 같은 방 주 1번 · 받는 방 visitPolicy에 따라 바로 praying
// 또는 동의 대기(asked). isReply=true면 "받은 마음"에 대한 답례라 정책/테마 제한을 건너뛴다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import {
  buildRoomView,
  validateDispatchOrThrow,
  getGuardianAwayDispatch,
  hasSentDispatchToday,
  hasSentDispatchToRoomWithinWeek,
  getActiveEntrusts,
  computeUnlockView,
  computeEntrustView,
  filterText,
  findCharacter,
  josaIGa,
  WishRoomError,
} from "@/lib/wishroom-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, buildMeView, wrNotificationDeepLink } from "../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const targetDbId = parseWishRoomDbId(id);
  if (targetDbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { guardian?: string; anon?: boolean; word?: string; isReply?: boolean };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }
  const guardian = body.guardian;
  if (!guardian) {
    return NextResponse.json({ success: false, error: "보낼 수호자를 골라주세요.", code: "INVALID" }, { status: 400, headers: CORS_HEADERS });
  }
  if (body.word) filterText(body.word, false);

  try {
    const data = await prisma.$transaction(async (tx) => {
      const targetRoom = await tx.wishRoom.findUnique({ where: { id: targetDbId }, include: { user: { select: { nickname: true } } } });
      if (!targetRoom || targetRoom.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (targetRoom.userId === auth.userId) throw new WishRoomError(403, "SELF", "내 소원방에는 보낼 수 없어요");

      const nowMs = Date.now();
      const isReply = !!body.isReply;

      // [S3] 보내는 사람의 "내 방" 테마 — 같은 분위기 제한 판정용(myRoom 없으면 제한 비교 생략).
      const myRoom = await tx.wishRoom.findFirst({ where: { userId: auth.userId, deletedAt: null }, select: { theme: true } });

      // 그 수호자가 내 entrustNow를 지키고 있는지(GUARDIAN_BUSY) — 내 방의 entrust 조회.
      let guardianGuardsMyRoom = false;
      if (myRoom) {
        const myFullRoom = await tx.wishRoom.findFirst({ where: { userId: auth.userId, deletedAt: null } });
        if (myFullRoom) {
          const myEntrusts = await getActiveEntrusts(tx, myFullRoom.id);
          const myV = computeUnlockView({
            createdAtMs: myFullRoom.createdAt.getTime(),
            devotionCount: myFullRoom.devotionCount,
            unlockedJson: myFullRoom.unlockedJson,
            lastUnlockAckDay: myFullRoom.lastUnlockAckDay,
            nowMs,
          });
          const { entrustNow } = computeEntrustView(myEntrusts, myV.dayN);
          guardianGuardsMyRoom = !!entrustNow && entrustNow.guardian === guardian;
        }
      }

      const [sentToday, sentThisWeek, away] = await Promise.all([
        hasSentDispatchToday(tx, auth.userId, nowMs),
        hasSentDispatchToRoomWithinWeek(tx, auth.userId, targetRoom.id, nowMs),
        getGuardianAwayDispatch(tx, auth.userId, guardian, nowMs),
      ]);
      const guardianAlreadyAway = !!away;

      const { ask } = validateDispatchOrThrow({
        targetPolicy: targetRoom.visitPolicy,
        targetSameThemeOnly: false, // [현재 데이터 범위] 테마 제한 방 개념은 아직 쓰지 않음(확장 대비 파라미터만 유지)
        targetTheme: targetRoom.theme,
        myTheme: myRoom?.theme ?? targetRoom.theme,
        isReply,
        sentToAnyRoomToday: sentToday,
        sentToThisRoomWithinWeek: sentThisWeek,
        guardianGuardsMyRoom,
        guardianAlreadyAway,
      });

      const dispatch = await tx.wishRoomDispatch.create({
        data: {
          senderUserId: auth.userId,
          guardian,
          outfit: targetRoom.theme,
          roomId: targetRoom.id,
          days: 1,
          price: 0,
          startDay: 0, // [S3] 파견은 항상 1일 고정 — 발신자 쪽엔 dayN 좌표계가 따로 없어 0 기준으로 기록(끝남 여부는 status로만 판정)
          endDay: 1,
          status: ask ? "asked" : "praying",
          anon: !!body.anon,
          word: body.word ?? null,
          isReply,
        },
      });

      // [QA 14건 — #12 신규] 대상 방 주인에게 GUARDIAN 알림 — "수호자 보내기"는 지금까지
      // 받는 쪽에 아무 알림도 없었다(전수 grep 확인). 알림함 "수호자" 칩 대응. ask=true(동의
      // 대기)와 false(바로 기도 시작)는 문구를 구분한다 — josaIGa()는 korean_josa.dart와
      // 동일한 유니코드 판정이라 어떤 수호자 이름이 와도 "하린이/월하가"처럼 정확하다.
      const guardianName = findCharacter(guardian)?.name ?? guardian;
      await createNotification(tx, {
        userId: targetRoom.userId,
        category: "community",
        title: ask ? "수호자가 기도를 청했어요" : "수호자가 찾아왔어요",
        body: ask
          ? `${guardianName}${josaIGa(guardianName)} 당신의 소원방에 함께 기도하길 청했어요.`
          : `${guardianName}${josaIGa(guardianName)} 찾아와 소원방을 함께 지켜주고 있어요.`,
        deepLink: wrNotificationDeepLink(targetRoom.id, "GUARDIAN"),
      });

      const roomView = await buildRoomView(tx, targetRoom, auth.userId, nowMs);
      const me = await buildMeView(tx, auth.userId, nowMs);
      return { room: roomView, me, ask, dispatchId: `wrd_${dispatch.id}` };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
