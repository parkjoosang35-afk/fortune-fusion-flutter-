// [귀인지도 Google Play Billing 실연동 — 2026-11-26] 공개(비인증) 복주머니
// 일회성 충전상품 카탈로그 API. 지금까지 Flutter 앱 코드
// (pouch_pay_catalog.dart)에 하드코딩되어 있던 상품 6종을 관리자가 직접
// 관리할 수 있도록 pouch_products 테이블에서 조회해 내려준다. src/app/api/
// public/subscription/plans/route.ts와 동일한 패턴(조회 전용, CORS 전체
// 허용, deletedAt/isActive 필터)을 그대로 따른다.
import { NextResponse } from "next/server";
import { prisma } from "@/lib/db";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function GET() {
  try {
    const products = await prisma.pouchProduct.findMany({
      where: { isActive: true, deletedAt: null },
      orderBy: { sortOrder: "asc" },
    });
    const data = products.map((p) => ({
      id: p.clientId,
      name: p.name,
      base: p.baseAmount,
      bonus: p.bonusAmount,
      price: p.priceKrw,
      tag: p.tag,
      // [Google Play Billing 실연동] 앱이 실제 결제창을 띄울 때 사용하는
      // Play Console "일회성 제품" 상품ID. null이면 아직 미등록(정책준비중)
      // 상태 — 앱은 이 경우 해당 상품의 결제 버튼을 비활성화해야 한다.
      googlePlayProductId: p.googlePlayProductId,
    }));
    return NextResponse.json({ success: true, data }, { headers: CORS_HEADERS });
  } catch (e) {
    console.error("[GET /api/public/pouch/products] 실패:", e);
    return NextResponse.json(
      { success: false, error: "복주머니 충전상품을 불러오지 못했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}
