-- [TodoWrite #5 — dowanyeo_report_jobs에 PDF 파일경로+만료일(3개월)+다운로드
-- 토큰 필드 추가, 2026-12]
--
-- [배경] 이 프로젝트는 기존에도 마이그레이션 이력과 dev.db 실제 스키마
-- 사이에 광범위한 drift가 있어(20261211010000_add_dowanyeo_report_job 등
-- 여러 선례) `prisma migrate dev`가 전체 리셋을 요구한다. 선례와 동일하게
-- 수기 마이그레이션 작성 + 수동 적용(sqlite3 CLI) +
-- `prisma migrate resolve --applied`로 이력만 기록하는 방식을 따른다 —
-- 기존 테이블/데이터는 전혀 건드리지 않고 컬럼만 ADD ONLY 한다.
--
-- [내용] dowanyeo_report_jobs(기존 테이블)에 PDF 생성/다운로드/만료 관리를
-- 위한 4개 컬럼을 추가한다. 전부 nullable 또는 기본값 포함이라 기존 행
-- (이미 success/failed로 종결된 9섹션 LLM 생성 Job들)은 전부
-- pdf_status='pending'으로 안전하게 채워지며 데이터 손실이 없다.
ALTER TABLE "dowanyeo_report_jobs" ADD COLUMN "pdf_path" TEXT;
ALTER TABLE "dowanyeo_report_jobs" ADD COLUMN "pdf_expires_at" DATETIME;
ALTER TABLE "dowanyeo_report_jobs" ADD COLUMN "pdf_download_token" TEXT;
ALTER TABLE "dowanyeo_report_jobs" ADD COLUMN "pdf_status" TEXT NOT NULL DEFAULT 'pending';

CREATE UNIQUE INDEX "dowanyeo_report_jobs_pdf_download_token_key" ON "dowanyeo_report_jobs"("pdf_download_token");
CREATE INDEX "dowanyeo_report_jobs_pdf_status_pdf_expires_at_idx" ON "dowanyeo_report_jobs"("pdf_status", "pdf_expires_at");
