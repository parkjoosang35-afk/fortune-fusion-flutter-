// 의상 구매 — Flutter WrRepository.buyOutfit() 대응. [SERVER] 가격/보유 검증.
// [원본] app/api.js T3 · POST /outfits/purchase { char, theme, idempotencyKey? }.
//
// [S5 경제 — 동일 결제 중복 처리 방지] items/[id]/purchase/route.ts 주석과 동일 이유
// (이미 @@unique([userId,charCode,theme])로 이중 지급은 막혀 있으나, 재전송 시 에러
// 대신 최초 성공 결과를 그대로 반환하기 위해 멱등키도 확인한다). theme==="free"이거나
// 이미 보유 중이면 애초에 결제가 발생하지 않으므로(아래 조기 반환) 그 경로는 멱등키를
// 저장하지 않는다 — 결제가 실제로 일어난 건만 키로 추적한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { getOwnedCharacterIds, getOwnedOutfits, isAlwaysOwnedCharacter, WishRoomError, WR, namedOutfitFor } from "@/lib/wishroom-engine";
import { spendLuckPouch } from "@/lib/luck-pouch-engine";
import { requireUser, unauthorizedResponse, wishroomOptionsResponse, CORS_HEADERS, toErrorResponse, buildMeView } from "../../_shared";

export const dynamic = "force-dynamic";

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: { char?: string; theme?: string; outfitId?: string; idempotencyKey?: string };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ success: false, error: "요청 본문이 올바르지 않습니다.", code: "BAD_REQUEST" }, { status: 400, headers: CORS_HEADERS });
  }
  const idempotencyKey = body.idempotencyKey || null;

  try {
    if (idempotencyKey) {
      const replay = await prisma.wishRoomOutfitOwned.findUnique({ where: { idempotencyKey } });
      if (replay) {
        const me = await buildMeView(prisma, auth.userId);
        return NextResponse.json({ success: true, idempotent: true, data: { me } }, { status: 201, headers: CORS_HEADERS });
      }
    }

    const data = await prisma.$transaction(async (tx) => {
      const char = body.char ?? "";
      const named = body.outfitId ? namedOutfitFor(char, body.outfitId) : null;
      if (body.outfitId && !named) throw new WishRoomError(403, 'INCOMPATIBLE', '하린·준 전용 의상이에요');
      const theme = named?.id ?? body.theme ?? "";
      const price = named?.price ?? WR.OUTFIT_PRICE[theme];
      if (price == null) throw new WishRoomError(400, "INVALID", "없는 의상이에요");

      // [캐릭터 보유 확인] F00/M00 등 price===0인 "항상 보유" 캐릭터는 구매 기록 없이도 보유로 취급한다.
      const charDef = WR.CHARACTERS.find((c) => c.id === char);
      let hasChar = !!charDef && isAlwaysOwnedCharacter(charDef);
      if (!hasChar) {
        const ownedChars = await getOwnedCharacterIds(tx, auth.userId);
        hasChar = ownedChars.has(char);
      }
      if (!hasChar) throw new WishRoomError(403, "NO_CHAR", "먼저 캐릭터와 함께해야 해요");

      const hasArt = !!named || !!(WR.OUTFIT_ART[char] && WR.OUTFIT_ART[char][theme]);
      if (!hasArt && theme !== "free") throw new WishRoomError(409, "NOT_READY", "이 의상은 아직 준비 중이에요");

      const ownedOutfits = await getOwnedOutfits(tx, auth.userId);
      const key = `${char}:${theme}`;
      if (theme === "free" || ownedOutfits.includes(key)) return { me: await buildMeView(tx, auth.userId) };

      const themeDef = WR.THEMES.find((t) => t.id === theme);
      const spendResult = await spendLuckPouch(tx, {
        userId: auth.userId,
        amount: price,
        sourceType: "wishroom_outfit_purchase",
        memo: `의상 · ${named?.name ?? themeDef?.label ?? theme} (${char})`,
      });
      if (!spendResult.ok) throw new WishRoomError(402, "INSUFFICIENT", "복주머니가 부족해요", { need: price, have: spendResult.balanceAfter ?? 0 });

      await tx.wishRoomOutfitOwned.create({ data: { userId: auth.userId, charCode: char, theme, purchasePrice: price, idempotencyKey } });

      const me = await buildMeView(tx, auth.userId);
      return { me };
    });

    return NextResponse.json({ success: true, data }, { status: 201, headers: CORS_HEADERS });
  } catch (e) {
    if ((e as { code?: string }).code === "P2002") {
      return NextResponse.json({ success: false, error: "이미 처리된 요청이에요. 잠시 후 화면을 새로고침해 주세요", code: "ALREADY_PROCESSED" }, { status: 409, headers: CORS_HEADERS });
    }
    return toErrorResponse(e);
  }
}

export async function OPTIONS() {
  return wishroomOptionsResponse();
}
