-- [귀인지도 1회용 초대 토큰 — 멱등 재시도 지원 컬럼 추가]
-- guinji_invite.used_member_id — 참여 완료 시 생성된 GuinjiMapMember.id를
-- 기록해, 네트워크 재시도/중복 클릭으로 같은 토큰이 다시 호출돼도 재계산
-- 없이 동일 결과를 반환할 수 있게 한다(FK 없음, 조회 전용).
ALTER TABLE "guinji_invite" ADD COLUMN "used_member_id" INTEGER;
