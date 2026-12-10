// [dowanyeo_v2(9섹션) 결제+생성 연동 — 2026-12] GET /api/public/premium-saju/dowanyeo-report/status/[jobId]
//
// start route.ts가 fire-and-forget으로 던진 DowanyeoReportJob의 현재 상태를
// Flutter가 폴링(3초 간격 권장, README §5 07 "가짜 타이머로 넘기지 않습니다")
// 하기 위한 조회 전용 엔드포인트. 본인 소유 Job만 조회 가능하다(userId 교차
// 확인 — 다른 사용자의 jobId를 추측해 조회하는 것을 막는다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest } from "@/lib/user-auth";

export const dynamic = "force-dynamic";

// [CORS — start/route.ts와 동일한 이유] Flutter Web 프리뷰에서 폴링이
// 막히지 않도록 연다.
const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 204,
    headers: {
      ...CORS_HEADERS,
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    },
  });
}

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ jobId: string }> }
) {
  try {
    const auth = await authenticateRequest(request);
    if (!auth) {
      return NextResponse.json(
        { success: false, error: "로그인이 필요합니다.", code: "LOGIN_REQUIRED" },
        { status: 401, headers: CORS_HEADERS }
      );
    }

    const { jobId: jobIdRaw } = await params;
    const jobId = Number(jobIdRaw);
    if (!Number.isInteger(jobId)) {
      return NextResponse.json(
        { success: false, error: "잘못된 요청입니다.", code: "INVALID_JOB_ID" },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const job = await prisma.dowanyeoReportJob.findUnique({ where: { id: jobId } });
    if (!job || job.userId !== auth.userId) {
      return NextResponse.json(
        { success: false, error: "신청 내역을 찾을 수 없습니다.", code: "JOB_NOT_FOUND" },
        { status: 404, headers: CORS_HEADERS }
      );
    }

    // status: "pending" | "success" | "failed". 성공 시에만 result를 그대로
    // 파싱해 내려준다(실패/대기 중에는 null) — resultJson은 saju_engine
    // DowanyeoReportResult 전체(9섹션)를 그대로 보존한 문자열이다.
    let result: unknown = null;
    if (job.status === "success" && job.resultJson) {
      try {
        result = JSON.parse(job.resultJson);
      } catch {
        result = null;
      }
    }

    return NextResponse.json(
      {
        success: true,
        data: {
          jobId: job.id,
          status: job.status,
          result,
          errorMessage: job.status === "failed" ? job.errorMessage : null,
          refunded: job.refundedAt != null,
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[GET /api/public/premium-saju/dowanyeo-report/status/[jobId]] 알 수 없는 오류:", e);
    return NextResponse.json(
      { success: false, error: "서버 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
