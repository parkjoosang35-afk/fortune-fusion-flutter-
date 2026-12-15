-- [정통종합사주 04 현실정보 "저장" 토글 — Stage 2, 2026-12]
--
-- [배경] 이전 단계(Stage 1)에서 README §5 04 "현실정보"의 5개 구조화
-- 필드(결혼/자녀/직업/연애/관심분야)를 매 신청마다 saju_engine에 그대로
-- 전달하도록 연결했다. 이번 단계는 회원이 원할 경우 이 5개 값을
-- user_profiles에 "저장"해 다음 신청 때 자동으로 다시 채워 넣을 수
-- 있게 하는 선택적 보관 컬럼을 추가한다(기존 테이블 ADD COLUMN만 —
-- 다른 마이그레이션과 동일하게 기존 데이터/컬럼은 전혀 건드리지 않는다).
--
-- [범위] 전부 nullable, 기본값 null(= "저장 안 함") — 기존 회원 전원이
-- 이 상태에서 시작하며 소급 입력은 없다. reality_interest는 다중 선택
-- 값이라 JSON 배열 문자열로 저장한다(request_payload 등 기존 컬럼과
-- 동일한 "리스트는 JSON 문자열 컬럼" 관례).
ALTER TABLE "user_profiles" ADD COLUMN "reality_marriage" TEXT;
ALTER TABLE "user_profiles" ADD COLUMN "reality_kids" TEXT;
ALTER TABLE "user_profiles" ADD COLUMN "reality_job" TEXT;
ALTER TABLE "user_profiles" ADD COLUMN "reality_love" TEXT;
ALTER TABLE "user_profiles" ADD COLUMN "reality_interest" TEXT;
ALTER TABLE "user_profiles" ADD COLUMN "reality_updated_at" DATETIME;
