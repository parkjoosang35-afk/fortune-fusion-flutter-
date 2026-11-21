// 완료 선언 / 취소(7일 이내) — Flutter WrRepository.complete() 대응.
// [원본] app/api.js 10 · POST /wish-rooms/{id}/complete { cancel?, outcome?, note? }.
// [4-B 신규 — CHECKLIST.md 대표님 판정] "⋯ → 소원 마무리 시트"(기준 원본:
// app3/extras.js Fulfill3)에서 고른 成(FULFILLED)/放(RELEASED)을 여기서 받는다.
// outcome 생략 시 기존 호환을 위해 FULFILLED로 간주(회귀 방지). RELEASED는
// FULFILLED와 달리 (1) "소중한 소원이 이루어졌어요" 축하 알림을 보내지 않고
// (2) wishStatus를 ACHIEVED로 바꾸지 않는다(放은 "이루어짐"이 아니므로 —
// review/route.ts의 "이루어진 소원에만 후기를 남길 수 있어요" 가드, explore_screen.dart
// canWrite가 자동으로 放 방에는 후기 CTA를 띄우지 않게 된다). note(한 줄, 최대
// 40자 — app3 원본은 60자지만 대표님 지시로 40자)는 두 outcome 모두에서 선택 입력.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, WishRoomError } from "@/lib/wishroom-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, wrNotificationDeepLink } from "../../../_shared";

export const dynamic = "force-dynamic";
const DAY_MS = 86400000;
const COMPLETE_OUTCOMES = ["FULFILLED", "RELEASED"];
const NOTE_MAX_LEN = 40; // [4-B] 대표님 지시 — app3 extras.js 원본(60자)과 다름, CHECKLIST.md 기록.

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { cancel?: boolean; outcome?: string; note?: string };
  try {
    body = await request.json().catch(() => ({}));
  } catch {
    body = {};
  }

  try {
    const view = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "방 주인만 선언할 수 있어요");

      if (body.cancel) {
        if (room.status !== "COMPLETED") throw new WishRoomError(409, "INVALID_STATE", "완료 상태가 아니에요");
        if (!room.completedAt || Date.now() > room.completedAt.getTime() + 7 * DAY_MS) {
          throw new WishRoomError(409, "CANCEL_EXPIRED", "완료 후 7일이 지나 취소할 수 없어요");
        }
        if (room.reviewRewardGranted) throw new WishRoomError(409, "REVIEWED", "후기를 남긴 소원은 되돌릴 수 없어요");

        const newStatus = room.devotionCount + room.supportCount > 0 ? "GROWING" : "ACTIVE";
        const updated = await tx.wishRoom.update({
          where: { id: dbId },
          // [4-B] 되돌리기 시 outcome/note도 함께 지워 "아직 마무리 전" 상태로 완전히 복귀시킨다.
          data: { status: newStatus, completedAt: null, wishStatus: "IN_PROGRESS", outcome: null, note: null },
          include: { user: { select: { nickname: true } } },
        });
        return buildRoomView(tx, updated, auth.userId);
      }

      if (!["ACTIVE", "GROWING"].includes(room.status)) throw new WishRoomError(409, "INVALID_STATE", "이미 완료된 소원이에요");

      // [4-B] outcome 생략 시 기존 호환을 위해 FULFILLED(成)로 간주 — 기존 호출부
      // (main_room_screen.dart `_CareSheet`)가 아직 outcome 없이 보내는 동안의 회귀 방지.
      const outcome = body.outcome && COMPLETE_OUTCOMES.includes(body.outcome) ? body.outcome : "FULFILLED";
      const note = typeof body.note === "string" ? body.note.trim().slice(0, NOTE_MAX_LEN) || null : null;
      const nowDate = new Date();
      const updated = await tx.wishRoom.update({
        where: { id: dbId },
        // [4-B] RELEASED(放)는 "이루어짐"이 아니므로 wishStatus는 IN_PROGRESS로 유지한다
        // (review/route.ts NOT_ACHIEVED 가드·explore_screen.dart canWrite가 자동으로
        // 후기 작성 CTA를 숨기게 됨 — 별도 분기 추가 없이 기존 가드가 그대로 작동).
        data: {
          status: "COMPLETED",
          completedAt: nowDate,
          wishStatus: outcome === "FULFILLED" ? "ACHIEVED" : "IN_PROGRESS",
          outcome,
          note,
        },
        include: { user: { select: { nickname: true } } },
      });

      if (outcome === "FULFILLED") {
        await createNotification(tx, {
          userId: auth.userId,
          category: "community",
          title: "소중한 소원이 이루어졌어요.",
          body: "소중한 소원이 이루어졌어요.",
          deepLink: wrNotificationDeepLink(dbId, "COMPLETE"),
        });
      }

      return buildRoomView(tx, updated, auth.userId);
    });

    return NextResponse.json({ success: true, data: view }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
