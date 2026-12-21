// [도완녀 PDF 파이프라인 — TodoWrite #9b/#9c 선행] pdf-storage.ts
// ====================================================================
// [이 파일의 역할] qa-check.ts를 통과한 PDF 바이너리를 "서버 내부 비공개
// 디렉터리"에 저장/조회/삭제하는 최소 파일시스템 헬퍼. 이 파일은 PDF를
// 렌더하지도, HTTP 응답을 만들지도 않는다 — 순수 파일 I/O 레이어다.
//
// [패턴 출처 — 발명 없음, 기존 코드 그대로 포팅]
//   1) 저장 루트를 앱 디렉터리 "밖"에 두는 이유와 방식은
//      bokju-coupon-image-service.ts의 STORAGE_ROOT(
//      `process.env.BOKJU_IMAGE_DIR ?? "/var/lib/sintong/bokju-coupons"`)를
//      그대로 모방한다 — "rsync --delete나 디렉터리 교체 배포 시 이미
//      발행된 파일이 통째로 삭제될 위험"이 PDF(3개월 보관)에도 동일하게
//      적용되기 때문이다.
//   2) 쓰기/읽기/삭제 함수 모양(mkdir recursive+mode 0o700, writeFile
//      flag:'wx'+mode 0o600, readFile 그대로, unlink + ENOENT 무시)은
//      share/_shared.ts의 writeOriginalPng/readOriginalPng/removeOriginalPng를
//      그대로 포팅했다(비공개 파일 저장 관례가 이미 검증되어 있음).
//      [flag 차이 — 발명 아님, 설계 요구사항 차이 반영] share/_shared.ts의
//      writeOriginalPng는 flag:'wx'를 쓰는데(동일 shareId로 재업로드 자체를
//      막아야 하는 "최초 1회성 스냅샷" 용도), 여기 writeDowanyeoPdf는
//      flag:'w'를 쓴다 — dowanyeo PDF는 "같은 jobId로 QA 실패 후 재생성
//      가능"해야 하므로(README §6 step5 "실패 시 발급하지 않습니다"는
//      곧 "재시도하면 통과한 새 PDF로 덮어써야 한다"는 뜻 — jobId당 PDF는
//      항상 "가장 최근의 QA 통과본" 1개만 존재하면 된다). 'wx'를 쓰면
//      재생성 시도마다 EEXIST로 실패해 버리므로 설계 요구와 맞지 않는다.

import { mkdir, readFile, writeFile, unlink } from "node:fs/promises";
import path from "node:path";

/** [STORAGE_ROOT 관례 — bokju-coupon-image-service.ts와 동일] 환경변수
 * 미설정 시 앱 디렉터리 밖 고정 경로로 폴백한다(배포 시 디렉터리 교체에도
 * 생존). .env에 DOWANYEO_PDF_DIR이 없으면 이 기본값을 쓴다 — 이번 턴에
 * 실제로 `mkdir -p /var/lib/sintong/dowanyeo-pdf`로 생성·쓰기 검증을
 * 마쳤다(로컬 개발 환경 기준). */
const STORAGE_ROOT = process.env.DOWANYEO_PDF_DIR ?? "/var/lib/sintong/dowanyeo-pdf";

export class PdfStorageError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "PdfStorageError";
  }
}

/** jobId는 DowanyeoReportJob.id(Prisma autoincrement 정수)이므로 경로
 * 순회(path traversal) 위험이 애초에 없다 — 그래도 방어적으로 정수
 * 형식만 허용한다(share/_shared.ts의 shareId 정규식 검증과 동일한
 * "식별자 형식 고정" 원칙). */
function pdfPathFor(jobId: number): string {
  if (!Number.isInteger(jobId) || jobId <= 0) {
    throw new PdfStorageError(`잘못된 jobId: ${jobId}`);
  }
  return path.join(STORAGE_ROOT, `dowanyeo_${jobId}.pdf`);
}

/** [호출부 계약] 이 경로는 DowanyeoReportJob.pdfPath 컬럼에 "서버 내부
 * 파일시스템 경로"로만 저장된다 — 어떤 API 응답에도 그대로 노출되지
 * 않는다(다운로드는 반드시 토큰 검증을 거친 GET API를 통해서만, 이
 * 경로를 읽어 스트리밍한다). */
export function resolveDowanyeoPdfPath(jobId: number): string {
  return pdfPathFor(jobId);
}

/** PDF 바이너리를 비공개 디렉터리에 저장(덮어쓰기 허용 — 위 flag 설명
 * 참고). 반환값은 DB에 저장할 pdfPath 그대로다. */
export async function writeDowanyeoPdf(jobId: number, bytes: Buffer): Promise<string> {
  const filePath = pdfPathFor(jobId);
  await mkdir(STORAGE_ROOT, { recursive: true, mode: 0o700 });
  await writeFile(filePath, bytes, { flag: "w", mode: 0o600 });
  return filePath;
}

/** 저장된 PDF를 그대로 읽어 반환한다 — 렌더/변환 없이 바이트 그대로
 * (share/_shared.ts의 readOriginalPng와 동일한 "Pattern B: 사전 저장 파일
 * 단순 읽기" — PDF는 1회 렌더(Playwright, 비용 큼) 후 최대 3개월간 반복
 * 다운로드되므로, 매 요청마다 다시 만드는 Pattern A는 적합하지 않다). */
export const readDowanyeoPdf = (pdfPath: string) => readFile(pdfPath);

/** 만료 배치(TodoWrite #9d)가 파일만 지우고 행은 보존할 때 사용한다.
 * 파일이 이미 없으면(ENOENT) 조용히 성공 처리한다(share/_shared.ts의
 * removeOriginalPng와 동일한 멱등 삭제 패턴). */
export async function removeDowanyeoPdf(pdfPath: string): Promise<void> {
  try {
    await unlink(pdfPath);
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error;
  }
}
