// [귀인지도 Google Play Billing 실연동 — 2026-11-26] 복주머니 충전상품(PouchProduct)
// 일회성(consumable) 구매를 Flutter 클라이언트가 Google Play에서 성공시킨 뒤,
// 그 purchaseToken을 서버가 Google Play Developer API로 직접 검증하고 나서야
// 비로소 복주머니(Wallet/POINT)를 지급하는 "진짜 결제 확정" 엔드포인트.
//
// [왜 클라이언트 신고만으로 지급하면 안 되는가] subscription/subscribe/route.ts의
// 과거 더미 결제(pgTxId를 서버가 임의 생성 "TOSS-TX-...")와 달리, 이 엔드포인트는
// 실제 돈이 오간 Google Play 거래를 다루므로 반드시 Google 서버에만 있는 진짜
// 구매 상태(purchaseState)를 조회해 확인해야 한다(google-play-billing-verifier.ts
// 모듈 상단 주석과 동일 원칙).
//
// [흐름]
//   1) 사용자 인증(requireUser) — wishes/_shared의 공용 JWT 패턴 재사용.
//   2) isBillingVerifierReady()가 false면(서비스 계정 키 미설정) 503으로 즉시 거부
//      — "일단 성공 처리" 폴백을 절대 두지 않는다(결제 보안 원칙, verifier 모듈과 동일).
//   3) googlePlayProductId로 PouchProduct 조회(미등록/비활성 상품이면 404).
//   4) verifyOneTimePurchase()로 Google에 실제 구매 상태 조회 — "purchased"가
//      아니면(cancelled/pending/unknown) 거부.
//   5) 멱등성: orderId를 Payment.pgTxId로 사용하므로, 동일 orderId가 이미 저장돼
//      있으면(네트워크 재시도 등으로 같은 확정 요청이 중복 도달한 경우) 재지급 없이
//      기존 결과를 그대로 success 응답한다(이중 지급 방지).
//   6) 트랜잭션: Payment 생성(orderType: "pouch_charge") + earnLuckPouch()로
//      baseAmount+bonusAmount 만큼 복주머니 지급.
//   7) 트랜잭션 커밋 후 Google에 acknowledge + consume 호출(미확인 시 Google이
//      3일 뒤 자동 환불하므로 반드시 호출 — consume은 소모성 상품 재구매 허용을 위해 필요).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { earnLuckPouch, createPouchPurchaseLot } from "@/lib/luck-pouch-engine";
import {
  isBillingVerifierReady,
  verifyOneTimePurchase,
  acknowledgeOneTimePurchase,
  consumeOneTimePurchase,
} from "@/lib/google-play-billing-verifier";
import { requireUser, unauthorizedResponse } from "../../wishes/_shared";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

// Flutter pouch_pay_service.dart의 kSourceTypePackPurchase와 반드시 동일해야 한다
// (서로 다른 문자열을 쓰면 PointHistory 조회/집계가 어긋난다 — 관리자/앱 정책 불일치
// 금지 원칙).
const SOURCE_TYPE_PACK_PURCHASE = "iap_pack_purchase";

export async function POST(request: NextRequest) {
  let body: { googlePlayProductId?: string; purchaseToken?: string };
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();
  const userId = auth.userId;

  const googlePlayProductId = body.googlePlayProductId?.trim();
  const purchaseToken = body.purchaseToken?.trim();
  if (!googlePlayProductId || !purchaseToken) {
    return NextResponse.json(
      { success: false, error: "googlePlayProductId, purchaseToken이 필요합니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  if (!isBillingVerifierReady()) {
    return NextResponse.json(
      {
        success: false,
        error: "결제 검증 시스템이 아직 준비되지 않았습니다(서비스 계정 키 미설정).",
      },
      { status: 503, headers: CORS_HEADERS }
    );
  }

  const product = await prisma.pouchProduct.findFirst({
    where: { googlePlayProductId, isActive: true, deletedAt: null },
  });
  if (!product) {
    return NextResponse.json(
      { success: false, error: "존재하지 않거나 등록되지 않은 상품입니다." },
      { status: 404, headers: CORS_HEADERS }
    );
  }

  let verified;
  try {
    verified = await verifyOneTimePurchase(googlePlayProductId, purchaseToken);
  } catch (e) {
    console.error("[POST /api/public/pouch/confirm-purchase] Google 검증 실패:", e);
    return NextResponse.json(
      { success: false, error: "Google Play 구매 검증에 실패했습니다." },
      { status: 502, headers: CORS_HEADERS }
    );
  }

  if (verified.state !== "purchased") {
    return NextResponse.json(
      { success: false, error: `유효하지 않은 구매 상태입니다(${verified.state}).` },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  if (!verified.orderId) {
    return NextResponse.json(
      { success: false, error: "Google 주문번호(orderId)를 확인할 수 없습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  // 멱등성: 동일 orderId로 이미 지급된 적이 있으면 재지급하지 않는다.
  const existingPayment = await prisma.payment.findUnique({
    where: { pgTxId: verified.orderId },
  });
  if (existingPayment) {
    return NextResponse.json(
      {
        success: true,
        data: {
          alreadyProcessed: true,
          grantedAmount: product.baseAmount + product.bonusAmount,
        },
      },
      { headers: CORS_HEADERS }
    );
  }

  const grantAmount = product.baseAmount + product.bonusAmount;

  try {
    await prisma.$transaction(async (tx) => {
      const payment = await tx.payment.create({
        data: {
          userId,
          orderType: "pouch_charge",
          amount: product.priceKrw,
          pgProvider: "google_play",
          pgTxId: verified.orderId as string,
          status: "paid",
        },
      });

      await earnLuckPouch(tx, {
        userId,
        amount: grantAmount,
        sourceType: SOURCE_TYPE_PACK_PURCHASE,
        memo: `복주머니 충전: ${product.name}`,
      });

      // [유료/무료 복주머니 분리 — 2026-12] 이 구매분을 7일 환불 추적
      // 대상 lot으로 별도 기록한다(Wallet.balance는 위 earnLuckPouch가
      // 이미 올렸으므로 중복 가산 없음).
      await createPouchPurchaseLot(tx, {
        userId,
        paymentId: payment.id,
        sourceType: SOURCE_TYPE_PACK_PURCHASE,
        amount: grantAmount,
      });
    });
  } catch (e) {
    console.error("[POST /api/public/pouch/confirm-purchase] 지급 트랜잭션 실패:", e);
    return NextResponse.json(
      { success: false, error: "복주머니 지급 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }

  // acknowledge/consume은 Google 쪽 상태 전이이므로 지급 자체(DB 트랜잭션)와는
  // 별개로 처리한다 — 여기서 실패해도 사용자는 이미 복주머니를 받았으므로 로그만
  // 남기고 응답은 success로 유지한다(재시도는 Google이 미확인 구매를 일정 기간
  // 재노출하므로 다음 앱 실행 시 자연 복구될 수 있음).
  try {
    await acknowledgeOneTimePurchase(googlePlayProductId, purchaseToken);
    await consumeOneTimePurchase(googlePlayProductId, purchaseToken);
  } catch (e) {
    console.error("[POST /api/public/pouch/confirm-purchase] acknowledge/consume 실패(지급은 완료됨):", e);
  }

  return NextResponse.json(
    {
      success: true,
      data: { alreadyProcessed: false, grantedAmount: grantAmount },
    },
    { headers: CORS_HEADERS }
  );
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}
