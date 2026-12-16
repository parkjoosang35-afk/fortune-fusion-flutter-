-- [네이버 간편가입 연동] users.naver_id 컬럼 추가 (kakao_id/google_id와 동일 패턴)
ALTER TABLE "users" ADD COLUMN "naver_id" TEXT;
CREATE UNIQUE INDEX "users_naver_id_key" ON "users"("naver_id");
