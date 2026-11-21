// 타임캡슐 결과 선택 — Flutter WrRepository.outcome() 대응.
// [원본] app/api.js C2 · POST /wish-rooms/{id}/outcome { outcome, text?, sealUntil?, note? }.
// FULFILLED: 완료 처리(idempotent — 이미 ACHIEVED면 그대로 반환). ONGOING: 진행중 유지.
// REWISH: 같은 방에서 새 문구·새 봉인일로 다시 봉인(capsule=LOCKED, outcome 리셋).
// [4-B 신규 — CHECKLIST.md 대표님 판정] RELEASED(放·내려놓기): app3/extras.js
// Fulfill3 "마음을 내려놓을게요" 1:1. FULFILLED와 달리 완료 알림·wishStatus=ACHIEVED
// 전환 없이 그대로 보관함(ARCHIVED)으로 보낸다 — 아래 complete/seal 플로우에서
// capsule_screen.dart·vault_screen.dart가 outcome=RELEASED 여부로 成/放 도장을
// 가른다. note(한 줄, 최대 40자 — app3 원본은 60자지만 대표님 지시로 40자 적용)는
// FULFILLED·RELEASED 양쪽 모두에서 선택적으로 받는다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, checkSealDate, filterText, WishRoomError } from "@/lib/wishroom-engine";
import { createNotification } from "@/lib/notification-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId, wrNotificationDeepLink } from "../../../_shared";

export const dynamic = "force-dynamic";

const VALID_OUTCOMES = ["FULFILLED", "ONGOING", "REWISH", "RELEASED"];
const NOTE_MAX_LEN = 40; // [4-B] 대표님 지시 — app3 extras.js 원본(60자)과 다름, CHECKLIST.md 기록.

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { outcome?: string; text?: string; sealUntil?: string; force?: boolean; note?: string };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }

  try {
    const view = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "방 주인만 고를 수 있어요");
      if (room.capsule !== "OPENED") throw new WishRoomError(409, "NOT_OPENED", "먼저 소원을 열어주세요");
      if (!body.outcome || !VALID_OUTCOMES.includes(body.outcome)) {
        throw new WishRoomError(400, "INVALID", "어떻게 되었는지 골라주세요");
      }

      // 중복 클릭·재전송 → idempotent (이미 ACHIEVED면 그대로 반환)
      if (body.outcome === "FULFILLED" && room.wishStatus === "ACHIEVED") {
        return buildRoomView(tx, room, auth.userId);
      }
      // [4-B 신규] RELEASED도 동일하게 idempotent — 이미 RELEASED로 끝난 방에
      // 재전송이 와도 상태를 다시 바꾸지 않고 그대로 반환한다.
      if (body.outcome === "RELEASED" && room.outcome === "RELEASED") {
        return buildRoomView(tx, room, auth.userId);
      }

      // [4-B 신규] 한 줄 메모 — app3/extras.js Fulfill3 note와 동일하게 FULFILLED·
      // RELEASED 양쪽에서 선택 입력. 대표님 지시대로 최대 40자(원본 60자와 다름).
      const note = typeof body.note === "string" ? body.note.trim().slice(0, NOTE_MAX_LEN) : undefined;

      const data: {
        wishStatus?: string;
        status?: string;
        completedAt?: Date;
        outcome: string | null;
        text?: string;
        sealUntil?: string;
        capsule?: string;
        unsealNotified?: boolean;
        note?: string;
      } = { outcome: body.outcome };

      if (note !== undefined && (body.outcome === "FULFILLED" || body.outcome === "RELEASED")) {
        data.note = note;
      }

      if (body.outcome === "FULFILLED") {
        const nowDate = new Date();
        data.wishStatus = "ACHIEVED";
        data.status = "COMPLETED";
        data.completedAt = nowDate;
        await createNotification(tx, {
          userId: auth.userId,
          category: "community",
          title: "소중한 소원이 이루어졌어요.",
          body: "소중한 소원이 이루어졌어요.",
          deepLink: wrNotificationDeepLink(dbId, "COMPLETE"),
        });
      }
      if (body.outcome === "ONGOING") {
        data.wishStatus = "IN_PROGRESS";
      }
      if (body.outcome === "REWISH") {
        if (body.text) {
          filterText(body.text, !!body.force);
          data.text = body.text.trim().slice(0, 100);
        }
        data.sealUntil = checkSealDate(body.sealUntil);
        data.capsule = "LOCKED";
        data.unsealNotified = false;
        data.outcome = null;
      }
      // [4-B 신규] RELEASED(放·내려놓기) — app3 flow.js release() 1:1: FULFILLED와
      // 달리 wishStatus/status는 바꾸지 않고(완료 알림도 없음) 바로 COMPLETED로
      // 넘겨 뒤이은 seal 호출(기존 "成 소원방 봉인하기" 버튼 재사용)로 ARCHIVED까지
      // 가게 한다 — 앱 쪽 흐름(outcome → complete 생략 → seal)과 맞추기 위해
      // completedAt/status를 FULFILLED와 동일하게 채운다(알림만 보내지 않음).
      if (body.outcome === "RELEASED") {
        data.status = "COMPLETED";
        data.completedAt = new Date();
      }

      const updated = await tx.wishRoom.update({
        where: { id: dbId },
        data,
        include: { user: { select: { nickname: true } } },
      });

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
