// 소원방 생성 — Flutter WrRepository.createRoom() 대응.
// [원본] app/api.js 라우트 1 · POST /wish-rooms.
// 진행 중인(ARCHIVED가 아닌) 소원방이 이미 있으면 409 ROOM_EXISTS.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { WR, WishRoomError, buildRoomView, checkSealDate, filterText, serializeEquip, getOwnedCharacterIds, type EquipShape } from "@/lib/wishroom-engine";
import { getOrCreateUserState, requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse } from "../_shared";

export const dynamic = "force-dynamic";

const DEFAULT_EQUIP: EquipShape = { CANDLE: "c_basic", FLOWER: "f_none", BACKGROUND: "b_night", SPECIAL: "s_none", DECORATION: [], SEAL: [], THEME: [] };

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: {
    text?: string;
    char?: string;
    sealUntil?: string | null;
    visibility?: "PUBLIC" | "LINK" | "PRIVATE";
    theme?: string;
    wishColor?: string;
    paper?: string;
    force?: boolean;
    draft?: boolean;
  };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }

  try {
    const view = await prisma.$transaction(async (tx) => {
      const existing = await tx.wishRoom.findFirst({
        where: { userId: auth.userId, status: { not: "ARCHIVED" }, deletedAt: null },
      });
      if (existing) {
        throw new WishRoomError(409, "ROOM_EXISTS", "진행 중인 소원방이 있어요");
      }

      const text = (body.text ?? "").trim();
      if (text.length > 100) {
        throw new WishRoomError(400, "TOO_LONG", "100자 이내로 적어주세요");
      }
      filterText(text, !!body.force); // 비어있음/욕설/개인정보 의심 시 WishRoomError throw

      // [S1 재구축 — 소원 작성 간소화 2026-11] 봉인일(sealUntil)은 항상 선택
      // 사항이다. draft 플래그와 무관하게, 클라이언트가 값을 보냈을 때만
      // 형식/범위를 검증(checkSealDate)하고, 보내지 않으면 그냥 null로
      // 저장한다(이전엔 draft가 아니면 무조건 SEAL_DATE_REQUIRED로 막았음).
      const isDraft = !!body.draft;
      const sealUntil = body.sealUntil ? checkSealDate(body.sealUntil) : null;

      const state = await getOrCreateUserState(tx, auth.userId);
      // [보안 수정 2026-10-19 — 전수검수 fix/wishroom-server-audit f655c6f+bbbe549
      // 반영] 방 생성 시 캐릭터 소유를 검증하지 않아 미보유 유료 캐릭터 코드로도
      // 방을 만들 수 있었다(PATCH /me/character는 NOT_OWNED 검사를 하는데 생성
      // 경로만 빠져 있었다 — 동일 기준을 적용). 미지정 시는 기존대로 대표 캐릭터
      // 기본값을 쓰되, 지정값이 미보유면 403으로 거부한다.
      const wantedChar = body.char || state.repCharCode;
      if (body.char && !(await getOwnedCharacterIds(tx, auth.userId)).has(body.char)) {
        throw new WishRoomError(403, "NOT_OWNED", "아직 함께하지 않는 캐릭터예요");
      }
      const theme = WR.THEMES.some((t) => t.id === body.theme) ? (body.theme as string) : "free";

      const room = await tx.wishRoom.create({
        data: {
          userId: auth.userId,
          charCode: wantedChar,
          text,
          theme,
          wishColor: body.wishColor || "hope",
          paper: body.paper || "hanji",
          // [S1 재구축 — 소원 작성 간소화 2026-11] 기본 공개범위는 "나만 보기"
          // (PRIVATE)다. 작성 화면에서 공개범위 선택 UI를 지웠으므로, 사용자가
          // 나중에 ⋯ 「함께 빌어달라고 하기」에서 직접 바꾸기 전까지는 PRIVATE으로 생성된다.
          visibility: body.visibility || "PRIVATE",
          status: isDraft ? "DRAFT" : "ACTIVE",
          equipJson: serializeEquip(DEFAULT_EQUIP),
          sealUntil,
          capsule: sealUntil ? "LOCKED" : null,
          points: 0,
          level: 1,
        },
        include: { user: { select: { nickname: true } } },
      });

      return buildRoomView(tx, room, auth.userId);
    });

    return NextResponse.json({ success: true, data: view }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
