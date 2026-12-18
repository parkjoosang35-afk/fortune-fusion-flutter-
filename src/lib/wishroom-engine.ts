// ══════════════════════════════════════════════════════════════════
// WishRoomEngine — 소원방(WishRoom) v2.6 서버 계산식의 단일 소스.
//
// [원본] design_handoff_sintong_wishroom_flutter/app/api.js (목 서버 = 서버 규칙의
// 정답지, [SERVER] 표시 부분). 이 파일은 그 목서버의 계산 로직을 TypeScript로
// 그대로 포팅한 것이다 — 수치·공식을 바꾸지 않는다(변경 시 docs/API_CONTRACT.md §6
// 과 data/wishroom_data.json을 함께 갱신해야 함).
//
// [카탈로그] LEVELS·DECAY·ITEMS·CHARACTERS·THEMES·SLOTS 등은
// src/data/wishroom_data.json(Flutter assets/wishroom/data/와 동일 파일)을
// 그대로 읽는다 — 앱과 서버가 같은 소스를 보므로 값이 어긋나지 않는다.
//
// prisma.$transaction 콜백 안에서 쓰는 것을 전제로 tx를 인자로 받는 함수들은
// luck-pouch-engine.ts 관례를 따른다.
// ══════════════════════════════════════════════════════════════════
import type { Prisma } from "@/generated/prisma/client";
import wishroomData from "@/data/wishroom_data.json";
import newOutfits from "@/data/outfits20.json";

export const NEW_OUTFITS = newOutfits;
export function namedOutfitFor(char: string, id: string) {
  return NEW_OUTFITS.find((o) => o.id === id && char === (o.gender === 'F' ? 'F00' : 'M00'));
}
import { earnLuckPouch } from "./luck-pouch-engine";

type Tx = Prisma.TransactionClient;

// ---------------- 카탈로그 타입 ----------------
export interface WrLevel {
  lv: number;
  name: string;
  pts: number;
  change: string;
  fx: string;
}
export interface WrDecayTier {
  minDays: number;
  brightness: number;
  label: string;
  badge: boolean;
  push?: boolean;
}
export interface WrItemEffect {
  type: "devo" | "support" | "cool" | "daily" | "pouch" | "decay";
  v: number;
}
export interface WrItemDef {
  id: string;
  slot: string;
  name: string;
  price?: number | null;
  owned?: boolean;
  freeTier?: boolean;
  glow?: string;
  img?: string;
  kind?: string;
  s?: number;
  aura?: string;
  effect?: WrItemEffect;
  desc?: string;
  theme?: string;
  tier?: string;
  glyph?: string;
  hanja?: string;
  color?: string;
  reward?: number;
}
export interface WrCharacterDef {
  id: string;
  code: string;
  name: string;
  title: string;
  grade: string;
  gender: string;
  emblem?: string;
  price: number;
  behaviors: string[];
  job?: string;
  type?: string;
  personality?: string;
  likes?: string;
  aura?: string;
  line?: string;
}
export interface WrSlotDef {
  id: string;
  label: string;
  max: number;
  glyph: string;
}

interface WishRoomDataShape {
  LEVELS: WrLevel[];
  DECAY: WrDecayTier[];
  // [v5 S1] ⚠️ dailyLimit/cooldownSec 필드명은 그대로 유지하되 의미가 바뀌었다(CHECKLIST.md v5
  // S1 지시 — 앱 수정 최소화 목적). dailyLimit: 10회→1회. cooldownSec: "쿨타임(초)" 개념
  // 자체가 폐기되어 항상 0(필드만 유지). holdMs/holdMinMs/streakAt/streakBonus는 v5 신규
  // (3초 hold 검증 + 7일 연속 보너스, 구 bonusAt=10회/bonusPouch 폐기).
  DEVOTION_RULE: { dailyLimit: number; cooldownSec: number; holdMs: number; holdMinMs: number; streakAt: number; streakBonus: number };
  // [v5 S2 신규] 매핑표 00-C UNLOCK SPEC — dayN(방 생성일부터 경과일) 기준 기능별 열림 문턱.
  UNLOCK: { guardian: number; decor: number; together: number; wardrobe: number; theme: number; wallpaper: number; shop: number };
  // [v5 신규] 소원 목표일 시트(21/49/100/없음)
  GOALS: number[];
  // [v5 신규] 복주머니 적립 세부 수치(매핑표 03장 pouch)
  POUCH: { pray: number; cheer: number; cheerMax: number; streak7: number; ad: number; adMax: number; welcome: number; won: number; dispatch: Record<string, number>; dispatchRecv: number; dispatchRecvMax: number };
  // [v5 신규] 각종 상한값(매핑표 03장 limits)
  LIMITS: { textMin: number; textMax: number; holdMinMs: number; adCooldownSec: number; cheerPerRoom: number; reportHide: number; txnKeep: number; msgMax: number; msgPerDay: number; msgPerMin: number; giftOptions: number[]; giftPerDay: number; giftNewDays: number; giftNewPerDay: number };
  CHARACTERS: WrCharacterDef[];
  SLOTS: WrSlotDef[];
  ITEMS: WrItemDef[];
  WISH_COLORS: Array<{ id: string; label: string; hanja: string; color: string; deep: string; desc: string }>;
  PAPERS: Array<{ id: string; label: string; bg: string[]; ink: string; sub: string }>;
  THEMES: Array<{ id: string; label: string; glyph: string; hanja: string; sub: string; color: string; deep: string; light: string; desc: string; room: string; outfitHint?: string }>;
  OUTFIT_ART: Record<string, Record<string, string>>;
  OUTFIT_PRICE: Record<string, number>;
  THEME_ITEMS?: unknown;
  TIER?: unknown;
  RITUAL: Record<string, { verb: string; icon: string; pose: string; done: string; src: string; lines: Array<[string, string | null]>; quotes: Array<[string, string]> }>;
  POSE_ART: Record<string, string>;
  EFFECT_CAP: { devo: number; support: number; cool: number; daily: number; pouch: number; decay: number };
  EFFECT_LABEL?: unknown;
  EFFECT_SHORT?: unknown;
  SUPPORT_REWARDS: Array<{ at: number; reward: string; icon: string; item: string; desc: string }>;
  EARN: Array<{ id: string; label: string; amount: number; limit: number; sub: string; auto?: boolean }>;
  WISH_TEMPLATES?: unknown;
  SEED_ROOMS?: unknown;
  SEED_COMMENTS?: unknown;
  NICKS: string[];
}

export const WR: WishRoomDataShape = wishroomData as unknown as WishRoomDataShape;

const DAY_MS = 86400000;

// ---------------- 시간 ----------------
/** KST 자정 기준 날짜 문자열 'YYYY-MM-DD' */
export function kstDate(t: number = Date.now()): string {
  return new Date(t + 9 * 3600e3).toISOString().slice(0, 10);
}

/** 'YYYY-MM-DD' 두 날짜 사이의 일수 차 (KST 날짜 기준) */
export function dayDiff(from: string, to: string): number {
  return Math.round((Date.parse(to + "T00:00:00Z") - Date.parse(from + "T00:00:00Z")) / DAY_MS);
}

export function addYears(d: string, y: number): string {
  const [Y, M, D2] = d.split("-").map(Number);
  const t = new Date(Date.UTC(Y + y, M - 1, D2));
  return t.toISOString().slice(0, 10);
}

/** 두 Date 사이의 "일수 경과"(절대 ms 차이 기준, absentDays 계산용) */
export function daysBetween(from: Date, to: Date): number {
  return Math.floor((to.getTime() - from.getTime()) / DAY_MS);
}

// [QA 14건 — #3] "함께빌기" 목록 익명화용 연령대 계산. UserProfile.birthDate('YYYY-MM-DD',
// 실제 가입자 데이터 — 신규/발명 금지, 있는 값만 사용)에서 "20대/30대…" 10년 단위 밴드만
// 뽑아낸다. 생일(월/일)까지는 고려하지 않는 연 단위 근사(이 용도엔 그걸로 충분 —
// 신당 사주 계산처럼 정밀 만나이가 필요한 기능이 아니다). birthDate가 없거나 형식이
// 비정상이면 null(호출부가 "익명" 폴백을 결정) — 절대 임의의 연령대를 지어내지 않는다.
export function ageBand(birthDate: string | null | undefined, nowMs: number = Date.now()): string | null {
  if (!birthDate) return null;
  const y = Number(birthDate.slice(0, 4));
  if (!Number.isFinite(y) || y < 1900) return null;
  const age = new Date(nowMs).getFullYear() - y;
  if (age < 10) return null; // 10세 미만은 밴드 표기 대상 아님 — 익명 폴백.
  const decade = Math.floor(age / 10) * 10;
  return decade >= 70 ? "70대 이상" : `${decade}대`;
}

// [QA 14건 — #3] region(WishRoom.region)은 스키마엔 있으나 어떤 생성/수정 라우트도 값을
// 채우지 않아(전수 grep 확인) 실제 방은 항상 빈 문자열이다 — "발명 금지" 원칙상 없는
// region을 지어낼 수 없으므로, 있는 신호(ageBand)만으로 최대한 정직하게 구성하고 그마저
// 없으면 "익명"으로 떨어진다. (src/app/api/public/wishes/[id]/comments/route.ts 26-28행의
// 동일 전례 — 그때는 region/ageBand 필드 자체가 없어 전면 보류했으나, 지금은 ageBand만은
// UserProfile.birthDate로 정직하게 계산 가능해졌으므로 그 범위 안에서만 구현한다.)
export function anonLabel(region: string | null | undefined, birthDate: string | null | undefined, nowMs: number = Date.now()): string {
  const r = region?.trim() || null;
  const band = ageBand(birthDate, nowMs);
  if (r && band) return `${r} · ${band}`;
  if (band) return band;
  if (r) return r;
  return "익명";
}

// ---------------- 레벨 · 포인트 ----------------
// [v5 S1 변경] ⚠️ "정성은 돈으로 못 삼"(매핑표 00-A 원칙 ⑤) — 레벨은 이제 순수하게
// "기도한 날 수"(= devotionCount, app3/flow.js의 n)로만 정해진다. WR.LEVELS[].pts는
// 더 이상 "성장 포인트 문턱"이 아니라 "기도한 날 수 문턱"(1·3·5·7·10·14·21·30·40·50)이다
// — 데이터 교체는 wishroom_data.json에서 끝났고, 여기 함수 두 개는 의미만 바뀌었을 뿐
// 시그니처는 그대로라 호출부(devotions/route.ts 등)를 바꿀 필요가 없다.
export function levelOf(prayedDays: number): number {
  let l = 1;
  for (const L of WR.LEVELS) {
    if (prayedDays >= L.pts) l = L.lv;
  }
  return l;
}

/** app3/flow.js stageIdx(n) 1:1 — 기도한 날 수(n) 기준 stage 인덱스(0-based, -1=기도 전). */
export function stageIdxOf(prayedDays: number): number {
  if (prayedDays <= 0) return -1;
  let idx = 0;
  WR.LEVELS.forEach((L, i) => {
    if (prayedDays >= L.pts) idx = i;
  });
  return idx;
}

export function levelDef(lv: number): WrLevel {
  return WR.LEVELS[Math.max(0, Math.min(WR.LEVELS.length - 1, lv - 1))];
}

/**
 * [v5 S1 변경] ⚠️ 레벨 산정 기준 = 기도한 날 수(devotionCount)만 반영한다(구: 정성 +
 * 응원×0.5 + 받은 복주머니×10 + bonusPts 합산 — "정성을 돈으로 살 수 있던" 구조를
 * 매핑표 00-A 원칙 ⑤에 따라 폐기). supportCount/pouchReceived/bonusPts 파라미터는
 * 호출부(devotions/supports route) 수정을 최소화하기 위해 시그니처만 유지하고
 * 계산에는 더 이상 사용하지 않는다 — 통계 표시용 컬럼은 여전히 별도로 누적된다.
 */
export function calcPoints(params: { devotionCount: number; supportCount: number; pouchReceived: number; bonusPts: number }): number {
  return params.devotionCount;
}

// ---------------- 감쇠 ----------------
// [v5 S1] 함수 로직은 그대로, WR.DECAY 데이터만 .8/.62/.48(최저 .48, 31일 티어 삭제)로 교체됨
// (wishroom_data.json 참고) — 이 함수는 수정할 필요가 없었다.
export function decayOf(days: number): WrDecayTier {
  let s = WR.DECAY[0];
  for (const d of WR.DECAY) {
    if (days >= d.minDays) s = d;
  }
  return s;
}

// ---------------- [v5 S2] 날짜별 열림(UNLOCK) — 매핑표 00-C UNLOCK SPEC 1:1 ----------------
// app3/flow.js의 open(k)/pending 로직을 그대로 포팅. "열림"은 저장하지 않고 매 요청 시
// dayN/prayedN으로부터 계산한다(순수 함수) — "ack(승인)했는지"만 WishRoom.unlockedJson에
// 영속 기록한다. pending 카드는 하루 1장만 보여주기 위해 lastUnlockAckDay로 오늘 이미
// 하나를 봤는지 판정한다.
export const UNLOCK_ORDER = ["guardian", "decor", "together", "wardrobe", "theme", "shop"] as const;
export type UnlockKey = (typeof UNLOCK_ORDER)[number] | "wallpaper";

export function parseUnlockedAcked(json: string | null): string[] {
  if (!json) return [];
  try {
    const arr = JSON.parse(json);
    return Array.isArray(arr) ? arr.filter((x) => typeof x === "string") : [];
  } catch {
    return [];
  }
}
export function serializeUnlockedAcked(acked: string[]): string {
  return JSON.stringify(acked);
}

/** open(k) = 소원 있음(= 방 존재 자체로 항상 true) AND 기도 1번 이상 AND dayN >= UNLOCK[k] */
export function isUnlocked(key: UnlockKey, dayN: number, prayedN: number): boolean {
  if (prayedN <= 0) return false;
  return dayN >= WR.UNLOCK[key];
}

export interface UnlockView {
  dayN: number;
  prayedN: number;
  stage: number; // app3/flow.js stageIdx(n) — 0-based, -1 = 기도 전
  unlocked: UnlockKey[]; // 현재 시점에 열려 있는 전체 키(ack 여부 무관)
  pendingUnlock: UnlockKey | null; // 열렸지만 아직 ack 안 한 것 중 순서상 첫 번째, 하루 1장만
  lastUnlockAckDay: string | null;
}

export function computeUnlockView(params: { createdAtMs: number; devotionCount: number; unlockedJson: string | null; lastUnlockAckDay: string | null; nowMs: number }): UnlockView {
  const dayN = Math.max(1, Math.floor((params.nowMs - params.createdAtMs) / DAY_MS) + 1);
  const prayedN = params.devotionCount; // v5: devotionCount = "기도한 날 수"(prayedN)
  const stage = stageIdxOf(prayedN);
  const acked = parseUnlockedAcked(params.unlockedJson);
  // [4-B 후속 — 대표님 판정 CHECKLIST.md "잠금은 사용자 단위, 새 소원에서도 유지"]
  // 매핑표 00-C "새 소원을 시작해도 이미 열린 기능은 다시 잠그지 않습니다". params.unlockedJson은
  // 이제 사용자 단위(WishRoomUserState.unlockedJson)로 전달되므로, "지금 방 날짜로 열린 것
  // (isUnlocked) ∪ 이 사용자가 이전에 연 것(acked)"의 합집합을 최종 unlocked로 쓴다 —
  // 00-A 핵심 우선 원칙에 따라 프로토타입(app3/flow.js open())의 "방 날짜만으로 계산"
  // 방식은 따르지 않는다(그건 프로토타입의 누락이었음).
  const unlockedCore = UNLOCK_ORDER.filter((k) => isUnlocked(k, dayN, prayedN) || acked.includes(k));
  const today = kstDate(params.nowMs);
  // [매핑표 00-C] "하루 1장만" — 오늘 이미 하나를 ack했으면 다음 카드는 보류.
  const alreadyAckedToday = params.lastUnlockAckDay === today;
  // acked에 이미 들어있는 키는 unlocked에 포함돼 있어도 `!acked.includes(k)`에서 걸러지므로,
  // 새 소원에서 "이미 연 기능"에 대한 열림 카드가 다시 뜨는 일은 없다(대표님 판정 "새
  // 소원에서는 열림 카드를 다시 보여주지 않습니다" 충족).
  const pendingUnlock = prayedN > 0 && !alreadyAckedToday ? unlockedCore.find((k) => !acked.includes(k)) ?? null : null;
  // [QA 14건 — #2 버그수정] 'wallpaper'는 UNLOCK_ORDER(ack/pendingUnlock 카드 대상)에
  // 없어 이 함수가 돌려주는 unlocked[]에 한 번도 포함되지 못했다 — Flutter
  // room.isFeatureUnlocked('wallpaper')가 항상 false가 되어, 65일째에도 "1일 뒤에
  // 열려요"(음수 차이를 max(1,·)로 바닥 처리한 값)로 보이는 버그의 원인이었다.
  // wallpaper는 열림 카드(UnlockCard)가 없는 항목이라 ack가 필요 없고, dayN은
  // 시간에 따라 감소하지 않으므로 "한 번 열리면 사용자 단위로 유지"는 이 순수
  // 계산만으로 자동 충족된다 — pendingUnlock 계산(위 줄)에는 영향을 주지 않도록
  // 최종 unlocked 배열에만 별도로 추가한다.
  const unlocked = isUnlocked('wallpaper', dayN, prayedN) ? [...unlockedCore, 'wallpaper' as UnlockKey] : unlockedCore;
  return { dayN, prayedN, stage, unlocked, pendingUnlock: pendingUnlock ?? null, lastUnlockAckDay: params.lastUnlockAckDay };
}

/**
 * [v5 S2 신규] POST .../unlock-ack {key} — app3/flow.js `ack(k)` 1:1 포팅.
 * "ack(승인)"이란 "열림 카드를 봤다"는 사용자 확인 — 열림 자체(isUnlocked)는 이미
 * dayN/prayedN만으로 항상 계산되는 순수 함수이고, 여기서는 그 카드를 "이미 봤다"는
 * 사실만 WishRoom.unlockedJson에 영속 기록한다.
 *
 * - key가 아직 열리지 않았으면(dayN < UNLOCK[key] 또는 기도 전) 409 LOCKED를 던진다
 *   (매핑표 00-C "잠긴 기능 호출 시 LOCKED 에러").
 * - 이미 ack된 key를 다시 ack해도 에러 없이 멱등하게 통과한다(app3/flow.js ack()도
 *   `if (!S.acked.includes(k))`로 조용히 무시 — 네트워크 재시도 등으로 중복 호출돼도
 *   안전해야 함).
 * - key === 'decor'를 "처음" ack할 때만 평생 1회 🧧 WELCOME 보너스 지급 대상임을
 *   grantWelcome=true로 알려준다(실제 지급은 호출부가 earnLuckPouch로 수행 —
 *   이 함수는 트랜잭션에 접근하지 않는 순수 함수로 유지).
 */
/**
 * [4-B 후속 — 대표님 판정 "잠금은 사용자 단위, 새 소원에서도 유지"] 이 사용자가 평생
 * 동안 ack한 열림 키 목록(WishRoomUserState.unlockedJson/lastUnlockAckDay)을 가져온다.
 * 과거엔 WishRoom(방 단위) 컬럼에서 읽었는데, 새 방을 만들 때마다 이 값이 초기화돼
 * 이미 열렸던 기능이 다시 잠기는 버그가 있었다(매핑표 00-C 위반 — 프로토타입 app3/
 * flow.js가 방 날짜로만 계산하던 걸 그대로 포팅한 결과였다). 사용자 행(WishRoomUserState)이
 * 아직 없으면(가입만 하고 아직 소원방을 만든 적 없는 극히 드문 경로) 빈 상태로 취급한다
 * — 실제 생성은 getOrCreateUserState(_shared.ts)가 다른 진입점(POST /wish-rooms,
 * GET /wish-rooms/me 등)에서 이미 보장하므로 여기서 새로 만들 필요는 없다.
 */
export async function getUserUnlockState(tx: Tx, userId: number): Promise<{ unlockedJson: string | null; lastUnlockAckDay: string | null }> {
  const state = await tx.wishRoomUserState.findUnique({ where: { userId }, select: { unlockedJson: true, lastUnlockAckDay: true } });
  return { unlockedJson: state?.unlockedJson ?? null, lastUnlockAckDay: state?.lastUnlockAckDay ?? null };
}

export function applyUnlockAckOrThrow(params: { key: string; dayN: number; prayedN: number; unlockedJson: string | null }): { unlockedJson: string; grantWelcome: boolean } {
  if (!(UNLOCK_ORDER as readonly string[]).includes(params.key)) {
    throw new WishRoomError(400, "INVALID_KEY", "올바르지 않은 열림 항목이에요");
  }
  const key = params.key as UnlockKey;
  if (!isUnlocked(key, params.dayN, params.prayedN)) {
    throw new WishRoomError(409, "LOCKED", "아직 열리지 않았어요");
  }
  const acked = parseUnlockedAcked(params.unlockedJson);
  const grantWelcome = key === "decor" && !acked.includes(key);
  if (!acked.includes(key)) acked.push(key);
  return { unlockedJson: serializeUnlockedAcked(acked), grantWelcome };
}

// ---------------- [S3 신규] 수호자에게 맡기기(代願, Entrust) ----------------
// app3/entrust.jsx Entrust3 · flow.js API.pay(kind:'entrust')/cancelEntrust()/ackEntrust() 1:1 포팅.
// "날" 단위는 WishRoom의 dayN(= computeUnlockView().dayN, 방 생성일부터 경과일)과 동일 체계를
// 쓴다 — entrust.startDay/endDay도 전부 이 dayN 좌표계의 정수다.
export const ENTRUST_DAYS = [1, 3, 7] as const;
export type EntrustDays = (typeof ENTRUST_DAYS)[number];

/** 하루 50 · 사흘 120 · 이레 250(복주머니) — wishroom_data.json POUCH.dispatch 표를 그대로 사용. */
export function entrustPriceFor(days: number): number {
  const table = WR.POUCH.dispatch as Record<string, number>;
  return table[String(days)] ?? 0;
}

export interface EntrustRow {
  id: number;
  guardian: string;
  days: number;
  price: number;
  startDay: number;
  endDay: number;
  status: string; // active | cancelled | done | acked
  cancelDay: number | null;
  refund: number | null;
}

export interface EntrustView {
  entrustNow: EntrustRow | null; // 오늘 진행중(startDay <= dayN < endDay, status='active')
  entrustNext: EntrustRow | null; // 예약됨(startDay > dayN, status='active')
  entrustDone: EntrustRow | null; // 기간 끝났지만 아직 ack 안 함(dayN >= endDay, status='active')
}

/** app3/flow.js view()의 entrustNow/entrustNext/entrustDone 산출 로직 1:1. */
export function computeEntrustView(entrusts: EntrustRow[], dayN: number): EntrustView {
  const active = entrusts.filter((e) => e.status === "active");
  const entrustNow = active.find((e) => e.startDay <= dayN && dayN < e.endDay) ?? null;
  const entrustNext = active.find((e) => e.startDay > dayN) ?? null;
  const entrustDone = active.find((e) => dayN >= e.endDay) ?? null;
  return { entrustNow, entrustNext, entrustDone };
}

/**
 * POST .../entrust 검증 — flow.js API.pay(kind:'entrust') 순서 그대로:
 * ALREADY_PRAYED_TODAY(오늘 이미 직접 기도했는데 오늘부터 맡기려는 경우만 막음 — 내일부터는 허용) →
 * ACTIVE_EXISTS(이미 진행중/예약된 맡기기가 있음) → OVER_LIMIT(지원 범위 밖 days) →
 * CONSECUTIVE(끝난 다음 날부터만 다시 맡길 수 있음 — 가장 최근 entrust의 endDay 이후만 허용) →
 * GUARDIAN_BUSY(그 수호자가 지금 다른 방에 파견 중이면 못 맡김).
 */
export function validateEntrustOrThrow(params: {
  days: number;
  startsToday: boolean; // true=오늘부터, false=내일부터
  dayN: number;
  devotedToday: boolean; // 오늘 이미 직접 기도했는지(devotionsToday 플래그)
  existing: EntrustView;
  lastEntrustEndDay: number | null; // 가장 최근(가장 늦게 끝난) entrust의 endDay, 없으면 null
  guardianAway: boolean; // 그 수호자가 지금 dispatch로 다른 방에 나가 있는지
}): { price: number; startDay: number; endDay: number } {
  if (!(ENTRUST_DAYS as readonly number[]).includes(params.days)) {
    throw new WishRoomError(400, "OVER_LIMIT", "하루 · 사흘 · 이레 중에서 골라주세요");
  }
  const startDay = params.startsToday ? params.dayN : params.dayN + 1;
  if (params.startsToday && params.devotedToday) {
    throw new WishRoomError(409, "ALREADY_PRAYED_TODAY", "오늘은 이미 직접 기도했어요 · 내일부터 맡길 수 있어요");
  }
  if (params.existing.entrustNow || params.existing.entrustNext) {
    throw new WishRoomError(409, "ACTIVE_EXISTS", "이미 맡겨 둔 기간이 있어요");
  }
  if (params.lastEntrustEndDay != null && startDay <= params.lastEntrustEndDay) {
    throw new WishRoomError(409, "CONSECUTIVE", "맡기기가 끝난 다음 날부터 다시 맡길 수 있어요");
  }
  if (params.guardianAway) {
    throw new WishRoomError(409, "GUARDIAN_BUSY", "수호자가 다른 방에 가 있어요");
  }
  const price = entrustPriceFor(params.days);
  return { price, startDay, endDay: startDay + params.days };
}

/** 그만두기 환급 — refund = floor(price * left / days), left = endDay - max(dayN+1, startDay). */
export function computeEntrustCancelRefund(entrust: { price: number; days: number; startDay: number; endDay: number }, dayN: number): { cancelDay: number; refund: number } {
  const cancelDay = Math.max(dayN + 1, entrust.startDay);
  const left = Math.max(0, entrust.endDay - cancelDay);
  const refund = Math.floor((entrust.price * left) / entrust.days);
  return { cancelDay, refund };
}

// ---------------- [S3 신규] 찾아온 수호자 / 수호자 보내기(Dispatch) ----------------
// app3/visit.jsx Visit3 · entrust.jsx Received3 · flow.js API.visit()/visitsIn()/sendBack()/
// thanks()/ackDispatch()/recallDispatch() 1:1 포팅. 무료 · 하루 1곳 · 같은 방 주 1번.
export interface DispatchAwayRow {
  id: number;
  guardian: string;
  roomId: number;
  days: number;
  status: string; // asked | praying | done | recalled
  createdAtMs: number; // [S3] 방마다 dayN 좌표계가 달라 day 정수 대신 실제 경과시간(ms)으로 만료를 판정한다.
}

/**
 * 내 수호자 중 지금 다른 방에 파견 나가 있는(끝나지 않은) 것 — entrust GUARDIAN_BUSY 판정에도
 * 재사용. [S3] dispatch.endDay는 보내는 사람 기준 dayN 좌표계가 없어 의미가 없으므로,
 * "생성 후 days일(ms)이 지나지 않았고 status가 아직 praying/asked"인지로 판정한다
 * (days=1 고정이라 사실상 "보낸 지 24시간 이내").
 */
export function isGuardianAway(dispatches: DispatchAwayRow[], guardian: string, nowMs: number): boolean {
  return dispatches.some((d) => d.guardian === guardian && (d.status === "praying" || d.status === "asked") && nowMs < d.createdAtMs + d.days * DAY_MS);
}

/**
 * POST .../visit (수호자 보내기) 검증 — flow.js API.visit() 순서 그대로:
 * VISIT_OFF(받는 방이 visitPolicy='off'이고 답례도 아님) → THEME(테마 제한 방인데 테마 다름,
 * 답례 제외) → DAY_CAP(내가 오늘 이미 한 곳 보냄) → ROOM_WEEK(이 방엔 이번 주 이미 다녀옴) →
 * GUARDIAN_BUSY(그 수호자가 내 방을 지키고 있거나 이미 다른 곳에 가 있음).
 * ask = targetPolicy==='ask' && !isReply(동의 대기로 보낼지), 호출부가 status 결정에 사용.
 */
export function validateDispatchOrThrow(params: {
  targetPolicy: string; // 받는 방의 visitPolicy
  targetSameThemeOnly: boolean; // 받는 방이 "같은 분위기만" 제한을 걸었는지(현재 데이터엔 없으나 확장 대비)
  targetTheme: string;
  myTheme: string;
  isReply: boolean; // "받은 마음"에 대한 답례로 보내는 경우 정책/테마 제한을 건너뜀
  sentToAnyRoomToday: boolean; // 오늘 이미 어딘가에 한 곳 보냈는지(DAY_CAP)
  sentToThisRoomWithinWeek: boolean; // 이 방엔 최근 7일 내 이미 보낸 적 있는지(ROOM_WEEK)
  guardianGuardsMyRoom: boolean; // 보내려는 그 수호자가 지금 내 entrustNow를 지키고 있는지
  guardianAlreadyAway: boolean; // 그 수호자가 이미 다른 파견 중인지
}): { ask: boolean } {
  if (params.targetPolicy === "off" && !params.isReply) {
    throw new WishRoomError(403, "VISIT_OFF", "이 소원방은 조용히 빌고 싶어 해요");
  }
  if (params.targetSameThemeOnly && params.targetTheme !== params.myTheme && !params.isReply) {
    throw new WishRoomError(403, "THEME", "같은 방 분위기의 수호자만 받는 방이에요");
  }
  if (params.sentToAnyRoomToday) {
    throw new WishRoomError(409, "DAY_CAP", "수호자 방문은 하루 한 곳이에요 · 내일 또 보낼 수 있어요");
  }
  if (params.sentToThisRoomWithinWeek) {
    throw new WishRoomError(409, "ROOM_WEEK", "이 방엔 이번 주에 이미 다녀왔어요");
  }
  if (params.guardianGuardsMyRoom) {
    throw new WishRoomError(409, "GUARDIAN_BUSY", "그 수호자는 내 방을 지키고 있어요");
  }
  if (params.guardianAlreadyAway) {
    throw new WishRoomError(409, "GUARDIAN_BUSY", "그 수호자는 다른 곳에서 기도 중이에요");
  }
  const ask = params.targetPolicy === "ask" && !params.isReply;
  return { ask };
}

/**
 * 받는 쪽이 돌려보냄(recall) — 환급 = floor(price * 남은일수 / days), 현재 price=0이라 항상 0.
 * [S3] dispatch는 day 정수 좌표계가 없으므로 createdAt+days(ms) 기준 실제 경과시간으로 계산한다.
 */
export function computeDispatchRecallRefund(dispatch: { price: number; days: number; createdAtMs: number }, nowMs: number): { refund: number } {
  if (dispatch.price <= 0 || dispatch.days <= 0) return { refund: 0 };
  const endMs = dispatch.createdAtMs + dispatch.days * DAY_MS;
  const leftDays = Math.max(0, Math.ceil((endMs - nowMs) / DAY_MS));
  const refund = Math.floor((dispatch.price * leftDays) / dispatch.days);
  return { refund };
}

/**
 * 받은 마음(visitsIn) 적립 — flow.js RULES.pouch.dispatchRecv(3) per 건, 평생 상한
 * dispatchRecvMax(15)까지만. 호출부(POST .../thanks 또는 ack 시점)가 lifetimeEarned를
 * 조회해 이 함수로 "이번에 줄 금액"을 구한 뒤 earnLuckPouch로 실제 지급한다.
 */
export function dispatchRecvRewardAmount(lifetimeEarned: number): number {
  const per = WR.POUCH.dispatchRecv ?? 0;
  const cap = WR.POUCH.dispatchRecvMax ?? 0;
  if (lifetimeEarned >= cap) return 0;
  return Math.min(per, cap - lifetimeEarned);
}

// ---------------- 장착 아이템 기운 합산 [SERVER] ----------------
export interface EffectsResult {
  devo: number;
  support: number;
  cool: number;
  daily: number;
  pouch: number;
  decay: number;
  src: Array<{ id: string; name: string; type: string; v: number; match: boolean }>;
}

export interface EquipShape {
  CANDLE?: string;
  FLOWER?: string;
  BACKGROUND?: string;
  SPECIAL?: string;
  DECORATION?: string[];
  SEAL?: string[];
  THEME?: string[];
}

const ITEM_BY_ID = new Map(WR.ITEMS.map((i) => [i.id, i]));
export function findItem(id: string): WrItemDef | undefined {
  return ITEM_BY_ID.get(id);
}

// [QA 14건 — #12 신규] 수호자 코드(F00 등) → 실제 이름(하린 등) 조회. data/wishroom_data.json
// CHARACTERS[].name(발명 없음, 기존 캐릭터 카탈로그 그대로) — 알림 문구 "{이름}이(가) 찾아왔어요"에 사용.
const CHARACTER_BY_CODE = new Map(WR.CHARACTERS.map((c) => [c.code ?? c.id, c]));
export function findCharacter(code: string): WrCharacterDef | undefined {
  return CHARACTER_BY_CODE.get(code);
}

// [QA 14건 — #5 서버 이식] Flutter korean_josa.dart의 hasFinalConsonant/josaIGa와 완전히
// 동일한 유니코드 한글 완성형(가=0xAC00~힣=0xD7A3) 코드포인트 판정 — "{수호자 이름}이(가)
// 찾아왔어요" 알림 문구용. 발명 없이 수학적으로 결정되는 값이라 어떤 이름이 와도 정확하다.
export function josaIGa(text: string): string {
  if (!text) return "가";
  const code = text.charCodeAt(text.length - 1);
  if (code < 0xac00 || code > 0xd7a3) return "가";
  return (code - 0xac00) % 28 !== 0 ? "이" : "가";
}

/** 장착 아이템 effect 합. aura === wishColor 이면 ×1.5(all 제외). 항목별 EFFECT_CAP 적용. [SERVER] */
export function effectsOf(equip: EquipShape, wishColor: string): EffectsResult {
  const ids = [
    equip.CANDLE,
    equip.FLOWER,
    equip.BACKGROUND,
    equip.SPECIAL,
    ...(equip.DECORATION || []),
    ...(equip.SEAL || []),
    ...(equip.THEME || []),
  ].filter((x): x is string => !!x);

  const sum = { devo: 0, support: 0, cool: 0, daily: 0, pouch: 0, decay: 0 };
  const src: EffectsResult["src"] = [];

  for (const id of ids) {
    const it = findItem(id);
    if (!it || !it.effect) continue;
    const match = it.aura === "all" || (!!wishColor && it.aura === wishColor);
    const v = it.effect.type === "daily" ? it.effect.v : Math.round(it.effect.v * (match && it.aura !== "all" ? 1.5 : 1));
    if (it.effect.type === "decay") sum.decay = Math.max(sum.decay, v);
    else (sum as Record<string, number>)[it.effect.type] += v;
    src.push({ id, name: it.name, type: it.effect.type, v, match: match && it.aura !== "all" });
  }

  (Object.keys(sum) as Array<keyof typeof sum>).forEach((k) => {
    sum[k] = Math.min(sum[k], WR.EFFECT_CAP[k]);
  });

  return { ...sum, src };
}

// ---------------- 텍스트 필터 · 봉인일 검증 [SERVER] ----------------
export class WishRoomError extends Error {
  status: number;
  code: string;
  extra: Record<string, unknown>;
  constructor(status: number, code: string, message: string, extra: Record<string, unknown> = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }
}

const PROFANITY = ["씨발", "시발", "병신", "개새", "fuck", "광고문의", "카톡친추"];
const PII_PATTERNS = [/01[016789][- .]?\d{3,4}[- .]?\d{4}/, /\d{2,3}-\d{3,4}-\d{4}/, /(로|길)\s?\d+/, /(동|호)\s?\d{2,4}호?/];

export function filterText(text: string | undefined | null, force: boolean): void {
  if (!text || !text.trim()) throw new WishRoomError(400, "EMPTY", "내용을 적어주세요");
  if (PROFANITY.some((w) => text.toLowerCase().includes(w))) {
    throw new WishRoomError(422, "FILTERED", "담을 수 없는 표현이 포함되어 있어요");
  }
  if (!force && PII_PATTERNS.some((rx) => rx.test(text))) {
    throw new WishRoomError(422, "PII_WARNING", "전화번호나 주소처럼 보이는 내용이 있어요");
  }
}

export function checkSealDate(s: string | null | undefined): string {
  const today = kstDate();
  if (!s || !/^\d{4}-\d{2}-\d{2}$/.test(s)) {
    throw new WishRoomError(400, "SEAL_DATE_REQUIRED", "봉인 날짜를 골라주세요");
  }
  if (dayDiff(today, s) < 1) {
    throw new WishRoomError(400, "SEAL_DATE_PAST", "봉인 날짜는 오늘 이후로 골라주세요");
  }
  if (s > addYears(today, 3)) {
    throw new WishRoomError(400, "SEAL_DATE_TOO_FAR", "봉인 날짜는 3년 이내로 골라주세요");
  }
  return s;
}

// ---------------- 후기 어뷰징 검사 [SERVER] ----------------
export function reviewAbuseFlags(text: string, recentTexts: string[], recentCount60s: number): string[] {
  const t = (text || "").trim();
  const s = t.replace(/\s/g, "");
  const flags: string[] = [];
  if (s.length < 20) flags.push("TOO_SHORT");
  if (/(.)\1{5,}/.test(s)) flags.push("REPEAT_CHAR");
  if (/^[0-9]+$/.test(s)) flags.push("NUMBERS_ONLY");
  const jamoCount = (s.match(/[ㄱ-ㅎㅏ-ㅣ]/g) || []).length;
  if (/^[ㄱ-ㅎㅏ-ㅣ]+$/.test(s) || jamoCount > s.length * 0.4) flags.push("JAMO");
  if (/^[a-zA-Z]+$/.test(s) && new Set(s.toLowerCase()).size < 5) flags.push("GIBBERISH");
  if (s.includes("가나다라마바사") || s.includes("abcdefg") || s.includes("qwerty") || s.includes("asdf")) flags.push("SEQUENCE");
  for (let L = 3; L <= Math.floor(s.length / 3); L++) {
    const u = s.slice(0, L);
    if (u.repeat(Math.ceil(s.length / L)).slice(0, s.length) === s) {
      flags.push("REPEAT_PHRASE");
      break;
    }
  }
  if (new Set(s).size < Math.min(8, s.length / 3)) flags.push("LOW_VARIETY");
  if (recentTexts.some((r) => r.replace(/\s/g, "") === s)) flags.push("DUPLICATE");
  if (recentCount60s >= 2) flags.push("RAPID");
  return [...new Set(flags)];
}

// ---------------- 어뷰징 의심 후기 관리자 승인 [SERVER, task 6 "소원방 WishConfig admin 운영설정화면"] ----------------
// [배경] POST /wish-rooms/{id}/review 등록 시 reviewAbuseFlags()가 의심 신호를 감지하면
// status="review"(보상 보류)로 저장되는데, 지금까지 이 "review" 상태를 승인(보상 지급 후
// visible 전환)하거나 반려(hidden_by_report 전환)할 관리자 기능이 전혀 없어 영구히 보류
// 상태로 멈춰 있었다. [id]/review/route.ts의 status==="visible" 분기(보상 계산: base
// 30 + 사진첨부 20)를 그대로 재사용해 수치를 중복 유지하지 않는다 — 운영 승인도 "진짜
// 등록 성공"과 동일한 보상을 받는다.
export async function grantReviewReward(
  tx: Tx,
  review: { id: number; roomId: number; userId: number; photoUrl: string | null }
): Promise<{ base: number; photo: number }> {
  const base = 30;
  const photoBonus = review.photoUrl ? 20 : 0;
  await earnLuckPouch(tx, { userId: review.userId, amount: base, sourceType: "wishroom_review", sourceId: review.roomId, memo: "소원 성취 후기(관리자 승인)" });
  if (photoBonus) {
    await earnLuckPouch(tx, { userId: review.userId, amount: photoBonus, sourceType: "wishroom_review_photo", sourceId: review.roomId, memo: "후기 사진 첨부(관리자 승인)" });
  }
  await tx.wishRoomReview.update({ where: { id: review.id }, data: { status: "visible", rewardGranted: true } });
  await tx.wishRoom.update({ where: { id: review.roomId }, data: { reviewRewardGranted: true } });
  return { base, photo: photoBonus };
}

// ---------------- 분당 요청 제한 [SERVER] — 호출부가 최근 타임스탬프 배열을 관리 ----------------
export function checkRateLimit(timestampsMs: number[], nowMs: number): void {
  const recent = timestampsMs.filter((x) => nowMs - x < 60e3);
  if (recent.length >= 10) {
    throw new WishRoomError(429, "RATE_LIMIT", "잠시 숨을 고르고 다시 시도해주세요");
  }
}

// ---------------- Equip JSON 직렬화 ----------------
export function parseEquip(json: string): EquipShape {
  try {
    const e = JSON.parse(json || "{}");
    return {
      CANDLE: e.CANDLE ?? "c_basic",
      FLOWER: e.FLOWER ?? "f_none",
      BACKGROUND: e.BACKGROUND ?? "b_night",
      SPECIAL: e.SPECIAL ?? "s_none",
      DECORATION: Array.isArray(e.DECORATION) ? e.DECORATION : [],
      SEAL: Array.isArray(e.SEAL) ? e.SEAL : [],
      THEME: Array.isArray(e.THEME) ? e.THEME : [],
    };
  } catch {
    return { CANDLE: "c_basic", FLOWER: "f_none", BACKGROUND: "b_night", SPECIAL: "s_none", DECORATION: [], SEAL: [], THEME: [] };
  }
}

export function serializeEquip(e: EquipShape): string {
  return JSON.stringify({
    CANDLE: e.CANDLE ?? "c_basic",
    FLOWER: e.FLOWER ?? "f_none",
    BACKGROUND: e.BACKGROUND ?? "b_night",
    SPECIAL: e.SPECIAL ?? "s_none",
    DECORATION: e.DECORATION ?? [],
    SEAL: e.SEAL ?? [],
    THEME: e.THEME ?? [],
  });
}

export interface LayoutPosShape {
  x: number;
  y: number;
  s: number;
}
export function parseLayout(json: string): Record<string, LayoutPosShape> {
  try {
    return JSON.parse(json || "{}");
  } catch {
    return {};
  }
}
export function serializeLayout(l: Record<string, LayoutPosShape>): string {
  return JSON.stringify(l);
}

// ---------------- outfitNow 계산 [SERVER] ----------------
/** Room.outfitNow = (outfit ?? theme) 의상 그림이 있고 보유했으면 그 테마, 아니면 free. */
export function outfitNowOf(params: { charCode: string; outfit: string | null; theme: string; ownedOutfits: string[]; isOwner: boolean }): string {
  const want = params.outfit || params.theme || "free";
  const named = namedOutfitFor(params.charCode, want);
  if (named) return named.theme === params.theme && (params.ownedOutfits.includes(`${params.charCode}:${want}`) || !params.isOwner) ? named.theme : 'free';
  const art = WR.OUTFIT_ART[params.charCode] && WR.OUTFIT_ART[params.charCode][want];
  // [버그수정 — 사용자 피드백] 소원방 테마(하느님방/부처님방/무소인방)를 고르면 수호자가 그 의상을
  // 입은 채로 방에 남아야 한다. 테마 의상은 방 자체의 선택이므로 소유와 무관하게 항상 허용하고,
  // 상점에서 산 의상(outfit 지정)은 기존대로 소유자만 입는다.
  const own = want === "free" || want === params.theme || params.ownedOutfits.includes(`${params.charCode}:${want}`) || !params.isOwner;
  return art && own ? want : "free";
}

// ---------------- WishRoom row -> DTO (roomView 포팅) ----------------
export interface WishRoomRow {
  id: number;
  userId: number;
  charCode: string;
  text: string;
  theme: string;
  outfit: string | null;
  wishColor: string;
  paper: string;
  visibility: string;
  region: string;
  visitPolicy: string; // [S3 신규] off/ask/open
  status: string;
  points: number;
  level: number;
  devotionCount: number;
  supportCount: number;
  pouchReceived: number;
  commentCount: number;
  devotionsToday: number;
  devotionsResetDate: string | null;
  lastDevotionAt: Date | null;
  lastActiveAt: Date;
  // [v5 S1/S2 신규 — Prisma WishRoom 컬럼]
  prayerStreak: number;
  unlockedJson: string | null;
  lastUnlockAckDay: string | null;
  equipJson: string;
  layoutJson: string;
  completedAt: Date | null;
  cancelUntil: Date | null;
  sealUntil: string | null;
  capsule: string | null;
  outcome: string | null;
  // [4-B 신규] 소원 마무리(成/放) 한 줄 메모 — CHECKLIST.md 대표님 판정.
  note: string | null;
  wishStatus: string | null;
  shareToken: string | null;
  snapshot: string | null;
  createdAt: Date;
  // [QA 14건 — #3 버그수정] 실제 Prisma relation 이름은 schema.prisma의
  // `user User @relation(...)`과 일치하는 `user`다 — 모든 호출부(34+ 라우트)가
  // `include: { user: { select: { nickname: true } } }`로 올바르게 조회하고 있었는데,
  // 이 인터페이스와 아래 roomView()만 틀린 필드명(`owner`)으로 읽고 있어 owner가 항상
  // ""였다(앱 전역 버그 — 초대장/완료공유 등에서도 닉네임이 비어 보였을 것).
  // profile.birthDate는 "함께빌기" 익명 라벨(연령대)에만 쓰인다 — 선택적으로만
  // select하므로(explore 라우트만 포함) 다른 호출부에선 undefined로 들어와도 무해하다
  // (anonLabel()이 null-safe하게 "익명"으로 폴백).
  user?: { nickname: string; profile?: { birthDate: string | null } | null } | null;
  bonusPts?: number; // 아이템 기운 보너스 누적(서버 계산용, DB에는 points에 통합 반영됨 — 캐시 전용 필드 아님. 별도 계산식에서만 사용)
  // [S6 신규 — "소원 수정 제한", wish-edit/route.ts 참고] goalDays=기도 목표(21/49/100,
  // null=없음). wishEditsToday/ResetDate=하루 3번 "문구 다듬기" 카운터. rewished=
  // "다른 소원으로" 평생 1회 소진 플래그.
  goalDays?: number | null;
  wishEditsToday?: number;
  wishEditsResetDate?: string | null;
  rewished?: boolean;
}

export interface RoomViewOptions {
  currentUserId: number | null;
  ownedOutfits: string[];
  supportedToday: boolean;
  supportRewardClaims: Array<{ at: number; itemCode: string | null }>;
  nowMs?: number;
  // [S3 신규] 이 방(내 방일 때만 의미 있음)의 진행중/예약중 맡기기 — 없으면 전부 null로 전달.
  entrusts?: EntrustRow[];
  // [S3 신규] 대표 수호자가 지금 다른 방에 파견 나가 있는지(entrust 시작 전 GUARDIAN_BUSY 안내용)
  guardianAway?: DispatchAwayRow | null;
  // [4-B 후속 — 대표님 판정 "잠금은 사용자 단위, 새 소원에서도 유지"] 방 소유자(r.userId)의
  // 평생 ack 기록(WishRoomUserState.unlockedJson/lastUnlockAckDay) — buildRoomView()가
  // getUserUnlockState()로 조회해 넘긴다. 전달하지 않으면(옵션) 기존 방 단위 필드로
  // 폴백한다(= 레거시 호출부 호환, 단 신규 소원 재시작 버그는 재발함).
  userUnlockedJson?: string | null;
  userLastUnlockAckDay?: string | null;
}

export function roomView(r: WishRoomRow, opts: RoomViewOptions) {
  const now = opts.nowMs ?? Date.now();
  const lvl = levelDef(r.level);
  const next = WR.LEVELS[r.level] || null;
  const isMine = r.userId === opts.currentUserId;
  const days = isMine ? daysBetween(r.lastActiveAt, new Date(now)) : 0;
  const decay = decayOf(days);
  const equip = parseEquip(r.equipJson);
  const layout = parseLayout(r.layoutJson);
  const fx = effectsOf(equip, r.wishColor);
  const today = kstDate(now);
  const devoToday = r.devotionsResetDate === today ? r.devotionsToday : 0;
  // [v5 S1] ⚠️ 필드명 유지 + 의미 변경(CHECKLIST.md v5 지시, 앱 수정 최소화 목적):
  //   dailyLimit  : 과거 "하루 10회+아이템daily보정" → 이제 거의 항상 1(fx.daily 보정은
  //                 레거시 아이템 효과 호환을 위해 더해지지만 실질적으로 하루 1회 의미).
  //   cooldownSec : 과거 "30초 쿨타임-아이템cool보정" → WR.DEVOTION_RULE.cooldownSec이
  //                 이제 0으로 고정되어 있어 사실상 폐기(fx.cool 보정만 남아 음수가 될 수
  //                 있으므로 0 미만을 방지).
  //   devotionsRemaining : 0 또는 1 (오늘 기도했으면 0, 안 했으면 1).
  //   cooldownUntil(아래) : "다음 날 KST 자정" — 더 이상 "30초 뒤"가 아니다.
  const dailyLimit = Math.max(1, WR.DEVOTION_RULE.dailyLimit + fx.daily);
  const cooldownSec = Math.max(0, WR.DEVOTION_RULE.cooldownSec - fx.cool);
  // [v5 S2 신규] 날짜별 열림 계산 — app3/flow.js view()의 dayN/prayedN/stage/unlocked/
  // pendingUnlock 포팅(computeUnlockView, 위 정의). 저장 없이 매 요청 시 파생한다.
  // [4-B 후속 — 대표님 판정 "잠금은 사용자 단위, 새 소원에서도 유지"] ack 기록은 이제
  // 사용자 단위(opts.userUnlockedJson/userLastUnlockAckDay)를 우선 사용한다 — buildRoomView()가
  // getUserUnlockState()로 조회해 전달한다. 전달이 없는 레거시 호출부만 방 단위 r.unlockedJson으로
  // 폴백한다(opts가 undefined인 ?? 체이닝).
  const unlockView = computeUnlockView({
    createdAtMs: r.createdAt.getTime(),
    devotionCount: r.devotionCount,
    unlockedJson: opts.userUnlockedJson !== undefined ? opts.userUnlockedJson : r.unlockedJson,
    lastUnlockAckDay: opts.userLastUnlockAckDay !== undefined ? opts.userLastUnlockAckDay : r.lastUnlockAckDay,
    nowMs: now,
  });
  // [v5 S1] 다음 날 KST 자정(ms epoch) — devotionsRemaining=0(오늘 이미 기도)일 때만 의미 있음.
  const nextMidnightKstMs = Date.parse(`${today}T00:00:00+09:00`) + DAY_MS;
  // [S3 신규] 내 방일 때만 entrust 상태를 계산해 room.entrustNow/entrustNext/entrustDone으로
  // 내려준다(남의 방 조회 시엔 opts.entrusts를 넘기지 않으므로 전부 null).
  const entrustView = computeEntrustView(opts.entrusts ?? [], unlockView.dayN);

  const outfitNow = outfitNowOf({
    charCode: r.charCode,
    outfit: r.outfit,
    theme: r.theme,
    ownedOutfits: opts.ownedOutfits,
    isOwner: isMine,
  });

  const sealedOn = kstDate(r.createdAt.getTime());
  const sealDaysLeft = r.sealUntil ? dayDiff(today, r.sealUntil) : null;
  const sealTotalDays = r.sealUntil ? dayDiff(sealedOn, r.sealUntil) : null;

  return {
    id: `wr_${r.id}`,
    ownerId: String(r.userId),
    owner: r.user?.nickname ?? "",
    region: r.region,
    // [QA 14건 — #3] "함께빌기(explore)" 전용 익명 표시 필드 — 기존 owner(실명 닉네임)는
    // 그대로 두고(초대장 등 다른 화면은 QA 지적 대상이 아니므로 실명 표시 유지), 새
    // 필드만 추가한다. Flutter explore_screen.dart가 이 필드를 쓰도록 교체.
    anonOwner: anonLabel(r.region, r.user?.profile?.birthDate ?? null, now),
    text: r.text,
    char: r.charCode,
    status: r.status,
    visibility: r.visibility,
    visitPolicy: r.visitPolicy, // [S3 신규]
    theme: r.theme,
    outfit: r.outfit,
    outfitNow,
    outfitId: r.outfit && namedOutfitFor(r.charCode, r.outfit)?.theme === r.theme && (opts.ownedOutfits.includes(`${r.charCode}:${r.outfit}`) || !isMine) ? r.outfit : null,
    wishColor: r.wishColor,
    paper: r.paper,
    devotionCount: r.devotionCount,
    supportCount: r.supportCount,
    pouchReceived: r.pouchReceived,
    level: r.level,
    commentCount: r.commentCount,
    points: r.points,
    levelName: lvl.name,
    curLevelPts: lvl.pts,
    nextLevelPts: next ? next.pts : null,
    brightness: Math.max(decay.brightness, fx.decay / 100),
    decayLabel: decay.label,
    decayBadge: decay.badge,
    isMine,
    supportedToday: opts.supportedToday,
    absentDays: days,
    devotionsToday: devoToday,
    devotionsRemaining: Math.max(0, dailyLimit - devoToday),
    dailyLimit,
    cooldownSec,
    daysLit: Math.max(1, Math.floor((now - r.createdAt.getTime()) / DAY_MS) + 1),
    // [v5 S1] ⚠️ 의미 변경: devoToday>=dailyLimit(=오늘 이미 기도함)일 때만 "다음 날 KST
    // 자정"을 돌려준다. 아직 기도 전이면 0(= 잠금 없음, 구 로직과 동일하게 "기도 가능" 표시).
    cooldownUntil: devoToday >= dailyLimit ? nextMidnightKstMs : 0,
    // [v5 S2 신규] 날짜별 열림 — 매핑표 00-C 필드명 그대로.
    dayN: unlockView.dayN,
    prayedN: unlockView.prayedN,
    stage: unlockView.stage,
    unlocked: unlockView.unlocked,
    pendingUnlock: unlockView.pendingUnlock,
    lastUnlockAckDay: unlockView.lastUnlockAckDay,
    // [S3 신규] 수호자에게 맡기기 상태 — 내 방이 아니면 opts.entrusts를 넘기지 않아 전부 null.
    entrustNow: entrustView.entrustNow,
    entrustNext: entrustView.entrustNext,
    entrustDone: entrustView.entrustDone,
    guardianAway: opts.guardianAway ?? null,
    completedAt: r.completedAt ? r.completedAt.getTime() : null,
    cancelUntil: r.completedAt ? r.completedAt.getTime() + 7 * DAY_MS : null,
    createdAt: r.createdAt.getTime(),
    equip,
    layout,
    effects: fx,
    rewards: isMine
      ? WR.SUPPORT_REWARDS.map((s) => {
          const claim = opts.supportRewardClaims.find((c) => c.at === s.at);
          return {
            ...s,
            reached: r.supportCount >= s.at,
            claimed: !!claim,
            got: claim?.itemCode ?? null,
          };
        })
      : undefined,
    sealUntil: r.sealUntil,
    sealedOn,
    capsule: r.capsule,
    sealDaysLeft,
    sealTotalDays,
    capsuleDue: !!(r.sealUntil && r.capsule === "LOCKED" && sealDaysLeft !== null && sealDaysLeft <= 0),
    outcome: r.outcome,
    note: r.note, // [4-B 신규]
    wishStatus: r.wishStatus,
    shareToken: r.shareToken,
    snapshot: r.snapshot ? JSON.parse(r.snapshot) : null,
    // [S6 신규 — "소원 수정 제한"] goal=기도 목표(21/49/100, null=없음, app3 view().goal
    // 1:1). wishEditsRemaining=오늘 남은 "문구 다듬기" 횟수(0~3). canRewish=지금
    // "다른 소원으로" 가능 여부(dayN<=3 && 아직 안 썼음) — Flutter가 매번 dayN을
    // 재계산하지 않고 바로 버튼 활성화 여부를 쓸 수 있게 서버가 미리 판정해 내려준다.
    goal: r.goalDays ?? null,
    wishEditsRemaining: Math.max(0, 3 - (r.wishEditsResetDate === today ? (r.wishEditsToday ?? 0) : 0)),
    canRewish: unlockView.dayN <= 3 && !r.rewished,
  };
}

// ---------------- 배경화면(W1~W5, docs/WALLPAPER.md) ----------------
/**
 * [SERVER] 배경화면 렌더 결과에 실제로 영향을 주는 필드(level·equip·char·완료여부·본문)만으로
 * "서명"을 만든다 — §8 "version +1 트리거"(소원 등록·레벨업·꾸미기·특수효과·테마·FULFILLED)만
 * 반영하고, 매 요청마다 바뀌는 촛불 감쇠(brightness)는 절대 넣지 않는다(그걸 넣으면 매일
 * "업데이트" 배지가 뜨는 버그가 생김 — WALLPAPER.md §2 경고). 원본 app/wp-manifest.js의
 * renderKey()와 1:1 동일한 설계 의도 — 문자열 그 자체를 wish_rooms.wp_key에 저장해두고,
 * 다음 조회 때 바뀌었으면만 wp_version을 +1 한다(단순 해시가 아니라 "바뀜 감지 카운터").
 */
export function wallpaperRenderKey(r: { level: number; equipJson: string; charCode: string; status: string; text: string }): string {
  const fulfilled = r.status === "ARCHIVED" || r.status === "COMPLETED";
  return JSON.stringify([r.level, r.equipJson, r.charCode, fulfilled, r.text]);
}

/**
 * W1/W2에서 호출 — 방의 renderKey가 마지막으로 저장된 wpKey와 다르면 wpVersion을 +1 하고
 * DB에 반영한다(= 원본 r.wpVersion/r.wpKey 포팅). 호출부는 반환된 version을 그대로
 * 매니페스트.version / latestVersion으로 사용하면 된다.
 */
export async function syncWallpaperVersion(tx: Tx, room: { id: number; level: number; equipJson: string; charCode: string; status: string; text: string; wpVersion: number; wpKey: string | null }): Promise<number> {
  const key = wallpaperRenderKey(room);
  if (room.wpKey === key) return room.wpVersion;
  const nextVersion = (room.wpVersion || 0) + 1;
  await tx.wishRoom.update({ where: { id: room.id }, data: { wpVersion: nextVersion, wpKey: key } });
  return nextVersion;
}

/**
 * W2(`GET /me/wallpaper`) 및 buildMeView()의 `me.wallpaper` 필드가 공유하는 뷰 빌더.
 * state.wallpaperRoomId가 null이면 "설정 안 함"(null)을 반환한다 — Flutter
 * WallpaperStatus.isSet getter(roomId != null)와 동치. 설정되어 있으면 그 방의
 * 최신 wpVersion을 계산해 latestVersion/needsUpdate까지 채운다(app/api.js W2 1:1 포팅,
 * `w.platform === 'ios' && latest > w.version`일 때만 needsUpdate — Android는
 * syncManifest로 항상 자동 반영되므로 "배지"가 필요 없다).
 */
export async function buildWallpaperStatusView(tx: Tx, state: { wallpaperRoomId: number | null; wallpaperPlatform: string | null; wallpaperTarget: string | null; wallpaperVersion: number; wallpaperAutoSynced: boolean; wallpaperSeenLevelNotice: number }) {
  if (state.wallpaperRoomId == null) return null;
  const room = await tx.wishRoom.findUnique({ where: { id: state.wallpaperRoomId } });
  let latestVersion = state.wallpaperVersion;
  if (room && room.deletedAt == null) {
    latestVersion = await syncWallpaperVersion(tx, room);
  }
  return {
    roomId: toWishRoomPublicIdLocal(state.wallpaperRoomId),
    platform: state.wallpaperPlatform,
    target: state.wallpaperTarget,
    version: state.wallpaperVersion,
    latestVersion,
    needsUpdate: state.wallpaperPlatform === "ios" && latestVersion > state.wallpaperVersion,
    autoSynced: state.wallpaperPlatform === "android",
    seenLevelNotice: state.wallpaperSeenLevelNotice,
  };
}

// _shared.ts의 toWishRoomPublicId와 동일 규칙(wr_{dbId})을 wishroom-engine.ts 내부에서도
// 써야 해서(순환 import 방지) 리터럴을 복제한다 — _shared.ts 주석의 CORS_HEADERS_LOCAL과
// 같은 선례를 따름. 두 곳의 포맷이 어긋나면 안 되므로 반드시 함께 수정할 것.
function toWishRoomPublicIdLocal(dbId: number): string {
  return `wr_${dbId}`;
}

// ---------------- 공용 DB 조회 헬퍼 ----------------
export async function getRoomOrThrow(tx: Tx, id: number) {
  const r = await tx.wishRoom.findUnique({ where: { id }, include: { user: { select: { nickname: true } } } });
  if (!r || r.deletedAt != null) {
    throw new WishRoomError(404, "NOT_FOUND", "소원방을 찾을 수 없어요");
  }
  return r;
}

export async function getOwnedOutfits(tx: Tx, userId: number): Promise<string[]> {
  const rows = await tx.wishRoomOutfitOwned.findMany({ where: { userId }, select: { charCode: true, theme: true } });
  return rows.map((r) => `${r.charCode}:${r.theme}`);
}

export async function getSupportedToday(tx: Tx, roomId: number, userId: number | null, nowMs: number): Promise<boolean> {
  if (userId == null) return false;
  const today = kstDate(nowMs);
  const row = await tx.wishRoomSupport.findUnique({
    where: { roomId_userId_dateKey: { roomId, userId, dateKey: today } },
  });
  return !!row;
}

export async function getSupportRewardClaims(tx: Tx, roomId: number) {
  return tx.wishRoomSupportRewardClaim.findMany({ where: { roomId }, select: { at: true, itemCode: true } });
}

/** roomView까지 완전히 채워서 반환하는 헬퍼(여러 라우트에서 공용으로 사용). */
export async function buildRoomView(tx: Tx, roomRow: WishRoomRow, currentUserId: number | null, nowMs: number = Date.now()) {
  const isMine = roomRow.userId === currentUserId;
  const [ownedOutfits, supportedToday, claims, entrusts, guardianAway, userUnlock] = await Promise.all([
    getOwnedOutfits(tx, roomRow.userId),
    getSupportedToday(tx, roomRow.id, currentUserId, nowMs),
    getSupportRewardClaims(tx, roomRow.id),
    // [S3 신규] 남의 방 조회 시엔 조회하지 않음(entrust는 "내 방"만의 개념).
    isMine ? getActiveEntrusts(tx, roomRow.id) : Promise.resolve([]),
    isMine ? getGuardianAwayDispatch(tx, roomRow.userId, roomRow.charCode, nowMs) : Promise.resolve(null),
    // [4-B 후속 — 대표님 판정 "잠금은 사용자 단위, 새 소원에서도 유지"] 열림 ack는 방
    // 소유자(roomRow.userId) 기준 — "지금 보는 사람"(currentUserId)이 아니라 "이 방의
    // 주인"의 평생 열림 기록을 합쳐야 한다(남의 방을 봐도 그 방 주인 기준 unlocked가
    // 나오는 게 맞다 — 기존 roomView()의 isMine 여부와 무관하게 항상 조회).
    getUserUnlockState(tx, roomRow.userId),
  ]);
  return roomView(roomRow, {
    currentUserId,
    ownedOutfits,
    supportedToday,
    supportRewardClaims: claims,
    nowMs,
    entrusts,
    guardianAway,
    userUnlockedJson: userUnlock.unlockedJson,
    userLastUnlockAckDay: userUnlock.lastUnlockAckDay,
  });
}

// ---------------- [S3 신규] Entrust/Dispatch DB 조회 헬퍼 ----------------
/** 진행중/예약중/기간만료 미확인(status='active') entrust를 모두 가져온다 — computeEntrustView가 분류. */
export async function getActiveEntrusts(tx: Tx, roomId: number): Promise<EntrustRow[]> {
  const rows = await tx.wishRoomEntrust.findMany({
    where: { roomId, status: "active" },
    orderBy: { startDay: "desc" },
  });
  return rows.map((e) => ({
    id: e.id,
    guardian: e.guardian,
    days: e.days,
    price: e.price,
    startDay: e.startDay,
    endDay: e.endDay,
    status: e.status,
    cancelDay: e.cancelDay,
    refund: e.refund,
  }));
}

/** 가장 최근(가장 늦게 끝난) entrust의 endDay — CONSECUTIVE(연달아 맡기기 금지) 판정용.
 * cancelled도 포함(중도 해지한 기간도 "그 날까지는 이미 썼다"는 의미이므로 연속 금지 대상). */
export async function getLastEntrustEndDay(tx: Tx, roomId: number): Promise<number | null> {
  const row = await tx.wishRoomEntrust.findFirst({
    where: { roomId },
    orderBy: { endDay: "desc" },
    select: { endDay: true, cancelDay: true, status: true },
  });
  if (!row) return null;
  return row.status === "cancelled" && row.cancelDay != null ? row.cancelDay : row.endDay;
}

/** 이 사용자의 대표 수호자가 지금 다른 방에 파견(praying/asked) 나가 있는지. */
export async function getGuardianAwayDispatch(tx: Tx, userId: number, guardian: string, nowMs: number): Promise<DispatchAwayRow | null> {
  const rows = await tx.wishRoomDispatch.findMany({
    where: { senderUserId: userId, guardian, status: { in: ["praying", "asked"] } },
    orderBy: { createdAt: "desc" },
  });
  const away: DispatchAwayRow[] = rows.map((r) => ({ id: r.id, guardian: r.guardian, roomId: r.roomId, days: r.days, status: r.status, createdAtMs: r.createdAt.getTime() }));
  const found = away.find((d) => isGuardianAway([d], guardian, nowMs));
  return found ?? null;
}

/** [G5 신규 — 46개 안내 팝업 전수 대조 공백 발견] app3/entrust.jsx DispatchBack 1:1.
 * 내가 보낸 수호자 중 기간이 끝났지만(praying이고 createdAt+days일 경과, 또는 이미
 * done으로 바뀜) 아직 확인(ackedAt)하지 않은 것 — 홈 화면 "代願 · 기도 일지" 카드용.
 * 가장 최근 1건만 반환(entrustDone과 동일하게 "하루 1장"). */
export async function getDispatchDone(tx: Tx, userId: number, nowMs: number): Promise<DispatchAwayRow | null> {
  const rows = await tx.wishRoomDispatch.findMany({
    where: { senderUserId: userId, ackedAt: null, status: { in: ["praying", "done"] } },
    orderBy: { createdAt: "desc" },
  });
  const finished = rows.find((r) => r.status === "done" || nowMs >= r.createdAt.getTime() + r.days * DAY_MS);
  if (!finished) return null;
  return { id: finished.id, guardian: finished.guardian, roomId: finished.roomId, days: finished.days, status: finished.status, createdAtMs: finished.createdAt.getTime() };
}

/** 오늘(KST) 이미 어딘가에 수호자를 보냈는지 — DAY_CAP 판정용. */
export async function hasSentDispatchToday(tx: Tx, senderUserId: number, nowMs: number): Promise<boolean> {
  const today = kstDate(nowMs);
  const todayStartMs = Date.parse(`${today}T00:00:00+09:00`);
  const row = await tx.wishRoomDispatch.findFirst({
    where: { senderUserId, createdAt: { gte: new Date(todayStartMs) } },
    select: { id: true },
  });
  return !!row;
}

/** 최근 7일 내 이 방에 이미 다녀왔는지 — ROOM_WEEK 판정용. */
export async function hasSentDispatchToRoomWithinWeek(tx: Tx, senderUserId: number, roomId: number, nowMs: number): Promise<boolean> {
  const row = await tx.wishRoomDispatch.findFirst({
    where: { senderUserId, roomId, createdAt: { gte: new Date(nowMs - 7 * DAY_MS) } },
    select: { id: true },
  });
  return !!row;
}

// ---------------- 보유 판정(아이템/캐릭터) ----------------
/**
 * price===0 또는 freeTier인 아이템은 구매 기록 없이도 항상 "보유"로 간주한다
 * (app/api.js freshDb()의 `ownedItems: D.ITEMS.filter(i => i.owned).map(...)` 시드와
 * 동치 — c_basic/f_none/b_night/s_none(가격0, 방 생성 시 기본 장착) + t_bible 등
 * freeTier 테마 소품 4종). 실제 DB(WishRoomItemOwned)에는 "구매한" 유료 아이템만 기록한다.
 */
export function isAlwaysOwnedItem(item: WrItemDef): boolean {
  return !!item.freeTier || item.price === 0;
}

export async function getOwnedItemIds(tx: Tx, userId: number): Promise<Set<string>> {
  const purchased = await tx.wishRoomItemOwned.findMany({ where: { userId }, select: { itemId: true } });
  const set = new Set(purchased.map((p) => p.itemId));
  for (const it of WR.ITEMS) {
    if (isAlwaysOwnedItem(it)) set.add(it.id);
  }
  return set;
}

/** F00/M00(price:0, grade:basic)은 항상 보유로 간주 — 그 외는 WishRoomCharacterOwned 기록 필요. */
export function isAlwaysOwnedCharacter(c: WrCharacterDef): boolean {
  return c.price === 0;
}

export async function getOwnedCharacterIds(tx: Tx, userId: number): Promise<Set<string>> {
  const purchased = await tx.wishRoomCharacterOwned.findMany({ where: { userId }, select: { charCode: true } });
  const set = new Set(purchased.map((p) => p.charCode));
  for (const c of WR.CHARACTERS) {
    if (isAlwaysOwnedCharacter(c)) set.add(c.code ?? c.id);
  }
  return set;
}

// ---------------- Me DTO (meView 포팅) ----------------
export interface MeRow {
  userId: number;
  nickname: string;
  joinedAt: Date; // User.createdAt
  pouch: number; // Wallet.balance
  repCharCode: string;
  skipIntro: boolean;
  wallpaper?: Record<string, unknown> | null;
}

export interface MeViewOptions {
  ownedChars: string[];
  ownedItems: string[];
  ownedOutfits: string[];
  giftToday: number;
  unreadCount: number;
  earnToday: Record<string, number>;
  // [G5 신규] 내가 보낸 수호자 중 기간이 끝났지만 아직 확인(ack) 안 한 것 — null이면
  // 보여줄 카드 없음. room이 아니라 me 레벨 개념이라(어느 방으로 보냈든 상관없이
  // "내" 홈 화면에 뜨는 카드) entrustDone과 달리 roomView가 아닌 meView에 싣는다.
  dispatchDone?: DispatchAwayRow | null;
  nowMs?: number;
}

export function meView(m: MeRow, opts: MeViewOptions) {
  const now = opts.nowMs ?? Date.now();
  const today = kstDate(now);
  return {
    id: String(m.userId),
    nick: m.nickname,
    pouch: m.pouch,
    repChar: m.repCharCode,
    ownedChars: opts.ownedChars,
    ownedItems: opts.ownedItems,
    ownedOutfits: opts.ownedOutfits,
    settings: { skipIntro: m.skipIntro },
    accountAgeDays: daysBetween(m.joinedAt, new Date(now)),
    earnToday: opts.earnToday,
    giftToday: opts.giftToday,
    wallpaper: m.wallpaper ?? null,
    unread: opts.unreadCount,
    dispatchDone: opts.dispatchDone ?? null,
    today,
    now,
  };
}
