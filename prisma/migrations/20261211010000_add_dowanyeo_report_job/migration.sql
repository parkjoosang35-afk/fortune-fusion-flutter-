-- [dowanyeo_v2(9섹션) 결제+생성 연동 — 2026-12]
--
-- [배경] 이 프로젝트는 기존에도 마이그레이션 이력과 dev.db 실제 스키마
-- 사이에 광범위한 drift가 있다(20261210010000_add_pouch_purchase_lot와
-- 동일 사례). `prisma migrate dev`가 "SQLite 개발 DB 전체 리셋 필요"를
-- 요구하여 reset 대신 수기 마이그레이션 작성 + 수동 적용 +
-- `prisma migrate resolve --applied`로 이력만 기록하는 전례를 그대로
--따른다 — 기존 테이블/데이터는 전혀 건드리지 않고 신규 테이블만
-- ADD ONLY 한다.
--
-- [내용] DowanyeoReportJob — 정통종합사주(dowanyeo_v2 9섹션) 신청 1건당
-- 1행. "admin_web 지갑이 결제 확인의 메인, saju_engine의 AbuseGuard는
-- 보조 안전장치"라는 사용자 확정 설계를 구현한다. 생성에 5분 이상
-- 걸릴 수 있어(실측 321초) 비동기 작업(시작 API + 폴링 API) 구조가
-- 필요하며, status 컬럼이 그 상태 머신(pending/success/failed)이다.
CREATE TABLE "dowanyeo_report_jobs" (
    "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    "user_id" INTEGER NOT NULL,
    "pouch_amount" INTEGER NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'pending',
    "request_payload" TEXT NOT NULL,
    "result_json" TEXT,
    "error_message" TEXT,
    "refunded_at" DATETIME,
    "started_at" DATETIME,
    "completed_at" DATETIME,
    "created_at" DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" DATETIME NOT NULL,
    CONSTRAINT "dowanyeo_report_jobs_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users" ("id") ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "dowanyeo_report_jobs_user_id_created_at_idx" ON "dowanyeo_report_jobs"("user_id", "created_at");
CREATE INDEX "dowanyeo_report_jobs_status_idx" ON "dowanyeo_report_jobs"("status");
