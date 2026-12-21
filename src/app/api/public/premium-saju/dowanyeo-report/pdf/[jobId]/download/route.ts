// [dowanyeo_v2(9섹션) PDF 다운로드(토큰 검증) — TodoWrite #9c] GET
// /api/public/premium-saju/dowanyeo-report/pdf/[jobId]/download?token=...
//
// [이 라우트의 역할] POST pdf/[jobId](9b, 이미 구현·검증 완료)가 발급한
// pdfDownloadToken을 검증한 뒤, 비공개 디렉터리에 저장된 PDF 바이너리를
// 그대로 스트리밍한다. 이 파일은 PDF를 렌더하지 않는다 — pdf-storage.ts의
// readDowanyeoPdf()로 "이미 저장된 바이트"를 읽어 그대로 반환하는 순수
// 조회 레이어다(pdf-storage.ts 주석의 "Pattern B: 사전 저장 파일 단순
// 읽기" 그대로).
//
// [설계 패턴 출처 — 발명 없음] share/[shareId]/route.ts GET과 동일한
// "토큰(식별자) 자체가 유일한 접근 통제 수단" 철학을 따른다 — shareId가
// 공개 식별자이자 접근권인 것처럼, 여기서는 jobId(공개 가능, 추측해도
// 의미 없음)와 별개로 pdfDownloadToken(randomBytes(16) — 추측 불가능한
// 32자리 hex)이 실제 접근권이다. Flutter가 이 URL을 webview/브라우저
// "다운로드" 액션에 그대로 쓸 수 있어야 하므로(Authorization 헤더를
// 싣기 어려운 호출 경로), JWT 로그인 검증은 요구하지 않는다 — 대신
// bokju-coupon-service.ts의 redeemToken과 동일한 신뢰 수준의 1회성
// 고엔트로피 토큰이 그 역할을 대신한다.
//
// [보안 — 열거(enumeration) 방지] jobId가 존재하지 않거나, pdfStatus가
// "ready"가 아니거나, 토큰이 일치하지 않는 경우는 전부 동일한 404
// NOT_FOUND로 응답한다(share/_shared.ts와 동일 원칙 — 존재 여부를
// 외부에 드러내지 않는다). 다만 "토큰이 정확히 일치했는데 만료된" 경우만
// 410 EXPIRED로 구분한다 — 이미 올바른 토큰을 제시했다는 것 자체가 과거
// 정당한 접근권을 가졌다는 증거이므로, 이 경우에 한해 "만료되었다"는
// 사실을 알려줘도 열거 공격에 새로운 정보를 주지 않는다(사용자가 "PDF
// 받기"를 다시 눌러 재생성을 시도하도록 안내할 수 있다).
//
// [토큰 비교 — 타이밍 공격 방어] 단순 `===` 대신 crypto.timingSafeEqual을
// 쓴다 — 길이가 다르면 즉시 불일치 처리(timingSafeEqual은 길이가 다르면
// 예외를 던지므로 먼저 길이를 확인한다).
import { timingSafeEqual } from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { prisma } from "@/lib/db";
import { resolveDowanyeoPdfPath, readDowanyeoPdf } from "@/lib/dowanyeo-pdf/pdf-storage";

export const dynamic = "force-dynamic";

const CORS_HEADERS = { "Access-Control-Allow-Origin": "*" };

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 204,
    headers: {
      ...CORS_HEADERS,
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
    },
  });
}

function notFound() {
  return NextResponse.json(
    { success: false, error: "다운로드 링크를 찾을 수 없습니다.", code: "NOT_FOUND" },
    { status: 404, headers: CORS_HEADERS }
  );
}

/** [타이밍 공격 방어] 두 문자열을 상수 시간으로 비교한다. 길이가 다르면
 * timingSafeEqual 자체가 예외를 던지므로, 그 경우 즉시 false로 취급한다
 * (길이 비교 단계에서 타이밍 차이가 나더라도, 토큰 길이는 고정
 * 32자리 hex이므로 공격자가 얻을 수 있는 정보가 없다 — bokju-coupon
 * redeemToken 검증과 동일 수준 방어). */
function tokensMatch(provided: string, expected: string): boolean {
  const a = Buffer.from(provided, "utf8");
  const b = Buffer.from(expected, "utf8");
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ jobId: string }> }
) {
  try {
    const { jobId: jobIdRaw } = await params;
    const jobId = Number(jobIdRaw);
    if (!Number.isInteger(jobId) || jobId <= 0) {
      return notFound();
    }

    const token = request.nextUrl.searchParams.get("token");
    if (!token || token.length === 0) {
      return notFound();
    }

    const job = await prisma.dowanyeoReportJob.findUnique({ where: { id: jobId } });
    if (
      !job ||
      job.pdfStatus !== "ready" ||
      !job.pdfDownloadToken ||
      !job.pdfExpiresAt ||
      !job.pdfPath
    ) {
      return notFound();
    }

    if (!tokensMatch(token, job.pdfDownloadToken)) {
      return notFound();
    }

    // [토큰은 일치 확인 완료 — 이제부터는 만료를 구분해 알려도 안전]
    if (job.pdfExpiresAt.getTime() <= Date.now()) {
      return NextResponse.json(
        {
          success: false,
          error: "다운로드 유효기간(발급 후 3개월)이 지났습니다. 리포트 화면에서 PDF를 다시 받아주세요.",
          code: "EXPIRED",
        },
        { status: 410, headers: CORS_HEADERS }
      );
    }

    // [경로 재구성 — job.pdfPath 컬럼 문자열을 그대로 신뢰하지 않는다]
    // DB의 pdfPath는 `dowanyeo_${jobId}.pdf`(파일명)로만 기록되어 있고
    // (route.ts POST 핸들러 참고), 저장소 루트와 결합한 "실제 파일시스템
    // 경로"는 pdf-storage.ts의 pdfPathFor(jobId)가 jobId로부터 결정론적으로
    // 계산한다 — jobId는 이미 위에서 Number.isInteger + token 검증을
    // 모두 통과했으므로 경로순회(path traversal) 위험이 없다.
    const filePath = resolveDowanyeoPdfPath(jobId);
    let bytes: Buffer;
    try {
      bytes = await readDowanyeoPdf(filePath);
    } catch (error) {
      // [파일이 물리적으로 없는 경우] pdfStatus="ready"인데 파일이 없는
      // 것은 비정상 상태다(예: 만료 삭제 배치(#9d)가 pdfStatus 갱신보다
      // 먼저 파일을 지운 경쟁 상태, 또는 수동 삭제). 고객에게는 그냥
      // "찾을 수 없다"로만 알리고, 서버 로그에 비정상 상태를 남긴다.
      console.error(
        `[GET .../pdf/${jobId}/download] pdfStatus=ready이지만 파일 읽기 실패(비정상):`,
        error
      );
      return notFound();
    }

    return new NextResponse(new Uint8Array(bytes), {
      status: 200,
      headers: {
        ...CORS_HEADERS,
        "Content-Type": "application/pdf",
        "Content-Length": String(bytes.length),
        "Content-Disposition": `attachment; filename="dowanyeo_${jobId}.pdf"`,
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
      },
    });
  } catch (e) {
    console.error("[GET /api/public/premium-saju/dowanyeo-report/pdf/[jobId]/download] 오류:", e);
    return NextResponse.json(
      { success: false, error: "PDF 다운로드 중 오류가 발생했습니다." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
