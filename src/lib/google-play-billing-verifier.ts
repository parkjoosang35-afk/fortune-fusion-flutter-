// [귀인지도 Google Play Billing 실연동 — 2026-11-26] Google Play Developer
// API(androidpublisher)로 클라이언트가 보낸 구매 영수증(purchaseToken)이
// 실제로 유효한지 서버가 직접 Google에 조회해 검증하는 모듈.
//
// [왜 이게 반드시 필요한가] 클라이언트(Flutter 앱)가 보낸 "성공했다"는 말만
// 믿고 복주머니를 지급하면, 앱을 변조하거나 네트워크 요청을 조작해 결제 없이
// 무한정 복주머니를 받는 것이 가능해진다. Google Play Developer API는
// Google 서버에만 있는 진짜 결제 기록을 조회하므로, 이 경로를 거쳐야만
// "실제로 돈을 냈는지"를 신뢰할 수 있다.
//
// [서비스 계정 키 필요] GOOGLE_PLAY_SERVICE_ACCOUNT_KEY_PATH(.env)가 가리키는
// JSON 키 파일이 있어야 동작한다. 키 발급 전까지는 isBillingVerifierReady()가
// false를 반환하며, 호출부(route.ts)는 이 경우 결제 확정 자체를 503으로
// 거부해야 한다(절대 "일단 성공 처리" 폴백을 두지 않는다 — 결제 보안 원칙).
import fs from "fs";
import { google } from "googleapis";

const PACKAGE_NAME = process.env.GOOGLE_PLAY_PACKAGE_NAME || "";
const KEY_PATH = process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_KEY_PATH || "";

export type VerifiedPurchaseState = "purchased" | "cancelled" | "pending" | "unknown";

export interface VerifiedOneTimePurchase {
  state: VerifiedPurchaseState;
  /** 이 purchaseToken이 다른 주문에서 이미 소비(consume)됐는지 여부 — 재지급 방지용. */
  consumptionState: "consumed" | "not_consumed" | "unknown";
  /** Google이 매긴 주문 ID(orderId). Payment.pgTxId로 저장해 중복 지급을 막는다. */
  orderId: string | null;
  /** 실제 결제 금액(최소 단위, KRW는 원 단위 그대로). */
  priceAmountMicros: string | null;
  priceCurrencyCode: string | null;
  raw: unknown;
}

export interface VerifiedSubscriptionPurchase {
  /** 구독이 활성 상태인지(만료시각이 현재보다 미래인지)는 호출부가 직접 판단. */
  expiryTimeMillis: number | null;
  /** Google Play Developer API v2(subscriptionState) 값. 예: SUBSCRIPTION_STATE_ACTIVE. */
  subscriptionState: string | null;
  orderId: string | null;
  raw: unknown;
}

let cachedAuthClient: InstanceType<typeof google.auth.GoogleAuth> | null = null;

/** 서비스 계정 키가 설정되어 있는지(= 실결제 검증이 가능한 상태인지). */
export function isBillingVerifierReady(): boolean {
  return Boolean(PACKAGE_NAME) && Boolean(KEY_PATH) && fs.existsSync(KEY_PATH);
}

function getAuthClient() {
  if (!isBillingVerifierReady()) {
    throw new Error(
      "Google Play 서비스 계정 키가 설정되지 않았습니다(GOOGLE_PLAY_SERVICE_ACCOUNT_KEY_PATH)."
    );
  }
  if (!cachedAuthClient) {
    cachedAuthClient = new google.auth.GoogleAuth({
      keyFile: KEY_PATH,
      scopes: ["https://www.googleapis.com/auth/androidpublisher"],
    });
  }
  return cachedAuthClient;
}

function getAndroidPublisher() {
  return google.androidpublisher({ version: "v3", auth: getAuthClient() });
}

/**
 * 일회성 제품(복주머니 충전상품 등) 구매 검증.
 * purchaseState: 0=purchased, 1=cancelled, 2=pending (Google 공식 문서 값).
 */
export async function verifyOneTimePurchase(
  productId: string,
  purchaseToken: string
): Promise<VerifiedOneTimePurchase> {
  const publisher = getAndroidPublisher();
  const res = await publisher.purchases.products.get({
    packageName: PACKAGE_NAME,
    productId,
    token: purchaseToken,
  });
  const data = res.data;
  const stateMap: Record<number, VerifiedPurchaseState> = {
    0: "purchased",
    1: "cancelled",
    2: "pending",
  };
  const consumptionMap: Record<number, "consumed" | "not_consumed"> = {
    0: "not_consumed",
    1: "consumed",
  };
  return {
    state:
      data.purchaseState !== undefined && data.purchaseState !== null
        ? (stateMap[data.purchaseState] ?? "unknown")
        : "unknown",
    consumptionState:
      data.consumptionState !== undefined && data.consumptionState !== null
        ? (consumptionMap[data.consumptionState] ?? "unknown")
        : "unknown",
    orderId: data.orderId ?? null,
    priceAmountMicros: null, // v3 products.get 응답에는 가격 필드가 없음(구매 시점 금액은 Payment.amount로 서버가 직접 기록).
    priceCurrencyCode: null,
    raw: data,
  };
}

/** 구매 확인(acknowledge) — 미확인 구매는 3일 뒤 Google이 자동 환불 처리하므로 반드시 호출해야 한다. */
export async function acknowledgeOneTimePurchase(
  productId: string,
  purchaseToken: string
): Promise<void> {
  const publisher = getAndroidPublisher();
  await publisher.purchases.products.acknowledge({
    packageName: PACKAGE_NAME,
    productId,
    token: purchaseToken,
    requestBody: {},
  });
}

/** 소모성(consumable) 상품을 Google 쪽에서도 "소비 완료"로 표시 — 동일 토큰 재구매 방지. */
export async function consumeOneTimePurchase(
  productId: string,
  purchaseToken: string
): Promise<void> {
  const publisher = getAndroidPublisher();
  await publisher.purchases.products.consume({
    packageName: PACKAGE_NAME,
    productId,
    token: purchaseToken,
  });
}

/**
 * 구독 구매 검증. purchases.subscriptions.get(v1, subscriptionId 필요)은 Google이
 * deprecated 처리했고 현재 googleapis 타입 정의에도 없으므로, 공식 권장 대체
 * API인 purchases.subscriptionsv2.get(subscriptionId 불필요, token만으로 조회)을
 * 사용한다. productId 인자는 acknowledge(v1, subscriptionId 필요) 호출에만 쓰인다.
 */
export async function verifySubscriptionPurchase(
  _productId: string,
  purchaseToken: string
): Promise<VerifiedSubscriptionPurchase> {
  const publisher = getAndroidPublisher();
  const res = await publisher.purchases.subscriptionsv2.get({
    packageName: PACKAGE_NAME,
    token: purchaseToken,
  });
  const data = res.data;
  const firstLineItem = data.lineItems?.[0];
  // v2 응답에는 orderId 필드가 없다(v1에만 존재) — 구독의 멱등키는 대신
  // purchaseToken 자체를 사용한다(호출부가 Payment.pgTxId로 purchaseToken을 저장).
  return {
    expiryTimeMillis: firstLineItem?.expiryTime ? new Date(firstLineItem.expiryTime).getTime() : null,
    subscriptionState: data.subscriptionState ?? null,
    orderId: null,
    raw: data,
  };
}

/** acknowledge는 v2에 없으므로(검증된 자동 확인 정책) v1 subscriptions.acknowledge를 그대로 사용한다. */
export async function acknowledgeSubscriptionPurchase(
  productId: string,
  purchaseToken: string
): Promise<void> {
  const publisher = getAndroidPublisher();
  await publisher.purchases.subscriptions.acknowledge({
    packageName: PACKAGE_NAME,
    subscriptionId: productId,
    token: purchaseToken,
    requestBody: {},
  });
}
