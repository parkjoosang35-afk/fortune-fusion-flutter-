-- [귀인지도 초심/정성/신통 구독 실결제 연동 — 2026-11-27]
-- ADD-only 수동 마이그레이션. 기존 컬럼은 전혀 변경하지 않는다.
-- subscription_plans에 구독 1회 결제당 지급할 복주머니 수량(기본+보너스)을
-- 추가한다. pouch_products(base_amount/bonus_amount)와 동일한 패턴.
-- null이면 복주머니 지급 없음(기존 알림패스 전용 구독과 100% 동일 동작 유지).
ALTER TABLE "subscription_plans" ADD COLUMN "pouch_base_amount" INTEGER;
ALTER TABLE "subscription_plans" ADD COLUMN "pouch_bonus_amount" INTEGER;
