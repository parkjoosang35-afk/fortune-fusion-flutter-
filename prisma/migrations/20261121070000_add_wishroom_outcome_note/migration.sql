-- 소원 마무리 「成/放」 지원 — 대표님 4-B 판정(CHECKLIST.md).
-- outcome 컬럼(String?)은 기존에도 FULFILLED/ONGOING/REWISH 자유 문자열을
-- 받던 필드라 ADD COLUMN 없이 그대로 "RELEASED" 값만 추가로 쓸 수 있다.
-- 이 마이그레이션은 완료 기록에 남길 한 줄 메모(note, 최대 40자·앱 레이어에서
-- 강제)만 ADD COLUMN 한다 — 기존 테이블/데이터는 전혀 건드리지 않는다.
ALTER TABLE "wish_rooms" ADD COLUMN "note" TEXT;
