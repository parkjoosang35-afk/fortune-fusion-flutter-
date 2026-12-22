// 귀인지도 스페셜 해설 해금 API — Flutter RelationDetailScreen(S6) 잠금 카드 대응.
// [귀인지도_최종_개발계획서_v2.0.md §6-5] `POST /guinji/unlocks`.
//
// [흐름] S6 "이 관계, 어떻게 대해야 할까" 잠금 카드에서 지도 소유자(owner)가
// 특정 멤버의 스페셜 해설을 해금한다. 해금 경로는 3가지:
//   - method="ad"      : 리워드 광고 1회 시청 완료 → 해금 (포인트 차감 없음)
//   - method="point"   : 복주머니 50P 차감 → 해금 (PointPolicy 'guinji_unlock_special')
//   - method="freepass": 프리패스 1회 차감 → 해금 [핸드오프 06 결제 시트 3택
//     이식, 2026-12] 프리패스는 콘텐츠 종류와 무관한 전역 자산(UserPass)이라,
//     §8.1 공통화 원칙에 따라 result-access-service.ts의
//     consumeFreePassOnce()를 그대로 재사용한다(귀인지도 전용 프리패스
//     차감 로직을 새로 만들지 않음 — 잔액/소비 단위가 전역과 완전히 동일).
// [M12] 멱등: unlock_record.@@unique([userId, memberId])로 "멤버당 1회만 해금"을
//   구조적으로 보장 — 이미 해금된 멤버 재요청은 에러가 아니라 unlocked:true를
//   그대로 반환한다(중복 과금/중복 광고/중복 프리패스 차감 방지).
// [일 5회 한도] PointPolicy('guinji_unlock_special').dailyLimit(=5)을 기준으로
//   오늘(KST) 신규 해금 건수를 카운트해 초과 시 429(freepass 포함 모든 방식 공통).
//
// [권한] 스페셜 해설은 "내 지도"의 관계를 보는 기능(S6는 owner 전용 화면)이므로
// member.map.ownerId === 요청자여야 한다(타인 지도 멤버 해금 시도는 FORBIDDEN).
//
// [요청] {memberId: "m_xxx", method: "ad"|"point"|"freepass"}
// [응답] {unlocked: true, remainingToday: number, freePassRemaining?: number}
// [에러 매핑] MEMBER_NOT_FOUND(404) / FORBIDDEN(403) / LIMIT_REACHED(429)
//   / INSUFFICIENT_BALANCE(400, point 방식 잔액 부족)
//   / NO_FREEPASS_BALANCE(403, freepass 방식인데 보유 프리패스 없음)
//
// [2026-12 사용자 지시 — "귀인지도도 해석을 LLM을 써서 정확하게 관계에
// 대해서 해석을 해줘야 해"] 해금 성공 직후, 궁합지도 unlock/route.ts와
// 동일한 원칙으로 LLM(claude-haiku-4-5) 10장 풀이를 생성/캐시한다.
// [LLM 호출 시점 — 트랜잭션 밖] Anthropic API 호출은 최대 35초×2회
// 걸릴 수 있어, DB 트랜잭션(SQLite 단일 writer) 안에서 호출하면 그
// 시간만큼 다른 모든 쓰기 요청이 block된다. 순서: 1) 1차 트랜잭션(멱등
// 확인 + 차감 + UnlockRecord 생성) → 2) 트랜잭션 밖 LLM 호출
// (resolveGuinjiDetail) → 3) method="point"이고 LLM이 끝내 실패해
// template로 귀결된 경우에만 자동 환불(궁합지도와 동일 원칙 — ad/
// freepass는 애초에 포인트 차감이 없으므로 환불 대상이 아니다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { spendLuckPouch } from "@/lib/luck-pouch-engine";
import { consumeFreePassOnce } from "@/lib/result-access-service";
import { resolveGuinjiDetail, serializeGuinjiDetail } from "@/lib/guinji-v2/guinji-detail-generation";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  parseGuinjiMemberDbId,
  requireUser,
  todayKstDateKey,
  unauthorizedResponse,
} from "../_shared";

export const dynamic = "force-dynamic";

const DEFAULT_UNLOCK_AMOUNT = 50;
const DEFAULT_DAILY_LIMIT = 5;

interface RequestBody {
  memberId?: string;
  method?: string;
}

export async function POST(request: NextRequest) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  let body: RequestBody;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { success: false, error: "요청 본문이 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  const memberDbId = body.memberId ? parseGuinjiMemberDbId(body.memberId) : null;
  const method =
    body.method === "point"
      ? "point"
      : body.method === "ad"
        ? "ad"
        : body.method === "freepass"
          ? "freepass"
          : null;

  if (memberDbId === null || method === null) {
    return NextResponse.json(
      { success: false, error: "memberId/method가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS }
    );
  }

  try {
    const outcome = await prisma.$transaction(async (tx) => {
      const member = await tx.guinjiMapMember.findUnique({
        where: { id: memberDbId },
        include: { map: true },
      });
      if (!member || member.deletedAt != null || member.status !== "active") {
        throw new Error("MEMBER_NOT_FOUND");
      }
      if (member.map.ownerId !== auth.userId) {
        throw new Error("FORBIDDEN");
      }

      const policy = await tx.pointPolicy.findUnique({
        where: { sourceType: "guinji_unlock_special" },
      });
      const dailyLimit = policy?.dailyLimit ?? DEFAULT_DAILY_LIMIT;
      const unlockAmount = policy?.isActive === false ? 0 : policy?.amount ?? DEFAULT_UNLOCK_AMOUNT;

      // [M12 멱등] 이미 이 멤버를 해금했다면 재과금/재광고 없이 그대로 unlocked 반환.
      const existing = await tx.guinjiUnlockRecord.findUnique({
        where: { userId_memberId: { userId: auth.userId, memberId: member.id } },
      });
      if (existing) {
        const dateKey = todayKstDateKey();
        // [일 5회 한도 버그수정 — 아래 신규 해금 분기와 동일하게 "광고"
        // 건수만 집계한다. 한도 자체가 method와 무관하게 전체를 세던
        // 시절의 잔재를 여기도 맞춰 고치지 않으면, 프리패스/복주머니로
        // 여러 번 해금한 사용자가 재조회(멱등 분기) 시 remainingToday가
        // 실제보다 낮게(심지어 0으로) 잘못 표시된다.
        const todayAdCount = await tx.guinjiUnlockRecord.count({
          where: { userId: auth.userId, dateKey, method: "ad" },
        });
        return {
          alreadyUnlocked: true,
          remainingToday: Math.max(0, dailyLimit - todayAdCount),
          member,
        };
      }

      // [일 5회 한도 — 2026-12 버그수정 "프리패스/복주머니도 막힌다"]
      // 기존에는 이 한도를 method(ad/point/freepass) 구분 없이 전부에
      // 적용했는데, Flutter 클라이언트(결정 B, guinji_map_relation_
      // detail_screen.dart `_SpecialLockedCard`)는 "오늘 광고로 열어볼
      // 수 있는 횟수를 모두 사용했어요. 프리패스나 복주머니로는 계속
      // 열어볼 수 있어요."라는 안내를 보여주고 프리패스/복주머니 버튼을
      // 계속 활성화해 둔다 — 그런데 서버가 여전히 모든 method를 한도에
      // 포함시켜 거부(429 LIMIT_REACHED)하고 있어서, 사용자가 안내를
      // 믿고 눌러도 "오늘의 해금 횟수를 모두 사용했어요" 에러만 반복
      // 수신하는 근본 원인이었다(실제 사용자 리포트로 재현 확인).
      // 이 일 5회 한도는 애초에 "광고 무료 해금 어뷰징 방지" 목적이므로
      // (prisma/seed_guinji_point_policies.ts 주석 참고), 사용자가 실제
      // 재화(복주머니 포인트)나 전역 자산(프리패스)을 쓰는 유료 해금은
      // 한도 적용 대상에서 제외한다 — method="ad"일 때만 거부한다.
      // [카운트도 "광고" 건수만] 집계 자체도 method="ad"로 좁혀야 한다 —
      // 그렇지 않으면 프리패스/복주머니로 이미 5번 이상 해금한 사용자가
      // 그 다음 "광고 보고 무료로 보기"를 시도할 때, 실제로는 광고를
      // 한 번도 안 썼는데도 LIMIT_REACHED로 거부되는 반대 방향 버그가
      // 생긴다.
      const dateKey = todayKstDateKey();
      const todayAdCount = await tx.guinjiUnlockRecord.count({
        where: { userId: auth.userId, dateKey, method: "ad" },
      });
      if (method === "ad" && todayAdCount >= dailyLimit) {
        throw new Error("LIMIT_REACHED");
      }

      // method="point"인 경우에만 복주머니를 차감한다. method="ad"는 클라이언트가
      // 리워드 광고 시청 완료 콜백을 마친 뒤 이 API를 호출한다고 신뢰한다(광고 SDK
      // 서버측 콜백 검증 자체는 이번 Phase 범위 밖 — fortune_ad_watch_logs 패턴과
      // 동일 수준의 세션 검증은 후속 Phase 과제로 남긴다).
      let freePassRemaining: number | undefined;
      if (method === "point" && unlockAmount > 0) {
        const spendResult = await spendLuckPouch(tx, {
          userId: auth.userId,
          amount: unlockAmount,
          sourceType: "guinji_unlock_special",
          sourceId: member.id,
          memo: `귀인지도 스페셜 해설 해금 (${member.name})`,
        });
        if (!spendResult.ok) {
          throw new Error("INSUFFICIENT_BALANCE");
        }
      } else if (method === "freepass") {
        // [핸드오프 06 결제 시트 ① 프리패스로 보기] 전역 UserPass에서 1회 소비.
        // 레거시 시간제 패스가 활성 상태면 차감 없이 통과(§9.2 기존 회원 보존).
        const consumed = await consumeFreePassOnce(tx, auth.userId);
        if (!consumed.ok) {
          throw new Error("NO_FREEPASS_BALANCE");
        }
        freePassRemaining = consumed.remainingAfter;
      }

      await tx.guinjiUnlockRecord.create({
        data: {
          userId: auth.userId,
          memberId: member.id,
          dateKey,
          method,
          amount: method === "point" ? unlockAmount : 0,
        },
      });

      return {
        alreadyUnlocked: false,
        remainingToday: Math.max(
          0,
          dailyLimit - (method === "ad" ? todayAdCount + 1 : todayAdCount),
        ),
        freePassRemaining,
        member,
        chargedAmount: method === "point" ? unlockAmount : 0,
        chargedMethod: method,
      };
    });

    // ── [LLM 생성/캐시 — 트랜잭션 밖] 관계 레코드를 조회해 10장 풀이 중
    // LLM 담당 7개 필드를 해금 직후 생성(또는 캐시 반환)한다. 관계가 아직
    // 계산되지 않은 레거시/이상 상태(이론상 발생하지 않아야 함 — 멤버
    // 생성 시 항상 judgeGuinjiRelationV2()가 함께 호출됨)에서는 LLM
    // 생성을 건너뛰고 detail:null로 응답한다(기존 동작과 동일하게 깨지지
    // 않도록 방어).
    const relationship = await prisma.guinjiRelationship.findUnique({
      where: { memberId: outcome.member.id },
    });

    let detailPayload: ReturnType<typeof serializeGuinjiDetail> | null = null;
    let llmSourceForResponse: "llm" | "template" | null = null;
    let refunded = false;

    if (relationship) {
      const ownerUser = await prisma.user.findUnique({
        where: { id: auth.userId },
        select: { nickname: true, gender: true },
      });
      const detailOutcome = await resolveGuinjiDetail(
        relationship,
        { name: ownerUser?.nickname ?? "나", gender: ownerUser?.gender ?? null },
        { name: outcome.member.name, gender: outcome.member.gender },
      );
      detailPayload = serializeGuinjiDetail(detailOutcome.detail);
      llmSourceForResponse = detailOutcome.llmSource;

      // [LLM 실패 환불] 이번 호출에서 새로 생성했고, 이번에 실제로
      // 포인트를 차감(method="point")했는데 LLM이 끝내 실패해 template로
      // 귀결된 경우에만 환불한다. ad/freepass는 포인트 차감이 없으므로
      // 환불 대상이 아니고, alreadyUnlocked(캐시 재열람)도 생성을 다시
      // 하지 않으므로 generatedJustNow가 false라 이 분기를 타지 않는다.
      if (
        detailOutcome.generatedJustNow &&
        llmSourceForResponse === "template" &&
        !outcome.alreadyUnlocked &&
        outcome.chargedMethod === "point" &&
        outcome.chargedAmount > 0
      ) {
        try {
          refunded = await refundGuinjiUnlockAmount(auth.userId, outcome.member.id, outcome.chargedAmount);
        } catch (e) {
          console.error(
            `[guinji/unlocks] LLM 실패 환불 처리 실패 memberId=${outcome.member.id}:`,
            e,
          );
        }
      } else if (llmSourceForResponse === "template") {
        // 캐시 재열람 등으로 과거에 이미 환불 처리됐는지 조회(배너 재노출용).
        const pastRefund = await prisma.pointHistory.findFirst({
          where: { sourceType: "guinji_unlock_special_refund", sourceId: outcome.member.id },
          select: { id: true },
        });
        refunded = pastRefund != null;
      }
    }

    return NextResponse.json(
      {
        success: true,
        data: {
          unlocked: true,
          remainingToday: outcome.remainingToday,
          ...(outcome.freePassRemaining !== undefined
            ? { freePassRemaining: outcome.freePassRemaining }
            : {}),
          ...(llmSourceForResponse ? { llmSource: llmSourceForResponse } : {}),
          refunded,
          detail: detailPayload,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    const message = e instanceof Error ? e.message : "UNKNOWN";
    const errorMap: Record<string, { status: number; error: string }> = {
      MEMBER_NOT_FOUND: { status: 404, error: "멤버를 찾을 수 없어요." },
      FORBIDDEN: { status: 403, error: "내 지도의 관계만 해금할 수 있어요." },
      LIMIT_REACHED: { status: 429, error: "오늘의 해금 횟수를 모두 사용했어요." },
      INSUFFICIENT_BALANCE: { status: 400, error: "복주머니가 부족해요." },
      NO_FREEPASS_BALANCE: { status: 403, error: "사용 가능한 프리패스가 없어요." },
    };
    const mapped = errorMap[message];
    if (mapped) {
      return NextResponse.json(
        { success: false, error: mapped.error, code: message },
        { status: mapped.status, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/guinji/unlocks] 실패:", e);
    return NextResponse.json(
      { success: false, error: "해금 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}

/**
 * [LLM 실패 환불 — 단건, 멱등] 궁합지도 refundGunghapUnlockAmount()와 동일
 * 원칙. `PointHistory(sourceType: "guinji_unlock_special_refund",
 * sourceId: memberId)` 행의 존재 여부로 멱등을 보장한다.
 */
async function refundGuinjiUnlockAmount(
  userId: number,
  memberId: number,
  amount: number,
): Promise<boolean> {
  return prisma.$transaction(async (tx) => {
    const already = await tx.pointHistory.findFirst({
      where: { sourceType: "guinji_unlock_special_refund", sourceId: memberId },
      select: { id: true },
    });
    if (already) return false;

    const wallet = await tx.wallet.findFirst({
      where: { userId, currencyType: "POINT", deletedAt: null },
    });
    if (!wallet) return false;

    const balanceAfter = wallet.balance + amount;
    await tx.wallet.update({
      where: { id: wallet.id },
      data: { balance: balanceAfter, balanceSyncedAt: new Date() },
    });
    await tx.pointHistory.create({
      data: {
        walletId: wallet.id,
        userId,
        amount,
        type: "earn",
        sourceType: "guinji_unlock_special_refund",
        sourceId: memberId,
        balanceAfter,
        memo: "귀인지도 스페셜 해설 생성 실패로 인한 자동 환불(무료 템플릿으로 대체 제공)",
      },
    });
    return true;
  });
}
