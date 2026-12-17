-- [2026-12 귀인지도 "본인 정보 수정" 기능] 소유자(본인)의 원본 생년월일/
-- 시간/성별을 저장할 컬럼을 추가한다. 멤버(map_member)와 동일한 원본
-- 필드를 guinji_map 테이블에도 추가해, PATCH로 다시 계산·수정할 수 있게
-- 한다. 전부 nullable + 기본값 포함 — 기존 지도(마이그레이션 이전 생성분)
-- 데이터 손실 없이 그대로 유지된다.
ALTER TABLE "guinji_map" ADD COLUMN "owner_gender" TEXT;
ALTER TABLE "guinji_map" ADD COLUMN "owner_solar_lunar" TEXT;
ALTER TABLE "guinji_map" ADD COLUMN "owner_birth_date" TEXT;
ALTER TABLE "guinji_map" ADD COLUMN "owner_birth_time" TEXT;
ALTER TABLE "guinji_map" ADD COLUMN "owner_birth_time_missing" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "guinji_map" ADD COLUMN "owner_is_leap_month" BOOLEAN NOT NULL DEFAULT false;
