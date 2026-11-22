// 소원 · 목표 고쳐 쓰기 — Flutter WrRepository.editWish() 대응. [SERVER]
// [S6 — CHECKLIST.md "소원 수정 제한", 대표님 S6 우선순위 1차 판정] app3/extras.js
// WishEdit3 · flow.js editWish(t)/rewish(t)/setGoal(g) 1:1 포팅.
//
// 기존 PATCH /wish-rooms/{id}(route.ts)의 text 수정은 "작성 중(DRAFT)"일 때만
// 자유롭게 허용하는 전혀 다른 용도(아직 확정 전 임시저장 고치기)라 그대로 둔다.
// 이 라우트는 "확정되어 진행 중인 소원"을 제한적으로 고치는 v5 신규 기능이다 —
// 두 라우트는 서로 배타적 상태(DRAFT vs 그 외)에서만 동작해 충돌하지 않는다.
//
// body: { mode: 'edit'|'rewish'|'goal', text?: string, goalDays?: number|null, force?: boolean }
//   edit   : 문구만 다듬기 — 하루 3번까지(KST 날짜 리셋, devotionsToday와 동일 패턴).
//            날짜·기도 횟수·dayN/prayedN/연속기록은 전혀 건드리지 않는다.
//   rewish : 완전히 다른 소원으로 교체 — 방 생성일(dayN) 기준 처음 3일 안에만,
//            평생(이 방의 라이프사이클 동안) 단 1번만 허용(rewished 플래그).
//            이 역시 dayN/prayedN/연속기록은 유지된다(flow.js rewish() 1:1 — 완료/
//            내려놓기와 달리 "같은 방에서 소원만 바꿔 담기"이기 때문).
//   goal   : 기도 목표(21/49/100일) 설정 — 횟수 제한 없음. 0 또는 null → 목표 없음
//            (app3 F1 GoalSheet3의 "정하지 않을래요"와 동치, flow.js view().goal은
//            falsy 체크만 하므로 0과 null을 같은 의미로 취급해도 안전하다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { buildRoomView, computeUnlockView, filterText, kstDate, WishRoomError } from "@/lib/wishroom-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, parseWishRoomDbId } from "../../../_shared";

export const dynamic = "force-dynamic";

const EDIT_MAX_PER_DAY = 3; // app3/flow.js editWish() — L.edit >= 3 → EDIT_LIMIT
const REWISH_MAX_DAY_N = 3; // app3/flow.js rewish() — v.dayN > 3 → LOCKED
const WISH_MAX_LEN = 100; // [기존 관례] createRoom/outcome REWISH와 동일 상한(원본 textarea는 60자지만, 서버 저장 한도는 기존 라우트들과 통일한다).
const VALID_MODES = ["edit", "rewish", "goal"];
const VALID_GOALS = [21, 49, 100]; // 0/null = 목표 없음(아래서 별도 처리)

export async function POST(request: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const dbId = parseWishRoomDbId(id);
  if (dbId === null) {
    return NextResponse.json({ success: false, error: "방 id가 올바르지 않습니다.", code: "INVALID_ID" }, { status: 400, headers: CORS_HEADERS });
  }
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { mode?: string; text?: string; goalDays?: number | null; force?: boolean };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }

  try {
    const view = await prisma.$transaction(async (tx) => {
      const room = await tx.wishRoom.findUnique({ where: { id: dbId }, include: { user: { select: { nickname: true } } } });
      if (!room || room.deletedAt != null) throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
      if (room.userId !== auth.userId) throw new WishRoomError(403, "NOT_OWNER", "방 주인만 고칠 수 있어요");
      // [상태 머신 §6] 작성 중(DRAFT)은 기존 PATCH .../route.ts가 자유롭게 처리하고,
      // 끝난 방(COMPLETED/SEALED/ARCHIVED)은 더 이상 고칠 대상이 아니다(새 소원으로
      // 다시 시작해야 함 — menuinfo.js note "전혀 다른 소원이 되었다면 이 소원을
      // 마무리하고 새로 담는 걸 권해요"와 동일 원칙).
      if (room.status === "DRAFT") {
        throw new WishRoomError(409, "USE_DRAFT_EDIT", "작성 중인 소원은 작성 화면에서 바로 고칠 수 있어요");
      }
      if (["COMPLETED", "SEALED", "ARCHIVED"].includes(room.status)) {
        throw new WishRoomError(409, "LOCKED", "끝난 소원은 고칠 수 없어요 · 새 소원을 담아 주세요");
      }

      if (!body.mode || !VALID_MODES.includes(body.mode)) {
        throw new WishRoomError(400, "INVALID", "무엇을 고칠지 골라주세요");
      }

      const nowMs = Date.now();
      const today = kstDate(nowMs);

      const data: { text?: string; wishEditsToday?: number; wishEditsResetDate?: string; rewished?: boolean; goalDays?: number | null } = {};

      if (body.mode === "goal") {
        // [F1 GoalSheet3 1:1] 21/49/100 중 하나 또는 0/null(목표 없음). 횟수 제한 없음.
        if (body.goalDays == null || body.goalDays === 0) {
          data.goalDays = null;
        } else if (VALID_GOALS.includes(body.goalDays)) {
          data.goalDays = body.goalDays;
        } else {
          throw new WishRoomError(400, "INVALID", "21 · 49 · 100일 중에서 골라주세요");
        }
      } else {
        // edit · rewish 공통 — 새 소원 문구 검증(비어있음/욕설/개인정보 의심).
        const text = (body.text ?? "").trim();
        if (!text) throw new WishRoomError(400, "EMPTY", "소원을 적어 주세요");
        if (text.length > WISH_MAX_LEN) throw new WishRoomError(400, "TOO_LONG", `${WISH_MAX_LEN}자 이내로 적어주세요`);
        filterText(text, !!body.force); // FILTERED/PII_WARNING/CRISIS 시 throw

        if (body.mode === "edit") {
          // [flow.js editWish() 1:1] 하루 3번까지 — devotionsToday와 동일한 KST
          // 날짜별 리셋 패턴(날짜가 바뀌면 리셋된 것으로 간주, 별도 배치job 불필요).
          const editsToday = room.wishEditsResetDate === today ? room.wishEditsToday : 0;
          if (editsToday >= EDIT_MAX_PER_DAY) {
            throw new WishRoomError(429, "EDIT_LIMIT", "오늘은 3번 모두 고쳤어요 · 내일 다시 고칠 수 있어요");
          }
          data.text = text;
          data.wishEditsToday = editsToday + 1;
          data.wishEditsResetDate = today;
        } else {
          // mode === 'rewish' — [flow.js rewish() 1:1] dayN<=3 AND 평생 1번만.
          if (room.rewished) {
            throw new WishRoomError(409, "USED", "다른 소원으로 바꾸기는 한 번만 할 수 있어요");
          }
          const unlockView = computeUnlockView({
            createdAtMs: room.createdAt.getTime(),
            devotionCount: room.devotionCount,
            unlockedJson: room.unlockedJson,
            lastUnlockAckDay: room.lastUnlockAckDay,
            nowMs,
          });
          if (unlockView.dayN > REWISH_MAX_DAY_N) {
            throw new WishRoomError(409, "LOCKED", "처음 3일이 지나 다른 소원으로 바꿀 수 없어요");
          }
          data.text = text;
          data.rewished = true;
        }
      }

      const updated = await tx.wishRoom.update({
        where: { id: dbId },
        data,
        include: { user: { select: { nickname: true } } },
      });

      return buildRoomView(tx, updated, auth.userId, nowMs);
    });

    return NextResponse.json({ success: true, data: view }, { headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
