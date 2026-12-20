// [정통종합사주 "13 나의 사주 보관함" 다건화 — 2026-12] GET /api/public/premium-saju/dowanyeo-report/list
//
// [배경] PremiumSajuLibraryScreen(Flutter)은 기존에 PremiumSajuState.reportId
// (세션 메모리의 "방금 발급된 리포트 1건"만)만 보여줄 수 있었다 — 코드
// 주석이 예고했던 "Step 3: 여러 건의 발급 이력을 보관하는 서버 목록 API"가
// 바로 이 라우트다. 로그인한 사용자의 DowanyeoReportJob 전체를
// createdAt desc로 반환한다(본인 소유만 — userId 교차 확인, status/[jobId]
// 라우트와 동일한 인증 패턴 재사용).
//
// [응답 설계] 각 리포트의 result(9섹션 전체 JSON)는 목록에 포함하지 않는다
// (용량이 크고 목록 화면에서는 필요 없음) — 상세 열람은 기존
// status/[jobId] 라우트가 이미 result까지 내려주므로 그대로 재사용한다
// (새 메커니즘을 만들지 않는다).
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { authenticateRequest } from "@/lib/user-auth";

export const dynamic = "force-dynamic";

// [CORS — start/status route.ts와 동일한 이유] Flutter Web 프리뷰에서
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

export async function GET(request: NextRequest) {
  try {
    const auth = await authenticateRequest(request);
    if (!auth) {
      return NextResponse.json(
        { success: false, error: "로그인이 필요합니다.", code: "LOGIN_REQUIRED" },
        { status: 401, headers: CORS_HEADERS }
      );
    }

    const jobs = await prisma.dowanyeoReportJob.findMany({
      where: { userId: auth.userId },
      orderBy: { createdAt: "desc" },
      select: {
        id: true,
        status: true,
        createdAt: true,
        completedAt: true,
        refundedAt: true,
      },
    });

    return NextResponse.json(
      {
        success: true,
        data: {
          jobs: jobs.map((job) => ({
            jobId: job.id,
            status: job.status, // pending | success | failed
            createdAt: job.createdAt.toISOString(),
            completedAt: job.completedAt ? job.completedAt.toISOString() : null,
            refunded: job.refundedAt != null,
          })),
        },
      },
      { headers: CORS_HEADERS }
    );
  } catch (e) {
    console.error("[GET /api/public/premium-saju/dowanyeo-report/list] 알 수 없는 오류:", e);
    return NextResponse.json(
      { success: false, error: "서버 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
