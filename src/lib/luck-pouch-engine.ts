// ══════════════════════════════════════════════════════════════════
// LuckPouchEngine — 복주머니(재화 구조 정리) 공용 적립 보조 로직의 단일 소스.
//
// [배경] 재화 구조 정리 작업에서 "복주머니 적립 구간표"는 여러 진입점
// (출석/커뮤니티/운세/부적/상담/응원 등)에서 발생하지만, 아래 두 가지
// "총량 규칙"은 모든 진입점에 공통으로 적용되어야 한다.
//   1) 일일 총 적립 상한(일반 80 / 이벤트 활성 시 120, 운영자 수동지급은 제외)
//   2) 활동 점수 구간 보너스(3/5/8/12점 달성 시 +3/+5/+8/+12, 1일 1회씩)
// 이 파일 하나에만 구현하고, 각 적립 발생 지점(wallet/earn, fortune/daily 등)은
// 이 모듈의 applyDailyCapAndEarn()/maybeGrantActivityTierBonus()만 호출한다
// (§ 정책 원칙: 관리자/앱 정책 불일치 금지 — 동일 로직 여러 곳에 복붙 금지).
//
// prisma.$transaction 콜백 안에서 사용하는 것을 전제로, 모든 함수는 tx(트랜잭션
// 클라이언트)를 첫 인자로 받는다.
// ══════════════════════════════════════════════════════════════════
import type { Prisma } from "@/generated/prisma/client";

type Tx = Prisma.TransactionClient;

/**
 * 운영자 수동 지급/차감은 일일 상한 계산에서 항상 제외한다.
 * [인트로 전면 개편] "signup_reward"(회원가입 보상)도 여기 포함시킨다 — 가입 직후
 * 다른 적립(출석 등)과 같은 날 겹쳐도 관리자가 설정한 보상 수량(기본 100개)이
 * 일일 상한(80/120)에 걸려 일부만 지급되는 일이 없도록 하기 위함이다. 어차피
 * PointPolicy.dailyLimit=1(1회 한정)로 중복 지급 자체가 막혀 있어 남용 위험은 없다.
 */
// [복주머니 광고 적립 시스템 - 2026-08] AD_WATCH_REWARD(광고 시청 보상)는 전역 일일
// 적립 상한(80/120)에서 면제한다(설계 결정: B안). 광고 전용 일일 제한(회원당 하루
// 시청 횟수 N회 / 광고 1건당 하루 최대 지급량)은 FortuneAdWatchLog 테이블의 당일
// COMPLETED 카운트로 별도 체크하므로, 전역 상한과 별개로 안전하게 면제할 수 있다.
// [행운상자 - 복주머니 탭 신규 기능 - 2026-09] POUCH_BOX_REWARD(행운상자
// 광고 시청 보상)도 AD_WATCH_REWARD와 동일한 이유로 전역 일일 적립 상한에서
// 면제한다. 행운상자 전용 일일 제한(하루 5회)은 PouchBoxOpenLog 테이블의
// 당일 COMPLETED 카운트로 별도 체크하므로 전역 상한과 별개로 안전하다.
// [2026-10 — 일일 상한 정책 폐지] clipToDailyCap()이 더 이상 이 목록을 참조하지
// 않는다(상한 자체가 없어졌으므로 "면제 대상" 개념도 무의미). 과거 맥락 보존을
// 위해 주석/상수는 남겨두되 미사용 경고는 의도적으로 무시한다.
// eslint-disable-next-line @typescript-eslint/no-unused-vars
// [1000 복주머니 리퍼럴 보상 — 2026-12] "invite_referral"(초대 링크를 통한
// 설치+가입 보상, 1000개)도 signup_reward와 동일한 이유로 일일 상한에서
// 면제한다 — 가입 당일 다른 적립과 겹쳐도 설계 확정 수량(1000개)이 전액
// 지급되어야 하며, InviteRewardClaim.status(ISSUED→CLAIMED) 전환 자체가
// "클레임 1건당 1회"를 구조적으로 보장하므로 남용 위험이 없다.
const CAP_EXEMPT_SOURCE_TYPES = new Set([
  "admin_adjust",
  "admin_grant",
  "manual",
  "signup_reward",
  "invite_referral",
  "AD_WATCH_REWARD",
  "POUCH_BOX_REWARD",
]);

/**
 * [복주머니 확장 Phase03 — 만월 부적(talisman_full_moon) 적립 ×2 배수, DECISION-004
 * 합리적 판단] bokjumeoni-plan §4는 만월 부적을 "다음 보름달까지 모든 적립×2"로
 * 정의한다. DECISION-004의 우려(지킴 부적의 완전 자동 촛불이 매일 의식을 약화시킬
 * 수 있음)는 이 부적과 무관하다 — 배수는 사용자가 직접 수행하는 행위(출석/커뮤니티/
 * 운세 등)의 "보상을 키울 뿐" 행위 자체를 대체하지 않으므로 완전 실사용(자동 배수)으로
 * 구현한다. 운영자 수동 지급/조정/가입보상은 배수 대상에서 제외한다(운영자가 명시한
 * 정확한 수량을 항상 그대로 보장해야 하므로).
 */
const MULTIPLIER_EXEMPT_SOURCE_TYPES = new Set([
  "admin_adjust",
  "admin_grant",
  "manual",
  "signup_reward",
  // [1000 복주머니 리퍼럴 보상 — 2026-12] 운영자가 확정한 정확한 1000개가
  // 만월 부적 배수(×2) 등으로 임의로 부풀려지지 않도록 signup_reward와
  // 동일하게 배수 면제 대상에 포함한다.
  "invite_referral",
]);

const FULL_MOON_TALISMAN_ITEM_CODE = "talisman_full_moon";
const FULL_MOON_MULTIPLIER = 2;

/**
 * 사용자가 현재 유효한(만료되지 않은) 만월 부적을 보유 중인지 확인해 배수를
 * 반환한다(보유 중이면 2, 아니면 1). sourceType이 배수 면제 목록에 있으면
 * DB 조회 없이 항상 1을 반환한다.
 */
export async function getFullMoonMultiplier(tx: Tx, userId: number, sourceType: string): Promise<number> {
  if (MULTIPLIER_EXEMPT_SOURCE_TYPES.has(sourceType)) return 1;
  const active = await tx.userInventoryItem.findFirst({
    where: {
      userId,
      expiresAt: { gt: new Date() },
      catalogItem: { itemCode: FULL_MOON_TALISMAN_ITEM_CODE },
    },
    select: { id: true },
  });
  return active ? FULL_MOON_MULTIPLIER : 1;
}

/**
 * [복주머니 적립 구간표 §활동 점수] 액션별 활동 점수 가중치.
 * sourceType(=PointHistory.sourceType)을 기준으로 오늘 하루 누적된 "활동 점수"를
 * 계산하는 데 사용한다. 목록에 없는 sourceType은 활동 점수에 반영하지 않는다.
 */
export const ACTIVITY_SCORE_WEIGHTS: Record<string, number> = {
  attendance: 1,
  fortune_first_view: 1,
  fortune_category_first_use: 1,
  community_post: 3,
  community_comment: 1,
  cheer_send: 1,
  talisman_make: 2,
  consultation_register: 2,
};

/** [복주머니 적립 구간표 §활동 점수 구간 보너스] 점수 도달 시 지급(1일 1회씩). */
export const ACTIVITY_SCORE_TIERS: Array<{ score: number; bonus: number }> = [
  { score: 3, bonus: 3 },
  { score: 5, bonus: 5 },
  { score: 8, bonus: 8 },
  { score: 12, bonus: 12 },
];

const ACTIVITY_TIER_BONUS_SOURCE_TYPE = "activity_tier_bonus";

// [복주머니 광고 적립 시스템] 광고 일일 제한(FortuneAdWatchLog 카운트) 계산도
// 동일한 KST 기준 "오늘" 판정을 사용해야 하므로 export한다.
export function todayRangeKst(): { start: Date; end: Date } {
  const now = new Date();
  const kstNow = new Date(now.getTime() + 9 * 60 * 60 * 1000);
  const y = kstNow.getUTCFullYear();
  const m = kstNow.getUTCMonth();
  const d = kstNow.getUTCDate();
  const startKst = new Date(Date.UTC(y, m, d, 0, 0, 0));
  const endKst = new Date(Date.UTC(y, m, d + 1, 0, 0, 0));
  return {
    start: new Date(startKst.getTime() - 9 * 60 * 60 * 1000),
    end: new Date(endKst.getTime() - 9 * 60 * 60 * 1000),
  };
}

// [소원방 3대 개선 - weekly scope] KST 기준 "이번 주" 구간(월요일 00:00 ~
// 다음 주 월요일 00:00)을 반환한다. weekly_box_opening(주간 소원함 개봉)의
// "7일 1회" 판정에 사용한다.
export function thisWeekRangeKst(): { start: Date; end: Date } {
  const now = new Date();
  const kstNow = new Date(now.getTime() + 9 * 60 * 60 * 1000);
  const y = kstNow.getUTCFullYear();
  const m = kstNow.getUTCMonth();
  const d = kstNow.getUTCDate();
  // getUTCDay(): 0=일 1=월 ... 6=토. 월요일을 주의 시작으로 삼는다.
  const dow = kstNow.getUTCDay();
  const daysSinceMonday = dow === 0 ? 6 : dow - 1;
  const mondayKst = new Date(Date.UTC(y, m, d - daysSinceMonday, 0, 0, 0));
  const nextMondayKst = new Date(Date.UTC(y, m, d - daysSinceMonday + 7, 0, 0, 0));
  return {
    start: new Date(mondayKst.getTime() - 9 * 60 * 60 * 1000),
    end: new Date(nextMondayKst.getTime() - 9 * 60 * 60 * 1000),
  };
}

async function getEconomyConfigValue(tx: Tx, key: string, fallback: number): Promise<number> {
  const row = await tx.economyConfig.findUnique({ where: { key } });
  return row?.value ?? fallback;
}

/** 오늘 하루의 일반 적립 총 상한을 반환한다(이벤트 활성 여부 반영). */
export async function getDailyEarnCap(tx: Tx): Promise<number> {
  const eventActive = (await getEconomyConfigValue(tx, "event_bonus_active", 0)) > 0;
  const key = eventActive ? "daily_earn_cap_event" : "daily_earn_cap_normal";
  const fallback = eventActive ? 120 : 80;
  return getEconomyConfigValue(tx, key, fallback);
}

/**
 * [재화 구조 정리 - 재연결] 지갑이 없는 경우 새로 생성하기 전에 반드시 해당
 * userId의 User 레코드가 실존하는지 먼저 확인한다. 확인 없이 바로
 * tx.wallet.create()를 호출하면 존재하지 않는 userId에 대해 Prisma가
 * P2003(ForeignKeyConstraintViolation)을 던지고, 이는 각 API 라우트의
 * catch 블록에서 구분되지 않아 "복주머니 부족"이 아닌 의도치 않은 500
 * 응답으로 이어진다(2026-08 테스트 중 cheer/empathize/highlight/expose_boost
 * 신규 엔드포인트 검증 과정에서 발견). 존재하지 않는 사용자는 명시적으로
 * USER_NOT_FOUND를 던져, 호출부(spendLuckPouch/applyDailyCapAndEarn 등)를
 * 거쳐 각 라우트가 404로 매핑할 수 있게 한다. 실제 앱 흐름에서는 userId가
 * 항상 인증된 사용자로부터 오므로 이 경로는 사실상 도달하지 않지만, 방어적으로
 * 처리해 "알 수 없는 500"이 발생하지 않도록 한다.
 */
async function getWalletOrCreate(tx: Tx, userId: number) {
  let wallet = await tx.wallet.findFirst({ where: { userId, currencyType: "POINT", deletedAt: null } });
  if (!wallet) {
    const userExists = await tx.user.findUnique({ where: { id: userId }, select: { id: true } });
    if (!userExists) {
      throw new Error("USER_NOT_FOUND");
    }
    wallet = await tx.wallet.create({ data: { userId, currencyType: "POINT", balance: 0 } });
  }
  return wallet;
}

/**
 * [2026-10 — 일일 총 적립 상한 정책 폐지 — 대표 요청]
 * 과거에는 "오늘 하루 이미 적립된 총량(운영자 지급 제외)에 requestedAmount를
 * 더했을 때 상한을 넘으면 상한까지만 잘라서 적립"하는 로직이었으나, 대표
 * 승인 하에 일일 상한 정책 자체를 완전히 폐지한다(마케팅쿠폰 지급액이
 * 의도와 다르게 깎여 나가는 문제가 계기였으나, 범위는 쿠폰에 한정하지 않고
 * 사이트 전체 모든 적립 경로에 적용되는 상한 규칙 자체를 없애기로 결정됨).
 *
 * 함수 시그니처(인자/반환 타입)는 유지한다 — 이 함수를 거쳐가는 25곳 이상의
 * 호출부(wallet/earn, 커뮤니티 글/댓글, 소원 등록/성취, 감사인장, 귀인지도,
 * 소원방, 마케팅쿠폰(bokju_coupon) 등)를 전혀 수정하지 않고도 "상한 없음"
 * 상태로 안전하게 전환하기 위함이다. economy_config의 daily_earn_cap_normal/
 * daily_earn_cap_event 값 및 관리자 설정 화면은 더 이상 실제 지급액에
 * 영향을 주지 않는다(레거시 설정값으로 남아있을 뿐).
 *
 * 되돌리고 싶을 경우, 이 함수 본문을 git 이력에서 복원하면 된다(원본 로직은
 * git log -p 로 이 주석이 추가되기 직전 커밋에서 확인 가능).
 */
/* eslint-disable @typescript-eslint/no-unused-vars */
export async function clipToDailyCap(
  _tx: Tx,
  _userId: number,
  requestedAmount: number,
  _sourceType: string
): Promise<{ grantedAmount: number; cap: number; todayTotal: number }> {
  return { grantedAmount: requestedAmount, cap: Infinity, todayTotal: 0 };
}
/* eslint-enable @typescript-eslint/no-unused-vars */

/**
 * 복주머니(Wallet/POINT) 적립을 "일일 상한 클리핑"까지 적용해서 실행한다.
 * grantedAmount가 0이면 지갑/이력을 만들지 않고 그대로 반환한다(상한 도달).
 */
export async function applyDailyCapAndEarn(
  tx: Tx,
  params: { userId: number; amount: number; sourceType: string; sourceId?: number; memo: string }
): Promise<{ grantedAmount: number; balanceAfter: number | null; capped: boolean; fullMoonApplied: boolean }> {
  // [복주머니 확장 Phase03 — 만월 부적 ×2] 일일 상한 클리핑 "이전"에 배수를 적용한다.
  // 즉 배수는 원래 지급되었어야 할 금액을 키우는 것이고, 그 커진 금액이 남은
  // 상한을 넘으면 여전히 클리핑된다(상한 자체를 우회하지 않음).
  const multiplier = await getFullMoonMultiplier(tx, params.userId, params.sourceType);
  const baseAmount = params.amount;
  const requestedAmount = baseAmount * multiplier;

  const { grantedAmount, cap } = await clipToDailyCap(tx, params.userId, requestedAmount, params.sourceType);
  if (grantedAmount <= 0) {
    const wallet = await tx.wallet.findFirst({ where: { userId: params.userId, currencyType: "POINT", deletedAt: null } });
    return { grantedAmount: 0, balanceAfter: wallet?.balance ?? null, capped: cap !== Infinity, fullMoonApplied: multiplier > 1 };
  }

  const wallet = await getWalletOrCreate(tx, params.userId);
  const balanceAfter = wallet.balance + grantedAmount;
  await tx.wallet.update({ where: { id: wallet.id }, data: { balance: balanceAfter, balanceSyncedAt: new Date() } });
  await tx.pointHistory.create({
    data: {
      walletId: wallet.id,
      userId: params.userId,
      amount: grantedAmount,
      type: "earn",
      sourceType: params.sourceType,
      sourceId: params.sourceId ?? null,
      balanceAfter,
      memo: multiplier > 1 ? `${params.memo} (만월 부적 ×${multiplier})` : params.memo,
    },
  });

  return { grantedAmount, balanceAfter, capped: grantedAmount < requestedAmount, fullMoonApplied: multiplier > 1 };
}

/**
 * [복주머니 적립 구간표 §활동 점수 구간 보너스]
 * 오늘 누적 활동 점수를 계산하고, 아직 지급되지 않은 새 구간(3/5/8/12)이 있으면
 * 가장 낮은 미지급 구간부터 순서대로 지급한다(중복 지급 방지는 sourceId=score로 판단).
 * 일일 총 상한과는 무관하게 지급한다(구간 보너스는 상한 계산의 대상이 아님 — 활동
 * 자체에 대한 별도 보상이므로 상한 클리핑을 적용하지 않는다. 다만 상한 남용을 막기
 * 위해 CAP_EXEMPT 목록에 넣지 않고 그대로 적립 API를 거치므로, 최종 지갑 반영은
 * applyDailyCapAndEarn을 쓰지 않고 직접 처리한다).
 */
export async function maybeGrantActivityTierBonus(
  tx: Tx,
  userId: number
): Promise<{ newlyGrantedTiers: number[]; todayScore: number }> {
  const { start, end } = todayRangeKst();
  const todayEarns = await tx.pointHistory.findMany({
    where: { userId, type: "earn", createdAt: { gte: start, lt: end } },
    select: { sourceType: true },
  });
  const todayScore = todayEarns.reduce((sum, h) => sum + (ACTIVITY_SCORE_WEIGHTS[h.sourceType] ?? 0), 0);

  const alreadyGranted = await tx.pointHistory.findMany({
    where: { userId, sourceType: ACTIVITY_TIER_BONUS_SOURCE_TYPE, createdAt: { gte: start, lt: end } },
    select: { sourceId: true },
  });
  const grantedScores = new Set(alreadyGranted.map((h) => h.sourceId));

  // [복주머니 확장 Phase03 — 만월 부적 ×2] "모든 적립"에 배수를 적용한다는 기획
  // 원칙에 따라 활동 점수 구간 보너스도 배수 대상에 포함한다.
  const tierMultiplier = await getFullMoonMultiplier(tx, userId, ACTIVITY_TIER_BONUS_SOURCE_TYPE);

  const newlyGrantedTiers: number[] = [];
  for (const tier of ACTIVITY_SCORE_TIERS) {
    if (todayScore >= tier.score && !grantedScores.has(tier.score)) {
      const bonusAmount = tier.bonus * tierMultiplier;
      const wallet = await getWalletOrCreate(tx, userId);
      const balanceAfter = wallet.balance + bonusAmount;
      await tx.wallet.update({ where: { id: wallet.id }, data: { balance: balanceAfter, balanceSyncedAt: new Date() } });
      await tx.pointHistory.create({
        data: {
          walletId: wallet.id,
          userId,
          amount: bonusAmount,
          type: "earn",
          sourceType: ACTIVITY_TIER_BONUS_SOURCE_TYPE,
          sourceId: tier.score,
          balanceAfter,
          memo:
            tierMultiplier > 1
              ? `활동 점수 ${tier.score}점 달성 보너스 (만월 부적 ×${tierMultiplier})`
              : `활동 점수 ${tier.score}점 달성 보너스`,
        },
      });
      newlyGrantedTiers.push(tier.score);
    }
  }

  return { newlyGrantedTiers, todayScore };
}

// [소원방 3대 개선 - 콤보보너스] "오늘의 3가지 완성" — 10채널 재설계 §10.
// altar_visit(제단 참배)/daily_candle(촛불)/daily_feed_visit(피드 둘러보기)
// 3종을 모두 "오늘(KST)" 지급받았으면 자동으로 콤보 보너스를 1일 1회 지급한다.
// 활동 점수 구간 보너스(maybeGrantActivityTierBonus)와 동일한 패턴으로,
// 일일 총 상한(clipToDailyCap) 계산에는 관여하지 않고(행동에 대한 별도
// 보상이므로) 중복 지급은 sourceType='daily_wish_combo' 오늘자 존재 여부로
// 막는다. 금액은 PointPolicy.daily_wish_combo에서 읽는다(하드코딩 금지).
const DAILY_WISH_COMBO_SOURCE_TYPE = "daily_wish_combo";
const DAILY_WISH_COMBO_REQUIRED_SOURCE_TYPES = ["altar_visit", "daily_candle", "daily_feed_visit"];

export async function maybeGrantDailyWishComboBonus(
  tx: Tx,
  userId: number
): Promise<{ comboGranted: boolean; comboAmount: number }> {
  const policy = await tx.pointPolicy.findUnique({ where: { sourceType: DAILY_WISH_COMBO_SOURCE_TYPE } });
  if (!policy || !policy.isActive) {
    return { comboGranted: false, comboAmount: 0 };
  }

  const { start, end } = todayRangeKst();

  const alreadyGrantedToday = await tx.pointHistory.findFirst({
    where: { userId, sourceType: DAILY_WISH_COMBO_SOURCE_TYPE, createdAt: { gte: start, lt: end } },
    select: { id: true },
  });
  if (alreadyGrantedToday) {
    return { comboGranted: false, comboAmount: 0 };
  }

  const todayEarns = await tx.pointHistory.findMany({
    where: {
      userId,
      type: "earn",
      createdAt: { gte: start, lt: end },
      sourceType: { in: DAILY_WISH_COMBO_REQUIRED_SOURCE_TYPES },
    },
    select: { sourceType: true },
  });
  const completedTypes = new Set(todayEarns.map((h) => h.sourceType));
  const allDone = DAILY_WISH_COMBO_REQUIRED_SOURCE_TYPES.every((t) => completedTypes.has(t));
  if (!allDone) {
    return { comboGranted: false, comboAmount: 0 };
  }

  const multiplier = await getFullMoonMultiplier(tx, userId, DAILY_WISH_COMBO_SOURCE_TYPE);
  const comboAmount = policy.amount * multiplier;
  const wallet = await getWalletOrCreate(tx, userId);
  const balanceAfter = wallet.balance + comboAmount;
  await tx.wallet.update({ where: { id: wallet.id }, data: { balance: balanceAfter, balanceSyncedAt: new Date() } });
  await tx.pointHistory.create({
    data: {
      walletId: wallet.id,
      userId,
      amount: comboAmount,
      type: "earn",
      sourceType: DAILY_WISH_COMBO_SOURCE_TYPE,
      balanceAfter,
      memo:
        multiplier > 1
          ? `오늘의 3가지 완성 보너스 (만월 부적 ×${multiplier})`
          : "오늘의 3가지 완성 보너스",
    },
  });

  return { comboGranted: true, comboAmount };
}

/**
 * 적립류 액션의 "일일 상한 클리핑 + 활동 점수 보너스 + 오늘의 3가지 완성 콤보"
 * 세 단계를 한 번에 처리하는 헬퍼. 대부분의 적립 진입점(커뮤니티/운세/부적/상담/
 * 소원방 등)은 이 함수 하나만 호출하면 충분하다(출석은 자체 스트릭 로직이 있어
 * applyDailyCapAndEarn만 개별 사용).
 */
export async function earnLuckPouch(
  tx: Tx,
  params: { userId: number; amount: number; sourceType: string; sourceId?: number; memo: string }
) {
  const earnResult = await applyDailyCapAndEarn(tx, params);
  const tierResult = await maybeGrantActivityTierBonus(tx, params.userId);
  const comboResult = await maybeGrantDailyWishComboBonus(tx, params.userId);
  return { ...earnResult, ...tierResult, ...comboResult };
}

// ══════════════════════════════════════════════════════════════════
// [귀인지도 유료/무료 복주머니 분리 — 2026-12]
// README §5 "13b 환불 정책 안내"가 이미 명시한 "구매분만 7일 이내 환불,
// 무료 획득분은 환불 불가" 정책을 실제로 집행하기 위한 보조 로직.
// 설계 확정(대표 승인): ①미출시 상태라 기존 데이터 이관 불필요
// ②차감 시 무료분을 항상 먼저 소진 ③환불 추적은 구매 건(lot) 단위
// ④서버/관리자 내부 전용(Flutter 지갑 화면 UI는 변경하지 않음).
//
// Wallet.balance는 지금까지처럼 "출처 무관 합계"로 계속 유지한다(기존
// 25곳 이상의 호출부가 이 값을 그대로 신뢰하므로 변경하지 않음). 그
// 합계 중 "아직 만료되지 않은 구매 lot들의 remainingAmount 합"이
// 유료분이고, 나머지가 무료분이라는 차집합으로 계산한다 — 별도로
// "무료분 잔액"을 저장하는 필드를 추가하지 않아도 항상 Wallet.balance와
// lot 합계만으로 일관되게 도출할 수 있다(데이터 중복 저장 금지).
// ══════════════════════════════════════════════════════════════════

const PURCHASE_LOT_EXPIRY_DAYS = 7;

/**
 * 구매(iap_pack_purchase) 또는 구독 지급(iap_sub_grant)으로 복주머니를
 * 지급한 직후 호출한다. earnLuckPouch()와는 별개로, "이 구매분이 7일 이내
 * 환불 추적 대상"임을 PouchPurchaseLot에 별도로 기록한다(Wallet.balance는
 * earnLuckPouch가 이미 올렸으므로 여기서는 건드리지 않는다).
 */
export async function createPouchPurchaseLot(
  tx: Tx,
  params: { userId: number; paymentId?: number; sourceType: "iap_pack_purchase" | "iap_sub_grant"; amount: number }
): Promise<void> {
  if (params.amount <= 0) return;
  const purchasedAt = new Date();
  const expiresAt = new Date(purchasedAt.getTime() + PURCHASE_LOT_EXPIRY_DAYS * 24 * 60 * 60 * 1000);
  await tx.pouchPurchaseLot.create({
    data: {
      userId: params.userId,
      paymentId: params.paymentId ?? null,
      sourceType: params.sourceType,
      purchasedAmount: params.amount,
      remainingAmount: params.amount,
      purchasedAt,
      expiresAt,
    },
  });
}

/**
 * 현재 "환불 가능한" 유료 복주머니 총량을 반환한다(만료되지 않은 lot들의
 * remainingAmount 합). 관리자 조회 기능 전용 — 차감 로직(spendLuckPouch)은
 * 이 함수를 쓰지 않고 트랜잭션 내부에서 동일 조건을 직접 재계산한다(동시성
 * 안전을 위해 차감과 조회를 같은 쿼리로 묶지 않음).
 */
export async function getRefundEligiblePouchAmount(
  tx: Tx,
  userId: number
): Promise<{ totalRefundable: number; lots: Array<{ id: number; sourceType: string; remainingAmount: number; purchasedAt: Date; expiresAt: Date; paymentId: number | null }> }> {
  const lots = await tx.pouchPurchaseLot.findMany({
    where: { userId, expiresAt: { gt: new Date() }, remainingAmount: { gt: 0 } },
    orderBy: { purchasedAt: "asc" },
    select: { id: true, sourceType: true, remainingAmount: true, purchasedAt: true, expiresAt: true, paymentId: true },
  });
  const totalRefundable = lots.reduce((sum, l) => sum + l.remainingAmount, 0);
  return { totalRefundable, lots };
}

/**
 * [복주머니 사용 구간표] 복주머니(Wallet/POINT) 차감 전용 헬퍼.
 * earnLuckPouch류와 대칭되는 지출 헬퍼로, 잔액이 부족하면 예외를 던지지 않고
 * { ok: false } 를 반환한다(호출부에서 사용자 친화적 안내 메시지로 변환하기 쉽도록).
 * 잔액이 충분하면 지갑 balance를 amount만큼 차감하고 PointHistory(type: "spend")를
 * 기록한다. 일일 상한(clipToDailyCap)은 "적립"에만 적용되는 규칙이므로 사용(차감)에는
 * 관여하지 않는다.
 *
 * [유료/무료 분리 — 2026-12] balance 차감과 별개로, "무료분 우선 소진 → 부족하면
 * 유료 lot을 오래된 것부터 차감"하는 순서로 PouchPurchaseLot.remainingAmount도
 * 함께 갱신한다. 무료분이란 "Wallet.balance 중 아직 만료되지 않은 구매 lot들의
 * remainingAmount 합을 뺀 나머지"로 정의하며, 별도 필드로 저장하지 않고 항상
 * 이 함수 호출 시점에 재계산한다(두 값이 따로 저장되면 불일치가 생길 수 있으므로).
 */
export async function spendLuckPouch(
  tx: Tx,
  params: { userId: number; amount: number; sourceType: string; sourceId?: number; memo: string }
): Promise<{ ok: boolean; balanceAfter: number | null; reason?: "INSUFFICIENT_BALANCE" }> {
  if (params.amount <= 0) {
    const wallet = await tx.wallet.findFirst({ where: { userId: params.userId, currencyType: "POINT", deletedAt: null } });
    return { ok: true, balanceAfter: wallet?.balance ?? 0 };
  }

  const wallet = await getWalletOrCreate(tx, params.userId);
  if (wallet.balance < params.amount) {
    return { ok: false, balanceAfter: wallet.balance, reason: "INSUFFICIENT_BALANCE" };
  }

  // 유료 lot(만료 안 된 것, 오래된 순)을 조회해 "무료분 우선, 그다음 유료분
  // 오래된 것부터" 순서로 얼마를 어느 lot에서 뺄지 계산한다(실제 UPDATE는
  // 아래에서 수행 — 조회와 갱신 사이 레이스는 이 함수가 이미 호출부의
  // prisma.$transaction 안에서 실행된다는 전제로 트랜잭션 격리에 맡긴다,
  // 기존 코드베이스 전체가 동일한 전제를 따름).
  const activeLots = await tx.pouchPurchaseLot.findMany({
    where: { userId: params.userId, expiresAt: { gt: new Date() }, remainingAmount: { gt: 0 } },
    orderBy: { purchasedAt: "asc" },
  });
  const paidRemainingTotal = activeLots.reduce((sum, l) => sum + l.remainingAmount, 0);
  const freeAmount = Math.max(0, wallet.balance - paidRemainingTotal);

  let remainingToDeduct = params.amount;
  const freeDeduct = Math.min(remainingToDeduct, freeAmount);
  remainingToDeduct -= freeDeduct;

  for (const lot of activeLots) {
    if (remainingToDeduct <= 0) break;
    const deductFromLot = Math.min(remainingToDeduct, lot.remainingAmount);
    if (deductFromLot <= 0) continue;
    await tx.pouchPurchaseLot.update({
      where: { id: lot.id },
      data: { remainingAmount: lot.remainingAmount - deductFromLot },
    });
    remainingToDeduct -= deductFromLot;
  }
  // remainingToDeduct가 0보다 크게 남는 경우는 wallet.balance >= amount 체크를
  // 이미 통과했는데도 lot 합계가 모자라는 상황(예: lot 도입 이전 적립/지급된
  // 구버전 데이터와의 경계)뿐이다 — 이 경우에도 Wallet.balance 차감 자체는
  // 기존과 동일하게 그대로 진행한다(사용자 경험에 영향 없음, 환불 추적
  // 정확도만 약간 보수적으로 낮아질 뿐 — 미출시 상태라 실제로는 발생하지 않음).

  const balanceAfter = wallet.balance - params.amount;
  await tx.wallet.update({ where: { id: wallet.id }, data: { balance: balanceAfter, balanceSyncedAt: new Date() } });
  await tx.pointHistory.create({
    data: {
      walletId: wallet.id,
      userId: params.userId,
      amount: -params.amount,
      type: "spend",
      sourceType: params.sourceType,
      sourceId: params.sourceId ?? null,
      balanceAfter,
      memo: params.memo,
    },
  });

  return { ok: true, balanceAfter };
}

/**
 * [재화 구조 정리 - 재연결] LuckPouchRule(ruleType="spend")에서 actionType에 해당하는
 * 현재 금액을 읽어온다. 관리자가 "복주머니관리" 화면에서 언제든 값을 바꿀 수 있도록,
 * 응원(cheer)/공감(empathize)/글강조(highlight)/노출강화(expose_boost) 등 신규 유료
 * 액션의 금액은 반드시 이 함수를 통해서만 읽어야 한다(엔드포인트에 하드코딩 금지 —
 * "관리자는 값만 조정, 구조는 고정" 원칙). 규칙이 없거나 비활성화된 경우에만 fallback을
 * 사용한다(seed 삭제/오류로 인한 기능 정지 방지용 안전장치).
 */
export async function getSpendRuleAmount(tx: Tx, actionType: string, fallback: number): Promise<number> {
  const rule = await tx.luckPouchRule.findFirst({
    where: { ruleType: "spend", actionType, isActive: true, deletedAt: null },
    orderBy: { displayPriority: "asc" },
  });
  return rule && rule.amount > 0 ? rule.amount : fallback;
}

// ══════════════════════════════════════════════════════════════════
// [복주머니 정책표 재정리 - 2026] 정책 기반 지급 횟수 강제(checkPolicyEligibility)
//
// [배경] PointPolicy.dailyLimit 필드는 스키마에 존재하지만, 지금까지 attendance
// API의 "규칙 없을 때 폴백 금액 조회" 용도로만 읽혔을 뿐, 실제로 "오늘 이미 N회
// 지급했으므로 더 이상 지급하지 않는다"를 강제하는 공용 로직이 없었다(신규
// sourceType: first_login_reward — 평생 1회, wish_reward — 1일 1회, review_reward
// — 상담 세션당 1회 등을 구현하려면 이 강제 로직이 반드시 필요).
//
// [원칙] 이 함수는 "판정만" 한다(부수효과 없음, 지급 자체는 하지 않음).
// 호출부(각 API route)가 이 함수로 eligible을 먼저 확인한 뒤, true일 때만
// earnLuckPouch()/applyDailyCapAndEarn()을 호출하는 흐름을 따른다.
//
// scope="daily": 오늘(KST 00:00~24:00) 동안 해당 sourceType으로 지급된 PointHistory
//   행 개수가 PointPolicy.dailyLimit 이상이면 거부한다.
// scope="lifetime": 가입 이후 전체 기간 동안 해당 sourceType으로 지급된 행 개수가
//   dailyLimit(이 경우 "평생 허용 횟수"로 의미 재해석) 이상이면 거부한다.
//   (signup_reward=1회, first_login_reward=1회 등에 사용)
//
// sourceId가 주어지면(예: 상담 세션 id) "해당 sourceType+sourceId 조합"으로 이미
// 지급된 이력이 있는지를 우선 확인한다(review_reward의 "상담 1건당 1회" 원칙).
// dailyLimit 설정 여부와 무관하게 sourceId 중복은 항상 차단한다.
//
// [소원방 3대 개선 - scope 확장] 기존에는 "weekly"를 지원하지 않아
// Flutter가 scope:'weekly'를 보내도 실제로는 daily(1일 1회)로 판정되는
// 알려진 버그가 있었다(weekly_box_opening이 매일 지급되던 원인). 이제
// "weekly"를 KST 기준 "이번 주 월요일 00:00 ~ 다음 주 월요일 00:00"
// 구간으로 정식 지원한다(dailyLimit 필드명은 그대로 재사용 — 스키마
// 변경 없이 "이 판정 구간 안에서 N회"라는 의미로 해석).
// ══════════════════════════════════════════════════════════════════
export async function checkPolicyEligibility(
  tx: Tx,
  userId: number,
  sourceType: string,
  opts: { scope: "daily" | "weekly" | "lifetime"; sourceId?: number }
): Promise<{ eligible: boolean; reason?: "DAILY_LIMIT_REACHED" | "ALREADY_GRANTED"; dailyLimit?: number | null }> {
  if (opts.sourceId != null) {
    const existing = await tx.pointHistory.findFirst({
      where: { userId, sourceType, sourceId: opts.sourceId },
    });
    if (existing) {
      return { eligible: false, reason: "ALREADY_GRANTED" };
    }
  }

  const policy = await tx.pointPolicy.findUnique({ where: { sourceType } });
  const dailyLimit = policy?.dailyLimit ?? null;
  if (dailyLimit == null) {
    return { eligible: true, dailyLimit: null };
  }

  if (opts.scope === "lifetime") {
    const count = await tx.pointHistory.count({ where: { userId, sourceType } });
    return count >= dailyLimit
      ? { eligible: false, reason: "DAILY_LIMIT_REACHED", dailyLimit }
      : { eligible: true, dailyLimit };
  }

  if (opts.scope === "weekly") {
    const { start, end } = thisWeekRangeKst();
    const count = await tx.pointHistory.count({
      where: { userId, sourceType, createdAt: { gte: start, lt: end } },
    });
    return count >= dailyLimit
      ? { eligible: false, reason: "DAILY_LIMIT_REACHED", dailyLimit }
      : { eligible: true, dailyLimit };
  }

  const { start, end } = todayRangeKst();
  const count = await tx.pointHistory.count({
    where: { userId, sourceType, createdAt: { gte: start, lt: end } },
  });
  return count >= dailyLimit
    ? { eligible: false, reason: "DAILY_LIMIT_REACHED", dailyLimit }
    : { eligible: true, dailyLimit };
}

// ══════════════════════════════════════════════════════════════════
// [1000 복주머니 리퍼럴 보상 — 소비(consume) — 2026-12]
// InviteRewardClaim(guinji/gunghap 익명 웹 참여 시 발급된 "1건당 1000개"
// 클레임 티켓)을 신규 가입 트랜잭션(auth/signup, auth/social-login의
// 신규가입 분기) 안에서 소비한다. 발급은 각 join 라우트(guinji
// g/[token]/join, gunghap g/[token]/join)에서 이미 처리했으므로, 여기서는
// "유효한 클레임인지 확인 → CLAIMED로 전환 → earnLuckPouch 지급"만 한다.
//
// [원칙] "링크를 통해 설치+가입"한 경우에만 보상한다 — claimToken은 그
// 링크의 결과 화면에서만 발급되므로, 토큰을 모르면 애초에 호출 자체가
// 불가능하다(organic 가입과 자연 분리). 토큰이 이미 CLAIMED/EXPIRED거나
// 자체 만료 시각이 지났으면 조용히 보상 없이 넘어간다(가입 자체를 막지
// 않음 — 보상은 가입의 전제조건이 아니다).
// ══════════════════════════════════════════════════════════════════

/**
 * 신규 가입 트랜잭션 안에서 inviteClaimToken을 소비해 1000 복주머니를
 * 지급한다. 유효하지 않은/이미 소비된/만료된 토큰이면 지급 없이
 * `{ granted: false }`를 반환한다(가입 흐름을 막지 않음).
 */
export async function consumeInviteRewardClaim(
  tx: Tx,
  params: { claimToken: string; claimedUserId: number; claimedIp?: string | null }
): Promise<{ granted: false } | { granted: true; amount: number; balanceAfter: number }> {
  const claim = await tx.inviteRewardClaim.findUnique({ where: { claimToken: params.claimToken } });
  if (!claim) return { granted: false };
  if (claim.status !== "ISSUED") return { granted: false };
  if (claim.expiresAt.getTime() < Date.now()) return { granted: false };

  // [동시 소비 경쟁 방지] status가 여전히 "ISSUED"인 행만 조건부로
  // "CLAIMED"로 갱신한다 — updateMany의 count가 0이면 이미 다른 요청이
  // 먼저 소비한 것이므로 보상 없이 종료한다(중복 지급 0건 보장).
  const locked = await tx.inviteRewardClaim.updateMany({
    where: { id: claim.id, status: "ISSUED" },
    data: {
      status: "CLAIMED",
      claimedAt: new Date(),
      claimedUserId: params.claimedUserId,
      claimedIp: params.claimedIp ?? null,
    },
  });
  if (locked.count === 0) return { granted: false };

  const result = await earnLuckPouch(tx, {
    userId: params.claimedUserId,
    amount: claim.rewardAmount,
    sourceType: "invite_referral",
    sourceId: claim.id,
    memo: `초대 링크로 가입 +${claim.rewardAmount} 복주머니`,
  });

  // [invite_referral은 CAP_EXEMPT_SOURCE_TYPES에 포함 — 일일 상한
  // 클리핑 없이 항상 claim.rewardAmount 전액이 grantedAmount>0으로
  // 지급되므로 balanceAfter는 이론상 항상 number다. 방어적으로 null
  // 폴백만 0 처리한다(타입 시스템상 number|null이기 때문).
  return { granted: true, amount: claim.rewardAmount, balanceAfter: result.balanceAfter ?? 0 };
}
