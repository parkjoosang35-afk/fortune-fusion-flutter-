// [도완녀 PDF 만료 배치 — TodoWrite #9d] expire-dowanyeo-pdfs.ts
//
// `DowanyeoReportJob.pdfExpiresAt`(생성 완료 시각 + 3개월)이 도래했지만
// 아직 pdfStatus="ready"인 Job을 찾아, src/lib/dowanyeo-pdf/pdf-expiry.ts의
// expireDuePdfs()로 실제 파일만 삭제하고 행은 이력으로 보존한다
// (schema.prisma pdfExpiresAt 주석 — "삭제는 파일만, 행은 유지").
//
// 실행(수동): cd /home/user/admin_web && npm run expire:dowanyeo-pdfs
// (= NODE_OPTIONS=--conditions=react-server tsx scripts/expire-dowanyeo-pdfs.ts
//  — pdf-expiry.ts/pdf-storage.ts가 "server-only"를 import하므로, Next.js
//  서버 번들 밖(tsx 단독 실행)에서 돌릴 때는 react-server 조건을 켜야
//  한다. purge:withdrawn npm 스크립트와 동일한 이유·동일한 처리.)
// 실행(cron 예시, 매일 새벽 4시 — purge-withdrawn-accounts.ts와 동일 시간대):
//   0 4 * * * cd /home/user/admin_web && npm run expire:dowanyeo-pdfs >> logs/pdf-expiry.log 2>&1
//
// [주의] purge-withdrawn-accounts.ts와 동일한 이유로 이 스크립트는 cron
// 등록 자체를 수행하지 않는다 — 실행 방식(cron/systemd timer 등) 선택은
// 배포 담당자의 몫으로 남긴다(인프라 결정을 임의로 하지 않는다는 원칙).
import "dotenv/config";
import { prisma } from "@/lib/db";
import { expireDuePdfs } from "@/lib/dowanyeo-pdf/pdf-expiry";

async function main() {
  console.log(`[expire-dowanyeo-pdfs] 시작: ${new Date().toISOString()}`);

  const summaries = await expireDuePdfs();

  if (summaries.length === 0) {
    console.log("만료 대상 PDF 없음.");
  } else {
    for (const s of summaries) {
      if (s.removed) {
        console.log(`- jobId=${s.jobId}: 파일 삭제 완료, pdfStatus=expired`);
      } else {
        console.log(`- jobId=${s.jobId}: 파일 삭제 실패(DB는 expired 처리됨) - ${s.error}`);
      }
    }
  }

  const removedCount = summaries.filter((s) => s.removed).length;
  const failedCount = summaries.length - removedCount;
  console.log(
    `[expire-dowanyeo-pdfs] 종료: 대상 ${summaries.length}건 중 ${removedCount}건 삭제 완료` +
      (failedCount > 0 ? `, ${failedCount}건 파일 삭제 실패(수동 확인 필요)` : "") +
      "."
  );

  await prisma.$disconnect();
}

main().catch((e) => {
  console.error("[expire-dowanyeo-pdfs] 실패:", e);
  process.exit(1);
});
