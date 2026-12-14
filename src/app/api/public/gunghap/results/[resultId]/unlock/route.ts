// 궁합지도(Gunghap Map) 상세 보고서 잠금해제 API — 100 복주머니 고정 차감
// + 실제 LLM 유료 해석 생성/캐시.
// [귀인지도 궁합지도 개발 지시서 §1-4, §2 "상세 보고서 잠금해제", 개발 승인(API 단계)]
// [2026-11 궁합 주제 반영 지시서 — Section 4/6] "유료 상세 해석은 기존
// 템플릿을 단순 반환하지 말고 실제 LLM 호출(claude-haiku-4-5)로 생성해야
// 한다" / "LLM 결과는 저장/캐시해 재열람 시 재생성(추가 LLM 비용)·중복
// 과금이 없어야 한다" 요구사항의 구현체.
//
// [100P 고정] 지시서 원문 "상세 보고서 비용은 100 복주머니입니다"를 그대로
// 고정값으로 둔다(이전 단계와 동일 — Section 4 작업은 "무엇을 보여줄지"만
// 바꾸고 "얼마를 받을지"는 건드리지 않는다).
//
// [멱등 — 동일 사용자 동일 보고서 재열람 시 중복 차감 금지] 기존과 동일:
// `GunghapUnlockRecord.@@unique([userId, resultId])`로 스키마 수준 보장.
// 차감 전에 먼저 기존 해금 기록을 조회해 있으면 차감 없이 그대로
// unlocked:true를 반환한다 — **이번 변경으로 추가된 것**은, 이미 해금한
// 경우 LLM을 다시 호출하지 않고 `GunghapPairResult.llmDetailJson`에 저장된
// 캐시를 그대로 반환한다는 점이다(LLM 재호출 비용 방지, "생성"의 멱등).
//
// [LLM 호출 시점 — 트랜잭션 밖] Anthropic API 호출은 최대 35초×2회
// 걸릴 수 있어(gunghap-interpret-service.ts), DB 트랜잭션(SQLite 단일
// writer) 안에서 호출하면 그 시간만큼 다른 모든 쓰기 요청이 block된다.
// 따라서 순서를 다음과 같이 분리한다:
//   1) 1차 트랜잭션: 멱등 확인 + 100P 차감 + UnlockRecord 생성(기존과 동일,
//      단 LLM 결과는 아직 없음 — 캐시가 비어 있으면 "차감은 됐지만 아직
//      해석이 없는" 중간 상태가 이론상 가능하나, 아래 3)에서 즉시 채운다).
//   2) 트랜잭션 밖에서 LLM 호출(generateGunghapInterpret).
//   3) 2차 업데이트: llmDetailJson/llmSource/llmModel/llmGeneratedAt을
//      GunghapPairResult에 저장(최초 1회만 — 이미 캐시가 있으면 이 단계
//      자체를 건너뛴다).
//
// [2026-11 추가 검수 지시 — "LLM 실패 시 100P 차감 정책 재검토"] 기존에는
// LLM이 전부 실패해 fallback(무료 템플릿 재포장)으로 귀결돼도 이미 차감한
// 100P를 그대로 두었다 — "사용자가 유료로 기대한 개인화 해석을 받지 못했는데
// 과금만 유지되는" 문제가 있었다. 이를 해결하기 위해 saju-renewal/fortune
// 도메인에 이미 있는 환불 패턴(`result-access-service.ts`의
// `failAndRefundResultAccess` POUCH 분기: Wallet 복구 + PointHistory
// type:"earn" 기록)과 동일한 원칙을 그대로 재사용해 자동 환불을 수행한다
// (새 메커니즘을 발명하지 않는다 — 다만 궁합지도 unlock은
// ResultAccessTransaction 모델을 쓰지 않는 독립 플로우이므로, 아래
// `refundGunghapUnlockIfLlmFailed()`가 Wallet/PointHistory를 직접
// 조작하는 축소판을 별도로 둔다).
//   - 환불 대상: "주제가 선택된(majorId 있음) 결과"에서 실제로 LLM을
//     호출했지만 MAX_LLM_ATTEMPTS(2)회 모두 실패해 fallback으로
//     귀결된 경우만(`interpretOutcome.source === "template"` **그리고**
//     애초에 LLM을 시도한 케이스 — 아래 레거시(majorId 없음) 분기는
//     처음부터 LLM을 시도조차 하지 않는 기존 정상 동작이므로 환불 대상이
//     아니다. 둘 다 llmSource="template"가 되지만 의미가 다르다).
//   - 사용자 경험: 환불되어도 fallback 텍스트(무료 템플릿 재포장)는 그대로
//     보여준다(§6 요구사항 "LLM 실패 시 fallback 결과 저장 및 재열람 처리"
//     유지) — "돈은 돌려주되 완전히 빈 결과를 보여주지는 않는다"는 절충.
//   - 멱등: 캐시(llmDetailJson)가 한 번 채워지면 이후 재열람은 캐시
//     히트 경로로 바로 빠지므로(아래 `if (outcome.result.llmDetailJson)`)
//     `generateAndCacheDetail()`/환불 로직 자체가 다시 실행되지 않는다 —
//     즉 환불도 생성과 마찬가지로 정확히 1회만 일어난다.
//
// [동시 요청에도 중복 차감 금지] 1차 트랜잭션은 기존과 동일한 이중 방어
// (SQLite 직렬화 + unique 제약 P2002 캐치)를 그대로 유지한다.
//
// [권한] 상세 보고서는 "내가 만든 궁합"의 결과이므로 invite.ownerId ===
// 요청자여야 한다(타인 결과 잠금해제 시도는 FORBIDDEN).
//
// [2026-12 "게스트도 상세 보고서를 무료로 본다" 설계 반영 — 생성 로직 공용화]
// 기존에 이 파일 안에만 있던 LLM 생성/캐시 로직(`generateAndCacheDetail`)을
// `gunghap-detail-generation.ts`로 추출해, 게스트 측 무료 열람 라우트
// (`g/[token]/detail/route.ts`)와 동일한 파이프라인을 공유한다 — "소유자가
// 보는 것과 게스트가 보는 것이 완전히 같은 콘텐츠"를 보장하기 위함이다.
// 이 파일(unlock)에는 "결제(100P 차감/환불)" 책임만 남긴다 — 생성 자체는
// 전혀 결제를 모르는 공용 모듈이 담당한다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { spendLuckPouch } from "@/lib/luck-pouch-engine";
import {
  resolveGunghapDetail,
  serializeGunghapDetailList,
  isKnownGunghapCategoryId,
} from "@/lib/gunghap/gunghap-detail-generation";
import {
  CORS_HEADERS,
  CORS_HEADERS_WITH_AUTH,
  getGunghapUnlockAmount,
  parseGunghapResultDbId,
  requireUser,
  resolveGunghapResultOwnerId,
  unauthorizedResponse,
} from "../../../_shared";

export const dynamic = "force-dynamic";

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ resultId: string }> },
) {
  const auth = await requireUser(request);
  if (!auth) return unauthorizedResponse();

  const { resultId } = await params;
  const dbId = parseGunghapResultDbId(resultId);
  if (dbId === null) {
    return NextResponse.json(
      { success: false, error: "resultId가 올바르지 않습니다." },
      { status: 400, headers: CORS_HEADERS },
    );
  }

  try {
    // [관리자 가격설정 연동] 트랜잭션 밖에서 현재 가격을 먼저 조회한다
    // (가격 자체는 거의 바뀌지 않는 값이라 트랜잭션 안에서 다시 조회할
    // 필요가 없다 — 짧은 SQLite 트랜잭션 유지 원칙).
    const unlockAmount = await getGunghapUnlockAmount();

    // ── 1차 트랜잭션: 소유권 확인 + 멱등 확인 + 가격 차감 ──
    const outcome = await prisma.$transaction(async (tx) => {
      const result = await tx.gunghapPairResult.findUnique({
        where: { id: dbId },
        include: { invite: { select: { ownerId: true, ownerName: true } } },
      });
      if (!result || result.deletedAt != null) {
        throw new Error("RESULT_NOT_FOUND");
      }
      // [Phase 2/3: DIRECT 결과(invite=null)는 ownerUserId로 판별 — 위
      // results/[resultId]/route.ts와 동일 원칙, 기존 INVITE 로직 불변]
      const resolvedOwnerId = resolveGunghapResultOwnerId(result);
      if (resolvedOwnerId !== auth.userId) {
        throw new Error("FORBIDDEN");
      }

      // [멱등 — 차감 전 선확인] 이미 해금했다면 재과금 없이 그대로 반환.
      const existing = await tx.gunghapUnlockRecord.findUnique({
        where: { userId_resultId: { userId: auth.userId, resultId: result.id } },
      });
      if (existing) {
        return { result, resolvedOwnerId, alreadyUnlocked: true, amount: existing.amount };
      }

      // [가격 차감 — Wallet 잔액 기준, 관리자 설정 가격 사용] 부족하면 차감 없이 예외.
      const spendResult = await spendLuckPouch(tx, {
        userId: auth.userId,
        amount: unlockAmount,
        sourceType: "gunghap_detail_unlock",
        sourceId: result.id,
        memo: `궁합지도 상세 보고서 해금 (${result.guestName})`,
      });
      if (!spendResult.ok) {
        throw new Error("INSUFFICIENT_BALANCE");
      }

      try {
        await tx.gunghapUnlockRecord.create({
          data: { userId: auth.userId, resultId: result.id, amount: unlockAmount },
        });
      } catch (e) {
        const code = (e as { code?: string }).code;
        // [동시 요청 극단 케이스] 차감까지 끝낸 뒤 insert에서 P2002가
        // 난다는 것은, 선확인 이후 아주 짧은 창(이론상 SQLite 단일 writer
        // 직렬화에서는 발생하지 않아야 하나, 방어적으로 처리) 사이에 다른
        // 트랜잭션이 끼어들었다는 뜻이다. 이 경우 이미 차감된 포인트는
        // 되돌리지 않고(트랜잭션 전체가 커밋되지 않으므로 자동 롤백됨)
        // 예외를 다시 던져 바깥 catch에서 일반 오류로 처리한다.
        if (code !== "P2002") throw e;
        throw new Error("CONCURRENT_UNLOCK_CONFLICT");
      }

      return {
        result,
        resolvedOwnerId,
        alreadyUnlocked: false,
        amount: unlockAmount,
        balanceAfter: spendResult.balanceAfter,
      };
    });

    // ── [공용 모듈 — 캐시 우선] 이미 llmDetailJson이 있으면 그대로
    // 반환하고, 없으면 생성한다(게스트용 detail 라우트와 동일한 함수).
    const detailOutcome = await resolveGunghapDetail(
      outcome.result,
      outcome.resolvedOwnerId!,
      outcome.result.invite?.ownerName ?? null,
    );
    const llmDetailList = detailOutcome.llmDetailList;
    const llmSourceForResponse = detailOutcome.llmSource;

    // [LLM 실패 환불 여부 — 응답에 항상 포함] 이번 호출에서 새로 생성했고
    // (캐시 히트가 아니고) 그 생성이 실제로 LLM을 시도했다가(majorId가
    // 알려진 주제) 실패해 template으로 귀결된 경우에만 환불을 시도한다.
    // 레거시(majorId 없음) 결과는 애초에 LLM을 시도하지 않으므로 환불 대상이
    // 아니고, 캐시 히트(이미 과거에 생성/환불 판단이 끝난 경우)는 아래에서
    // 과거 환불 이력만 조회한다.
    let refundedJustNow = false;
    if (
      detailOutcome.generatedJustNow &&
      llmSourceForResponse === "template" &&
      isKnownGunghapCategoryId(outcome.result.majorId)
    ) {
      try {
        refundedJustNow = await refundGunghapUnlockAmount(outcome.result.id);
      } catch (e) {
        console.error(
          `[gunghap/unlock] LLM 실패 환불 처리 실패 resultId=gr_${outcome.result.id}:`,
          e,
        );
      }
    }

    // [과거 환불 이력 조회 — 재열람 시에도 refunded:true를 계속 보여주기 위함]
    const refundRecord = refundedJustNow
      ? null // 방금 환불했으면 또 조회할 필요 없음(바로 true로 확정).
      : await prisma.pointHistory.findFirst({
          where: { sourceType: "gunghap_detail_unlock_refund", sourceId: outcome.result.id },
          select: { id: true },
        });
    const refunded = refundedJustNow || refundRecord != null;

    return NextResponse.json(
      {
        success: true,
        data: {
          unlocked: true,
          alreadyUnlocked: outcome.alreadyUnlocked,
          amountCharged: outcome.alreadyUnlocked ? 0 : outcome.amount,
          balanceAfter: "balanceAfter" in outcome ? outcome.balanceAfter : undefined,
          llmSource: llmSourceForResponse,
          // [LLM 실패 환불] true면 "실제 LLM 호출이 모두 실패해 100P를
          // 환불했고, 대신 무료 템플릿 기반 결과를 보여주는 중"이라는 뜻.
          // Flutter 쪽에서 이 플래그로 "일부 환불 안내" 배너를 띄울 수 있다
          // (이번 승인 범위에서는 서버 플래그 제공까지만 — Flutter UI 반영은
          // 별도 작업으로 분리).
          refunded,
          detail: serializeGunghapDetailList(llmDetailList),
        },
      },
      { headers: CORS_HEADERS },
    );
  } catch (e) {
    const message = e instanceof Error ? e.message : "UNKNOWN";
    const errorMap: Record<string, { status: number; error: string }> = {
      RESULT_NOT_FOUND: { status: 404, error: "결과를 찾을 수 없어요." },
      FORBIDDEN: { status: 403, error: "내가 만든 궁합 결과만 해금할 수 있어요." },
      INSUFFICIENT_BALANCE: { status: 400, error: "복주머니가 부족해요." },
      CONCURRENT_UNLOCK_CONFLICT: { status: 409, error: "처리 중 충돌이 발생했어요. 다시 시도해 주세요." },
    };
    const mapped = errorMap[message];
    if (mapped) {
      return NextResponse.json(
        { success: false, error: mapped.error, code: message },
        { status: mapped.status, headers: CORS_HEADERS },
      );
    }
    console.error("[POST /api/public/gunghap/results/[resultId]/unlock] 실패:", e);
    return NextResponse.json(
      { success: false, error: "잠금해제 처리 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS },
    );
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 200, headers: CORS_HEADERS_WITH_AUTH });
}

/**
 * [LLM 실패 환불 — 단건, 멱등] `GunghapUnlockRecord`로 이미 "차감됐다"는
 * 사실이 보장되는 resultId에 대해, 정확히 1회만 100P를 되돌린다.
 * `PointHistory(sourceType: "gunghap_detail_unlock_refund", sourceId: resultId)`
 * 행의 존재 여부로 멱등을 보장한다(스키마 변경 없이 기존
 * `@@index([sourceType, sourceId])`로 조회 가능) — 동시 요청이 겹쳐도
 * `inFlightLlmGeneration` in-flight dedup이 애초에 이 함수가 같은 resultId에
 * 대해 동시에 두 번 실행되는 것 자체를 막아주므로, 이 조회는 "같은 보고서를
 * 나중에 재열람(캐시 미스가 재발하지 않는 한 사실상 재호출되지 않음)"하는
 * 극단적 레이스에 대비한 2중 방어다.
 */
async function refundGunghapUnlockAmount(resultId: number): Promise<boolean> {
  return prisma.$transaction(async (tx) => {
    const already = await tx.pointHistory.findFirst({
      where: { sourceType: "gunghap_detail_unlock_refund", sourceId: resultId },
      select: { id: true },
    });
    if (already) return false;

    const unlockRecord = await tx.gunghapUnlockRecord.findFirst({ where: { resultId } });
    if (!unlockRecord) return false; // 차감 기록 자체가 없으면(이론상 불가) 환불할 것도 없음.

    const wallet = await tx.wallet.findFirst({
      where: { userId: unlockRecord.userId, currencyType: "POINT", deletedAt: null },
    });
    if (!wallet) return false;

    // [관리자 가격설정 연동] 환불 금액은 "현재 가격"이 아니라 반드시 이
    // unlockRecord에 당시 실제로 차감된 금액(amount)을 그대로 돌려준다 —
    // 차감 이후 관리자가 가격을 바꿔도 환불액이 달라지지 않도록 하기 위함.
    const amount = unlockRecord.amount;
    const balanceAfter = wallet.balance + amount;
    await tx.wallet.update({
      where: { id: wallet.id },
      data: { balance: balanceAfter, balanceSyncedAt: new Date() },
    });
    await tx.pointHistory.create({
      data: {
        walletId: wallet.id,
        userId: unlockRecord.userId,
        amount,
        type: "earn",
        sourceType: "gunghap_detail_unlock_refund",
        sourceId: resultId,
        balanceAfter,
        memo: "궁합지도 상세 해석 생성 실패로 인한 자동 환불(무료 템플릿으로 대체 제공)",
      },
    });
    return true;
  });
}
