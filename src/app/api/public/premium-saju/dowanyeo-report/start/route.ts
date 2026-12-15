// [dowanyeo_v2(9섹션) 결제+생성 연동 — 2026-12] POST /api/public/premium-saju/dowanyeo-report/start
//
// [설계 — "진행" 확정안 그대로 구현]
//   1) admin_web 지갑이 결제 확인의 메인이다 — 이 라우트 안에서 Prisma
//      트랜잭션으로 Wallet.balance(복주머니)를 원자적으로 차감함과 동시에
//      DowanyeoReportJob(status="pending") 행을 생성한다(잔액부족이면 행 자체를
//      만들지 않는다 — spendLuckPouch()의 "임의 차감 금지" 원칙과 동일).
//   2) Python saju_engine의 AbuseGuard(payment_id)는 보조 안전장치일 뿐이다 —
//      payment_id로 이 Job의 id(문자열화)를 그대로 전달한다.
//   3) 생성이 5분 이상(실측 321초) 걸릴 수 있어 이 라우트는 트랜잭션 커밋 직후
//      callDowanyeoReport()를 "기다리지 않고"(fire-and-forget) 바로 jobId를
//      반환한다. admin_web은 서버리스가 아니라 영속 Node 프로세스(`next start`)
//      이므로, 응답을 보낸 뒤에도 이 프로미스는 계속 실행되어 완료 시 Job 행을
//      success/failed로 갱신한다(완료 전 진행 상태는 status 폴링 라우트가
//      "pending"으로 그대로 보여준다 — 폴링 쪽에 별도 "진행 단계" 필드는
//      두지 않는다, Flutter 쪽 5단계 감성 문구는 클라이언트가 자체 타이머로
//      순환 표시하고 최종 성공/실패만 서버 값을 따른다).
//   4) 생성 실패 시 반드시 환불한다("생성이 실패하면 복주머니는 그대로
//      돌려 드려요") — ResultAccessService.failAndRefundResultAccess()와
//      동일한 원자적 가드(updateMany where status="pending")로 중복 환불을
//      막는다.
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest } from "@/lib/user-auth";
import { spendLuckPouch } from "@/lib/luck-pouch-engine";
import { createNotification, sajuReportDeepLink } from "@/lib/notification-engine";
import {
  callDowanyeoReport,
  SajuEngineClientError,
  type SajuBirthInput,
  type DowanyeoRealityInput,
} from "@/lib/saju-renewal/saju-engine-client";

export const dynamic = "force-dynamic";

// [CORS — Flutter 웹 프리뷰 대응] wallet/route.ts 등 기존 공개 API와 동일하게
// Access-Control-Allow-Origin을 연다. 이 라우트가 없으면 Flutter Web(다른
// 오리진의 브라우저)에서 결제+생성 신청 자체가 막힌다(Android/iOS 네이티브는
// CORS 영향을 받지 않지만, 웹 프리뷰 테스트를 위해 동일하게 적용).
const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 204,
    headers: {
      ...CORS_HEADERS,
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}

/** README §5 06g와 동일 값(Flutter kPremiumSajuNeedPouch=990). 가격 변경 시
 * 이 상수만 바꾸면 된다 — 과거 Job 행은 당시 실제 차감액(pouchAmount)을
 * 그대로 보존하므로 영향 없다. */
const DOWANYEO_REPORT_PRICE = 990;

class DowanyeoStartError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

const ERROR_STATUS: Record<string, number> = {
  LOGIN_REQUIRED: 401,
  BIRTH_INFO_REQUIRED: 400,
  GENDER_REQUIRED: 400,
  INSUFFICIENT_POUCH_BALANCE: 400,
};

const ERROR_MESSAGE: Record<string, string> = {
  LOGIN_REQUIRED: "로그인이 필요합니다.",
  BIRTH_INFO_REQUIRED: "출생정보가 등록되어 있지 않습니다. 프로필을 먼저 입력해주세요.",
  GENDER_REQUIRED: "성별을 입력해 주세요.",
  INSUFFICIENT_POUCH_BALANCE: "보유한 복주머니가 부족합니다.",
};

/** "YYYY-MM-DD" → {year,month,day}. engine/pillars/route.ts와 동일 패턴. */
function parseBirthDate(birthDate: string): { year: number; month: number; day: number } | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate);
  if (!match) return null;
  return { year: Number(match[1]), month: Number(match[2]), day: Number(match[3]) };
}

function parseBirthTime(
  birthTime: string | null | undefined,
  birthTimeUnknown: boolean
): { hour?: number; minute?: number } {
  if (birthTimeUnknown || !birthTime) return {};
  const match = /^(\d{1,2}):(\d{1,2})$/.exec(birthTime);
  if (!match) return {};
  return { hour: Number(match[1]), minute: Number(match[2]) };
}

interface RequestBody {
  /** README §5 04 "현실정보"의 자유 질문(PremiumSajuRealityInfo.question). */
  question?: unknown;
  // [2026-12 현실정보(INPUT) 5필드] PremiumSajuRealityInfo(Flutter)와 1:1
  // 대응 — 전부 선택값, 생략 시 기존 동작과 100% 동일(하위 호환).
  marriage?: unknown;
  kids?: unknown;
  job?: unknown;
  love?: unknown;
  interest?: unknown;
}

/** rawBody의 현실정보 필드를 DowanyeoRealityInput으로 안전 파싱한다. 타입이
 * 어긋나면(예: 문자열이 아님) 해당 필드만 undefined로 떨어뜨려 엔진 쪽
 * Optional 기본값(None)과 동일하게 처리되도록 한다 — question 파싱과
 * 동일한 방어적 패턴. */
function parseReality(rawBody: RequestBody): DowanyeoRealityInput {
  const str = (v: unknown): string | undefined =>
    typeof v === "string" && v.trim() !== "" ? v.slice(0, 200) : undefined;
  const interest =
    Array.isArray(rawBody.interest) && rawBody.interest.every((v) => typeof v === "string")
      ? (rawBody.interest as string[]).slice(0, 20)
      : undefined;
  return {
    marriage: str(rawBody.marriage),
    kids: str(rawBody.kids),
    job: str(rawBody.job),
    love: str(rawBody.love),
    interest,
  };
}

/**
 * [비동기 생성 — 트랜잭션 밖에서 호출] Job을 "진행 중"으로 표시하고 엔진을
 * 호출한 뒤, 결과에 따라 success/failed로 종결하고 실패 시 환불한다. 이
 * 함수의 Promise는 start 핸들러가 await하지 않는다(fire-and-forget) — 응답은
 * 이미 jobId와 함께 반환된 뒤이므로, 여기서 던지는 예외는 밖에서 잡을 수
 * 없다. 그래서 내부에서 전부 try/catch로 직접 처리하고 console.error로만
 * 남긴다(미처리 rejection으로 프로세스에 영향 주지 않기 위함).
 */
async function runDowanyeoGenerationInBackground(
  jobId: number,
  userId: number,
  birthInput: SajuBirthInput,
  question: string,
  pouchAmount: number,
  reality: DowanyeoRealityInput
): Promise<void> {
  try {
    await prisma.dowanyeoReportJob.update({
      where: { id: jobId },
      data: { startedAt: new Date() },
    });

    const result = await callDowanyeoReport(birthInput, String(jobId), question, {}, reality);

    // [완료 알림 — Task D2] Job 상태 갱신과 알림 생성을 하나의 트랜잭션으로
    // 묶는다(createNotification은 tx를 받는 전제이므로 — notification-engine.ts
    // 관례와 동일). 실제 OS 푸시(FCM)는 존재하지 않으므로 여기서 생성되는
    // 것은 앱 내 알림센터(벨) 항목뿐이다 — Flutter NotificationProvider가
    // `/api/public/notifications` 폴링/진입 시 조회로 받아본다.
    await prisma.$transaction(async (tx) => {
      const claimed = await tx.dowanyeoReportJob.updateMany({
        where: { id: jobId, status: "pending" },
        data: {
          status: "success",
          resultJson: JSON.stringify(result),
          completedAt: new Date(),
        },
      });
      // count !== 1이면 이미 다른 경로로 종결된 것 — 중복 알림 방지.
      if (claimed.count !== 1) return;

      await createNotification(tx, {
        userId,
        category: "fortune_update",
        title: "정통종합사주 풀이서가 도착했어요",
        body: "도완녀 선생님의 정통종합사주 9가지 이야기가 모두 완성됐어요.",
        deepLink: sajuReportDeepLink(jobId),
      });
    });
  } catch (e) {
    const message =
      e instanceof SajuEngineClientError
        ? e.message
        : e instanceof Error
          ? e.message
          : String(e);
    console.error(`[dowanyeo-report/start] Job#${jobId} 생성 실패:`, message);

    await prisma.$transaction(async (tx) => {
      const claimed = await tx.dowanyeoReportJob.updateMany({
        where: { id: jobId, status: "pending" },
        data: { status: "failed", errorMessage: message, completedAt: new Date() },
      });
      // count !== 1이면 이미 다른 경로(예: 중복 호출)로 종결된 것 — 중복 환불 방지.
      if (claimed.count !== 1) return;

      // [환불 — ResultAccessService.failAndRefundResultAccess()와 동일 원리]
      // spendLuckPouch는 "지출" 전용이라 역연산은 직접 처리한다(Wallet 원상복구 +
      // PouchPurchaseLot 복구는 하지 않는다 — lot은 "구매분 7일 환불 추적"
      // 용도이고, 여기 환불은 "생성 실패에 대한 즉시 복구"라 전액을 그냥
      // Wallet.balance에 더해 돌려준다. 동일 사용자가 이후 실제로 구매환불을
      // 받을 금액 계산에는 영향이 없다 — 이 990개는애초에 lot에서 차감되지
      // 않은 "일반 잔액" 차감으로 취급해도 안전하다, 미출시 상태라 실사용 영향 없음).
      const wallet = await tx.wallet.findFirst({
        where: { userId, currencyType: "POINT", deletedAt: null },
      });
      if (!wallet) return;
      const balanceAfter = wallet.balance + pouchAmount;
      await tx.wallet.update({
        where: { id: wallet.id },
        data: { balance: balanceAfter, balanceSyncedAt: new Date() },
      });
      await tx.pointHistory.create({
        data: {
          walletId: wallet.id,
          userId,
          amount: pouchAmount,
          type: "earn",
          sourceType: "dowanyeo_report_refund",
          sourceId: jobId,
          balanceAfter,
          memo: "정통종합사주 생성 실패 환불",
        },
      });
      await tx.dowanyeoReportJob.update({
        where: { id: jobId },
        data: { refundedAt: new Date() },
      });
    });
  }
}

export async function POST(request: NextRequest) {
  try {
    const auth = await authenticateRequest(request);
    if (!auth) {
      throw new DowanyeoStartError("LOGIN_REQUIRED", ERROR_MESSAGE.LOGIN_REQUIRED);
    }
    const userId = auth.userId;

    let rawBody: RequestBody = {};
    try {
      rawBody = await request.json();
    } catch {
      // 본문이 비어있어도 question은 선택값이므로 통과시킨다.
    }
    const question = typeof rawBody.question === "string" ? rawBody.question.slice(0, 2000) : "";
    const reality = parseReality(rawBody);

    // ── 항상 "내 사주"만 생성한다(모드 B 없음) — engine/pillars/route.ts의
    // 모드 A와 동일한 UserProfile 조회 패턴. ──
    const user = await prisma.user.findUnique({ where: { id: userId }, include: { profile: true } });
    if (!user || !user.profile?.birthDate) {
      throw new DowanyeoStartError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
    }
    const parsedDate = parseBirthDate(user.profile.birthDate);
    if (!parsedDate) {
      throw new DowanyeoStartError("BIRTH_INFO_REQUIRED", ERROR_MESSAGE.BIRTH_INFO_REQUIRED);
    }
    const { hour, minute } = parseBirthTime(user.profile.birthTime, user.profile.birthTimeUnknown);
    const gender = user.gender === "male" || user.gender === "female" ? user.gender : undefined;
    if (!gender) {
      throw new DowanyeoStartError("GENDER_REQUIRED", ERROR_MESSAGE.GENDER_REQUIRED);
    }

    const birthInput: SajuBirthInput = {
      year: parsedDate.year,
      month: parsedDate.month,
      day: parsedDate.day,
      hour,
      minute,
      gender,
      isLunar: user.profile.isLunar,
      isLeapMonth: user.profile.isLeapMonth,
    };

    // ── §"admin_web 지갑이 메인" — 차감과 Job 생성을 하나의 트랜잭션으로 원자화. ──
    const job = await prisma.$transaction(async (tx) => {
      const spend = await spendLuckPouch(tx, {
        userId,
        amount: DOWANYEO_REPORT_PRICE,
        sourceType: "dowanyeo_report",
        memo: "정통종합사주(도완녀) 생성 신청",
      });
      if (!spend.ok) {
        throw new DowanyeoStartError(
          "INSUFFICIENT_POUCH_BALANCE",
          ERROR_MESSAGE.INSUFFICIENT_POUCH_BALANCE
        );
      }
      return tx.dowanyeoReportJob.create({
        data: {
          userId,
          pouchAmount: DOWANYEO_REPORT_PRICE,
          status: "pending",
          requestPayload: JSON.stringify({ ...birthInput, question, ...reality }),
        },
      });
    });

    // ── [비동기 트리거 — 응답을 막지 않음] 321초+ 걸릴 수 있는 엔진 호출을
    // await하지 않고 백그라운드로 던진다. admin_web은 영속 Node 프로세스라
    // 이 Promise는 응답 이후에도 계속 실행된다. ──
    void runDowanyeoGenerationInBackground(
      job.id,
      userId,
      birthInput,
      question,
      DOWANYEO_REPORT_PRICE,
      reality
    );

    return NextResponse.json(
      { success: true, data: { jobId: job.id } },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    if (e instanceof DowanyeoStartError) {
      return NextResponse.json(
        { success: false, error: e.message, code: e.code },
        { status: ERROR_STATUS[e.code] ?? 400, headers: CORS_HEADERS }
      );
    }
    console.error("[POST /api/public/premium-saju/dowanyeo-report/start] 알 수 없는 오류:", e);
    return NextResponse.json(
      { success: false, error: "서버 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
