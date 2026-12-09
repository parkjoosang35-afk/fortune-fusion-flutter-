// [귀인지도 Google Play Billing 실연동 — 2026-11-26] 구독(SubscriptionPlan) 실결제
// 확정 엔드포인트. subscription/subscribe/route.ts(과거 더미 결제: pgTxId를 서버가
// 임의 생성)와 달리, 이 엔드포인트는 Flutter가 Google Play에서 실제로 구독 결제를
// 성공시킨 뒤 받은 purchaseToken을 서버가 Google Play Developer API
// (subscriptionsv2.get)로 직접 조회해 검증하고 나서야 UserSubscription을 활성화한다.
//
// [v1 대신 v2 사용 이유] google-play-billing-verifier.ts의 verifySubscriptionPurchase()
// 주석과 동일 — purchases.subscriptions.get(v1)은 Google이 deprecated 처리했고
// 현재 googleapis 타입 정의에도 없다. v2(subscriptionsv2.get)는 subscriptionId 없이
// token만으로 조회 가능하고 orderId를 반환하지 않으므로, 멱등키로는 purchaseToken
// 자체를 UserSubscription.pgSubscriptionId(@unique)에 저장해 사용한다.
//
// [흐름]
//   1) 사용자 인증(requireUser).
//   2) isBillingVerifierReady() false면 503(가짜 성공 폴백 없음 — verifier 모듈과 동일 원칙).
//   3) googlePlayProductId로 SubscriptionPlan 조회(미등록/비활성 시 404).
//   4) verifySubscriptionPurchase()로 Google에 실제 구독 상태 조회 — subscriptionState가
//      ACTIVE/IN_GRACE_PERIOD가 아니면 거부(CANCELED/EXPIRED/ON_HOLD/PAUSED/PENDING 등).
//   5) 멱등성: purchaseToken을 UserSubscription.pgSubscriptionId로 저장하므로, 동일
//      토큰으로 이미 활성화된 구독이 있으면 재처리 없이 기존 결과를 그대로 반환한다.
//   6) 트랜잭션: 기존 활성 구독 취소 → 신규 UserSubscription 생성(만료시각은 Google이
//      준 expiryTimeMillis를 그대로 사용 — 서버가 자체 계산하지 않음, 가장 정확한 값) →
//      Payment 기록(orderType: "subscription") → subscribe/route.ts와 동일한 알림패스
//      자동지급(passPolicy) 로직 재사용(3축 정책 일관성 — 정책 불일치 금지 원칙).
//   7) 커밋 후 acknowledgeSubscriptionPurchase() 호출(미확인 시 Google이 자동 환불).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { countPassGrantFields, OpenPassServiceError } from "@/lib/open-pass-service";
import { earnLuckPouch, createPouchPurchaseLot } from "@/lib/luck-pouch-engine";
import {
  isBillingVerifierReady,
  verifySubscriptionPurchase,
  acknowledgeSubscriptionPurchase,
} from "@/lib/google-play-billing-verifier";
import { requireUser, unauthorizedResponse } from "../../wishes/_shared";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

// [초심/정성/신통 구독 실결제 연동 — 2026-11-27] Flutter pouch_pay_service.dart의
// kSourceTypeSubGrant와 반드시 동일해야 한다(관리자/앱 정책 불일치 금지 원칙).
const SOURCE_TYPE_SUB_GRANT = "iap_sub_grant";

// Google Play Developer API v2 subscriptionState 중 "결제가 유효하게 유지 중"으로
// 간주할 상태 — 유예기간(결제 실패했지만 아직 서비스 유지 중)도 포함한다.
const ACTIVE_SUBSCRIPTION_STATES = new Set([
  "SUBSCRIPTION_STATE_ACTIVE",
  "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
]);

function parseBenefits(raw: string): string[] {
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.filter((x) => typeof x === "string") : [];
  } catch {
    return [];
  }
}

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

  const plan = await prisma.subscriptionPlan.findFirst({
    where: { googlePlayProductId, isActive: true, deletedAt: null },
  });
  if (!plan) {
    return NextResponse.json(
      { success: false, error: "존재하지 않거나 등록되지 않은 구독 플랜입니다." },
      { status: 404, headers: CORS_HEADERS }
    );
  }

  let verified;
  try {
    verified = await verifySubscriptionPurchase(googlePlayProductId, purchaseToken);
  } catch (e) {
    console.error("[POST /api/public/subscription/confirm-purchase] Google 검증 실패:", e);
    return NextResponse.json(
      { success: false, error: "Google Play 구독 검증에 실패했습니다." },
      { status: 502, headers: CORS_HEADERS }
    );
  }

  if (!verified.subscriptionState || !ACTIVE_SUBSCRIPTION_STATES.has(verified.subscriptionState)) {
    return NextResponse.json(
      { success: false, error: `유효하지 않은 구독 상태입니다(${verified.subscriptionState ?? "unknown"}).` },
      { status: 400, headers: CORS_HEADERS }
    );
  }
  if (!verified.expiryTimeMillis) {
    return NextResponse.json(
      { success: false, error: "구독 만료 시각을 확인할 수 없습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  // 멱등성: 동일 purchaseToken으로 이미 활성화된 구독이 있으면 재처리하지 않는다.
  const existingSub = await prisma.userSubscription.findUnique({
    where: { pgSubscriptionId: purchaseToken },
    include: { plan: true },
  });
  if (existingSub) {
    return NextResponse.json(
      {
        success: true,
        data: {
          alreadyProcessed: true,
          id: `sub_${existingSub.id}`,
          status: existingSub.status,
          currentPeriodEnd: existingSub.currentPeriodEnd.toISOString(),
          // [초심/정성/신통] 이미 처리된 재시도 요청이므로 복주머니를 다시
          // 지급하지 않는다(이중 지급 방지 — 최초 처리 시점에 이미 지급됨).
          grantedPouchAmount: 0,
        },
      },
      { headers: CORS_HEADERS }
    );
  }

  const periodEnd = new Date(verified.expiryTimeMillis);
  const now = new Date();

  try {
    const result = await prisma.$transaction(async (tx) => {
      const payment = await tx.payment.create({
        data: {
          userId,
          orderType: "subscription",
          amount: plan.price,
          pgProvider: "google_play",
          // Payment.pgTxId(@unique)는 purchaseToken을 그대로 사용한다(구독 v2 응답에는
          // orderId가 없음 — google-play-billing-verifier.ts verifySubscriptionPurchase 주석 참조).
          pgTxId: purchaseToken,
          status: "paid",
        },
      });

      // 기존 활성 구독은 취소 처리(플랜 변경/재구독 시나리오) — subscribe/route.ts와 동일.
      await tx.userSubscription.updateMany({
        where: { userId, status: "active", deletedAt: null },
        data: { status: "cancelled" },
      });

      const subscription = await tx.userSubscription.create({
        data: {
          userId,
          planId: plan.id,
          status: "active",
          startedAt: now,
          currentPeriodEnd: periodEnd,
          pgSubscriptionId: purchaseToken,
        },
        include: { plan: true },
      });

      // [귀인지도 3축 정책] subscribe/route.ts와 동일한 알림패스 자동지급 로직
      // 재사용 — 실결제/더미결제 양쪽 경로가 동일한 혜택을 지급해야 한다(정책
      // 불일치 금지 원칙).
      let issuedPass: { userPassId: number; policyId: number; policyName: string; expiresAt: Date; bonusPoint: number } | null = null;
      const passPolicy = await tx.passPolicy.findFirst({
        where: { passType: "subscription", isActive: true, deletedAt: null },
        orderBy: { id: "asc" },
      });
      if (passPolicy) {
        const grantFields = countPassGrantFields(passPolicy, now);
        const passExpiresAt = grantFields.expiresAt;
        const userPass = await tx.userPass.create({
          data: {
            userId,
            policyId: passPolicy.id,
            activatedAt: now,
            ...grantFields,
            sourceType: "subscription",
          },
        });

        let wallet = await tx.wallet.findFirst({
          where: { userId, currencyType: "POINT", deletedAt: null },
        });
        if (!wallet) {
          wallet = await tx.wallet.create({ data: { userId, currencyType: "POINT", balance: 0 } });
        }
        if (passPolicy.bonusPoint > 0) {
          const priorBonus = await tx.pointHistory.findFirst({
            where: { userId, sourceType: "pass_subscription_bonus" },
            select: { id: true },
          });
          if (!priorBonus) {
            const balanceAfter = wallet.balance + passPolicy.bonusPoint;
            await tx.wallet.update({
              where: { id: wallet.id },
              data: { balance: balanceAfter, balanceSyncedAt: now },
            });
            await tx.pointHistory.create({
              data: {
                walletId: wallet.id,
                userId,
                amount: passPolicy.bonusPoint,
                type: "earn",
                sourceType: "pass_subscription_bonus",
                sourceId: userPass.id,
                balanceAfter,
                memo: `구독 알림패스 지급 보너스: ${passPolicy.name}`,
              },
            });
          }
        }

        await tx.operationLog.create({
          data: {
            actorType: "user",
            actorId: userId,
            action: "claim_subscription_pass",
            targetType: "user_pass",
            targetId: userPass.id,
            before: null,
            after: JSON.stringify({
              policyId: passPolicy.id,
              subscriptionId: subscription.id,
              expiresAt: passExpiresAt.toISOString(),
            }),
          },
        });

        issuedPass = {
          userPassId: userPass.id,
          policyId: passPolicy.id,
          policyName: passPolicy.name,
          expiresAt: passExpiresAt,
          bonusPoint: passPolicy.bonusPoint,
        };
      }

      // [초심/정성/신통 구독 실결제 연동 — 2026-11-27] plan.pouchBaseAmount가
      // 설정된 플랜(초심/정성/신통)만 복주머니를 추가 지급한다. 기존 알림패스
      // 전용 구독(베이직/프리미엄류, pouchBaseAmount=null)은 이 분기를 건너뛰어
      // 기존 동작을 100% 그대로 유지한다.
      let grantedPouchAmount = 0;
      if (plan.pouchBaseAmount != null) {
        grantedPouchAmount = plan.pouchBaseAmount + (plan.pouchBonusAmount ?? 0);
        await earnLuckPouch(tx, {
          userId,
          amount: grantedPouchAmount,
          sourceType: SOURCE_TYPE_SUB_GRANT,
          sourceId: subscription.id,
          memo: `${plan.name} 구독 복주머니 지급`,
        });

        // [유료/무료 복주머니 분리 — 2026-12] 구독 지급분도 실결제(Google
        // Play)로 이뤄지는 "구매"로 간주해 7일 환불 추적 lot을 생성한다
        // (README "결제로 담은 복주머니" 문구에 구독 지급분이 포함되는지는
        // 문면상 불명확하나, 환불 추적 범위를 보수적으로 넓히는 쪽이 사용자
        // 보호에 안전하다는 판단).
        await createPouchPurchaseLot(tx, {
          userId,
          paymentId: payment.id,
          sourceType: SOURCE_TYPE_SUB_GRANT,
          amount: grantedPouchAmount,
        });
      }

      return { subscription, issuedPass, grantedPouchAmount };
    });

    // acknowledge는 DB 트랜잭션과 별개(Google 쪽 상태 전이) — 실패해도 사용자는
    // 이미 구독 혜택을 받았으므로 로그만 남기고 응답은 success로 유지한다.
    try {
      await acknowledgeSubscriptionPurchase(googlePlayProductId, purchaseToken);
    } catch (e) {
      console.error("[POST /api/public/subscription/confirm-purchase] acknowledge 실패(활성화는 완료됨):", e);
    }

    const { subscription, issuedPass, grantedPouchAmount } = result;
    return NextResponse.json(
      {
        success: true,
        data: {
          alreadyProcessed: false,
          id: `sub_${subscription.id}`,
          grantedPouchAmount,
          plan: {
            id: `plan_${subscription.plan.id}`,
            name: subscription.plan.name,
            price: subscription.plan.price,
            period: subscription.plan.period,
            benefits: parseBenefits(subscription.plan.benefits),
            isActive: subscription.plan.isActive,
          },
          status: subscription.status,
          startedAt: subscription.startedAt.toISOString(),
          currentPeriodEnd: subscription.currentPeriodEnd.toISOString(),
          issuedPass: issuedPass
            ? {
                userPassId: issuedPass.userPassId,
                policyId: issuedPass.policyId,
                policyName: issuedPass.policyName,
                expiresAt: issuedPass.expiresAt.toISOString(),
                bonusPoint: issuedPass.bonusPoint,
              }
            : null,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    if (e instanceof OpenPassServiceError) {
      return NextResponse.json({ success: false, error: e.message, code: e.code }, { status: 409, headers: CORS_HEADERS });
    }
    console.error("[POST /api/public/subscription/confirm-purchase] 활성화 트랜잭션 실패:", e);
    return NextResponse.json(
      { success: false, error: "구독 활성화 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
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
