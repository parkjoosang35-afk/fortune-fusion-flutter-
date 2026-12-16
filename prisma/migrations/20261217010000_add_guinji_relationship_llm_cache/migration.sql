-- [2026-12 귀인지도 LLM 상세 해석] relationship(GuinjiRelationship) 테이블에
-- 궁합지도(gunghap_pair_result)와 동일한 LLM 캐시 4컬럼을 추가한다.
ALTER TABLE "relationship" ADD COLUMN "llm_detail_json" TEXT;
ALTER TABLE "relationship" ADD COLUMN "llm_source" TEXT;
ALTER TABLE "relationship" ADD COLUMN "llm_model" TEXT;
ALTER TABLE "relationship" ADD COLUMN "llm_generated_at" DATETIME;
