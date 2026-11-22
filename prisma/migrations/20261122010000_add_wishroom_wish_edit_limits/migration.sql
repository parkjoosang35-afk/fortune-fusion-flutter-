-- S6 마무리 — "소원 수정 제한"(대표님 S6 우선순위 1차 판정). app3/extras.js
-- WishEdit3 · flow.js editWish()/rewish()/setGoal() 1:1 포팅에 필요한 컬럼 추가.
-- 기존 테이블/데이터는 전혀 건드리지 않는다(전부 nullable 또는 기본값 포함 ADD COLUMN).
ALTER TABLE "wish_rooms" ADD COLUMN "goal_days" INTEGER;
ALTER TABLE "wish_rooms" ADD COLUMN "wish_edits_today" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "wish_rooms" ADD COLUMN "wish_edits_reset_date" TEXT;
ALTER TABLE "wish_rooms" ADD COLUMN "rewished" BOOLEAN NOT NULL DEFAULT false;
