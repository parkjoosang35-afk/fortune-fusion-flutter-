// [도완녀 PDF 파이프라인 — TodoWrite #9d] pdf-expiry.ts
// ====================================================================
// [이 파일의 역할] `pdfExpiresAt`(생성 완료 시각 + 3개월)이 지났지만 아직
// 파일이 남아있는(pdfStatus="ready") DowanyeoReportJob을 찾아, 비공개
// 디렉터리의 실제 PDF 파일만 삭제하고 행(row)은 이력으로 보존한다.
//
// [패턴 출처 — 발명 없음] account-purge.ts(purgeDueAccounts) + 그 실행
// 스크립트 scripts/purge-withdrawn-accounts.ts의 "라이브러리 함수 /
// 실행 스크립트 분리" 구조를 그대로 포팅했다 — 라이브러리는 순수 로직만
// 담고, cron 등록 여부/스케줄은 배포 담당자의 몫으로 남긴다(해당 파일
// 주석의 "샌드박스 환경에 cron 데몬이 없거나 운영 서버 구성이 배포
// 단계에서 결정되므로, 실행 방식 선택은 배포 담당자의 몫" 원칙 동일 적용).
//
// [행(row) 보존 원칙 — schema.prisma pdfExpiresAt 주석 그대로] "행 자체는
// 이력으로 보존 — 기존 point_expiry_batches와 동일하게 '삭제는 파일만,
// 행은 유지' 원칙". 이 함수는 pdfPath만 null로 되돌리고 pdfStatus를
// "expired"로 전환한다 — resultJson(9섹션 LLM 원문), pouchAmount(과금
// 이력) 등 다른 컬럼은 전혀 건드리지 않는다.
//
// [다운로드 차단 메커니즘] GET pdf/[jobId]/download/route.ts는 이미
// `!job.pdfPath` 조건에서 404를 반환하므로(토큰이 살아있어도), pdfPath를
// null로 되돌리는 것만으로 다운로드가 즉시 차단된다 — 이 파일은 그
// 라우트 코드를 변경하지 않는다(이미 구현된 방어 그대로 재사용).
//
// [멱등성] pdfPath가 이미 null이거나 파일이 물리적으로 없는 경우도
// 정상 처리한다(removeDowanyeoPdf 자체가 ENOENT를 무시 — pdf-storage.ts
// 참고). 같은 배치를 하루에 여러 번 돌려도 안전하다.
import "server-only";
import { prisma } from "@/lib/db";
import { removeDowanyeoPdf, resolveDowanyeoPdfPath } from "@/lib/dowanyeo-pdf/pdf-storage";

export interface PdfExpirySummary {
  jobId: number;
  removed: boolean;
  /** 파일 삭제 자체가 실패한 경우(권한 등 비정상 상황) — 이 경우 DB
   * 상태는 전환하지 않고 다음 배치 실행 때 재시도되도록 남겨둔다(파일은
   * 못 지웠는데 DB만 "만료 처리됨"으로 표시하면, 실제로는 여전히
   * 디스크에 남아있는 PDF가 "지워졌다"고 거짓 기록되는 모순이 생기므로). */
  error?: string;
}

/** `pdfStatus="ready"`이면서 `pdfExpiresAt`이 이미 지난 Job을 모두 찾아
 * 파일만 삭제하고 `pdfStatus="expired"`, `pdfPath=null`로 전환한다.
 * `pdfDownloadToken`/`pdfExpiresAt`은 그대로 보존한다(언제 어떤 토큰이
 * 발급되었는지는 감사 목적상 지우지 않는다 — point_expiry_batches류의
 * "행은 이력으로 유지" 원칙과 동일. 어차피 pdfPath가 null이 되는 순간
 * 다운로드 라우트가 토큰 유효성과 무관하게 404를 반환하므로 토큰이
 * 남아있어도 더 이상 실질적 접근권이 아니다). */
export async function expireDuePdfs(now: Date = new Date()): Promise<PdfExpirySummary[]> {
  const due = await prisma.dowanyeoReportJob.findMany({
    where: {
      pdfStatus: "ready",
      pdfExpiresAt: { lte: now },
      pdfPath: { not: null },
    },
    select: { id: true, pdfPath: true },
  });

  const summaries: PdfExpirySummary[] = [];
  for (const job of due) {
    // [TOCTOU 방어 — updateMany where로 원자적 선점] 삭제 도중 다른
    // 프로세스/중복 실행이 같은 파일을 두 번 건드리지 않도록, 먼저
    // pdfStatus를 "expired"로 선점한 뒤에만 실제 파일 삭제를 수행한다
    // (pdf/[jobId]/route.ts의 "generating" 선점과 동일한 원자적 가드
    // 패턴 — where에 pdfStatus:"ready" 조건을 걸어 claimed.count가
    // 1일 때만 이 Job을 내가 처리 중임을 보장한다).
    const claimed = await prisma.dowanyeoReportJob.updateMany({
      where: { id: job.id, pdfStatus: "ready" },
      data: { pdfStatus: "expired", pdfPath: null },
    });
    if (claimed.count !== 1) {
      // 다른 실행이 이미 선점/처리함 — 건너뛴다.
      continue;
    }

    if (!job.pdfPath) {
      summaries.push({ jobId: job.id, removed: true });
      continue;
    }

    // [실제 파일시스템 절대경로 재구성 — job.pdfPath를 그대로 쓰지 않는다]
    // DB의 pdfPath 컬럼에는 파일명만 저장되어 있다(POST pdf/[jobId]/route.ts:
    // `pdfPath: \`dowanyeo_${jobId}.pdf\`` — 디렉터리 없이 파일명뿐). 이
    // 값을 그대로 unlink에 넘기면 프로세스의 현재 작업 디렉터리(cwd) 기준
    // 상대경로로 해석되어 실제 저장 위치(STORAGE_ROOT)를 찾지 못하고
    // ENOENT로 조용히 무시된다(removeDowanyeoPdf가 ENOENT를 멱등 처리하므로
    // 에러도 나지 않고 그냥 아무 일도 안 일어난다 — 반드시
    // resolveDowanyeoPdfPath(jobId)로 STORAGE_ROOT와 결합한 절대경로를
    // 다시 계산해야 한다. download route.ts GET 핸들러가 이미 이 방식을
    // 쓰고 있으므로 동일 패턴을 따른다).
    const absolutePath = resolveDowanyeoPdfPath(job.id);
    try {
      await removeDowanyeoPdf(absolutePath);
      summaries.push({ jobId: job.id, removed: true });
    } catch (error) {
      // [파일 삭제 실패 — DB는 이미 expired로 전환됨] removeDowanyeoPdf는
      // ENOENT를 이미 내부에서 무시하므로, 여기까지 예외가 올라온다는
      // 것은 권한 등 비정상 상황이다. DB 상태를 되돌리지는 않는다(토큰
      // 기반 다운로드는 pdfPath=null 체크로 이미 차단되어 있으므로
      // 고객 입장에서 보안 문제는 없음) — 서버 로그로 남겨 운영자가
      // 디스크에 남은 파일을 수동 정리하도록 한다.
      const message = error instanceof Error ? error.message : String(error);
      console.error(`[pdf-expiry] Job#${job.id} 파일 삭제 실패(DB는 expired 처리됨):`, message);
      summaries.push({ jobId: job.id, removed: false, error: message });
    }
  }

  return summaries;
}
