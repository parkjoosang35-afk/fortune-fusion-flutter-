-- 귀인지도 회원가입 및 통합 사주 프로필 시스템 — PART 3-2(버전 필드) +
-- 어뷰징 방지(30일 수정 횟수 추적) 대응. 기존 테이블/데이터는 전혀
-- 건드리지 않는다(전부 nullable 또는 기본값 포함 ADD COLUMN — 기존
-- 회원 전원 소급 영향 없음).
ALTER TABLE "user_profiles" ADD COLUMN "profile_version" INTEGER NOT NULL DEFAULT 1;
ALTER TABLE "user_profiles" ADD COLUMN "engine_version" TEXT NOT NULL DEFAULT 'phase1-4-v1';
ALTER TABLE "user_profiles" ADD COLUMN "last_birth_edit_at" DATETIME;
ALTER TABLE "user_profiles" ADD COLUMN "birth_edit_count_30d" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "user_profiles" ADD COLUMN "birth_edit_window_start" DATETIME;
