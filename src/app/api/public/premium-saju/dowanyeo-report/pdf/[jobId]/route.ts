// [dowanyeo_v2(9섹션) PDF 발급 — 2026-12 TodoWrite #9b] POST
// /api/public/premium-saju/dowanyeo-report/pdf/[jobId]
//
// [이 라우트의 역할] 이미 status="success"로 완결된 DowanyeoReportJob
// (9섹션 LLM 생성 완료)에 대해, 그 결과를 A4 PDF로 렌더링하고 qa-check.ts
// 검사를 통과한 경우에만 다운로드 가능 상태로 전환한다. resultJson(9섹션
// LLM 원문) 생성과는 완전히 분리된 "후속 단계"다 — start/route.ts의
// runDowanyeoGenerationInBackground()는 이 라우트를 호출하지 않는다
// (PDF는 고객이 "PDF 받기"를 눌렀을 때 On-demand로 생성한다 — 모든
// 성공 Job에 대해 자동으로 PDF까지 만들면 saju_engine facts/categories69를
// 불필요하게 추가 호출하게 되어, 9섹션만 보고 PDF를 받지 않는 고객에게도
// 비용이 발생한다).
//
// [파이프라인 — 전부 기존 모듈 그대로 재사용, 새 계산 없음]
//   1) job.requestPayload를 SajuBirthInput으로 복원(이미 start route.ts가
//      저장해 둔 "엔진에 실제로 쓰인 입력값" 그대로 — 재파싱 없음)
//   2) getSajuFacts() — birthKey 캐시 재사용(엔진 재계산 없음, §6/§7 원칙)
//   3) callCategories69() — 캐시 없음(건당 1회, 15s 타임아웃)
//   4) job.resultJson을 DowanyeoReportResult로 파싱(이미 9섹션+front
//      전부 포함 — 재생성하지 않음)
//   5) profile.birthText/name을 profile-text.ts로 조립(발명 금지 근거는
//      그 파일 주석 참고)
//   6) buildReportJson() → renderReportToPdf() → runQaCheck()
//   7) 불합격(qa-check.ts의 passed=false)이면 PDF를 저장하지 않고
//      pdfStatus="failed"로 기록(README §6 step5 "실패 시 발급하지
//      않습니다" — 고객에게 불완전한 PDF를 주지 않는다)
//   8) 합격이면 pdf-storage.ts로 비공개 디렉터리에 저장 + 토큰 발급 +
//      만료일(완료 시각+3개월) + pdfStatus="ready"
import { randomBytes } from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest } from "@/lib/user-auth";
import {
  getSajuFacts,
  callCategories69,
  SajuEngineClientError,
  type SajuBirthInput,
  type DowanyeoReportResult,
} from "@/lib/saju-renewal/saju-engine-client";
import { buildReportJson } from "@/lib/dowanyeo-pdf/build-report-json";
import { renderReportToPdf, RenderPdfError } from "@/lib/dowanyeo-pdf/render-pdf";
import { runQaCheck } from "@/lib/dowanyeo-pdf/qa-check";
import { writeDowanyeoPdf, PdfStorageError } from "@/lib/dowanyeo-pdf/pdf-storage";
import { formatBirthTextKo, resolveProfileName } from "@/lib/dowanyeo-pdf/profile-text";

export const dynamic = "force-dynamic";

// [CORS — start/status route.ts와 동일한 이유] Flutter Web 프리뷰 대응.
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

/** README/기획 확정값(TodoWrite #5 schema.prisma 주석과 동일) — PDF
 * 생성 완료 시각 + 3개월. */
const PDF_EXPIRY_MONTHS = 3;

class PdfGenerateError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

const ERROR_STATUS: Record<string, number> = {
  LOGIN_REQUIRED: 401,
  INVALID_JOB_ID: 400,
  JOB_NOT_FOUND: 404,
  JOB_NOT_SUCCESS: 409,
  PDF_ALREADY_GENERATING: 409,
  INVALID_REQUEST_PAYLOAD: 500,
  INVALID_RESULT_JSON: 500,
  QA_CHECK_FAILED: 422,
  REPORT_CONTENT_INCOMPLETE: 422,
};

const ERROR_MESSAGE: Record<string, string> = {
  LOGIN_REQUIRED: "로그인이 필요합니다.",
  INVALID_JOB_ID: "잘못된 요청입니다.",
  JOB_NOT_FOUND: "신청 내역을 찾을 수 없습니다.",
  JOB_NOT_SUCCESS: "아직 리포트 생성이 완료되지 않았습니다.",
  PDF_ALREADY_GENERATING: "이미 PDF를 생성하고 있어요. 잠시 후 다시 시도해주세요.",
  INVALID_REQUEST_PAYLOAD: "요청 정보가 손상되어 PDF를 생성할 수 없습니다.",
  INVALID_RESULT_JSON: "리포트 결과가 손상되어 PDF를 생성할 수 없습니다.",
};

/** job.requestPayload(= start/route.ts가 JSON.stringify({...birthInput,
 * question, ...reality})로 저장한 문자열)에서 SajuBirthInput 부분만
 * 복원한다. birthInput 필드들(year/month/day/hour/minute/gender/isLunar/
 * isLeapMonth)은 이미 "엔진에 실제로 전달된 값 그대로"이므로 재파싱하지
 * 않고 그대로 꺼내 쓴다(§4 원칙 — 재계산 금지와 동일하게, 재파싱도
 * 하지 않는다: 문자열 날짜를 다시 쪼개는 것이 아니라 이미 구조화된
 * 숫자 필드를 그대로 읽는다). */
function parseBirthInputFromPayload(requestPayload: string): SajuBirthInput | null {
  let raw: unknown;
  try {
    raw = JSON.parse(requestPayload);
  } catch {
    return null;
  }
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  if (typeof r.year !== "number" || typeof r.month !== "number" || typeof r.day !== "number") {
    return null;
  }
  return {
    year: r.year,
    month: r.month,
    day: r.day,
    hour: typeof r.hour === "number" ? r.hour : undefined,
    minute: typeof r.minute === "number" ? r.minute : undefined,
    gender: r.gender === "male" || r.gender === "female" ? r.gender : undefined,
    isLunar: typeof r.isLunar === "boolean" ? r.isLunar : undefined,
    isLeapMonth: typeof r.isLeapMonth === "boolean" ? r.isLeapMonth : undefined,
  };
}

export async function POST(
  request: NextRequest,
  { params }: { params: Promise<{ jobId: string }> }
) {
  try {
    const auth = await authenticateRequest(request);
    if (!auth) {
      throw new PdfGenerateError("LOGIN_REQUIRED", ERROR_MESSAGE.LOGIN_REQUIRED);
    }

    const { jobId: jobIdRaw } = await params;
    const jobId = Number(jobIdRaw);
    if (!Number.isInteger(jobId)) {
      throw new PdfGenerateError("INVALID_JOB_ID", ERROR_MESSAGE.INVALID_JOB_ID);
    }

    const job = await prisma.dowanyeoReportJob.findUnique({
      where: { id: jobId },
      include: { user: { include: { profile: true } } },
    });
    if (!job || job.userId !== auth.userId) {
      throw new PdfGenerateError("JOB_NOT_FOUND", ERROR_MESSAGE.JOB_NOT_FOUND);
    }
    if (job.status !== "success" || !job.resultJson) {
      throw new PdfGenerateError("JOB_NOT_SUCCESS", ERROR_MESSAGE.JOB_NOT_SUCCESS);
    }
    // [이미 ready면 그대로 성공 응답 — 재생성하지 않는다] 고객이 "PDF
    // 받기"를 중복 클릭해도 비싼 Playwright 렌더를 매번 다시 돌리지
    // 않는다. pdfStatus="pending"(최초) 또는 "failed"(재시도 희망)일
    // 때만 아래로 진행한다.
    if (job.pdfStatus === "ready" && job.pdfDownloadToken && job.pdfExpiresAt) {
      return NextResponse.json(
        {
          success: true,
          data: {
            jobId: job.id,
            pdfStatus: job.pdfStatus,
            pdfDownloadToken: job.pdfDownloadToken,
            pdfExpiresAt: job.pdfExpiresAt.toISOString(),
          },
        },
        { headers: CORS_HEADERS }
      );
    }

    // [중복 생성 가드 — updateMany where로 원자적 선점] 같은 Job에 대해
    // 동시에 두 번 눌렀을 때, Playwright 렌더(초 단위 비용)가 두 번
    // 돌지 않도록 "pending/failed" 상태에서만 "generating"으로 선점한다.
    const claimed = await prisma.dowanyeoReportJob.updateMany({
      where: { id: jobId, pdfStatus: { in: ["pending", "failed"] } },
      data: { pdfStatus: "generating" },
    });
    if (claimed.count !== 1) {
      throw new PdfGenerateError("PDF_ALREADY_GENERATING", ERROR_MESSAGE.PDF_ALREADY_GENERATING);
    }

    try {
      const birthInput = parseBirthInputFromPayload(job.requestPayload);
      if (!birthInput) {
        throw new PdfGenerateError("INVALID_REQUEST_PAYLOAD", ERROR_MESSAGE.INVALID_REQUEST_PAYLOAD);
      }

      let dowanyeoReport: DowanyeoReportResult;
      try {
        dowanyeoReport = JSON.parse(job.resultJson) as DowanyeoReportResult;
      } catch {
        throw new PdfGenerateError("INVALID_RESULT_JSON", ERROR_MESSAGE.INVALID_RESULT_JSON);
      }

      // ── [facts/categories69 — 발명 없음, 기존 엔진 클라이언트 재사용] ──
      // getSajuFacts()는 birthKey 캐시가 있으면 엔진을 재호출하지 않는다
      // (9섹션 생성 시점에 이미 같은 birthInput으로 한 번 호출됐을
      // 가능성이 높으므로 보통 캐시 히트).
      const { facts } = await getSajuFacts(birthInput);
      const categories69Response = await callCategories69(birthInput);

      const profile = job.user.profile;
      const birthText = formatBirthTextKo({
        year: birthInput.year,
        month: birthInput.month,
        day: birthInput.day,
        isLunar: birthInput.isLunar ?? false,
        hour: birthInput.hour,
        minute: birthInput.minute,
        timeUnknown: profile?.birthTimeUnknown ?? birthInput.hour === undefined,
      });
      const name = resolveProfileName(profile?.realName, job.user.nickname);
      const sex: "남자" | "여자" = birthInput.gender === "female" ? "여자" : "남자";
      const timeKnown = !(profile?.birthTimeUnknown ?? birthInput.hour === undefined);

      const reportJson = buildReportJson({
        facts,
        categories69: categories69Response.categories69,
        dowanyeoReport,
        front: dowanyeoReport.front ?? null,
        profile: { name, birthText, sex, timeKnown },
      });

      const renderResult = await renderReportToPdf(reportJson);
      const qa = runQaCheck(reportJson, renderResult);

      if (!qa.passed) {
        // [README §6 step5 "실패 시 발급하지 않습니다"] 불합격 사유를
        // errorMessage 자리와 별개로 pdfStatus="failed"로만 남긴다 —
        // resultJson(9섹션)은 그대로 보존하고(이미 성공한 생성), PDF
        // 쪽만 재시도 가능 상태로 둔다.
        console.error(
          `[dowanyeo-report/pdf] Job#${jobId} qa-check 불합격:`,
          qa.fails.join(" | ")
        );
        await prisma.dowanyeoReportJob.update({
          where: { id: jobId },
          data: { pdfStatus: "failed" },
        });
        // [2026-12 사용자 실측 신고 — 정직한 실패 메시지] rule_fallback
        // (LLM 생성이 끝내 실패해 계산값이 그대로 노출)이 원인일 때
        // "다시 시도해주세요"는 거짓 희망이다 — 이 라우트의 재시도는
        // job.resultJson(이미 확정된 9섹션 텍스트)을 그대로 다시 읽어
        // PDF만 재렌더링할 뿐, 실패한 섹션의 LLM 재생성은 전혀 수행하지
        // 않으므로 몇 번을 눌러도 똑같이 실패한다(발명 금지 — 고객에게
        // 거짓 안내를 하지 않는다). 이 경우는 9섹션 리포트 자체의 재생성이
        // 필요하다는 사실을 정확히 알린다.
        const isFallbackIssue = qa.fails.some((f) => f.includes("[미완성본문]"));
        throw new PdfGenerateError(
          isFallbackIssue ? "REPORT_CONTENT_INCOMPLETE" : "QA_CHECK_FAILED",
          isFallbackIssue
            ? "리포트 일부 내용이 완전히 생성되지 못했습니다. 고객센터로 문의해주시면 리포트를 다시 생성해드리겠습니다."
            : "PDF 생성 결과가 검수 기준을 통과하지 못했습니다. 다시 시도해주세요."
        );
      }

      const pdfExpiresAt = new Date();
      pdfExpiresAt.setMonth(pdfExpiresAt.getMonth() + PDF_EXPIRY_MONTHS);
      // [bokju-coupon-service.ts redeemToken 관례와 동일] 추측 불가능한
      // 1회성 다운로드 식별자. unique 제약으로 DB 레벨 충돌 방지.
      const pdfDownloadToken = randomBytes(16).toString("hex");

      await writeDowanyeoPdf(jobId, renderResult.pdfBuffer);
      await prisma.dowanyeoReportJob.update({
        where: { id: jobId },
        data: {
          pdfPath: `dowanyeo_${jobId}.pdf`,
          pdfExpiresAt,
          pdfDownloadToken,
          pdfStatus: "ready",
        },
      });

      return NextResponse.json(
        {
          success: true,
          data: {
            jobId: job.id,
            pdfStatus: "ready",
            pdfDownloadToken,
            pdfExpiresAt: pdfExpiresAt.toISOString(),
          },
        },
        { headers: CORS_HEADERS }
      );
    } catch (innerError) {
      // [선점 해제] QA_CHECK_FAILED 경로는 이미 위에서 "failed"로 기록했다
      // — 여기서는 그 밖의 예외(엔진 호출 실패, 렌더 실패 등)에서만
      // "generating" 상태가 영구히 남지 않도록 "failed"로 되돌린다.
      if (
        !(innerError instanceof PdfGenerateError && innerError.code === "QA_CHECK_FAILED")
      ) {
        await prisma.dowanyeoReportJob
          .updateMany({
            where: { id: jobId, pdfStatus: "generating" },
            data: { pdfStatus: "failed" },
          })
          .catch(() => undefined);
      }
      throw innerError;
    }
  } catch (e) {
    if (e instanceof PdfGenerateError) {
      return NextResponse.json(
        { success: false, error: e.message, code: e.code },
        { status: ERROR_STATUS[e.code] ?? 400, headers: CORS_HEADERS }
      );
    }
    const message =
      e instanceof SajuEngineClientError || e instanceof RenderPdfError || e instanceof PdfStorageError
        ? e.message
        : e instanceof Error
          ? e.message
          : String(e);
    console.error("[POST /api/public/premium-saju/dowanyeo-report/pdf/[jobId]] 오류:", message);
    return NextResponse.json(
      { success: false, error: "PDF 생성 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
