-- [2026-12 귀인지도 LLM 실패 환불] unlock_record(GuinjiUnlockRecord) 테이블에
-- 궁합지도(gunghap_unlock_record)와 동일한 amount 컬럼을 추가한다.
ALTER TABLE "unlock_record" ADD COLUMN "amount" INTEGER NOT NULL DEFAULT 0;
